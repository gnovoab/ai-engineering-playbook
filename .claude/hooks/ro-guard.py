#!/usr/bin/env python3
"""STAGED, NOT WIRED: PreToolUse guard for read-only reviewer Bash (Security Reviewer gate).

Nothing registers this hook and reviewer shims have no Bash tool, so it is inert today.
Enable only after formal Security Reviewer approval of L1-L3 (adapters/claude/README.md).
Register it in a settings file (never agent frontmatter: not enforced when the folder is
untrusted) with "onFailure": "block"; the default for a missing, crashing or slow hook
is fail-open. Allowlist of exact read-only argv forms; every other command is denied.
git runs with repo-configured fsmonitor, hooks, pager, textconv and external diff disabled.
"""
import json, re, shlex, sys

GUARDED = {"code-reviewer", "security-reviewer", "principal-developer",
           "enterprise-reviewer", "human-assurance-reviewer"}
TOKEN = re.compile(r"(?!~)[A-Za-z0-9_./:@=,+~^-]+")  # used with fullmatch: `$` would accept a trailing newline
CONTROL = re.compile(r"[\x00-\x1f\x7f]")
GIT_SUB = {"show", "log", "diff", "ls-tree", "cat-file", "rev-parse", "rev-list", "merge-base"}
GIT_FLAGS = {"--stat", "--name-only", "--name-status", "--oneline", "-p", "--patch", "--numstat",
             "--no-color", "--no-ext-diff", "--no-textconv", "-s", "-t", "-r", "--long",
             "--abbrev-commit", "-n", "--"}
GH_SUB = {("pr", "view"), ("pr", "diff"), ("pr", "checks")}
GH_FLAGS = {"--name-only", "--json", "--comments", "--repo", "-R", "--patch"}


def decide(data):
    """Return None (not guarded: no agent_type, as in a main-thread session, or an unlisted agent), ('deny', reason) or ('allow', rewritten_command_or_None)."""
    if data.get("tool_name") != "Bash" or data.get("agent_type") not in GUARDED:
        return None
    tool_input = data.get("tool_input")
    command = tool_input.get("command") if isinstance(tool_input, dict) else None
    if not isinstance(command, str):
        return ("deny", "missing command")
    if CONTROL.search(command):
        return ("deny", "control character in command")
    try:
        argv = shlex.split(command, posix=True)
    except ValueError:
        return ("deny", "unparseable command")
    if not argv:
        return ("deny", "empty command")
    if any(not TOKEN.fullmatch(a) for a in argv):
        return ("deny", "token outside safe charset")
    if argv[0] == "git":
        if len(argv) < 2 or argv[1] not in GIT_SUB:
            return ("deny", "git subcommand not allowlisted")
        for a in argv[2:]:
            if a.startswith("-") and not (a in GIT_FLAGS or re.fullmatch(r"-U[0-9]+", a)):
                return ("deny", "git flag not allowlisted: " + a)
        extra = ["--no-textconv", "--no-ext-diff"] if argv[1] in {"diff", "show", "log"} else []
        safe = ["git", "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null",
                "-c", "core.pager=cat", argv[1]] + extra + argv[2:]
        return ("allow", shlex.join(safe))
    if argv[0] == "gh":
        if len(argv) < 3 or (argv[1], argv[2]) not in GH_SUB:
            return ("deny", "gh subcommand not allowlisted")
        for a in argv[3:]:
            if a.startswith("-") and a not in GH_FLAGS:
                return ("deny", "gh flag not allowlisted: " + a)
        return ("allow", None)
    return ("deny", "program not allowlisted: " + argv[0])


def main():
    try:
        verdict = decide(json.load(sys.stdin))
    except Exception as exc:  # fail closed on anything unexpected
        verdict = ("deny", "guard error (fail closed): %s" % exc)
    if verdict is None:
        return
    out = {"hookEventName": "PreToolUse", "permissionDecision": verdict[0]}
    if verdict[0] == "deny":
        out["permissionDecisionReason"] = verdict[1]
    elif verdict[1]:
        out["updatedInput"] = {"command": verdict[1]}
    print(json.dumps({"hookSpecificOutput": out}))


if __name__ == "__main__":
    main()
