#!/usr/bin/env python3
"""Format check for docs/owner-message-standard.md (presence and format only).

Usage:
  python3 scripts/test-owner-message.py            # self-test: built-in samples + the doc's examples
  python3 scripts/test-owner-message.py FILE|-     # check one message from a file or stdin

Stdlib only. Exit 0 when every check passes, 1 otherwise. This checks the shape of
a message; it cannot judge whether the chosen state, action or risk class is right.
"""
from __future__ import annotations

import pathlib
import re
import sys

STATES = ("WAITING ON YOU", "RUNNING", "DONE", "BLOCKED")
STATE_RE = re.compile(r"^(WAITING ON YOU|RUNNING|DONE|BLOCKED)(?:: (\S.*))?$")
MAX_STATE_TEXT = 80
MAX_SUMMARY_LINES = 5
NOTHING_RE = re.compile(r"^Nothing needed from you\.$")
ACTION_RE = re.compile(r"^Action: \S.* \| Where: \S.* \| Paste: \S.*$")
# Risk classes R1-R3 as defined in ADR-0011 (PR #117, proposed, not in force). Format labels only.
RISK_CLASSES = ("R1", "R2", "R3")
RETIRED_CLASSES = ("routine", "high-risk", "irreversible")
DECISION_RE = re.compile(r"^(\d+)\. \S.*\bDefault: \S.*\bRisk: (R1|R2|R3)\.?$")
NUMBERED_RE = re.compile(r"^\d+\. ")
# Section markers and their required order (non-decreasing rank).
RANK = {"decisions": 1, "paste": 2, "details": 3, "ask": 4}

DOC = pathlib.Path(__file__).resolve().parent.parent / "docs" / "owner-message-standard.md"


def _marker(line: str) -> str | None:
    if line in ("Decisions", "Decisions:"):
        return "decisions"
    if line.startswith("Paste to: ") and line[len("Paste to: "):].strip():
        return "paste"
    if line in ("Details", "Details:"):
        return "details"
    if line.startswith("Ask:"):
        return "ask"
    return None


def check(message: str) -> list[str]:
    """Return a list of format errors; empty means the message conforms."""
    errors: list[str] = []
    lines = message.strip("\n").split("\n")
    if not lines or not lines[0].strip():
        return ["message is empty"]

    m = STATE_RE.match(lines[0])
    if not m:
        return [f"first line must be one of {', '.join(STATES)} optionally followed by ': text', got {lines[0]!r}"]
    state, text = m.group(1), m.group(2)
    if text is not None and len(text) > MAX_STATE_TEXT:
        errors.append(f"state text longer than {MAX_STATE_TEXT} characters")
    waiting = state == "WAITING ON YOU"

    # Structural lines outside fenced blocks, with their indices.
    body: list[tuple[int, str]] = []
    in_fence = False
    for i, line in enumerate(lines):
        if line.startswith("```"):
            in_fence = not in_fence
            body.append((i, "```"))
            continue
        if not in_fence:
            body.append((i, line.rstrip()))
    if in_fence:
        errors.append("unclosed fenced block")

    second = lines[1].rstrip() if len(lines) > 1 else ""
    actions = [ln for _, ln in body if ln.startswith("Action:")]
    if waiting:
        if not ACTION_RE.match(second):
            errors.append("WAITING ON YOU: line 2 must be 'Action: <what> | Where: <where> | Paste: <text or nothing>'")
        if len(actions) != 1:
            errors.append(f"WAITING ON YOU: exactly one Action line required, found {len(actions)}")
    else:
        if not NOTHING_RE.match(second):
            errors.append(f"{state}: line 2 must be 'Nothing needed from you.'")
        if actions:
            errors.append(f"{state}: no Action line allowed")

    # Walk sections in order.
    current = "summary"
    last_rank = 0
    seen: dict[str, int] = {}
    summary_lines = 0
    decision_numbers: list[int] = []
    decision_lines = 0
    expect_fence_after_paste = False
    for i, line in body:
        if i < 2:
            continue
        if expect_fence_after_paste and line:
            if line != "```":
                errors.append("'Paste to:' must be followed by a fenced block")
            expect_fence_after_paste = False
        mk = _marker(line)
        if mk:
            if RANK[mk] < last_rank:
                errors.append(f"section '{mk}' is out of order (order: Decisions, Paste to, Details, Ask)")
            last_rank = max(last_rank, RANK[mk])
            seen[mk] = seen.get(mk, 0) + 1
            current = mk
            if mk == "paste":
                expect_fence_after_paste = True
            continue
        if not line or line == "```":
            continue
        if current == "summary":
            summary_lines += 1
        elif current == "decisions":
            decision_lines += 1
            dm = DECISION_RE.match(line)
            if not dm:
                retired = [c for c in RETIRED_CLASSES if re.search(rf"\bRisk: {re.escape(c)}\b", line)]
                if retired:
                    errors.append(f"risk class {retired[0]!r} is retired; use R1, R2 or R3, got {line!r}")
                elif NUMBERED_RE.match(line):
                    errors.append(f"numbered decision needs 'Default: ...' and 'Risk: R1|R2|R3', got {line!r}")
                else:
                    errors.append(f"decision line needs '<n>. ... Default: ... Risk: R1|R2|R3', got {line!r}")
            else:
                decision_numbers.append(int(dm.group(1)))
    if expect_fence_after_paste:
        errors.append("'Paste to:' must be followed by a fenced block")

    if summary_lines > MAX_SUMMARY_LINES:
        errors.append(f"summary has {summary_lines} lines; at most {MAX_SUMMARY_LINES}")
    for name in ("decisions", "details", "ask"):
        if seen.get(name, 0) > 1:
            errors.append(f"section '{name}' appears more than once")
    if "decisions" in seen:
        if not waiting:
            errors.append(f"{state}: Decisions only allowed with WAITING ON YOU")
        if not decision_lines:
            errors.append("Decisions section is empty")
        elif len(decision_numbers) == decision_lines and decision_numbers != list(range(1, len(decision_numbers) + 1)):
            errors.append(f"decisions must be numbered 1..n, got {decision_numbers}")

    if waiting:
        # The final paragraph (after the last blank line, outside fences) must start with 'Ask:'.
        paragraphs: list[list[str]] = [[]]
        for _, line in body:
            if line == "":
                if paragraphs[-1]:
                    paragraphs.append([])
            else:
                paragraphs[-1].append(line)
        if not paragraphs[-1]:
            paragraphs.pop()
        if not paragraphs or not paragraphs[-1][0].startswith("Ask:") or len(paragraphs) < 2:
            errors.append("WAITING ON YOU: final paragraph must restate the action, starting with 'Ask:'")
    elif "ask" in seen:
        errors.append(f"{state}: no 'Ask:' paragraph allowed when nothing is needed")
    return errors


VALID = {
    "waiting-minimal": (
        "WAITING ON YOU\n"
        "Action: Approve the board item | Where: issue #275 | Paste: approved\n"
        "\n"
        "Ask: approve the board item on #275 by pasting 'approved'."
    ),
    "waiting-full": (
        "WAITING ON YOU: two decisions\n"
        "Action: Reply with your answers | Where: this chat | Paste: 1 default, 2 default\n"
        "Two options remain for the release.\n"
        "Recommendation: take both defaults; they keep scope small.\n"
        "Default if no answer: nothing ships.\n"
        "\n"
        "Decisions\n"
        "1. Ship slice A first? Default: yes. Risk: R2.\n"
        "2. Rotate the token now? Default: no. Risk: R3.\n"
        "\n"
        "Paste to: devops-cicd\n"
        "```text\n"
        "Action: this line is inside a fence and is ignored.\n"
        "```\n"
        "\n"
        "Details\n"
        "Board #275. Evidence: Verified.\n"
        "\n"
        "Ask: reply in this chat with your answers to decisions 1 and 2."
    ),
    "running": "RUNNING: tests\nNothing needed from you.\nTests are running.",
    "done-details": "DONE\nNothing needed from you.\n\nDetails\nHead abc123.",
    "blocked": "BLOCKED: waits for PR #901\nNothing needed from you.\nDefault: resume after merge.",
    "waiting-r1": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Confirm default? Default: yes. Risk: R1\n\nAsk: a."
    ),
}

INVALID = {
    "lowercase-state": "Waiting on you\nAction: x | Where: y | Paste: z\n\nAsk: x",
    "unknown-state": "IN PROGRESS\nNothing needed from you.",
    "long-state-text": "DONE: " + "x" * 81 + "\nNothing needed from you.",
    "waiting-no-action": "WAITING ON YOU\nPlease merge.\n\nAsk: merge.",
    "waiting-action-missing-where": "WAITING ON YOU\nAction: merge PR\n\nAsk: merge.",
    "waiting-two-actions": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\nAction: d | Where: e | Paste: f\n\nAsk: a."
    ),
    "waiting-no-ask": "WAITING ON YOU\nAction: a | Where: b | Paste: c\nSummary.",
    "waiting-ask-not-last": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nAsk: a.\n\nDetails\nBoard #1."
    ),
    "done-with-action": "DONE\nNothing needed from you.\nAction: a | Where: b | Paste: c",
    "running-without-nothing-line": "RUNNING\nTests are running.",
    "nothing-line-missing-period": "BLOCKED: waits for PR #901\nNothing needed from you\nDefault: resume after merge.",
    "ask-when-not-waiting": "DONE\nNothing needed from you.\n\nAsk: nothing.",
    "details-not-last": (
        "DONE\nNothing needed from you.\n\nDetails\nBoard #1.\n\nPaste to: qa-engineer\n```\nhi\n```"
    ),
    "six-summary-lines": "RUNNING\nNothing needed from you.\n1\n2\n3\n4\n5\n6",
    "decision-without-risk": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes.\n\nAsk: a."
    ),
    "decision-unknown-risk": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes. Risk: medium.\n\nAsk: a."
    ),
    "decisions-when-done": "DONE\nNothing needed from you.\n\nDecisions\n1. X? Default: y. Risk: R1.",
    "decision-retired-routine": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes. Risk: routine.\n\nAsk: a."
    ),
    "decision-retired-high-risk": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes. Risk: high-risk.\n\nAsk: a."
    ),
    "decision-retired-irreversible": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes. Risk: irreversible.\n\nAsk: a."
    ),
    "decision-empty-risk": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes. Risk:\n\nAsk: a."
    ),
    "decision-unknown-class-r4": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes. Risk: R4.\n\nAsk: a."
    ),
    "decision-lowercase-class": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n1. Merge? Default: yes. Risk: r1.\n\nAsk: a."
    ),
    "decision-second-missing-class": (
        "WAITING ON YOU\nAction: a | Where: b | Paste: c\n\nDecisions\n"
        "1. Merge? Default: yes. Risk: R3.\n2. Hold? Default: no.\n\nAsk: a."
    ),
    "paste-without-fence": "DONE\nNothing needed from you.\n\nPaste to: qa-engineer\nrun the tests",
    "unclosed-fence": "DONE\nNothing needed from you.\n\nPaste to: qa-engineer\n```\nrun the tests",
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
    for n, msg in enumerate(examples, 1):
        errs = check(msg)
        if errs:
            failures += 1
            print(f"FAIL doc example {n}: {errs}")
        m = STATE_RE.match(msg.split("\n", 1)[0])
        if m:
            states_seen.add(m.group(1))
    missing = set(STATES) - states_seen
    if missing:
        failures += 1
        print(f"FAIL doc examples missing states: {sorted(missing)}")
    total = len(VALID) + len(INVALID) + len(examples) + 2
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
