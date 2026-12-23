#!/usr/bin/env python3
"""Format check for docs/owner-message-standard.md (presence and format only).

Usage:
  python3 scripts/test-owner-message.py            # self-test: built-in samples + the doc's examples
  python3 scripts/test-owner-message.py FILE|-     # check one reply (one or more cards) from a file or stdin

Stdlib only. Exit 0 when every check passes, 1 otherwise. Every WAITING ON YOU
card must carry a TOP: line in the stated form; a RUNNING, DONE or BLOCKED card
may carry one and only its form is checked. This checks the shape of a reply;
it cannot judge whether the chosen state, action, tag, risk class or ranking is
right, whether GitHub state was checked first, or whether a card repeats an
earlier one. Approval-claim checks are a heuristic on wording; they still cannot
tell whether the SHA is the current head: they check only that an approval claim
carries a full 40-character SHA and that a stale-approval line is well formed
(alone on its line, so a bare claim cannot ride along on it).
Known limit (accepted residual risk): the heuristic fires only on the words
"approved" or "approves" on a line outside a fenced block that also holds
"PR #<digits>", "head" or "reviewer". It does not catch other wordings (for
example "approval given", "approving", "LGTM", "signed off", "ready to merge"),
a bare "#<digits> approved" without "PR", "head" or "Reviewer", or any line
inside a fenced paste block. It is a net for honest slips, not a control; the
card convention is to write "PR #<digits>" for pull requests and "issue
#<digits>" for board items, and the owner and reviewers still check the
claim. The TOP line check accepts any free text as the item; it checks form,
not that the item is the rank-1 priority.
"""
from __future__ import annotations

import datetime
import pathlib
import re
import sys

STATES = ("WAITING ON YOU", "RUNNING", "DONE", "BLOCKED")
STATE_RE = re.compile(
    r"^(WAITING ON YOU|RUNNING|DONE|BLOCKED) \| CARD ([1-9]\d*) \| "
    r"(\d{4}-\d{2}-\d{2} \d{2}:\d{2}) (UTC|[+-]\d{2}:\d{2})(?: \| (\S.*))?$"
)
STATE_WORD_RE = re.compile(r"^(WAITING ON YOU|RUNNING|DONE|BLOCKED)\b")
MAX_STATE_TEXT = 80
MAX_SUMMARY_LINES = 5
MAX_LINK = 100
NOTHING_LINE = "Nothing needed from you."
ACTIONS_LINE = "Actions: 1"
NO_CHANGE = ("No change.", "No change")
CARD_SEPARATOR = "---"
# Action-card fields in order: lines 3-7 of a WAITING ON YOU card.
HEAD_FIELDS = ("ACTION", "LINK", "WHY", "NEXT", "TOP")
ALL_FIELDS = HEAD_FIELDS + ("DETAILS", "PARKED")
URL_RE = re.compile(r"^https?://\S+$")
PARKED_RE = re.compile(r"^PARKED: (0|[1-9]\d* \(oldest \d+d\))$")
TOP_RE = re.compile(
    r"^TOP: \S.*?\. This card (serves it|runs in parallel without delaying it|"
    r"displaces it \((owner directive|security or safety stop|blocked on owner): \S[^)]*\))\.$"
)
# Whole-line form (an action card carries it as the WHY: line); any other text on the line fails.
STALE_RE = re.compile(
    r"^(?:WHY: )?approval stale for new head: PR #[1-9]\d* approved @ ([0-9a-f]{40}), "
    r"head now @ ([0-9a-f]{40})\.$"
)
STALE_LINE_ERROR = (
    "stale-approval line must be 'approval stale for new head: PR #<n> approved @ "
    "<40-hex SHA>, head now @ <different 40-hex SHA>.' alone on its line (an action card: the WHY: line)"
)
APPROVAL_CLAIM_RE = re.compile(r"(?i:approved) @ [0-9a-f]{40}\b")
PASTE_RE = re.compile(r"^PASTE INTO \S.*$")
FENCE_OPEN_OK = ("```", "```text")
# Obvious commentary inside a paste block (heuristic; the block must be pasted as it stands).
COMMENTARY_RE = re.compile(r"^\s*(Note:|NOTE:|Commentary:|Comment:|<!--|\(note\b|PASTE INTO\b)", re.I)
BANNED_PHRASES = ("STILL WAITING", "reminder", "open items")
# Colour markers: emoji, pictographs, coloured circles and squares, variation selector.
COLOUR_RE = re.compile("[\U0001F300-\U0001FAFF\u2600-\u27BF\u2B00-\u2BFF\uFE0F]")
# Risk classes R1-R3 as defined in ADR-0011 (PR #117, proposed, not in force). Format labels only.
RISK_CLASSES = ("R1", "R2", "R3")
RETIRED_CLASSES = ("routine", "high-risk", "irreversible")
TAG_RE = r"BLOCKS UAT \(step [1-9]\d*\)|PARKED \((\d{4}-\d{2}-\d{2})\)"
DECISION_RE = re.compile(
    r"^(\d+)\. \S.*? Default: \S.*?\. Risk: (R1|R2|R3), \S.*?\.(?: (" + TAG_RE + r")\.?)?$"
)
NUMBERED_RE = re.compile(r"^\d+\. ")
RETIRED_MARKERS = (
    ("Action:", "the 'Action: | Where: | Paste:' line is retired; use 'Actions: 1' and the ACTION/LINK lines"),
    ("Paste to:", "'Paste to:' is retired; label a paste block 'PASTE INTO <tab>'"),
)

DOC = pathlib.Path(__file__).resolve().parent.parent / "docs" / "owner-message-standard.md"


def _valid_date(text: str, fmt: str) -> bool:
    try:
        datetime.datetime.strptime(text, fmt)
    except ValueError:
        return False
    return True


def split_cards(message: str) -> list[str]:
    """Split a reply into cards on '---' lines outside fenced blocks."""
    cards: list[list[str]] = [[]]
    in_fence = False
    for line in message.strip("\n").split("\n"):
        if line.startswith("```"):
            in_fence = not in_fence
        if not in_fence and line.rstrip() == CARD_SEPARATOR:
            cards.append([])
            continue
        cards[-1].append(line)
    return ["\n".join(c).strip("\n") for c in cards]


def check(message: str) -> list[str]:
    """Return a list of format errors for a whole reply; empty means it conforms."""
    stripped = message.strip()
    if not stripped:
        return ["message is empty"]
    if stripped in NO_CHANGE:
        return []
    cards = split_cards(message)
    errors: list[str] = []
    for n, card in enumerate(cards, 1):
        prefix = f"card {n}: " if len(cards) > 1 else ""
        if card.strip() in NO_CHANGE:
            errors.append(f"{prefix}'No change.' must be the whole reply, not one card among others")
            continue
        errors.extend(prefix + e for e in check_card(card))
    return errors


def _fields(lines: list[tuple[int, str]]) -> dict[str, list[int]]:
    found: dict[str, list[int]] = {f: [] for f in ALL_FIELDS}
    for i, line in lines:
        for f in ALL_FIELDS:
            if line.startswith(f + ":"):
                found[f].append(i)
    return found


def check_card(card: str) -> list[str]:
    errors: list[str] = []
    lines = card.strip("\n").split("\n")
    if not lines or not lines[0].strip():
        return ["card is empty"]

    lowered = card.lower()
    for phrase in BANNED_PHRASES:
        if phrase.lower() in lowered:
            errors.append(f"banned phrase {phrase!r} (no footer, no list of other waiting actions)")
    if COLOUR_RE.search(card):
        errors.append("colour marker or emoji found; state is shown in capitals, never by colour")

    m = STATE_RE.match(lines[0])
    if not m:
        hint = "'<STATE> | CARD <n> | YYYY-MM-DD HH:MM UTC|+HH:MM' optionally followed by ' | text'"
        return errors + [f"line 1 must be {hint} with STATE one of {', '.join(STATES)}, got {lines[0]!r}"]
    state, _num, stamp, _zone, text = m.groups()
    if not lines[0].isascii():
        errors.append("line 1 must be plain ASCII capitals")
    if not _valid_date(stamp, "%Y-%m-%d %H:%M"):
        errors.append(f"line 1 timestamp {stamp!r} is not a real date and time")
    if text is not None and len(text) > MAX_STATE_TEXT:
        errors.append(f"line 1 text longer than {MAX_STATE_TEXT} characters")
    waiting = state == "WAITING ON YOU"

    # Lines outside fenced blocks (fence markers kept as '```'), and the fenced blocks.
    body: list[tuple[int, str]] = []
    fences: list[dict] = []
    in_fence = False
    for i, line in enumerate(lines):
        if line.startswith("```"):
            if not in_fence:
                fences.append({"open": i, "info": line.rstrip(), "content": []})
            in_fence = not in_fence
            body.append((i, "```"))
            continue
        if in_fence:
            fences[-1]["content"].append(line)
        else:
            body.append((i, line.rstrip()))
    if in_fence:
        errors.append("unclosed fenced block")

    for _, line in body:
        if re.search(r"approval stale", line, re.I):
            sm = STALE_RE.match(line)
            if not sm or sm.group(1) == sm.group(2):
                errors.append(STALE_LINE_ERROR)
        elif re.search(r"\bapprove[sd]\b", line, re.I) and (
            re.search(r"PR #\d+", line, re.I)
            or re.search(r"\bhead\b", line, re.I)
            or re.search(r"\breviewer\b", line, re.I)
        ):
            if not APPROVAL_CLAIM_RE.search(line):
                errors.append("PR approval claim must carry the full 40-character head SHA: 'approved @ <sha>'")

    for marker, why in RETIRED_MARKERS:
        if any(line.startswith(marker) for _, line in body):
            errors.append(why)

    # Code blocks are paste blocks only.
    if len(fences) > 1:
        errors.append(f"at most one paste block per card, found {len(fences)}")
    for fence in fences:
        above = lines[fence["open"] - 1].rstrip() if fence["open"] > 0 else ""
        if not PASTE_RE.match(above):
            errors.append("a code block must have 'PASTE INTO <tab>' on the line directly above it")
        if fence["info"] not in FENCE_OPEN_OK:
            errors.append(f"paste block must open with ``` or ```text, got {fence['info']!r}")
        if any(COMMENTARY_RE.match(c) for c in fence["content"]):
            errors.append("paste block holds commentary; it must hold only the text to paste")
        if not any(c.strip() for c in fence["content"]):
            errors.append("paste block is empty")
    paste_labels = [i for i, line in body if line.startswith("PASTE INTO")]
    for i in paste_labels:
        if not (i + 1 < len(lines) and lines[i + 1].startswith("```")):
            errors.append("'PASTE INTO <tab>' must be followed directly by a fenced block")

    second = lines[1].rstrip() if len(lines) > 1 else ""
    if waiting:
        if second != ACTIONS_LINE:
            errors.append(f"WAITING ON YOU: line 2 must be exactly {ACTIONS_LINE!r} (one action per card)")
        errors.extend(_check_action_card(lines, body, fences))
    else:
        errors.extend(_check_quiet_card(state, second, body, fences))
    return errors


def _check_action_card(lines: list[str], body: list[tuple[int, str]], fences: list[dict]) -> list[str]:
    errors: list[str] = []
    found = _fields(body)
    for f in ALL_FIELDS:
        if len(found[f]) != 1:
            errors.append(f"WAITING ON YOU: exactly one '{f}:' line required, found {len(found[f])}")
    for offset, f in enumerate(HEAD_FIELDS, 2):
        line = lines[offset].rstrip() if offset < len(lines) else ""
        if not re.match(rf"^{f}: \S", line):
            errors.append(f"WAITING ON YOU: line {offset + 1} must be '{f}: ...' (order ACTION, LINK, WHY, NEXT, TOP)")
    top_line = lines[6].rstrip() if len(lines) > 6 else ""
    if not TOP_RE.match(top_line):
        errors.append(
            "TOP line must be 'TOP: <item>. This card serves it.|runs in parallel without delaying it.|"
            "displaces it (<owner directive|security or safety stop|blocked on owner>: <reason>).'"
        )
    if errors:
        return errors

    action = lines[2]
    if "`" in action:
        errors.append("ACTION must be plain prose: no code or backticks")
    link = lines[3][len("LINK: "):].strip()
    if len(link) > MAX_LINK:
        errors.append(f"LINK longer than {MAX_LINK} characters")
    if not fences and not URL_RE.match(link):
        errors.append("LINK must be a URL (a tab name only on a paste card)")

    details_i = found["DETAILS"][0]
    parked_i = found["PARKED"][0]
    if not URL_RE.match(lines[details_i][len("DETAILS:"):].strip()):
        errors.append("DETAILS must be a link (URL), not written-out details")
    if parked_i != details_i + 1:
        errors.append("PARKED line must come directly after the DETAILS line")
    if not PARKED_RE.match(lines[parked_i].rstrip()):
        errors.append(f"PARKED line must be 'PARKED: 0' or 'PARKED: <N> (oldest <N>d)', got {lines[parked_i]!r}")

    # Between TOP (line 7) and DETAILS: only a paste block or a Decisions block.
    decisions_seen = False
    decision_numbers: list[int] = []
    decision_lines = 0
    in_decisions = False
    in_fence = False
    for i in range(7, details_i):
        line = lines[i].rstrip()
        if line.startswith("```"):
            in_fence = not in_fence
            in_decisions = False
            continue
        if in_fence or not line or line.startswith("PASTE INTO"):
            if line.startswith("PASTE INTO"):
                in_decisions = False
            continue
        if line in ("Decisions", "Decisions:"):
            if decisions_seen:
                errors.append("section 'Decisions' appears more than once")
            decisions_seen = in_decisions = True
            continue
        if in_decisions:
            decision_lines += 1
            errors.extend(_check_decision(line, decision_numbers))
            continue
        errors.append(f"unexpected line between TOP and DETAILS: {line!r}")
    if decisions_seen:
        if not decision_lines:
            errors.append("Decisions section is empty")
        elif len(decision_numbers) == decision_lines and decision_numbers != list(range(1, decision_lines + 1)):
            errors.append(f"decisions must be numbered 1..n, got {decision_numbers}")
        if fences:
            errors.append("a card holds a paste block or a Decisions block, never both (one action per card)")
    if any(i < 7 or i > details_i for i in (f["open"] for f in fences)):
        errors.append("the paste block goes between TOP and DETAILS")

    # After PARKED: a blank line, then one final paragraph starting with 'Ask:'.
    rest = [ln.rstrip() for ln in lines[parked_i + 1:]]
    paragraphs: list[list[str]] = [[]]
    for line in rest:
        if line == "":
            if paragraphs[-1]:
                paragraphs.append([])
        else:
            paragraphs[-1].append(line)
    paragraphs = [p for p in paragraphs if p]
    if not rest or rest[0] != "" or len(paragraphs) != 1 or not paragraphs[0][0].startswith("Ask:"):
        errors.append("WAITING ON YOU: after the PARKED line comes a blank line and one final 'Ask:' paragraph, nothing else")
    return errors


def _check_decision(line: str, numbers: list[int]) -> list[str]:
    dm = DECISION_RE.match(line)
    if dm:
        numbers.append(int(dm.group(1)))
        if dm.group(3) is None and re.search(r"BLOCKS UAT|PARKED", line):
            return [f"decision tag must be 'BLOCKS UAT (step <N>)' or 'PARKED (YYYY-MM-DD)' at the end, got {line!r}"]
        tag_date = dm.group(4)
        if tag_date and not _valid_date(tag_date, "%Y-%m-%d"):
            return [f"PARKED tag date {tag_date!r} is not a real date"]
        return []
    retired = [c for c in RETIRED_CLASSES if re.search(rf"\bRisk: {re.escape(c)}\b", line)]
    if retired:
        return [f"risk class {retired[0]!r} is retired; use R1, R2 or R3, got {line!r}"]
    if re.search(r"\bRisk: (R1|R2|R3)\.?\s*(BLOCKS UAT|PARKED|$)", line):
        return [f"Risk needs the cost if wrong: 'Risk: R<n>, <cost>.', got {line!r}"]
    if re.search(r"BLOCKS UAT|PARKED", line):
        return [f"decision tag must be 'BLOCKS UAT (step <N>)' or 'PARKED (YYYY-MM-DD)' at the end, got {line!r}"]
    if NUMBERED_RE.match(line):
        return [f"numbered decision needs 'Default: ... . Risk: R1|R2|R3, <cost if wrong>.', got {line!r}"]
    return [f"decision line needs '<n>. ... Default: ... . Risk: R1|R2|R3, <cost>. [tag]', got {line!r}"]


def _check_quiet_card(state: str, second: str, body: list[tuple[int, str]], fences: list[dict]) -> list[str]:
    errors: list[str] = []
    if second != NOTHING_LINE:
        errors.append(f"{state}: line 2 must be {NOTHING_LINE!r}")
    if fences:
        errors.append(f"{state}: no code block; a paste block is an owner action and needs WAITING ON YOU")
    action_like = ("Actions:",) + tuple(f + ":" for f in ALL_FIELDS if f != "TOP") + ("PASTE INTO", "Ask:")
    for _, line in body:
        if line.startswith(action_like):
            errors.append(f"{state}: no action-card line allowed, got {line!r}")
        if line in ("Decisions", "Decisions:"):
            errors.append(f"{state}: Decisions only allowed with WAITING ON YOU")
    summary = 0
    details = 0
    top_count = 0
    for i, line in body:
        if i < 2:
            continue
        if line in ("Details", "Details:"):
            details += 1
            continue
        if details == 0 and line and line != "```":
            summary += 1
            if re.match(r"(?i)\s*top\s*:", line):
                top_count += 1
                if top_count == 1 and summary != 1:
                    errors.append(f"{state}: a TOP line must be the first summary line")
                if not TOP_RE.match(line):
                    errors.append(
                        "TOP line must be 'TOP: <item>. This card serves it.|runs in parallel without delaying it.|"
                        "displaces it (<owner directive|security or safety stop|blocked on owner>: <reason>).'"
                    )
    if top_count > 1:
        errors.append(f"{state}: at most one TOP line allowed")
    if summary > MAX_SUMMARY_LINES:
        errors.append(f"summary has {summary} lines; at most {MAX_SUMMARY_LINES}")
    if details > 1:
        errors.append("section 'Details' appears more than once")
    return errors


W1 = "WAITING ON YOU | CARD 3 | 2026-12-22 14:05 UTC"
HEAD = (
    W1 + "\nActions: 1\n"
    "ACTION: Merge PR #900 on GitHub.\n"
    "LINK: https://github.com/o/r/pull/900\n"
    "WHY: Checks are green.\n"
    "NEXT: Slice 2 starts.\n"
    "TOP: Build environment. This card serves it.\n"
)
TAIL = "\nDETAILS: https://github.com/o/r/pull/900\nPARKED: 2 (oldest 5d)\n\nAsk: merge PR #900."


def _dec(*decision_lines: str) -> str:
    return HEAD + "\nDecisions\n" + "\n".join(decision_lines) + "\n" + TAIL


PASTE_HEAD = HEAD.replace("LINK: https://github.com/o/r/pull/900", "LINK: OpenCode framework tab")

VALID = {
    "waiting-minimal": HEAD + TAIL,
    "waiting-parked-zero": HEAD + TAIL.replace("PARKED: 2 (oldest 5d)", "PARKED: 0"),
    "waiting-offset-zone": (HEAD + TAIL).replace("14:05 UTC", "15:05 +01:00"),
    "waiting-state-text": (HEAD + TAIL).replace("14:05 UTC", "14:05 UTC | merge PR #900"),
    "waiting-decisions-tagged": _dec(
        "1. Ship slice A first? Default: yes. Risk: R2, slice B slips a day. BLOCKS UAT (step 4).",
        "2. Rotate the token now? Default: no. Risk: R3, token stays exposed. PARKED (2026-12-15).",
    ),
    "waiting-decision-untagged": _dec("1. Confirm default? Default: yes. Risk: R1, a rerun."),
    "waiting-paste": (
        PASTE_HEAD + "\nPASTE INTO OpenCode framework tab\n```text\nRun the setup brief.\n```\n" + TAIL
    ),
    "running": "RUNNING | CARD 1 | 2026-12-22 09:00 UTC | tests\nNothing needed from you.\nTests are running.",
    "done-details": "DONE | CARD 2 | 2026-12-22 09:30 UTC\nNothing needed from you.\n\nDetails\nHead abc123.",
    "blocked": "BLOCKED | CARD 4 | 2026-12-22 10:00 UTC | GitHub outage\nNothing needed from you.\nDefault: rerun later.",
    "no-change": "No change.",
    "no-change-bare": "No change",
    "two-cards": (
        HEAD + TAIL + "\n\n---\n\n" + "RUNNING | CARD 4 | 2026-12-22 14:06 UTC\nNothing needed from you.\nReviews run."
    ),
    "waiting-top-parallel": (HEAD + TAIL).replace(
        "TOP: Build environment. This card serves it.",
        "TOP: Build environment. This card runs in parallel without delaying it.",
    ),
    "waiting-top-displaces": (HEAD + TAIL).replace(
        "TOP: Build environment. This card serves it.",
        "TOP: Build environment. This card displaces it (security or safety stop: secret found in a CI log).",
    ),
    "running-with-top": (
        "RUNNING | CARD 6 | 2026-12-22 15:10 UTC\nNothing needed from you.\n"
        "TOP: Build environment. This card runs in parallel without delaying it.\nTests are running."
    ),
    "done-without-top": "DONE | CARD 7 | 2026-12-22 15:20 UTC\nNothing needed from you.\nCompleted work.",
    "waiting-approval-sha": (HEAD + TAIL).replace(
        "WHY: Checks are green.",
        "WHY: PR #900 approved @ 0123456789abcdef0123456789abcdef01234567 by the Code Reviewer.",
    ),
    "waiting-approval-stale": (HEAD + TAIL).replace(
        "WHY: Checks are green.",
        "WHY: approval stale for new head: PR #900 approved @ 0123456789abcdef0123456789abcdef01234567, head now @ fedcba9876543210fedcba9876543210fedcba98.",
    ),
    "running-approval-stale": (
        "RUNNING | CARD 11 | 2026-12-22 15:55 UTC\nNothing needed from you.\n"
        "approval stale for new head: PR #900 approved @ 0123456789abcdef0123456789abcdef01234567, "
        "head now @ fedcba9876543210fedcba9876543210fedcba98."
    ),
}

INVALID = {
    "lowercase-state": (HEAD + TAIL).replace("WAITING ON YOU", "Waiting on you"),
    "unknown-state": "IN PROGRESS | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.",
    "no-card-number": "RUNNING | 2026-12-22 09:00 UTC\nNothing needed from you.",
    "card-zero": "RUNNING | CARD 0 | 2026-12-22 09:00 UTC\nNothing needed from you.",
    "no-timestamp": "RUNNING | CARD 1\nNothing needed from you.",
    "bad-timestamp": "RUNNING | CARD 1 | 2026-13-40 25:00 UTC\nNothing needed from you.",
    "no-zone": "RUNNING | CARD 1 | 2026-12-22 09:00\nNothing needed from you.",
    "old-state-line": "RUNNING: tests\nNothing needed from you.",
    "colour-emoji-state": "\U0001F7E2 DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.",
    "colour-emoji-body": "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\n\U0001F534 failed",
    "long-state-text": "DONE | CARD 1 | 2026-12-22 09:00 UTC | " + "x" * 81 + "\nNothing needed from you.",
    "waiting-old-action-line": (
        W1 + "\nAction: merge | Where: GitHub | Paste: nothing\n\nAsk: merge."
    ),
    "waiting-actions-2": (HEAD + TAIL).replace("Actions: 1", "Actions: 2"),
    "waiting-no-actions-line": (HEAD + TAIL).replace("Actions: 1\n", ""),
    "waiting-two-action-lines": (HEAD + TAIL).replace("WHY:", "ACTION: Also paste.\nWHY:"),
    "waiting-order-swapped": (HEAD + TAIL).replace(
        "WHY: Checks are green.\nNEXT: Slice 2 starts.", "NEXT: Slice 2 starts.\nWHY: Checks are green."
    ),
    "waiting-no-why": (HEAD + TAIL).replace("WHY: Checks are green.\n", ""),
    "waiting-why-two-lines": (HEAD + TAIL).replace("WHY: Checks are green.", "WHY: Checks are green.\nAnd reviews."),
    "waiting-action-code": (HEAD + TAIL).replace("Merge PR #900 on GitHub.", "Run `gh pr merge 900`."),
    "waiting-link-not-url": (HEAD + TAIL).replace("LINK: https://github.com/o/r/pull/900", "LINK: the PR page"),
    "waiting-link-long": (HEAD + TAIL).replace("pull/900\nWHY", "pull/900" + "x" * 80 + "\nWHY"),
    "waiting-details-text": (HEAD + TAIL).replace("DETAILS: https://github.com/o/r/pull/900", "DETAILS: head abc123"),
    "waiting-old-details-section": HEAD + "\nDetails\nHead abc.\nPARKED: 0\n\nAsk: merge.",
    "waiting-no-parked": (HEAD + TAIL).replace("PARKED: 2 (oldest 5d)\n", ""),
    "waiting-parked-bad-form": (HEAD + TAIL).replace("PARKED: 2 (oldest 5d)", "PARKED: 2"),
    "waiting-parked-not-after-details": (HEAD + TAIL).replace(
        "DETAILS: https://github.com/o/r/pull/900\nPARKED: 2 (oldest 5d)",
        "PARKED: 2 (oldest 5d)\nDETAILS: https://github.com/o/r/pull/900",
    ),
    "waiting-no-ask": HEAD + TAIL.replace("\n\nAsk: merge PR #900.", ""),
    "waiting-ask-not-last": HEAD + TAIL + "\n\nMore text.",
    "waiting-footer-after-ask": HEAD + TAIL + "\nSTILL WAITING ON YOU: 2 open: 1) merge PR #900 (new)",
    "banned-reminder": (HEAD + TAIL).replace("Checks are green.", "Reminder: checks are green."),
    "banned-open-items": "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\nTwo open items remain.",
    "banned-still-waiting": "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\nStill waiting on merge.",
    "done-with-action-line": "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\nACTION: merge.",
    "done-with-actions-line": "DONE | CARD 1 | 2026-12-22 09:00 UTC\nActions: 1",
    "running-without-nothing-line": "RUNNING | CARD 1 | 2026-12-22 09:00 UTC\nTests are running.",
    "nothing-line-missing-period": "BLOCKED | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you",
    "ask-when-not-waiting": "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\n\nAsk: nothing.",
    "six-summary-lines": "RUNNING | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\n1\n2\n3\n4\n5\n6",
    "done-with-paste-block": (
        "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\n\nPASTE INTO OpenCode\n```\nhi\n```"
    ),
    "done-with-code-block": "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\n```\nlog\n```",
    "decisions-when-done": (
        "DONE | CARD 1 | 2026-12-22 09:00 UTC\nNothing needed from you.\n\nDecisions\n"
        "1. X? Default: y. Risk: R1, none."
    ),
    "paste-without-label": PASTE_HEAD + "\n```text\nRun the setup brief.\n```\n" + TAIL,
    "paste-old-label": PASTE_HEAD + "\nPaste to: devops-cicd\n```text\nRun the setup brief.\n```\n" + TAIL,
    "paste-label-gap": PASTE_HEAD + "\nPASTE INTO OpenCode\n\n```text\nRun the setup brief.\n```\n" + TAIL,
    "paste-label-without-block": PASTE_HEAD + "\nPASTE INTO OpenCode\nRun the setup brief.\n" + TAIL,
    "paste-commentary": (
        PASTE_HEAD + "\nPASTE INTO OpenCode\n```text\nNote: paste this after lunch.\nRun it.\n```\n" + TAIL
    ),
    "paste-language-fence": PASTE_HEAD + "\nPASTE INTO OpenCode\n```bash\nls\n```\n" + TAIL,
    "two-paste-blocks": (
        PASTE_HEAD + "\nPASTE INTO A\n```\none\n```\n\nPASTE INTO B\n```\ntwo\n```\n" + TAIL
    ),
    "paste-and-decisions": (
        PASTE_HEAD + "\nPASTE INTO OpenCode\n```\nRun it.\n```\n\nDecisions\n"
        "1. Send? Default: yes. Risk: R2, a rerun.\n" + TAIL
    ),
    "paste-after-details": PASTE_HEAD + TAIL.replace("\n\nAsk:", "\n\nPASTE INTO OpenCode\n```\nRun it.\n```\n\nAsk:"),
    "unclosed-fence": PASTE_HEAD + "\nPASTE INTO OpenCode\n```\nRun it.\n" + TAIL,
    "stray-summary-line": HEAD + "\nSome extra summary.\n" + TAIL,
    "decision-without-risk": _dec("1. Merge? Default: yes."),
    "decision-risk-without-cost": _dec("1. Merge? Default: yes. Risk: R3. BLOCKS UAT (step 2)."),
    "decision-unknown-risk": _dec("1. Merge? Default: yes. Risk: medium, a day."),
    "decision-retired-routine": _dec("1. Merge? Default: yes. Risk: routine, a day."),
    "decision-retired-high-risk": _dec("1. Merge? Default: yes. Risk: high-risk, a day."),
    "decision-retired-irreversible": _dec("1. Merge? Default: yes. Risk: irreversible, a day."),
    "decision-empty-risk": _dec("1. Merge? Default: yes. Risk:"),
    "decision-unknown-class-r4": _dec("1. Merge? Default: yes. Risk: R4, a day."),
    "decision-lowercase-class": _dec("1. Merge? Default: yes. Risk: r1, a day."),
    "decision-bad-tag-no-step": _dec("1. Merge? Default: yes. Risk: R3, a day. BLOCKS UAT."),
    "decision-bad-tag-parked-no-date": _dec("1. Merge? Default: yes. Risk: R3, a day. PARKED."),
    "decision-bad-tag-date": _dec("1. Merge? Default: yes. Risk: R3, a day. PARKED (2026-02-30)."),
    "decision-second-missing-class": _dec(
        "1. Merge? Default: yes. Risk: R3, a day.", "2. Hold? Default: no."
    ),
    "decision-misnumbered": _dec("2. Merge? Default: yes. Risk: R3, a day."),
    "decisions-empty": HEAD + "\nDecisions\n" + TAIL,
    "no-change-among-cards": HEAD + TAIL + "\n\n---\n\nNo change.",
    "second-card-bad": HEAD + TAIL + "\n\n---\n\nRUNNING\nNothing needed from you.",
    "waiting-no-top": (HEAD + TAIL).replace("TOP: Build environment. This card serves it.\n", ""),
    "waiting-top-before-next": (HEAD + TAIL).replace(
        "NEXT: Slice 2 starts.\nTOP: Build environment. This card serves it.",
        "TOP: Build environment. This card serves it.\nNEXT: Slice 2 starts.",
    ),
    "waiting-top-no-relation": (HEAD + TAIL).replace(
        "TOP: Build environment. This card serves it.", "TOP: Build environment."
    ),
    "waiting-top-displaces-no-reason": (HEAD + TAIL).replace(
        "TOP: Build environment. This card serves it.", "TOP: Build environment. This card displaces it."
    ),
    "waiting-two-top-lines": (HEAD + TAIL).replace(
        "TOP: Build environment. This card serves it.",
        "TOP: Build environment. This card serves it.\nTOP: Build environment. This card serves it.",
    ),
    "running-top-bad-form": (
        "RUNNING | CARD 8 | 2026-12-22 15:30 UTC\nNothing needed from you.\n"
        "TOP: Build environment. This card displaces it (needed it).\nTests are running."
    ),
    "running-two-top-lines": (
        "RUNNING | CARD 9 | 2026-12-22 15:40 UTC\nNothing needed from you.\n"
        "TOP: Build environment. This card serves it.\n"
        "TOP: Build environment. This card runs in parallel without delaying it.\nTests are running."
    ),
    "running-top-titlecase": (
        "RUNNING | CARD 10 | 2026-12-22 15:50 UTC\nNothing needed from you.\n"
        "Top: Build environment. This card serves it.\nTests are running."
    ),
    "approval-no-sha": (HEAD + TAIL).replace(
        "WHY: Checks are green.", "WHY: Code Reviewer approved PR #900."
    ),
    "approval-short-sha": (HEAD + TAIL).replace(
        "WHY: Checks are green.", "WHY: PR #900 approved @ 0123abc by the Code Reviewer."
    ),
    "approval-stale-same-sha": (HEAD + TAIL).replace(
        "WHY: Checks are green.",
        "WHY: approval stale for new head: PR #900 approved @ 0123456789abcdef0123456789abcdef01234567, "
        "head now @ 0123456789abcdef0123456789abcdef01234567.",
    ),
    "approval-bare-before-stale": (HEAD + TAIL).replace(
        "WHY: Checks are green.",
        "WHY: Code Reviewer approved PR #900. approval stale for new head: PR #900 approved @ "
        "0123456789abcdef0123456789abcdef01234567, head now @ fedcba9876543210fedcba9876543210fedcba98.",
    ),
    "approval-stale-with-prefix-text": (HEAD + TAIL).replace(
        "WHY: Checks are green.",
        "WHY: Checks are green; approval stale for new head: PR #900 approved @ "
        "0123456789abcdef0123456789abcdef01234567, head now @ fedcba9876543210fedcba9876543210fedcba98.",
    ),
    "approval-stale-trailing-text": (HEAD + TAIL).replace(
        "WHY: Checks are green.",
        "WHY: approval stale for new head: PR #900 approved @ 0123456789abcdef0123456789abcdef01234567, "
        "head now @ fedcba9876543210fedcba9876543210fedcba98. Code Reviewer approved PR #900.",
    ),
    "running-bare-approval-before-stale": (
        "RUNNING | CARD 12 | 2026-12-22 16:00 UTC\nNothing needed from you.\n"
        "Code Reviewer approved PR #900. approval stale for new head: PR #900 approved @ "
        "0123456789abcdef0123456789abcdef01234567, head now @ fedcba9876543210fedcba9876543210fedcba98."
    ),
    "approval-approves-no-sha": (HEAD + TAIL).replace(
        "WHY: Checks are green.", "WHY: Code Reviewer approves PR #900."
    ),
    "running-top-indented-bad-form": (
        "RUNNING | CARD 13 | 2026-12-22 16:10 UTC\nNothing needed from you.\n"
        "  TOP: Build environment.\nTests are running."
    ),
    "running-top-space-before-colon": (
        "RUNNING | CARD 14 | 2026-12-22 16:20 UTC\nNothing needed from you.\n"
        "TOP : Build environment. This card serves it.\nTests are running."
    ),
    "running-top-not-first-summary": (
        "RUNNING | CARD 15 | 2026-12-22 16:30 UTC\nNothing needed from you.\n"
        "Tests are running.\nTOP: Build environment. This card serves it."
    ),
    "approval-stale-malformed": (HEAD + TAIL).replace(
        "WHY: Checks are green.", "WHY: approval stale for new head: PR #900."
    ),
}


def doc_examples() -> list[str]:
    text = DOC.read_text(encoding="utf-8")
    return re.findall(r"^````text\n(.*?)\n````$", text, flags=re.S | re.M)


def doc_risk_class_problems() -> list[str]:
    """The doc must define exactly R1-R3, mark ADR-0011 as proposed, and not use retired classes."""
    text = DOC.read_text(encoding="utf-8")
    problems: list[str] = []
    for c in RISK_CLASSES:
        if not re.search(rf"^\| `{c}` \|", text, flags=re.M):
            problems.append(f"risk class table has no row for {c}")
    if "ADR-0011 is proposed and not in force" not in text:
        problems.append("doc must state that ADR-0011 is proposed and not in force")
    for c in RETIRED_CLASSES:
        if f"`{c}`" in text or re.search(rf"\bRisk: {re.escape(c)}\b", text):
            problems.append(f"doc still uses retired class {c!r}")
    return problems


def self_test() -> int:
    failures = 0
    class_problems = doc_risk_class_problems()
    for problem in class_problems:
        print(f"FAIL doc risk classes: {problem}")
    if class_problems:
        failures += 1
    for name, msg in VALID.items():
        errs = check(msg)
        if errs:
            failures += 1
            print(f"FAIL valid sample {name}: {errs}")
    for name, msg in INVALID.items():
        if not check(msg):
            failures += 1
            print(f"FAIL invalid sample {name}: accepted")
    examples = doc_examples()
    states_seen = set()
    paste_example = False
    for n, msg in enumerate(examples, 1):
        errs = check(msg)
        if errs:
            failures += 1
            print(f"FAIL doc example {n}: {errs}")
        m = STATE_WORD_RE.match(msg.split("\n", 1)[0])
        if m:
            states_seen.add(m.group(1))
        paste_example = paste_example or "\nPASTE INTO " in msg
    missing = set(STATES) - states_seen
    if missing:
        failures += 1
        print(f"FAIL doc examples missing states: {sorted(missing)}")
    if not paste_example:
        failures += 1
        print("FAIL doc examples have no PASTE INTO card")
    total = len(VALID) + len(INVALID) + len(examples) + 3
    print(f"owner-message: {total - failures}/{total} checks passed")
    return 1 if failures else 0


def main(argv: list[str]) -> int:
    if len(argv) == 1:
        return self_test()
    source = sys.stdin.read() if argv[1] == "-" else pathlib.Path(argv[1]).read_text(encoding="utf-8")
    errs = check(source)
    for e in errs:
        print(f"FAIL {e}")
    if not errs:
        print("OK")
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
