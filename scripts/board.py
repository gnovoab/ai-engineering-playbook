#!/usr/bin/env python3
"""Board command: a read-only, one-screen view of open pull requests and board items per stream.

Usage:
  python3 scripts/board.py                  # 80-column text report
  python3 scripts/board.py --stream uat     # one stream, longer lists
  python3 scripts/board.py --json           # the same data as JSON
  python3 scripts/board.py --no-color       # plain text (also when NO_COLOR is set or not a TTY)

Stdlib only. It runs the owner's own `gh` login through one wrapper, run(argv), that accepts only a
frozen set of read-only command shapes and executes them with shell=False. It never asks gh for a
token, never reads gh configuration files, and writes only to stdout and stderr.

Exit codes: 0 complete, 1 PARTIAL (a source failed, was rate-limited or was truncated), 2 usage.
Unknown values are printed as `?`, never as blank or 0. Read-only is enforced here, not by the token.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import time

OWNER = "gnovoab"
REPOS = {"playbook": "gnovoab/ai-engineering-playbook", "casino": "gnovoab/online-casino"}
# Board projects read with `gh project item-list`. The workspace board carries no Project field;
# its items default to the Framework stream unless a UAT title or medium-article label says otherwise.
BOARDS = {"engineering": "3", "workspace": "4"}
WORKSPACE_BOARD = "workspace"
STREAMS = ("UAT", "Casino other", "Football", "Slots", "Framework", "Medium", "CV", "Unassigned stream")
STREAM_KEYS = {"uat": "UAT", "casino": "Casino other", "football": "Football", "slots": "Slots",
               "framework": "Framework", "medium": "Medium", "cv": "CV", "unassigned": "Unassigned stream"}
PROJECT_FIELD_STREAM = {"online-casino": "Casino other", "football": "Football", "slots": "Slots",
                        "task-board-web": "Framework", "cv": "CV", "career-workstation": "CV"}
MEDIUM_LABEL = "medium-article"
# A pull request with no linked board item goes to its repository's default stream.
PR_DEFAULT_STREAM = {"playbook": "Framework", "casino": "Unassigned stream"}
# Explicit "parked" signals for human-owned items: shown as [PARKED], not counted in WAITING ON YOU.
# Status Blocked outranks the parked label: a Blocked owner item stays [DECIDE] and is counted.
# In Progress does not outrank it: an item the owner parked while doing it stays [PARKED].
PARKED_LABEL = "parked"
PARKED_STATUSES = ("Backlog", "Parked")
STALE_SECONDS = 15 * 60
FIELD_MAX = 120
WIDTH = 80
PR_LIMIT = "100"
RUN_LIMIT = "20"
ITEM_LIMIT = "1000"
PR_FIELDS = ("number,title,url,isDraft,headRefOid,mergeStateStatus,reviewDecision,"
             "statusCheckRollup,reviewRequests,comments,body")
RUN_FIELDS = "workflowName,status,conclusion,headSha,createdAt,event"

# BEGIN ALLOWLIST ---------------------------------------------------------------------------------
# The only gh command shapes run() will execute. Each shape is an exact positional pattern; a token
# is either a literal string or a compiled regular expression that must fully match. Anything else,
# including any extra flag, is refused before a process is started.
_REPO = re.compile(r"gnovoab/(?:ai-engineering-playbook|online-casino)")
_NUM = re.compile(r"[0-9]{1,7}")
_FIELDS = re.compile(r"[A-Za-z]+(?:,[A-Za-z]+)*")
_LIMIT = re.compile(r"[1-9][0-9]{0,3}")
# GraphQL is permitted only as this pinned constant. None means no GraphQL query is permitted.
PINNED_GRAPHQL = None
# Exactly the three shapes collect() uses; the tests fail if a shape is added that collect() does not use.
ALLOWED_SHAPES = (
    ("gh", "pr", "list", "--repo", _REPO, "--state", "open", "--limit", _LIMIT, "--json", _FIELDS),
    ("gh", "run", "list", "--repo", _REPO, "--branch", "main", "--limit", _LIMIT, "--json", _FIELDS),
    ("gh", "project", "item-list", _NUM, "--owner", OWNER, "--format", "json", "--limit", _LIMIT),
)
# Defence in depth: refused anywhere in argv even if a shape above were loosened by mistake.
FORBIDDEN_TOKENS = frozenset({"-X", "--method", "-f", "-F", "--field", "--raw-field", "--input", "-H", "--header",
                              "--web", "-w", "--hostname", "graphql", "token", "auth"})


class Refused(Exception):
    """Raised when argv is not one of the allowed read-only shapes."""


class SourceError(Exception):
    """Raised when an allowed read fails; message is sanitised and states the reason honestly."""


def _shape_ok(argv, shape):
    if len(argv) != len(shape):
        return False
    for tok, want in zip(argv, shape):
        if isinstance(want, str):
            if tok != want:
                return False
        elif not want.fullmatch(tok):
            return False
    return True


def check_argv(argv):
    """Raise Refused unless argv exactly matches one allowed read-only shape."""
    if not isinstance(argv, (list, tuple)) or not all(isinstance(t, str) for t in argv):
        raise Refused("argv must be a list of strings")
    if any(t in FORBIDDEN_TOKENS or t.startswith(("-X", "--method", "--input", "-f", "-F", "-H")) for t in argv):
        if not (PINNED_GRAPHQL is not None and list(argv) == list(PINNED_GRAPHQL)):
            raise Refused("forbidden token in argv")
    if not any(_shape_ok(argv, s) for s in ALLOWED_SHAPES):
        raise Refused("argv is not an allowed read-only shape")


# END ALLOWLIST -----------------------------------------------------------------------------------


def _exec(argv):
    """Start gh with shell=False and no stdin. Tests replace this function; run() always checks first."""
    env = dict(os.environ)
    # GH_DEBUG is set to 0 and the legacy DEBUG removed so gh never writes request/response debug output
    # (which can include headers).
    env.pop("DEBUG", None)
    env.update({"GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1", "NO_COLOR": "1", "GH_PAGER": "cat",
                "GH_DEBUG": "0"})
    return subprocess.run(list(argv), shell=False, stdin=subprocess.DEVNULL, capture_output=True,
                          text=True, timeout=60, env=env, check=False)


def run(argv):
    """The single gh entry point: validate argv against the allowlist, execute, return parsed JSON."""
    check_argv(argv)
    try:
        r = _exec(argv)
    except FileNotFoundError:
        raise SourceError("gh not found") from None
    except subprocess.TimeoutExpired:
        raise SourceError("timed out") from None
    if r.returncode != 0:
        err = (r.stderr or "") + " " + (r.stdout or "")
        if re.search(r"rate limit|HTTP 429|abuse detection", err, re.I):
            raise SourceError("rate-limited")
        first = next((ln for ln in (r.stderr or "").splitlines() if ln.strip()), "exit %d" % r.returncode)
        raise SourceError(clean(first, 60))
    try:
        return json.loads(r.stdout)
    except ValueError:
        raise SourceError("unreadable JSON") from None


# --- sanitising -----------------------------------------------------------------------------------
_TOKEN_RE = re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9]{16,}|github_pat_[A-Za-z0-9_]{16,})"
                       r"|(?i:authorization:\s*(?:(?:token|bearer|basic)\s+)?)\S+|(?i:bearer\s+)\S+")
_UNSAFE_RE = re.compile("[\x00-\x1f\x7f-\x9f\u061c\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff]")


def clean(value, limit=FIELD_MAX):
    """Make a remote string safe for a terminal: no control/escape/bidi chars, one line, capped, redacted."""
    if value is None:
        return "?"
    s = _UNSAFE_RE.sub(" ", str(value))
    s = _TOKEN_RE.sub("[redacted]", " ".join(s.split()))
    if len(s) > limit:
        s = s[: max(limit - 3, 1)].rstrip() + "..."
    return s


# --- review verdicts ------------------------------------------------------------------------------
APPROVAL_RE = re.compile(r"^Code Reviewer: APPROVED @ ([0-9a-f]{40})$")
CHANGES_RE = re.compile(r"Code Reviewer:\s*\**\s*(?:REQUEST(?:ED)? CHANGES|CHANGES REQUESTED)", re.I)
NEAR_APPROVAL_RE = re.compile(r"Code Reviewer:\s*\**\s*APPROVED\b", re.I)


def review_state(comments, head):
    """Newest Code Reviewer verdict by the owner login wins.

    Returns one of: reviewed (canonical approval on the exact head), older (canonical approval on
    another SHA), changes (newest verdict requests changes), nonstandard (an approval line exists but
    not in the exact canonical form), none, or unknown (comments missing or possibly truncated).
    """
    if comments is None or not head or len(comments) >= 100:
        return "unknown"
    verdict, near = None, False
    ordered = sorted(comments, key=lambda c: str(c.get("createdAt") or ""))
    for c in ordered:
        if ((c.get("author") or {}).get("login")) != OWNER:
            continue
        for line in str(c.get("body") or "").split("\n"):
            line = line.rstrip("\r")
            m = APPROVAL_RE.match(line)
            if m:
                verdict = ("approved", m.group(1))
            elif CHANGES_RE.search(line):
                verdict = ("changes", None)
            elif NEAR_APPROVAL_RE.search(line):
                near = True
    if verdict is None:
        return "nonstandard" if near else "none"
    if verdict[0] == "changes":
        return "changes"
    return "reviewed" if verdict[1] == head else "older"


REVIEW_WORDS = {"reviewed": "+reviewed", "older": "approval on older SHA", "changes": "changes requested",
                "nonstandard": "approval not in exact form", "none": "no approval", "unknown": "approval ?"}


def checks_state(rollup):
    """green, failing, running or unknown (no checks reported counts as unknown, never green)."""
    if not rollup:
        return "unknown"
    states = []
    for c in rollup:
        if c.get("__typename") == "StatusContext" or "state" in c:
            st = str(c.get("state") or "").upper()
            states.append("green" if st == "SUCCESS" else "failing" if st in ("FAILURE", "ERROR") else "running")
        else:
            if str(c.get("status") or "").upper() != "COMPLETED":
                states.append("running")
                continue
            con = str(c.get("conclusion") or "").upper()
            states.append("green" if con in ("SUCCESS", "NEUTRAL", "SKIPPED") else "failing")
    if "failing" in states:
        return "failing"
    return "running" if "running" in states else "green"


# --- model ----------------------------------------------------------------------------------------
def item_labels(item):
    """Labels as a list of strings; any other shape (for example one string) is treated as no labels."""
    labels = item.get("labels")
    return [str(x) for x in labels] if isinstance(labels, list) else []


def is_parked(item):
    """Explicit parked signal (label or status); status Blocked always outranks it."""
    status = item.get("status")
    if status == "Blocked":
        return False
    return PARKED_LABEL in item_labels(item) or status in PARKED_STATUSES


def item_stream(item, board):
    title = str(item.get("title") or "").lstrip(" [")
    if title.startswith("UAT"):
        return "UAT"
    proj = item.get("project")
    if proj:
        return PROJECT_FIELD_STREAM.get(str(proj), "Unassigned stream")
    if MEDIUM_LABEL in item_labels(item):
        return "Medium"
    if board == WORKSPACE_BOARD:
        return "Framework"
    return "Unassigned stream"


def _list_of_dicts(value):
    """A JSON list whose every element is an object; anything else is an unexpected shape."""
    return isinstance(value, list) and all(isinstance(v, dict) for v in value)


def collect(now=None):
    """Read every source through run(); a failing source is recorded, never silently zeroed."""
    now = time.time() if now is None else now
    sources = {}
    data = {"items": None, "prs": {}, "ci": {}}

    def read(name, argv):
        try:
            val = run(argv)
            sources[name] = {"ok": True, "note": "ok", "read_at": time.time()}
            return val
        except (SourceError, Refused) as e:
            sources[name] = {"ok": False, "note": clean(str(e), 60), "read_at": time.time()}
            return None

    def unexpected(name):
        if sources[name]["ok"]:
            sources[name].update(ok=False, note="unexpected shape")

    items = []
    board_ok = True
    for board, num in BOARDS.items():
        d = read("board " + board, ["gh", "project", "item-list", num, "--owner", OWNER, "--format", "json",
                                     "--limit", ITEM_LIMIT])
        bad_shape = (not isinstance(d, dict) or not isinstance(d.get("items"), list)
                     or not all(isinstance(it, dict) for it in d["items"]))
        total = None
        if not bad_shape and "totalCount" in d:
            total = d.get("totalCount")
            if isinstance(total, bool) or not isinstance(total, int) or total < 0:
                bad_shape = True
        if bad_shape:
            board_ok = False
            unexpected("board " + board)
            continue
        if (total > len(d["items"])) if isinstance(total, int) else len(d["items"]) >= int(ITEM_LIMIT):
            sources["board " + board].update(ok=False, note="truncated")
            board_ok = False
        for it in d["items"]:
            items.append((board, it))
    data["items"] = items if board_ok else (items or None)
    data["board_complete"] = board_ok
    for short, repo in REPOS.items():
        name = short + " PRs"
        d = read(name, ["gh", "pr", "list", "--repo", repo, "--state", "open", "--limit", PR_LIMIT,
                        "--json", PR_FIELDS])
        if not _list_of_dicts(d):
            unexpected(name)
            d = None
        elif len(d) >= int(PR_LIMIT):
            sources[name].update(ok=False, note="truncated")
        data["prs"][short] = d
        name = short + " CI"
        d = read(name, ["gh", "run", "list", "--repo", repo, "--branch", "main", "--limit", RUN_LIMIT,
                        "--json", RUN_FIELDS])
        if not _list_of_dicts(d):
            unexpected(name)
            d = None
        data["ci"][short] = d
    return build(data, sources, now)


def ci_summary(runs):
    if not runs:
        return "?", []
    latest = {}
    for r in sorted(runs, key=lambda r: str(r.get("createdAt") or ""), reverse=True):
        latest.setdefault(str(r.get("workflowName") or "?"), r)
    rows, words = [], []
    for wf, r in sorted(latest.items()):
        if str(r.get("status") or "").lower() != "completed":
            w = "running"
        elif str(r.get("conclusion") or "").lower() in ("success", "neutral", "skipped"):
            w = "green"
        else:
            w = "red"
        words.append(w)
        rows.append({"workflow": clean(wf, 40), "result": w, "sha": clean(str(r.get("headSha") or "?")[:7], 7),
                     "at": clean(r.get("createdAt"), 25)})
    overall = "red" if "red" in words else "running" if "running" in words else "green"
    return overall, rows


def build(data, sources, now):
    # Board items are keyed by (repository, number); items without a number (draft items) are skipped,
    # because they cannot be linked from a pull request and would otherwise collide on a None key.
    by_num, by_url = {}, {}
    for board, it in data["items"] or []:
        content = it.get("content") or {}
        num = content.get("number")
        if not isinstance(num, int) or isinstance(num, bool):
            continue
        key = (str(content.get("repository") or "?"), num)
        stream = item_stream(it, board)
        prev = by_num.get(key)
        if prev is None or (not prev["has_project"] and it.get("project")):
            by_num[key] = {"num": num, "repo": key[0], "title": clean(it.get("title")),
                           "status": clean(it.get("status")), "owner": it.get("owner"), "stream": stream,
                           "has_project": bool(it.get("project")),
                           "parked": is_parked(it)}
        for url in it.get("linked pull requests") or []:
            by_url.setdefault(str(url), key)
    board_repos = sorted({k[0] for k in by_num if k[0] != "?"})
    ref_re = (re.compile("(" + "|".join(re.escape(r) for r in board_repos) + r")(?:#|/issues/)([0-9]+)")
              if board_repos else None)

    prs = []
    for short, lst in data["prs"].items():
        for p in lst or []:
            head = str(p.get("headRefOid") or "")
            rv = review_state(p.get("comments"), head)
            ck = checks_state(p.get("statusCheckRollup"))
            mss = str(p.get("mergeStateStatus") or "UNKNOWN").upper()
            draft = bool(p.get("isDraft"))
            changes = rv == "changes" or p.get("reviewDecision") == "CHANGES_REQUESTED"
            needs_update = changes or ck == "failing"
            num = p.get("number")
            number = num if isinstance(num, int) and not isinstance(num, bool) else "?"
            merge_now = (not draft and mss == "CLEAN" and ck == "green" and rv == "reviewed" and not changes
                         and number != "?")
            linked = by_url.get(str(p.get("url")))
            if linked is None and ref_re:
                m = ref_re.search(str(p.get("body") or ""))
                linked = (m.group(1), int(m.group(2))) if m else None
            # A linked board item's stream wins; otherwise the repository default (playbook: Framework).
            stream = (by_num[linked]["stream"] if linked in by_num
                      else PR_DEFAULT_STREAM.get(short, "Unassigned stream"))
            state = []
            if draft:
                state.append("draft")
            if needs_update:
                state.append("needs update")
            if ck == "running":
                state.append("checks running")
            if not state:
                state.append({"CLEAN": "clean", "DIRTY": "conflict", "BEHIND": "behind", "BLOCKED": "blocked",
                              "UNSTABLE": "unstable"}.get(mss, "?"))
            reqs = [str((r or {}).get("login") or "") for r in (p.get("reviewRequests") or [])]
            prs.append({"repo": short, "number": number, "title": clean(p.get("title")),
                        "url": clean(p.get("url")), "head": clean(head, 40), "draft": draft,
                        "merge_state": clean(mss.lower(), 20), "checks": ck, "verdict": rv,
                        "review_word": REVIEW_WORDS[rv], "state": ", ".join(state), "needs_update": needs_update,
                        "merge_now": merge_now, "stream": stream,
                        "board_item": linked[1] if linked in by_num else None,
                        "review_requested": OWNER in reqs})

    waiting, parked = [], []
    markers = {"Todo": "[DECIDE]", "Blocked": "[DECIDE]", "In Progress": "[OWN]"}
    for it in sorted(by_num.values(), key=lambda i: (i["repo"], i["num"])):
        if it["owner"] != "human" or it["status"] == "Done":
            continue
        marker = "[PARKED]" if it["parked"] else markers.get(it["status"])
        if marker:
            (parked if it["parked"] else waiting).append(
                {"marker": marker, "kind": "board", "ref": "#%s" % it["num"], "title": it["title"],
                 "stream": it["stream"], "status": it["status"]})
    for p in prs:
        if p["review_requested"] and not p["draft"]:
            waiting.append({"marker": "[REVIEW]", "kind": "pr", "ref": "%s #%s" % (p["repo"], p["number"]),
                            "title": p["title"], "stream": p["stream"], "status": p["state"]})

    pr_complete = all(sources.get(s + " PRs", {}).get("ok") for s in REPOS)
    board_complete = bool(data.get("board_complete"))
    active = []
    if board_complete:
        for it in sorted(by_num.values(), key=lambda i: (i["status"] != "Blocked", i["repo"], i["num"])):
            if it["status"] in ("In Progress", "Blocked"):
                active.append({"stream": it["stream"], "ref": "%s#%s" % (clean(it["repo"], 40), it["num"]),
                               "status": it["status"], "title": it["title"], "owner": clean(it["owner"], 40)})
    streams = {}
    for s in STREAMS:
        counts = None
        if board_complete:
            counts = {"todo": 0, "in_progress": 0, "blocked": 0}
            for it in by_num.values():
                if it["stream"] == s:
                    key = {"Todo": "todo", "In Progress": "in_progress", "Blocked": "blocked"}.get(it["status"])
                    if key:
                        counts[key] += 1
        streams[s] = {"board": counts, "prs": [p for p in prs if p["stream"] == s],
                      "active": [a for a in active if a["stream"] == s] if board_complete else None}

    ci = {}
    for short in REPOS:
        overall, rows = ci_summary(data["ci"].get(short))
        if not sources.get(short + " CI", {}).get("ok"):
            overall = "?"
        ci[short] = {"overall": overall, "workflows": rows}

    partial = not all(v["ok"] for v in sources.values())
    oldest = min((v["read_at"] for v in sources.values()), default=now)
    stale = (time.time() - oldest) > STALE_SECONDS or (now - oldest) > STALE_SECONDS
    return {"schema": 1, "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(now)),
            "partial": partial, "stale": stale,
            "sources": {k: {"ok": v["ok"], "note": v["note"]} for k, v in sources.items()},
            "merge_now": [p for p in prs if p["merge_now"]], "merge_now_complete": pr_complete,
            "waiting": waiting, "waiting_complete": pr_complete and board_complete, "parked": parked,
            "parked_complete": board_complete,
            "streams": streams, "ci": ci}


# --- rendering ------------------------------------------------------------------------------------
COLORS = {"[MERGE]": "32", "[DECIDE]": "33", "[REVIEW]": "36", "[OWN]": "35", "[PARKED]": "90",
          "+reviewed": "32", "PARTIAL": "31", "STALE": "33"}


def count_word(n, complete):
    if complete:
        return str(n)
    return "%d+?" % n if n else "?"


def fit(line):
    return line if len(line) <= WIDTH else line[: WIDTH - 3] + "..."


def render(model, stream=None, color=False):
    caps = ({"top": 25, "wait": 25, "prs": 40, "parked": 25, "active": 40} if stream
            else {"top": 5, "wait": 6, "prs": 3, "parked": 2, "active": 2})
    want = (lambda s: s == stream) if stream else (lambda s: True)
    out = []
    flags = [w for w, on in (("PARTIAL", model["partial"]), ("STALE", model["stale"])) if on]
    if flags:
        out.append(" ".join(flags) + " - data incomplete or old; unknown values are shown as ?")
    merge = [p for p in model["merge_now"] if want(p["stream"])]
    wait = [w for w in model["waiting"] if want(w["stream"])]
    parked = [w for w in model.get("parked", []) if want(w["stream"])]
    ci_top = ", ".join("%s %s" % (k, v["overall"]) for k, v in model["ci"].items())
    parked_complete = bool(model.get("parked_complete", model["waiting_complete"]))
    parked_word = (" (+%s parked)" % count_word(len(parked), parked_complete)
                   if parked or not parked_complete else "")
    top = "MERGE NOW: %s | WAITING ON YOU: %s%s" % (
        count_word(len(merge), model["merge_now_complete"]), count_word(len(wait), model["waiting_complete"]),
        parked_word)
    ci_line = "CI main: %s" % ci_top
    if len(top) + 3 + len(ci_line) <= WIDTH:
        out.append(top + " | " + ci_line)
    else:  # keep the CI result whole instead of truncating it away
        out.extend([top, ci_line])
    srcs = model["sources"]
    bad = ["%s %s" % (k, v["note"]) for k, v in srcs.items() if not v["ok"]]
    good = sum(1 for v in srcs.values() if v["ok"])
    out.append("SOURCES: %d/%d ok (gh: board, PRs, CI)%s | read %s" % (
        good, len(srcs), "; FAILED " + ", ".join(bad) if bad else "", model["generated_at"]))
    if bad and len(out[-1]) > WIDTH:  # keep the failure reasons visible instead of truncating them away
        out[-1] = "SOURCES: %d/%d ok | read %s" % (good, len(srcs), model["generated_at"])
        out.extend("  FAILED " + b for b in bad)
    if stream:
        out.append("STREAM FILTER: %s" % stream)
    out.append("=" * WIDTH)

    def section(title, rows, cap, empty):
        out.append(title)
        if not rows:
            out.append("  " + empty)
        for r in rows[:cap]:
            out.append("  " + r)
        if len(rows) > cap:
            out.append("  +%d more (use --stream or --json)" % (len(rows) - cap))

    section("MERGE NOW", ["[MERGE] %s #%s +reviewed %s" % (p["repo"], p["number"], p["title"]) for p in merge],
            caps["top"], "(none)" if model["merge_now_complete"] else "? (PR data incomplete)")
    section("WAITING ON YOU", ["%-8s %s %s" % (w["marker"], w["ref"], w["title"]) for w in wait], caps["wait"],
            "(none)" if model["waiting_complete"] else "? (data incomplete)")
    # Parked owner backlog is listed after the counted rows, one line per item, and never counted.
    for w in parked[: caps["parked"]]:
        out.append("  %-8s %s %s" % (w["marker"], w["ref"], w["title"]))
    if len(parked) > caps["parked"]:
        out.append("  +%d more parked (use --stream or --json)" % (len(parked) - caps["parked"]))
    if not parked_complete:
        out.append("  [PARKED] (may be incomplete: board read partial)")
    out.append("STREAMS")
    for s in STREAMS:
        if not want(s):
            continue
        st = model["streams"][s]
        b = st["board"]
        bw = "todo %d, doing %d, blocked %d" % (b["todo"], b["in_progress"], b["blocked"]) if b else "board ?"
        pw = count_word(len(st["prs"]), model["merge_now_complete"])
        out.append("  %-17s %s | open PRs %s" % (s, bw, pw))
        acts = st.get("active") or []
        for a in acts[: caps["active"]]:
            out.append("    %s %s %s | owner: %s" % (a["status"], a["ref"], a["title"], a["owner"]))
        if len(acts) > caps["active"]:
            out.append("    +%d more active (use --stream)" % (len(acts) - caps["active"]))
        rows = ["%s #%s %s | %s | %s" % (p["repo"], p["number"], p["state"], p["review_word"], p["title"])
                for p in st["prs"]]
        for r in rows[: caps["prs"]]:
            out.append("    " + r)
        if len(rows) > caps["prs"]:
            out.append("    +%d more (use --stream)" % (len(rows) - caps["prs"]))
    out.append("CI ON MAIN")
    for k, v in model["ci"].items():
        if not v["workflows"]:
            out.append("  %-9s ?" % k)
        for w in v["workflows"]:
            out.append("  %-9s %-7s %s @ %s %s" % (k, w["result"], w["workflow"], w["sha"], w["at"]))
    lines = [fit(ln) for ln in out]
    if color:
        def paint(ln):
            for word, code in COLORS.items():
                ln = ln.replace(word, "\x1b[%sm%s\x1b[0m" % (code, word))
            return ln
        lines = [paint(ln) for ln in lines]
    return "\n".join(lines) + "\n"


def main(argv=None):
    ap = argparse.ArgumentParser(description="Read-only per-stream board view (uses your own gh login).")
    ap.add_argument("--stream", choices=sorted(STREAM_KEYS), help="show one stream only")
    ap.add_argument("--json", action="store_true", help="print the data as JSON")
    ap.add_argument("--no-color", action="store_true", help="plain text output")
    args = ap.parse_args(argv)
    model = collect()
    stream = STREAM_KEYS.get(args.stream) if args.stream else None
    if args.json:
        sys.stdout.write(json.dumps(model, indent=2, sort_keys=True, ensure_ascii=True) + "\n")
    else:
        color = not args.no_color and not os.environ.get("NO_COLOR") and sys.stdout.isatty()
        sys.stdout.write(render(model, stream, color))
    return 1 if model["partial"] else 0


if __name__ == "__main__":
    sys.exit(main())
