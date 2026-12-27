#!/usr/bin/python3 -I
"""Claude Code PreToolUse hook: allow only file reading inside the repository and the Jira read tools. Fails closed."""
import json
import os
import signal
import sys

signal.signal(signal.SIGALRM, lambda *_: os._exit(2))  # refuse rather than time out open
signal.alarm(5)

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
FILES = {"Read", "Grep", "Glob"}
JIRA = {"mcp__jira-coordinator__jira_" + n for n in ("status", "search", "get", "access_check")}


def inside(path):
    if path != path.strip() or path.startswith("~"):
        return False
    real = os.path.realpath(os.path.join(ROOT, path))
    return real == ROOT or real.startswith(ROOT + os.sep)


def permitted(event):
    name, given = event["tool_name"], event.get("tool_input") or {}
    if name in JIRA:
        return True
    if name not in FILES:
        return False
    paths = [given[k] for k in ("file_path", "path") if given.get(k)]
    patterns = [given.get("glob")] + ([given.get("pattern")] if name == "Glob" else [])
    if any(p and (p.startswith(("/", "~")) or ".." in p) for p in patterns):
        return False
    return all(inside(p) for p in paths)


try:
    ok = permitted(json.load(sys.stdin))
except Exception:
    ok = False
if not ok:
    print("Refused: this entry allows only Jira reads and files inside the repository.", file=sys.stderr)
    sys.exit(2)
