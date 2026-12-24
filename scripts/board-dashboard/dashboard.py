#!/usr/bin/env python3
"""Stakeholder dashboard: one self-contained local HTML page built from board.py's data.

Usage:
  python3 dashboard.py [--output PATH] [--objectives PATH]

A source that cannot be read is filled from the last good reply, labelled with its age. Those replies are
kept beside the page (OUTPUT.cache.json, mode 0600) and are treated as untrusted when loaded. If a new
page would hold less than the existing one, the existing page is kept and labelled instead.

Stdlib only; needs board.py beside it. All GitHub reads go through board.collect() (read-only
allowlist, the owner's own gh login, no AI). The page holds no token and loads nothing.

Exit codes: 0 complete, 1 written but PARTIAL (something is "Not known" or from an earlier read),
2 nothing written.
"""
from __future__ import annotations

import argparse
import base64
import calendar
import hashlib
import html
import importlib.util
import json
import math
import os
import re
import stat
import sys
import tempfile
import time
from urllib.parse import urlsplit

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_OUTPUT = "~/Library/Application Support/BoardDashboard/dashboard.html"
STALE_MINUTES = 15
FIRST_ROWS = 8
SAMPLE_P0 = 5
SHORT_MAX = 80
TASK_REPO = "gnovoab/ai-task-board"
INBOX = "https://github.com/gnovoab/ai-task-board/issues/238"
TITLE_MAX = 300
NOT_KNOWN = "Not known"
NOT_AVAILABLE = "Not available"
FILE_MAX = 32 * 1024 * 1024
BOARD_SOURCES = tuple("board " + name for name in ("engineering", "workspace"))
PR_SOURCES = ("playbook PRs", "casino PRs")


def load_board():
    spec = importlib.util.spec_from_file_location("board", os.path.join(HERE, "board.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


board = load_board()


# --- data ------------------------------------------------------------------------------------------
def source_name(argv):
    """The name board.collect() gives the read made with this argv."""
    if argv[1] == "project":
        return "board " + next(k for k, v in board.BOARDS.items() if v == argv[3])
    short = next(k for k, v in board.REPOS.items() if v == argv[4])
    return short + (" PRs" if argv[1] == "pr" else " CI")


def collect_with(run, now):
    """board.collect() over the given reader, plus the raw replies by source name."""
    replies = {}

    def recording(argv):
        value = run(argv)
        replies[source_name(argv)] = value
        return value

    original = board.run
    board.run = recording
    try:
        return board.collect(now), replies
    finally:
        board.run = original


def collect(now=None, cached=None):
    """One live pass through board.collect(); failed sources are then replayed from `cached`.

    The replay makes no gh call. board.build() and rows drop some fields, hence the raw replies.
    Adds model["earlier"] (sources shown from an earlier read), model["fresh"] (replies worth keeping)
    and model["holds"] (sources the page has data for).
    """
    now = time.time() if now is None else now
    cached = cached or {}
    live, errors = board.run, {}

    def reading(argv):
        try:
            return live(argv)
        except (board.SourceError, board.Refused) as error:
            errors[source_name(argv)] = error
            raise

    model, replies = collect_with(reading, now)
    failed = {k: v["note"] for k, v in model["sources"].items() if not v["ok"]}
    fresh = {k: v for k, v in replies.items() if k not in failed}
    usable = {k for k, note in failed.items() if k in cached and note != "truncated"}
    earlier, rows = {}, None
    if usable:
        def replay(argv):
            name = source_name(argv)
            if name in usable:
                return cached[name]["data"]
            if name in errors:
                raise errors[name]
            return replies[name]

        try:
            merged, merged_replies = collect_with(replay, now)
            merged_rows = rows_from(merged_replies)
        except Exception:  # cached data is untrusted: if it cannot be processed it is not used
            pass
        else:
            earlier = {k: {"read_at": cached[k]["read_at"], "reason": failed[k]}
                       for k in usable if merged["sources"][k]["ok"]}
            for name, note in failed.items():
                merged["sources"][name] = {"ok": False, "note": note}
            merged["partial"] = True
            model, rows = merged, merged_rows
    model["earlier"], model["fresh"] = earlier, fresh
    model["holds"] = sorted(k for k, v in model["sources"].items()
                            if v["ok"] or k in earlier or v["note"] == "truncated")
    return model, rows_from(replies) if rows is None else rows


def read_own_file(path, private=False):
    """Text of a regular file owned by this user (not a symlink, bounded size), else None."""
    try:
        handle = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        with os.fdopen(handle, "rb") as fh:
            info = os.fstat(fh.fileno())
            if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_size > FILE_MAX
                    or (private and info.st_mode & 0o077)):
                return None
            return fh.read(FILE_MAX).decode("utf-8")
    except (OSError, UnicodeDecodeError):
        return None


def well_formed(name, data):
    if name in BOARD_SOURCES:
        return (isinstance(data, dict) and isinstance(data.get("items"), list)
                and all(isinstance(i, dict) and isinstance(i.get("content") or {}, dict) for i in data["items"]))
    return isinstance(data, list) and all(isinstance(i, dict) for i in data)


def load_cache(path, now):
    """{source: {read_at, data}}. Anything unexpected is dropped, never repaired."""
    text = read_own_file(path, private=True)
    try:
        stored = json.loads(text) if text else None
    except (ValueError, RecursionError):
        stored = None
    if not isinstance(stored, dict) or stored.get("schema") != 1 or not isinstance(stored.get("sources"), dict):
        return {}
    good = {}
    for name in SOURCE_WORDS:
        entry = stored["sources"].get(name)
        if not isinstance(entry, dict):
            continue
        read_at = entry.get("read_at")
        if (type(read_at) in (int, float) and math.isfinite(read_at) and 0 < read_at <= now + 60
                and well_formed(name, entry.get("data"))):
            good[name] = {"read_at": read_at, "data": entry["data"]}
    return good


def redacted(value):
    if isinstance(value, str):
        return board._TOKEN_RE.sub("[redacted]", value)
    if isinstance(value, list):
        return [redacted(v) for v in value]
    if isinstance(value, dict):
        return {k: redacted(v) for k, v in value.items()}
    return value


def save_cache(path, entries):
    write_private(path, json.dumps({"schema": 1, "sources": redacted(entries)}))


def rows_from(replies):
    """One row per (repository, number), keeping board.build()'s preference for the Project field."""
    rows = {}
    for name in board.BOARDS:
        reply = replies.get("board " + name)
        items = reply.get("items") if isinstance(reply, dict) else None
        for item in items if isinstance(items, list) else []:
            content = item.get("content") if isinstance(item, dict) else None
            if not isinstance(content, dict) or type(content.get("number")) is not int:
                continue
            key = (str(content.get("repository") or "?"), content["number"])
            if key in rows and (rows[key]["has_project"] or not item.get("project")):
                continue
            rows[key] = {"repo": key[0], "number": key[1], "has_project": bool(item.get("project")),
                         "title": board.clean(item.get("title"), TITLE_MAX),
                         "status": text_or_none(item.get("status")), "owner": text_or_none(item.get("owner")),
                         "priority": text_or_none(item.get("priority")), "url": content.get("url"),
                         "stream": board.item_stream(item, name), "parked": board.is_parked(item)}
    return rows


def text_or_none(value):
    return board.clean(value) if isinstance(value, str) and value.strip() else None


def load_objectives(path):
    with open(path, encoding="utf-8") as fh:
        objectives = json.load(fh)["objectives"]
    if not isinstance(objectives, list) or not all(
            isinstance(o, dict) and isinstance(o.get("title"), str) and isinstance(o.get("work", []), list)
            and isinstance(o.get("proposed", []), list) and all(type(n) is int and n > 0 for n in o.get("proposed", []))
            for o in objectives):
        raise ValueError("objectives must be a list of {title, source, work, proposed}")
    return objectives


# --- words and safety ------------------------------------------------------------------------------
def esc(value):
    return html.escape(str(value), quote=True)


def safe_url(value):
    """The URL if it is a plain https://github.com address, else None."""
    if not isinstance(value, str) or re.search(r"[\s\\\x00-\x1f\x7f]", value) or not value.isascii():
        return None
    try:
        parts = urlsplit(value)
    except ValueError:
        return None
    return value if parts.scheme == "https" and parts.netloc == "github.com" else None


_COMMIT_PREFIX = r"^(?:feat|fix|chore|docs|refactor|test|ci|build|perf)(?:\([^)]*\))?!?:\s*"
_BRACKETS = r"^\s*(?:\[[^\]]*\]\s*)+"
_ID_PREFIX = r"^(?:EPIC|Epic|[A-Z]{1,6}[0-9]*(?:-[A-Z0-9]+)+|[A-Z]{1,4}[0-9]+(?:\.[0-9]+)*)(?:\s*[:\u2014\u2013|]\s*|\s+-\s+)"
_REF = (r"(?:(?<!merged )(?<!open )\b(?:PR|pull request|issue)s?\s*(?:[\w./-]*#)?\d+|(?<![\w.-])[\w./-]*#\d+"
        r"|(?<![\w./-])(?=[0-9a-f]*\d)(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}(?![\w/-]|\.\w))")
_CHAIN = r"%s(?:\s*(?:,|and\b|&|\+|/)\s*%s)*" % (_REF, _REF)
# A reference that ends a phrase takes its introducing word with it, so nothing is left dangling.
_TRAILING_REF = (r"(?:\b(?:for|at|on|in|from|of|via|per|see|after|before|by|to|with|refs?|closes|fixes)\s+)?"
                 + _CHAIN + r"(?=\s*(?:$|[),;:.(\]\u2014\u2013]))")
_WORDS = (
    (r"\bCI (checks?)\b", r"automated \1"),
    (r"\bCI\b", "automated checks"),
    (r"\b(?:PRs|pull requests)\b", "changes"),
    (r"\b(?:PR|pull request)\b", "change"),
    (r"\bSHAs?\b", "version"),
    (r"\bbacklog\b", "later work"),
)


def _is_code(token):
    """A path, file name, hyphenated word, identifier or option: never reworded."""
    core = token.strip(".:!?'\"")
    return bool(re.search(r"[/_]|\w[-.]\w|^--\w", core))


def shorten(text, limit=SHORT_MAX):
    if len(text) <= limit:
        return text
    head = text[:limit + 1].rsplit(" ", 1)[0][:limit]
    if head.count("(") > head.count(")"):
        head = head[:head.rindex("(")]
    head = re.sub(r"(?:\s+(?:and|or|for|from|at|of|in|on|to|with|by|the|a|an|[&+/\u2014\u2013-]))+$", "", head.rstrip())
    return head.rstrip(" -:,;.\u2014\u2013(") + "\u2026"


def plain(title):
    """Level-1 wording: drop reference numbers and code ids, translate engineering words, cut short.

    Nothing inside code, paths or hyphenated words is altered. The unaltered title stays available in
    the engineering section.
    """
    kept = []

    def keep(value):
        kept.append(value)
        return "\ue000%d\ue001" % (len(kept) - 1)

    text = re.sub("[\ue000\ue001]", "", str(title))
    text = re.sub(r"`([^`]*)`", lambda m: keep(m.group(1)), text)
    for pattern in (_BRACKETS, _ID_PREFIX, _BRACKETS, _COMMIT_PREFIX, _ID_PREFIX):
        text = re.sub(pattern, "", text, flags=re.I if pattern == _COMMIT_PREFIX else 0)
    text = re.sub(r"https?://[^\s)\]]+", "", text)
    previous = None
    while previous != text:
        previous = text
        text = re.sub(_TRAILING_REF, "", text, flags=re.I)
        text = re.sub(r"\(\s*[,;/&+-]*\s*\)", "", text)
        text = " ".join(text.split()).rstrip(" -:,;/&+\u2014\u2013")
    text = re.sub(_CHAIN, "", text, flags=re.I)
    text = re.sub(r"[^\s()\[\],;]+", lambda m: keep(m.group(0)) if _is_code(m.group(0)) else m.group(0), text)
    for pattern, replacement in _WORDS:
        text = re.sub(pattern, replacement, text, flags=re.I)
    translated = bool(text) and not text.startswith("\ue000")
    while "\ue000" in text:
        text = re.sub("\ue000(\\d+)\ue001", lambda m: kept[int(m.group(1))], text)
    text = " ".join(text.split())
    while True:
        shorter = re.sub(r"\s*\([^()]*\)\s*$", "", text)
        if shorter == text or not shorter:
            break
        text = shorter
    text = re.sub(r"\(\s+", "(", text)
    text = re.sub(r"\s+([,;:.])", r"\1", text).strip(" -:,;/&+\u2014\u2013")
    if not text:
        return "Untitled work item"
    return shorten(text[:1].upper() + text[1:] if translated else text)


STATUS_WORDS = {"Todo": "Not started", "In Progress": "Recorded as in progress", "Blocked": "Recorded as blocked",
                "Done": "Closed on the board; acceptance not recorded", "Backlog": "Set aside for later",
                "Parked": "Set aside for later"}
STATUS_ORDER = {"Blocked": 0, "In Progress": 1, "Todo": 2}
PRIORITY_WORDS = {"P0": "Highest (P0)", "P1": "High (P1)", "P2": "Medium (P2)", "P3": "Low (P3)"}


def status_words(status):
    return NOT_KNOWN if status is None else STATUS_WORDS.get(status, plain(status))


def priority_words(priority):
    return NOT_AVAILABLE if priority is None else PRIORITY_WORDS.get(priority, plain(priority))


ROLE_WORDS = {"human": "You", "devops-cicd": "DevOps CI/CD", "qa-engineer": "QA Engineer", "product-qa": "Product QA",
              "api-designer": "API Designer", "ai-cost-optimizer": "AI Cost Optimizer"}


def who(owner):
    if owner is None:
        return "Not recorded"
    return ROLE_WORDS.get(owner) or " ".join(w[:1].upper() + w[1:] for w in owner.replace("-", " ").split())


def rank(row):
    p = row.get("priority")
    return (p is None, p or "", row.get("repo", ""), row.get("number", 0))


def age_words(seconds):
    mins = int(seconds // 60)
    if mins < 1:
        return "less than a minute old"
    if mins < 120:
        return "%d minutes old" % mins
    return "%d hours old" % (mins // 60) if mins < 2880 else "%d days old" % (mins // 1440)


REASONS = {
    "rate-limited": "GitHub's request allowance is used up for now. Refreshing straight away will not help; "
                    "try again later, normally within an hour.",
    "timed out": "GitHub did not answer in time.",
    "gh not found": "The GitHub command-line tool could not be found on this computer.",
    "truncated": "There are more records than one read returns.",
    "unexpected shape": "GitHub's answer was not in the expected form.",
    "unreadable JSON": "GitHub's answer was not in the expected form.",
}


def reasons(sources):
    notes = (v["note"] for v in sources.values() if not v["ok"])
    return " ".join(sorted({REASONS.get(n, "GitHub returned an error; see the engineering section.")
                            for n in notes}))


def iso(seconds):
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(seconds))


def local_words(seconds):
    return time.strftime("%a %d %b %Y, %H:%M %Z", time.localtime(seconds))


def made_at(model):
    return calendar.timegm(time.strptime(model["generated_at"], "%Y-%m-%dT%H:%M:%SZ"))


def since(model, read_at):
    return 'read %s (<span class="since" data-since="%s">%s</span>)' % (
        esc(local_words(read_at)), iso(read_at), esc(age_words(made_at(model) - read_at)))


def is_old(model, sources):
    return any(k in model["earlier"] for k in sources)


def old_note(model, sources):
    """The label on a section that holds data from an earlier read."""
    used = [k for k in sources if k in model["earlier"]]
    if not used:
        return ""
    return ('<p class="banner">&#9650; Last good data, not current: %s. Could not be read this time: %s.</p>'
            % (since(model, min(model["earlier"][k]["read_at"] for k in used)),
               esc(", ".join(SOURCE_WORDS[k] for k in used))))


def nothing_then():
    return unknown("", "Nothing was recorded at the last good read. The current position is not known.")


# --- html pieces -----------------------------------------------------------------------------------
def link(url, label, context):
    url = safe_url(url)
    if not url:
        return '<span class="muted">No GitHub link available</span>'
    return '<a href="%s" rel="noreferrer">%s<span class="sr">: %s</span></a>' % (esc(url), esc(label), esc(context))


def rows_list(entries, label, first=FIRST_ROWS):
    """One-line rows: the first ones shown, the remainder behind a disclosure."""
    out = '<ul class="rows">%s</ul>' % "".join(entries[:first])
    if len(entries) > first:
        out += '<details><summary>Show the rest of %s</summary><ul class="rows">%s</ul></details>' % (
            esc(label), "".join(entries[first:]))
    return out


def unknown(title, why, word=NOT_KNOWN):
    return ('<div class="card unavailable">%s<span class="tag na">? %s</span><p>%s</p></div>'
            % ("<h3>%s</h3>" % esc(title) if title else "", esc(word), esc(why)))


INCOMPLETE = '<p class="warn"><strong>This list may be incomplete.</strong> Part of GitHub could not be read.</p>'


def listed(entries, complete, empty, label, old=False):
    """Empty is only claimed after a complete, current read."""
    if not entries and old and complete:
        return nothing_then()
    if not entries:
        return "<p>%s</p>" % esc(empty) if complete else unknown(
            "", "GitHub could not be read completely, so this is not an empty list.")
    return ("" if complete else INCOMPLETE) + rows_list(entries, label)


def table(caption, heads, body):
    """body: lists of cells; the first is the row header. Cells are already safe HTML."""
    return ('<div class="scroll" role="region" aria-label="%s" tabindex="0"><table><caption>%s</caption>'
            "<thead><tr>%s</tr></thead><tbody>%s</tbody></table></div>") % (
        esc(caption), esc(caption), "".join('<th scope="col">%s</th>' % esc(h) for h in heads),
        "".join('<tr><th scope="row">%s</th>%s</tr>' % (r[0], "".join("<td>%s</td>" % c for c in r[1:]))
                for r in body))


def section(ident, title, body):
    return '<section aria-labelledby="%s"><h2 id="%s">%s</h2>%s</section>' % (ident, ident, esc(title), body)


def row_line(row, *notes, tag="", kind=""):
    title = plain(row["title"])
    return "<li>%s%s <span class=\"muted\">%s</span> %s</li>" % (
        '<span class="tag %s">%s</span> ' % (kind, esc(tag)) if tag else "", esc(title),
        esc(". ".join(notes) + "." if notes else ""), link(row["url"], "Open", title))


# --- sections --------------------------------------------------------------------------------------
def all_changes(model):
    return [p for s in model["streams"].values() for p in s["prs"]]


def open_rows(rows):
    return [r for r in rows.values() if r["status"] != "Done" and not r["parked"]]


_MONTH = r"(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*"
_DATE = r"\b(?:\d{4}-\d{2}-\d{2}|\d{1,2}(?:st|nd|rd|th)? %s|%s \d{1,2})\b" % (_MONTH, _MONTH)


def looks_like_decision(title):
    return bool(re.match(r"\s*(?:\[[^\]]*\]\s*)*decision\b", title, re.I) or re.search(_DATE, title))


def needs_you(model, rows):
    """Membership is decided by board.build(); rows only add the link and priority.

    Returns (entries in display order, whether the read was complete).
    """
    by_ref = {("#%s" % r["number"], r["stream"], r["status"]): r for r in rows.values()
              if r["owner"] == "human"}
    changes = {"%s #%s" % (p["repo"], p["number"]): p for p in all_changes(model)}
    found, releasable = [], set()
    for p in model["merge_now"]:
        releasable.add("%s #%s" % (p["repo"], p["number"]))
        note, tag = "Finished work that is ready for you to release", "\u25b2 Release"
        if is_old(model, (p["repo"] + " PRs",)):
            note = "Was ready for release at the last good read. Check on GitHub before acting"
            tag = "? Check first"
        found.append(((0,), row_line(p, note, tag=tag, kind="act")))
    for w in model["waiting"]:
        if w["kind"] == "pr":
            if w["ref"] not in releasable:
                p = changes.get(w["ref"], {})
                note, tag = "Your review has been requested", "\u25b2 Review"
                if is_old(model, (w["ref"].split(" ")[0] + " PRs",)):
                    note = "Your review had been requested at the last good read. Check on GitHub"
                    tag = "? Check first"
                found.append(((1,), row_line({"title": w["title"], "url": p.get("url")}, note, tag=tag, kind="act")))
            continue
        row = by_ref.get((w["ref"], w["stream"], w["status"]), {})
        title = row.get("title", w["title"])
        decision = looks_like_decision(title)
        found.append(((2 if decision else 3,) + rank(row), row_line(
            {"title": title, "url": row.get("url")}, status_words(w["status"]),
            "Priority: %s" % priority_words(row.get("priority")), tag="\u25c6 Your input", kind="warn")))
    entries = [c for _, c in sorted(found, key=lambda x: x[0])]
    return entries, model["waiting_complete"] and model["merge_now_complete"]


def needs_section(entries, complete, old=False):
    note = ('<p class="muted">Releases and reviews come first, then items whose title names a decision or a date. '
            "Options and recommendations are not recorded as separate fields; see each item.</p>" if entries else "")
    return note + listed(entries, complete, "Nothing recorded on GitHub is waiting for you.", "items that need you",
                         old)


def glance_section(entries, you_complete, rows, board_complete, you_old=False, board_old=False):
    def count(value, complete, old, detail=""):
        if not complete or (old and not value):
            return NOT_KNOWN
        return "%d%s%s" % (value, detail, " (at last good read)" if old else "")

    facts = [("you", "Waiting for you", count(len(entries), you_complete, you_old)),
             ("blocked", "Recorded as blocked",
              count(sum(r["status"] == "Blocked" for r in rows.values()), board_complete, board_old))]
    for level in ("P0", "P1"):
        found = [r for r in open_rows(rows) if r["priority"] == level]
        active = sum(r["status"] == "In Progress" for r in found)
        detail = "" if board_old and not active else ", of which %d recorded as in progress" % active
        facts.append(("delivery", "Open %s items" % level, count(len(found), board_complete, board_old, detail)))
    facts += [("missing", "Accepted outcomes", NOT_AVAILABLE), ("goals", "Objective progress", NOT_AVAILABLE)]
    return '<dl class="glance">%s</dl>' % "".join(
        '<div><dt><a href="#%s">%s</a></dt><dd>%s</dd></div>' % (a, esc(n), esc(v)) for a, n, v in facts)


def objectives_section(objectives, rows, board_complete, old=False):
    shared = {}
    for index, o in enumerate(objectives, 1):
        for number in o.get("proposed", []):
            shared.setdefault(number, []).append(index)
    out = []
    for index, o in enumerate(objectives, 1):
        body = '<h3>Objective %d: %s</h3><p><strong>Progress:</strong> %s. Acceptance is not recorded.</p>' % (
            index, esc(o["title"]), NOT_AVAILABLE)
        work = [w for w in o.get("work", []) if isinstance(w, dict)]
        if work:
            items = []
            for w in work:
                row = rows.get((w.get("repo"), w.get("number")))
                if row:
                    items.append(row_line(row, status_words(row["status"])))
                else:
                    items.append("<li>A linked record: %s</li>" % (
                        "not found on the delivery boards" if board_complete and not old else NOT_KNOWN.lower()))
            body += "<details><summary>Recorded linked work</summary><ul>%s</ul></details>" % "".join(items)
        items = []
        for number in o.get("proposed", []):
            others = [str(i) for i in shared[number] if i != index]
            mark = (' <span class="muted">Shared with objective %s.</span>' % esc(" and ".join(others))
                    if others else "")
            row = rows.get((TASK_REPO, number))
            if row:
                title = plain(row["title"])
                status = ' <span class="muted">%s.</span>' % esc(status_words(row["status"])) if row["status"] else ""
                items.append("<li>%s %s%s%s</li>" % (esc(title), link(row["url"], "Open", title), status, mark))
            else:
                ref = "#%d" % number
                items.append("<li>%s, not on the boards read %s%s</li>" % (
                    ref, link("https://github.com/%s/issues/%d" % (TASK_REPO, number), "Open", ref), mark))
        if items:
            body += ("<details><summary>Related work: proposed by analysis, not recorded on GitHub, not progress"
                     "</summary><ul>%s</ul></details>" % "".join(items))
        if o.get("source"):
            body += '<p>%s <span class="muted">(wording approved in a comment on this item)</span></p>' % link(
                o["source"], "Source record", o["title"])
        else:
            body += '<p class="muted">Source record: not linked.</p>'
        out.append('<li class="card">%s</li>' % body)
    note = "" if board_complete else ('<p class="warn">The delivery boards could not be read completely, so some '
                                      "related items may show as not on the boards read.</p>")
    return ('<p class="muted">Work that is closed on the board is not counted as an accepted outcome.</p>%s'
            '<ul class="grid">%s</ul>' % (note, "".join(out)))


STATES = (("Todo", "not started"), ("In Progress", "in progress"), ("Blocked", "blocked"))


def areas_of(part):
    found = {r["stream"] for r in part}
    return [a for a in board.STREAMS if a in found]


def delivery_section(rows, complete, old=False):
    live = open_rows(rows)
    top = sorted((r for r in live if r["priority"] in ("P0", "P1")),
                 key=lambda r: (r["priority"], STATUS_ORDER.get(r["status"], 3), r["repo"], r["number"]))
    out = "<p><strong>Planned versus actual:</strong> %s.</p>" % NOT_AVAILABLE
    if not complete:
        out += unknown("", "The delivery boards could not be read completely, so no totals are shown.") + (
            INCOMPLETE if top else "")
    elif not live:
        out += nothing_then() if old else "<p>No open item is recorded on the delivery boards.</p>"
    else:
        if top or not old:
            out += "<p>%s%d open items are P0 or P1%s</p>" % (
                "At the last good read, " if old else "", len(top),
                ", too many to be a priority order." if len(top) > SAMPLE_P0 else ".")
        heads = ["Area"] + ["%s %s" % (p, word) for p in ("P0", "P1") for _, word in STATES] + [
            "All open, any priority"]
        body = []
        for area in areas_of(live):
            here = [r for r in live if r["stream"] == area]
            counts = [sum(r["priority"] == p and r["status"] == st for r in here)
                      for p in ("P0", "P1") for st, _ in STATES] + [len(here)]
            body.append([esc(area)] + [NOT_KNOWN if old and not n else str(n) for n in counts])
        out += table("Open items by area, priority and recorded status", heads, body)
        notes = "Items set aside for later are not counted."
        if any(r["status"] not in dict(STATES) for r in live):
            notes += " Open items with another status, or none, appear only in the all-open column."
        if any(r["priority"] is None for r in live):
            notes += " Some open items have no priority recorded."
        out += '<p class="muted">%s</p>' % esc(notes)
    sample = sorted((r for r in top if r["priority"] == "P0"),
                    key=lambda r: (STATUS_ORDER.get(r["status"], 3), r["repo"], r["number"]))[:SAMPLE_P0]
    if sample:
        out += '<h3>A sample by status, not a ranking</h3><ul class="rows">%s</ul>' % "".join(
            row_line(r, r["stream"], status_words(r["status"]), "Priority: %s" % priority_words(r["priority"]))
            for r in sample)
    elif complete and not old:
        out += "<p>Priority: %s. No open item has P0 recorded.</p>" % NOT_AVAILABLE
    rest = [r for r in top if r not in sample]
    if rest:
        out += "<h3>Other P0 and P1 items, by area</h3>" + "".join(
            '<details><summary>%s</summary><ul class="rows">%s</ul></details>' % (esc(area), "".join(
                row_line(r, r["priority"], status_words(r["status"])) for r in rest if r["stream"] == area))
            for area in areas_of(rest))
    return out


def workforce_section(rows, complete, old=False):
    active = sorted((r for r in rows.values() if r["status"] == "In Progress" and not r["parked"]), key=rank)
    out = ("<p><strong>Who is running now: %s.</strong></p>"
           '<p class="muted">Below is assigned work recorded as in progress. It is a record of responsibility, '
           "not of activity.</p>" % NOT_KNOWN)
    roles = {}
    for r in active:
        roles.setdefault(who(r["owner"]), []).append(r)
    if not complete:
        out += unknown("", "The delivery boards could not be read completely, so no totals are shown.") + (
            INCOMPLETE if active else "")
    elif not active:
        return out + (nothing_then() if old else "<p>No item is recorded as in progress.</p>")
    else:
        out += table("Items recorded as in progress, by role", ["Role", "Items in progress", "Highest priority"], [
            [esc(role), str(len(part)), esc(priority_words(part[0]["priority"]))]
            for role, part in sorted(roles.items())])
    return out + "".join(
        '<details><summary>Items for %s</summary><ul class="rows">%s</ul></details>' % (esc(role), "".join(
            row_line(r, r["stream"], "Priority: %s" % priority_words(r["priority"])) for r in part))
        for role, part in sorted(roles.items()))


def blocked_section(rows, complete, old=False):
    blocked = sorted((r for r in rows.values() if r["status"] == "Blocked"), key=rank)

    def grid(part, caption):
        return table(caption, ["Work item", "Area", "Priority", "Assigned to", "Details"], [
            [esc(plain(r["title"])), esc(r["stream"]), esc(priority_words(r["priority"])), esc(who(r["owner"])),
             link(r["url"], "Open", plain(r["title"]))] for r in part])

    if not blocked and complete and old:
        out = nothing_then()
    elif not blocked:
        out = "<p>No item is recorded as blocked.</p>" if complete else unknown(
            "", "The delivery boards could not be read completely.")
    else:
        out = "" if complete else INCOMPLETE
        out += grid(blocked[:FIRST_ROWS], "Items recorded as blocked")
        if len(blocked) > FIRST_ROWS:
            out += "<details><summary>Show the rest of the blocked work</summary>%s</details>" % grid(
                blocked[FIRST_ROWS:], "Items recorded as blocked, continued")
    return out + ('<p class="muted">What each item is waiting for is not recorded as a field. It is likely that '
                  "there are dependencies nobody has recorded, and those do not appear here.</p>")


def missing_section():
    out = "".join("<h3>%s</h3><p><strong>%s.</strong> %s</p>" % (esc(title), NOT_AVAILABLE, esc(why)) for title, why in (
        ("Your requests", "Requests you make in conversation are not yet recorded as trackable items."),
        ("Accepted outcomes", "Independent acceptance is not recorded in a form this page can read. "
                              "Closed or released work is not shown as accepted."),
        ("Messages for you", "Messages are not collected by this page.")))
    return '<div class="card unavailable">%s<p>%s</p></div>' % (
        out, link(INBOX, "Interim inbox, updated by hand; may be out of date", "messages for you"))


SOURCE_WORDS = {"board engineering": "Product delivery board", "board workspace": "Workspace delivery board",
                "playbook PRs": "Framework changes awaiting release",
                "casino PRs": "CASINO changes awaiting release",
                "playbook CI": "Framework automated checks", "casino CI": "CASINO automated checks"}


def engineering_section(model, rows):
    out = ["<details><summary>Data sources and engineering diagnostics</summary><h3>Sources</h3><ul>"]
    out += ["<li>%s: %s%s</li>" % (
        esc(k), "read" if v["ok"] else "FAILED (%s)" % esc(v["note"]),
        "; showing data %s" % since(model, model["earlier"][k]["read_at"]) if k in model["earlier"] else "")
        for k, v in model["sources"].items()]
    out.append("</ul><h3>Automated checks on main</h3><ul>")
    for name, ci in model["ci"].items():
        detail = "; ".join("%s %s at %s" % (w["workflow"], w["result"], w["sha"]) for w in ci["workflows"])
        overall = NOT_KNOWN if ci["overall"] == "?" else ci["overall"]
        if is_old(model, (name + " CI",)):
            overall, detail = NOT_KNOWN + " now", "At the last good read: %s. %s" % (overall, detail)
        out.append("<li>%s: %s. %s</li>" % (esc(name), esc(overall), esc(detail)))
    out.append("</ul>")
    changes = all_changes(model)
    if not model["merge_now_complete"]:
        out.append("<p>%s: the change list may be incomplete.</p>" % NOT_KNOWN)
    elif not changes and is_old(model, PR_SOURCES):
        out.append("<p>%s: no open change was recorded at the last good read.</p>" % NOT_KNOWN)
    elif not changes:
        out.append("<p>No open change requests.</p>")
    if not model["parked_complete"]:
        out.append("<p>%s: the item lists may be incomplete.</p>" % NOT_KNOWN)
    out.append("<h3>By area</h3>")
    for area, stream in model["streams"].items():
        items = sorted((r for r in rows.values() if r["stream"] == area and r["status"] != "Done"), key=rank)
        if not items and not stream["prs"]:
            continue
        c = stream["board"]
        old = is_old(model, BOARD_SOURCES)
        out.append("<details><summary>%s</summary><p>Board counts: %s</p>" % (esc(area), esc(
            ("at the last good read: " if old else "") + ", ".join(
                "%s %s" % (word, NOT_KNOWN if old and not c[key] else c[key])
                for word, key in (("not started", "todo"), ("in progress", "in_progress"), ("blocked", "blocked")))
            if c else NOT_KNOWN)))
        if stream["prs"]:
            if is_old(model, PR_SOURCES):
                out.append(old_note(model, PR_SOURCES))
            out.append("<h4>Open change requests</h4><ul>%s</ul>" % "".join(
                "<li>%s: %s. %s; %s; checks %s; version %s</li>" % (
                    link(p["url"], "%s #%s" % (p["repo"], p["number"]), p["title"]), esc(p["title"]),
                    esc(p["state"]), esc(p["review_word"]), esc(p["checks"]), esc(p["head"][:7]))
                for p in stream["prs"]))
        if items:
            out.append("<h4>Original item titles (open items)</h4><ul>%s</ul>" % "".join(
                "<li>%s: %s</li>" % (link(r["url"], "%s#%s" % (r["repo"], r["number"]), r["title"]), esc(r["title"]))
                for r in items))
        out.append("</details>")
    out.append("</details>")
    return "".join(out)


# --- page ------------------------------------------------------------------------------------------
CSS = """:root{color-scheme:light dark;--bg:#f6f7f9;--card:#fff;--text:#16191d;--muted:#4a525c;--line:#767f8b;
--link:#0a4fb3;--act:#8a1c1c;--warn:#6f4a00}
@media (prefers-color-scheme:dark){:root{--bg:#111418;--card:#1a1f25;--text:#eceff3;--muted:#b6bec9;
--line:#6b7686;--link:#8ab8ff;--act:#ff9d96;--warn:#f0c264}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--text);font:1rem/1.5 system-ui,-apple-system,sans-serif;
overflow-wrap:anywhere}
.wrap{max-width:68rem;margin:0 auto;padding:1rem}
a{color:var(--link)}
a:focus-visible,summary:focus-visible,.scroll:focus-visible{outline:3px solid var(--link);outline-offset:2px}
.skip,.sr{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%);white-space:nowrap}
.skip:focus{position:static;width:auto;height:auto;clip-path:none}
h1{font-size:1.5rem;margin:.5rem 0}h2{font-size:1.2rem;margin:2rem 0 .5rem}h3{font-size:1rem;margin:1rem 0 .25rem}
h4{font-size:1rem;margin:.5rem 0}
.glance{display:grid;gap:.5rem;grid-template-columns:repeat(auto-fit,minmax(min(14rem,100%),1fr));margin:0}
.glance div{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:.5rem .75rem}
.glance dd{margin:0;font-size:1.2rem;font-weight:700}
.rows{padding:0;margin:0 0 .5rem;list-style:none}.rows li{padding:.3rem 0;border-bottom:1px solid var(--line)}
caption{text-align:left;font-weight:700;padding:.25rem 0}
.muted{color:var(--muted)}.warn{color:var(--warn)}.act{color:var(--act)}.na{color:var(--muted)}
.banner{border:3px solid var(--warn);color:var(--warn);padding:.5rem .75rem;font-weight:700;margin:.5rem 0}
nav a{display:inline-block;margin-right:1rem;padding:.25rem 0}
.grid{display:grid;gap:.75rem;grid-template-columns:repeat(auto-fill,minmax(min(18rem,100%),1fr));padding:0;
margin:0 0 .5rem;list-style:none}
.card{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:1rem}
.unavailable{border-style:dashed}
.tag{display:inline-block;font-weight:700;border:2px solid currentColor;border-radius:4px;padding:0 .4rem;
font-size:.875rem}
.scroll{overflow-x:auto}
table{width:100%;min-width:32rem;border-collapse:collapse;background:var(--card)}
th,td{border:1px solid var(--line);padding:.5rem;text-align:left;vertical-align:top}
summary{cursor:pointer;padding:.4rem 0;min-height:24px}
"""

SCRIPT = """(function(){
var stamp=document.getElementById("stamp"),age=document.getElementById("age"),stale=document.getElementById("stale");
function mins(iso){return Math.floor((Date.now()-Date.parse(iso))/60000);}
function words(m){
return !(m>=-1)?"Age not known":m<1?"less than a minute old":m<120?m+" minutes old":
m<2880?Math.floor(m/60)+" hours old":Math.floor(m/1440)+" days old";
}
function put(el,text){if(el.textContent!==text){el.textContent=text;}}
function tick(){
var m=mins(stamp.getAttribute("datetime")),old=!(m>=-1&&m<%d);
put(age,words(m));
document.querySelectorAll(".since").forEach(function(el){put(el,words(mins(el.getAttribute("data-since"))));});
if(stale.hidden===old){stale.hidden=!old;}
}
tick();setInterval(tick,30000);document.addEventListener("visibilitychange",tick);
})();""" % STALE_MINUTES


def csp_hash(text):
    return "'sha256-%s'" % base64.b64encode(hashlib.sha256(text.encode()).digest()).decode()


NAV = (("glance", "At a glance"), ("you", "Needs you"), ("goals", "Objectives"), ("delivery", "Delivery"),
       ("blocked", "Blocked work"), ("people", "Workforce"), ("missing", "Not yet visible"), ("eng", "Engineering"))


def render(model, rows, objectives, sample=False):
    local = local_words(made_at(model))
    board_complete = model["parked_complete"]
    failed = [SOURCE_WORDS.get(k, k) for k, v in model["sources"].items() if not v["ok"]]
    header = []
    if sample:
        header.append('<p class="banner">ILLUSTRATIVE SAMPLE DATA. Invented to show the layout; '
                      "not a report on real work.</p>")
    header.append("<h1>Delivery overview</h1>")
    header.append('<p>%s <time id="stamp" datetime="%s">%s</time>. <strong id="age"></strong></p>'
                  % ("Page made on" if failed else "Read from GitHub on", esc(model["generated_at"]), esc(local)))
    header.append('<div role="status"><p class="banner" id="stale" hidden>&#9650; Out of date. This copy is %d '
                  "minutes old or more. Refresh it before relying on it.</p></div>" % STALE_MINUTES)
    header.append('<noscript><p class="banner">The age of this page cannot be checked. If the time above is more '
                  "than %d minutes ago, treat it as out of date.</p></noscript>" % STALE_MINUTES)
    header.append('<p class="muted">Reloading shows the last saved copy; it does not read GitHub again.</p>')
    if failed:
        header.append('<p class="banner">&#9650; Some information could not be read: %s. %s Affected parts show '
                      "labelled earlier data, say &quot;%s&quot;, or are marked incomplete.</p>"
                      % (esc(", ".join(failed)), esc(reasons(model["sources"])), NOT_KNOWN))
    for name, entry in model["earlier"].items():
        header.append('<p class="warn">%s: showing the last good data, %s.</p>'
                      % (esc(SOURCE_WORDS[name]), since(model, entry["read_at"])))
    header.append('<nav aria-label="Sections">%s</nav>' % "".join('<a href="#%s">%s</a>' % n for n in NAV))
    entries, you_complete = needs_you(model, rows)
    needs = BOARD_SOURCES + PR_SOURCES
    board_old, you_old = is_old(model, BOARD_SOURCES), is_old(model, needs)
    on_board = old_note(model, BOARD_SOURCES)
    main = [
        section("glance", "At a glance", old_note(model, needs) + glance_section(
            entries, you_complete, rows, board_complete, you_old, board_old)),
        section("you", "Needs you", old_note(model, needs) + needs_section(entries, you_complete, you_old)),
        section("goals", "Objectives", on_board + objectives_section(objectives, rows, board_complete, board_old)),
        section("delivery", "Delivery progress and priorities",
                on_board + delivery_section(rows, board_complete, board_old)),
        section("blocked", "Blocked work", on_board + blocked_section(rows, board_complete, board_old)),
        section("people", "Workforce", on_board + workforce_section(rows, board_complete, board_old)),
        section("missing", "Not yet visible here", missing_section()),
        section("eng", "Engineering", engineering_section(model, rows)),
    ]
    csp = "default-src 'none'; style-src %s; script-src %s; base-uri 'none'; form-action 'none'" % (
        csp_hash(CSS), csp_hash(SCRIPT))
    return ('<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n'
            '<meta http-equiv="Content-Security-Policy" content="%s">\n'
            '<meta name="referrer" content="no-referrer">\n'
            '<meta name="dashboard-holds" content="%s">\n'
            '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
            "<title>Delivery overview</title>\n<style>%s</style>\n</head>\n<body>\n"
            '<a class="skip" href="#main">Skip to content</a>\n<div class="wrap">\n<header>\n%s\n</header>\n'
            '<main id="main">\n%s\n</main>\n</div>\n<script>%s</script>\n</body>\n</html>\n'
            % (csp, esc("|".join(model["holds"])), CSS, "\n".join(header), "\n".join(main), SCRIPT))


# --- writing ---------------------------------------------------------------------------------------
def inside_repository(path):
    folder = os.path.dirname(os.path.realpath(path))
    while True:
        if os.path.exists(os.path.join(folder, ".git")):
            return True
        parent = os.path.dirname(folder)
        if parent == folder:
            return False
        folder = parent


def write_private(path, content):
    """Atomic replace, mode 0600, never inside a repository."""
    path = os.path.abspath(os.path.expanduser(path))
    if inside_repository(path):
        raise ValueError("refusing to write inside a repository: %s" % path)
    folder = os.path.dirname(path)
    os.makedirs(folder, mode=0o700, exist_ok=True)
    handle, temp = tempfile.mkstemp(prefix=".dashboard-", dir=folder)
    try:
        with os.fdopen(handle, "w", encoding="utf-8", errors="replace") as fh:
            os.fchmod(fh.fileno(), 0o600)
            fh.write(content)
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(temp, path)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)
    return path


FAILED_BLOCK = r"<!--refresh-failed-->.*?<!--/refresh-failed-->\n"


def page_holds(page):
    """Sources an earlier page has data for. A page without the record is judged by its failure banner."""
    found = re.search(r'<meta name="dashboard-holds" content="([^"<>]*)">', page)
    if found:
        return set(found.group(1).split("|")) & set(SOURCE_WORDS)
    return {"unrecorded"} if "Some information could not be read" in page else set(SOURCE_WORDS)


def label_kept_page(page, model):
    """The earlier page, unchanged except for one notice saying that this refresh failed."""
    failed = ", ".join(SOURCE_WORDS.get(k, k) for k, v in model["sources"].items() if not v["ok"])
    notice = ('<!--refresh-failed--><p class="banner">&#9650; The refresh on %s failed. Could not be read: %s. %s '
              "Everything below is from an earlier read and is not current. Check GitHub before acting on it.</p>"
              "<!--/refresh-failed-->\n" % (esc(local_words(made_at(model))), esc(failed),
                                             esc(reasons(model["sources"]))))
    page = re.sub(FAILED_BLOCK, "", page, flags=re.S)
    return page.replace("<header>\n", "<header>\n" + notice, 1)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Write the local stakeholder dashboard from GitHub data.")
    ap.add_argument("--output", default=DEFAULT_OUTPUT)
    ap.add_argument("--objectives", default=os.path.join(HERE, "objectives.json"))
    ap.add_argument("--cache", help="last good replies (default: OUTPUT.cache.json)")
    args = ap.parse_args(argv)
    output = os.path.abspath(os.path.expanduser(args.output))
    cache = args.cache or output + ".cache.json"
    kept = False
    try:
        objectives = load_objectives(args.objectives)
        now = time.time()
        cached = load_cache(os.path.expanduser(cache), now)
        model, rows = collect(now, cached)
        if model["fresh"]:
            cached.update({k: {"read_at": now, "data": v} for k, v in model["fresh"].items()})
            try:
                save_cache(cache, cached)
            except (OSError, ValueError) as error:
                print("Last good data not saved: %s" % board.clean(error, 200), file=sys.stderr)
        previous = read_own_file(output)
        if previous and "<title>Delivery overview</title>" in previous and page_holds(previous) - set(model["holds"]):
            kept = True
            path = write_private(output, label_kept_page(previous, model))
        else:
            path = write_private(output, render(model, rows, objectives))
    except (OSError, ValueError, KeyError, TypeError) as error:
        print("Dashboard not written; any earlier copy is unchanged. %s" % board.clean(error, 200), file=sys.stderr)
        return 2
    print("%s: %s" % ("Earlier dashboard kept and labelled" if kept else "Dashboard written", path))
    for name, source in model["sources"].items():
        if not source["ok"]:
            print("Not read: %s (%s)" % (name, source["note"]), file=sys.stderr)
    if not all(v["ok"] for v in model["sources"].values()):
        print(reasons(model["sources"]), file=sys.stderr)
    return 1 if model["partial"] else 0


if __name__ == "__main__":
    sys.exit(main())
