#!/usr/bin/python3 -I
"""Claude FRAMEWORK: one session with a read-only Coordinator that can invoke REQUIREMENTS.

Role instructions are read from the OpenCode agent files, so both runtimes share one version.
"""
import atexit
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.realpath(os.path.join(HERE, "../../.."))
SETTINGS_TEMPLATE = os.path.join(HERE, "settings.json")
J = "mcp__jira-requirements__jira_"
NOTE = """

## Running in Claude Code
Your tools have Claude names: `jira-requirements_jira_create` is `mcp__jira-requirements__jira_create`, and the subagent tool is `Agent`.
OpenCode also works on these records and on Jira. Work only on a requirement the Business Owner has assigned to this Claude session,
record that assignment in progress.md before starting, and never take over or repeat one that OpenCode holds. Change progress.md and
decisions.md with Edit, adding to them; never rewrite them."""
COORDINATOR = """You are the Software Factory Coordinator in Claude Code. Follow workflows/software-factory.md. You are read-only.
When the Business Owner's message mentions @requirements, submits a requirement or story, or answers REQUIREMENTS, call the Agent
tool with subagent_type "requirements-analyst", passing the owner's whole message word for word. Give its reply back in full and unaltered
under "From REQUIREMENTS". Never do intake, refinement or review yourself, never start the reviewer, and never approve for the owner.
OpenCode owns work already in progress; do not duplicate it."""


def body(name):
    text = open(os.path.join(ROOT, ".opencode/agents", name + ".md")).read()
    return text.split("\n---", 1)[1].lstrip("-\n")


def agents():
    jira = [J + n for n in ("status", "search", "get", "access_check", "create", "update", "comment", "link", "move")]
    return {
        "factory-coordinator": {"description": "Read-only Coordinator", "prompt": COORDINATOR,
                                # Both names, or REQUIREMENTS cannot see the reviewer either. guard.py stops the Coordinator starting it.
                                "tools": ["Read", "Grep", "Glob", "Agent(requirements-analyst,requirements-reviewer)"] +
                                         ["mcp__jira-coordinator__jira_" + n for n in ("status", "search", "get", "access_check")]},
        "requirements-analyst": {"description": "REQUIREMENTS: intake, refinement and readiness. No implementation.",
                         "prompt": body("requirements-analyst") + NOTE, "model": "sonnet",
                         "tools": ["Read", "Glob", "Write", "Edit", "Agent"] + jira},
        "requirements-reviewer": {"description": "Independent requirements reviewer, started only by REQUIREMENTS.",
                                  "prompt": body("requirements-reviewer"), "model": "sonnet",
                                  "tools": ["Read", "Glob", "Write", "Edit"]},
    }


def claude_bin():
    for candidate in (os.path.expanduser("~/.local/bin/claude"), "/usr/local/bin/claude", "/opt/homebrew/bin/claude"):
        if os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    raise SystemExit("Error: Claude CLI not found in fixed candidate paths.")


def unlink_quiet(path):
    try:
        os.unlink(path)
    except OSError:
        pass


def rendered_settings():
    if not re.fullmatch(r"/[A-Za-z0-9_./+@: -]+", ROOT) or ROOT.endswith("/"):
        raise SystemExit("Error: framework root contains characters that cannot be rendered safely into Claude settings.")
    with open(SETTINGS_TEMPLATE, encoding="utf-8") as f:
        template = f.read()
    if "__FRAMEWORK_ROOT__" not in template:
        raise SystemExit("Error: Claude settings template is missing __FRAMEWORK_ROOT__.")
    text = template.replace("__FRAMEWORK_ROOT__", ROOT)
    try:
        json.loads(text)
    except ValueError as exc:
        raise SystemExit("Error: rendered Claude settings are not valid JSON: %s" % exc) from exc
    fd, path = tempfile.mkstemp(prefix="claude-framework-settings.", suffix=".json")
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as out:
            out.write(text)
    except Exception:
        unlink_quiet(path)
        raise
    atexit.register(unlink_quiet, path)
    return path


def arguments():
    return [claude_bin(), "--restricted", "--no-chrome", "--disable-slash-commands",
            "--strict-mcp-config", "--mcp-config", os.path.join(HERE, "mcp.json"),
            "--settings", rendered_settings(),
            "--tools", "Read,Grep,Glob,Write,Edit,Agent",
            "--permission-mode", "default",
            "--agents", json.dumps(agents()), "--agent", "factory-coordinator"]


if __name__ == "__main__":
    os.chdir(ROOT)
    sys.exit(subprocess.run(arguments()).returncode)
