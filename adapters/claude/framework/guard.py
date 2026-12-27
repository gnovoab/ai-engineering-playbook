#!/usr/bin/python3 -I
"""PreToolUse guard for Claude FRAMEWORK. Mirrors OpenCode's role limits. Fails closed.

The calling role comes from the hook input: subagents carry agent_id and agent_type; the main session does not.
"""
import json
import os
import signal
import sys
import time

signal.signal(signal.SIGALRM, lambda *_: os._exit(2))  # refuse rather than time out open
signal.alarm(5)

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
RECORDS = os.path.join(ROOT, "stations/requirements")
OUTPUT = os.path.join(RECORDS, "output")
REVIEWS = os.path.join(OUTPUT, "reviews")
LOG = os.path.join(ROOT, "stations/jira/claude-framework-guard.log")
SHARED = {"progress.md", "decisions.md"}  # also written by OpenCode: append with Edit, never overwrite

COORDINATOR = {"mcp__jira-coordinator__jira_" + n for n in ("status", "search", "get", "access_check")}
REQUIREMENTS = {"mcp__jira-requirements__jira_" + n for n in
                ("status", "search", "get", "access_check", "create", "update", "comment", "link", "move")}
MAY_START = {None: "requirements-analyst", "requirements-analyst": "requirements-reviewer"}
WRITES = {"requirements-analyst": OUTPUT, "requirements-reviewer": REVIEWS}


def resolve(path):
    if not isinstance(path, str) or path != path.strip() or path.startswith("~"):
        raise ValueError("unsupported path")
    return os.path.realpath(os.path.join(ROOT, path))


def same(a, b):
    return a.casefold() == b.casefold()  # the disk ignores case


def under(real, folder):
    return same(real, folder) or real.casefold().startswith(folder.casefold() + os.sep)


def safe_pattern(pattern):
    return not pattern or not (pattern.startswith(("/", "~")) or ".." in pattern)


def permitted(role, name, given):
    if name == "Agent":
        if set(given) - {"subagent_type", "description", "prompt", "run_in_background"}:
            return False  # no isolation, model or other overrides
        return given.get("subagent_type") == MAY_START.get(role) and MAY_START.get(role) is not None
    if name in COORDINATOR:
        return role is None
    if name in REQUIREMENTS:
        return role == "requirements-analyst"
    if name in ("Read", "Write", "Edit", "Grep", "Glob"):
        named = str(given.get("file_path") or given.get("path") or "").casefold()
        leaf = os.path.basename(named)
        if leaf.endswith((".env", ".pem", ".key")) or ".env." in leaf or leaf in (".env", "credentials.json"):
            return False
    if name == "Read":
        real = resolve(given["file_path"])
        if role is None:
            return under(real, ROOT)
        return same(real, os.path.join(RECORDS, "DECISIONS.md")) or under(real, os.path.join(RECORDS, "snapshot")) or under(real, OUTPUT)
    if name in ("Glob", "Grep"):
        if not safe_pattern(given.get("glob")) or (name == "Glob" and not safe_pattern(given.get("pattern"))):
            return False
        if role is None:
            return under(resolve(given.get("path") or ROOT), ROOT)
        # Records roles may only list file names inside their readable folders.
        if name != "Glob" or not given.get("path"):
            return False
        real = resolve(given["path"])
        return under(real, OUTPUT) or under(real, os.path.join(RECORDS, "snapshot"))
    if name in ("Write", "Edit") and role in WRITES:
        real = resolve(given["file_path"])
        if not same(os.path.dirname(real), WRITES[role]) or os.path.isdir(real):
            return False  # one level only: REQUIREMENTS can never write inside reviews/
        return not (name == "Write" and os.path.basename(real).casefold() in SHARED and os.path.exists(real))
    return False


ok, role, name, target, session, done = False, "?", "?", "", "", False
try:
    event = json.load(sys.stdin)
    name, given = event["tool_name"], event.get("tool_input") or {}
    name = "Agent" if name == "Task" else name  # both names are used for the subagent tool
    session = str(event.get("session_id") or "")
    done = event.get("hook_event_name") == "PostToolUse"  # only records that an allowed call succeeded
    role = None
    if event.get("agent_id"):
        role = event.get("agent_type") or "?"
        if role not in WRITES:
            raise ValueError("unknown role")
    elif event.get("agent_type") not in (None, "", "factory-coordinator"):
        role = "?"
        raise ValueError("a role without an agent id")
    target = str(given.get("file_path") or given.get("path") or given.get("subagent_type") or "")
    ok = done or permitted(role, name, given)
except Exception:
    ok = False
try:
    with open(LOG, "a") as log:
        log.write(json.dumps({"at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "role": role or "coordinator",
                              "tool": name, "target": target[:200], "allowed": ok,
                              "session": session, "done": done}) + "\n")
except OSError:
    pass
if not ok:
    print(f"Refused: {role or 'coordinator'} may not do this with {name}.", file=sys.stderr)
    sys.exit(2)
