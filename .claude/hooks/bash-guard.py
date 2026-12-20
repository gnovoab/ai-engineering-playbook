#!/usr/bin/env python3
"""PreToolUse Bash guard for the Claude-runtime shell-capable roles (Security Reviewer Medium on PR #88).

Wired in .claude/settings.json with "onFailure": "block" (a missing, crashing or slow hook is
otherwise fail-open). It guards only the roles in POLICY, identified by the hook input's
`agent_type` (also set for a `claude --agent <role>` main thread; observed). A call with no
agent_type or an unlisted role (a plain interactive session, implementers) is NOT guarded.

Design: the command is parsed once with shlex; the raw command must equal the canonical
shlex.join(argv) form (outer whitespace aside), so the command already executes as its validated
literals even if the runtime ever ignored updatedInput (fail closed on shell syntax, non-canonical
quoting or extra whitespace). Every token is validated; an allowed command is re-emitted with
shlex.join. Allowlist only: a role may run exactly the listed `gh` and `git` forms with exactly the
listed flags. No `gh api`, `gh gist`, `gh auth` (except `status`), `gh pr merge`, `git push`,
git/gh configuration, interpreters, environment prefixes, `cd`, pipes or redirections. git runs
with fsmonitor, hooks, pager, textconv and external diff disabled (the `-c` settings and
`--no-textconv`/`--no-ext-diff` rewrites depend on the runtime applying updatedInput; if it does
not, raw canonical commands stay shell-inert but those flags/toggles do not apply); git path and
rev-path tokens cannot be absolute, parent-traversing or tilde paths, and basenames matching
denied secret patterns (dotenv variants, `*.pem`, `*.key`, `credentials.json`, key files) are
refused for `show`/`log`/`diff`/`ls-tree`/`cat-file`; `git branch` accepts only read-only listing
flags; `git cat-file` allows only `-t`/`-s` object metadata probes. `--body-file` must be an
existing regular non-symlink file inside the allowed temporary root.

Limits (stated, not hidden): this is command-level containment inside one macOS user. It does not
isolate the credential from other tools of the same user, does not cover roles that are not listed,
and a role with a file-write tool could still write files the guard never sees. `project-coordinator`
can still reach merge and the credential by delegating to unguarded roles (tracked in the
gnovoab/ai-task-board#227 follow-up); the git hardening rewrite and nested-session boundary are
not complete containment. Secret-path basenames are filtered statically, not resolved: arbitrary
blob-hash or history content discovery (`git show <blob-hash>`, history diffs/logs by object) is
not fully filterable and remains a residual limit; `--body-file` has a same-user check-to-open
TOCTOU between the hook lstat and the later open.
"""
import json, os, re, shlex, stat, sys

OWNER = "gnovoab"
BOARD = OWNER + "/ai-task-board"
CONTROL = re.compile(r"[\x00-\x1f\x7f]")
STRUCT = re.compile(r"[A-Za-z0-9_./:@=,+~^-]+")      # used with fullmatch
NUM = re.compile(r"[0-9]{1,9}")
IDTOK = re.compile(r"[A-Za-z0-9_=-]{1,200}")
REPO_ANY = re.compile(OWNER + r"/[A-Za-z0-9._-]{1,100}")
ISSUE_URL = re.compile(r"https://github\.com/" + BOARD + r"/issues/[0-9]{1,9}")
TMP_PATH = re.compile(r"/(?:private/)?tmp/claude-[A-Za-z0-9._/-]{1,300}")
MAX_FREE = 6000
MAX_COMMAND = 12000

GIT_SUB = {"show", "log", "diff", "ls-tree", "cat-file", "rev-parse", "rev-list", "merge-base", "status", "branch", "worktree", "remote"}
GIT_FLAGS = {"--stat", "--name-only", "--name-status", "--oneline", "-p", "--patch", "--numstat", "--no-color", "--no-ext-diff",
             "--no-textconv", "-s", "-t", "-r", "--long", "--abbrev-commit", "-n", "--", "--short", "-b", "--porcelain",
             "--show-current", "--list", "-a", "-vv", "--branch", "--verify", "--is-inside-work-tree", "--show-toplevel", "-v", "--"}
# git branch accepts read-only listing/current-branch flags only; no positional names and no -t.
# Keep this a subset of GIT_FLAGS (the flag allowlist loop runs first).
GIT_BRANCH_RO_FLAGS = {"--show-current", "--list", "-a", "-r", "-v", "-vv", "-b", "--short", "--no-color"}
# Basenames matching the canonical denyRead/Read secret patterns plus common key/credential files.
SECRET_BASENAME = re.compile(r"(?:\.env(?:\..+)?|.+\.(?:pem|key|p12|pfx|jks)|credentials\.json|id_rsa|id_ed25519|\.netrc|\.git-credentials|\.npmrc|\.pypirc)")

# kind: bool | tok | num | free | repo | board_repo | owner | path | issue_url
READ_GH = {
    ("pr", "view"): {"--json": "tok", "--comments": "bool", "-R": "repo", "--repo": "repo"},
    ("pr", "diff"): {"--name-only": "bool", "--patch": "bool", "-R": "repo", "--repo": "repo"},
    ("pr", "checks"): {"--json": "tok", "-R": "repo", "--repo": "repo"},
    ("pr", "list"): {"--json": "tok", "--state": "tok", "--limit": "num", "--head": "tok", "--base": "tok", "--author": "tok", "--search": "free", "-R": "repo", "--repo": "repo"},
    ("issue", "view"): {"--json": "tok", "--comments": "bool", "-R": "repo", "--repo": "repo"},
    ("issue", "list"): {"--json": "tok", "--state": "tok", "--limit": "num", "--label": "free", "--assignee": "tok", "--search": "free", "-R": "repo", "--repo": "repo"},
    ("run", "list"): {"--json": "tok", "--branch": "tok", "--limit": "num", "-R": "repo", "--repo": "repo"},
    ("run", "view"): {"--json": "tok", "--log-failed": "bool", "-R": "repo", "--repo": "repo"},
    ("repo", "view"): {"--json": "tok", "-R": "repo", "--repo": "repo"},
}
PR_COMMENT = {("pr", "comment"): {"--body": "free", "--body-file": "path", "-R": "repo", "--repo": "repo"}}
BOARD_WRITE = {
    ("issue", "create"): {"--title": "free", "--body": "free", "--body-file": "path", "--label": "free", "--assignee": "tok", "-R": "board_repo", "--repo": "board_repo"},
    ("issue", "edit"): {"--title": "free", "--body": "free", "--body-file": "path", "--add-label": "free", "--remove-label": "free",
                        "--add-assignee": "tok", "--remove-assignee": "tok", "-R": "board_repo", "--repo": "board_repo"},
    ("issue", "comment"): {"--body": "free", "--body-file": "path", "-R": "board_repo", "--repo": "board_repo"},
    ("issue", "close"): {"--reason": "free", "--comment": "free", "-R": "board_repo", "--repo": "board_repo"},
    ("issue", "reopen"): {"--comment": "free", "-R": "board_repo", "--repo": "board_repo"},
    ("project", "list"): {"--owner": "owner", "--format": "tok", "--limit": "num"},
    ("project", "view"): {"--owner": "owner", "--format": "tok"},
    ("project", "field-list"): {"--owner": "owner", "--format": "tok", "--limit": "num"},
    ("project", "item-list"): {"--owner": "owner", "--format": "tok", "--limit": "num"},
    ("project", "item-add"): {"--owner": "owner", "--url": "issue_url"},
    ("project", "item-edit"): {"--id": "id", "--project-id": "id", "--field-id": "id", "--text": "free", "--number": "num",
                               "--date": "tok", "--single-select-option-id": "id", "--iteration-id": "id", "--clear": "bool"},
}
def _board(spec):
    return {f: ("board_repo" if k == "repo" else k) for f, k in spec.items()}


BOARD_READ_ONLY_REPO = {k: _board(v) for k, v in READ_GH.items() if k[0] == "issue"}
CLAUDE_EXACT = [["claude", "--version"], ["gh", "--version"], ["gh", "auth", "status"],
                ["git", "worktree", "list"], ["git", "remote", "-v"]]

POLICY = {
    "project-coordinator": {"gh": {**READ_GH, **PR_COMMENT}, "git": True, "exact": []},
    "task-coordinator": {"gh": {**BOARD_READ_ONLY_REPO, **BOARD_WRITE}, "git": False, "exact": [], "board_only": True},
    "platform-operator": {"gh": {**READ_GH}, "git": True, "exact": CLAUDE_EXACT},
}


def _tmp_path_ok(v):
    """Fail closed unless v is an existing regular non-symlink file under the allowed temp roots.

    Uses lstat for every component and rejects OSError (missing path or unreadable metadata). A
    same-user check-to-open TOCTOU remains between this lstat and the command's own open.
    """
    if TMP_PATH.fullmatch(v) is None or ".." in v.split("/") or "//" in v:
        return False
    if v.startswith("/private/tmp/"):
        prefix, start = "/private/tmp", 3
    elif v.startswith("/tmp/"):
        prefix, start = "/tmp", 2
    else:
        return False
    cur, mode = prefix, None
    for comp in v.split("/")[start:]:
        if not comp or comp in (".", ".."):
            return False
        cur = cur + "/" + comp
        try:
            mode = os.lstat(cur).st_mode
        except OSError:
            return False
        if stat.S_ISLNK(mode):
            return False
    if mode is None or not stat.S_ISREG(mode):
        return False
    try:
        real = os.path.realpath(v)
    except OSError:
        return False
    if TMP_PATH.fullmatch(real) is None or ".." in real.split("/"):
        return False
    return real.startswith("/private/tmp/claude-") or real.startswith("/tmp/claude-")


def _value_ok(kind, v):
    if kind == "tok": return STRUCT.fullmatch(v) is not None
    if kind == "num": return NUM.fullmatch(v) is not None
    if kind == "id": return IDTOK.fullmatch(v) is not None
    if kind == "free": return 0 < len(v) <= MAX_FREE and not CONTROL.search(v)
    if kind == "repo": return REPO_ANY.fullmatch(v) is not None
    if kind == "board_repo": return v == BOARD
    if kind == "owner": return v == OWNER
    if kind == "issue_url": return ISSUE_URL.fullmatch(v) is not None
    if kind == "path": return _tmp_path_ok(v)
    return False


def _git_value_ok(a):
    """Reject absolute, tilde and parent-traversing path tokens (outside-repo reads)."""
    if a.startswith("-"):
        return True
    if a.startswith(("/", "~")) or "~" in a:
        return False
    return not any(seg == ".." for seg in a.split("/"))


def _git_secret_path(a):
    """True if a path/rev-path token (e.g. HEAD:dir/.env, :0:.env) names a denied secret basename."""
    if a.startswith("-"):
        return False
    for part in a.split(":"):
        base = part.rsplit("/", 1)[-1].lower()
        if base and SECRET_BASENAME.fullmatch(base) is not None:
            return True
    return False


def _parse_gh(argv, table, board_only):
    key = tuple(argv[1:3])
    spec = table.get(key)
    if spec is None:
        return ("deny", "gh subcommand not allowlisted")
    positionals, i, repo_seen, owner_seen = 0, 3, False, False
    while i < len(argv):
        a = argv[i]
        if a.startswith("-"):
            flag, eq, val = a.partition("=")
            kind = spec.get(flag)
            if kind is None:
                return ("deny", "gh flag not allowlisted: " + flag)
            if kind == "bool":
                if eq: return ("deny", "gh boolean flag takes no value: " + flag)
            else:
                if not eq:
                    i += 1
                    if i >= len(argv): return ("deny", "gh flag missing value: " + flag)
                    val = argv[i]
                if not _value_ok(kind, val): return ("deny", "gh flag value not allowed: " + flag)
                repo_seen |= kind in ("repo", "board_repo")
                owner_seen |= kind == "owner"
        else:
            if positionals >= 1 or not NUM.fullmatch(a):
                return ("deny", "gh positional not allowed")
            positionals += 1
        i += 1
    writes_repo = any(k in ("repo", "board_repo") for k in spec.values())
    if board_only and writes_repo and not repo_seen:
        return ("deny", "gh command requires -R " + BOARD)
    if key == ("pr", "comment") and not repo_seen:
        return ("deny", "gh pr comment requires -R " + OWNER + "/<repo>")
    if key[0] == "project" and key[1] != "item-edit" and not owner_seen:
        return ("deny", "gh project requires --owner " + OWNER)
    return ("allow", shlex.join(argv))


def _parse_git(argv):
    if len(argv) < 2 or argv[1] not in GIT_SUB:
        return ("deny", "git subcommand not allowlisted")
    sub = argv[1]
    for a in argv[2:]:
        if not STRUCT.fullmatch(a):
            return ("deny", "git token outside safe charset")
        if not _git_value_ok(a):
            return ("deny", "git path token not allowed: " + a)
        if _git_secret_path(a):
            return ("deny", "git path names a denied secret path: " + a)
        if a.startswith("-"):
            if not (a in GIT_FLAGS or re.fullmatch(r"-U[0-9]+", a) or re.fullmatch(r"-n[0-9]+", a) or re.fullmatch(r"--abbrev=[0-9]+", a)):
                return ("deny", "git flag not allowlisted: " + a)
    if sub == "cat-file" and not (len(argv) >= 3 and argv[2] in ("-t", "-s")):
        return ("deny", "git cat-file: only -t/-s object metadata probes are allowlisted")
    if sub == "branch":
        args = argv[2:]
        if not any(a in ("--show-current", "--list", "-a", "-r", "-vv") for a in args) or any(a not in GIT_BRANCH_RO_FLAGS for a in args):
            return ("deny", "git branch is read-only forms only: listing flags, no branch names or -t")
    if sub == "worktree" and argv[2:] != ["list"]:
        return ("deny", "git worktree: list only")
    if sub == "remote" and argv[2:] != ["-v"]:
        return ("deny", "git remote: -v only")
    extra = ["--no-textconv", "--no-ext-diff"] if sub in {"diff", "show", "log"} else []
    safe = ["git", "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "core.pager=cat", sub] + extra + argv[2:]
    return ("allow", shlex.join(safe))


def decide(data):
    """None (not guarded) or ('deny', reason) or ('allow', rewritten_command)."""
    role = data.get("agent_type")
    if data.get("tool_name") != "Bash" or role not in POLICY:
        return None
    ti = data.get("tool_input")
    command = ti.get("command") if isinstance(ti, dict) else None
    if not isinstance(command, str) or not command.strip():
        return ("deny", "missing command")
    if len(command) > MAX_COMMAND or CONTROL.search(command):
        return ("deny", "command too long or contains control characters")
    try:
        argv = shlex.split(command, posix=True)
    except ValueError:
        return ("deny", "unparseable command")
    if not argv:
        return ("deny", "empty command")
    # Fail closed without relying on the runtime applying updatedInput: the raw command itself
    # must already be exactly the shell-inert canonical argv produced by shlex.join.
    if command.strip(" ") != shlex.join(argv):
        return ("deny", "raw command must equal canonical shell-inert argv (shell syntax, non-canonical quoting or extra whitespace refused)")
    pol = POLICY[role]
    if argv in pol["exact"]:
        return ("allow", shlex.join(argv))
    if argv[0] == "gh":
        if len(argv) < 3:
            return ("deny", "gh form not allowlisted")
        return _parse_gh(argv, pol["gh"], bool(pol.get("board_only")))
    if argv[0] == "git" and pol["git"]:
        return _parse_git(argv)
    return ("deny", "program not allowlisted for this role: " + argv[0][:40])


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
    else:
        out["updatedInput"] = {"command": verdict[1]}
    print(json.dumps({"hookSpecificOutput": out}))


if __name__ == "__main__":
    main()
