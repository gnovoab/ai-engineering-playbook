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
TOCTOU between the hook lstat and the later open. The UAT dispatch helper is disabled for every
role (ai-task-board#276): the dispatch gate scans command text, path-token realpaths and small
existing executed shell-script contents, but static scanning cannot catch arbitrary obfuscation
(fully split variables or encoded/dynamically computed paths), and non-executed arguments (for
example git/cat/grep file operands) are not content-scanned; it is defence in depth, not a
sandbox boundary. Same-user replacement of the helper after the hook checks it and before the
executed command runs is also outside the hook.

Log-only would-be-deny mode (PR A, proposal section B, 2026-12-21): main() also evaluates each
Bash call against the proposed B1 settings deny patterns and the proposed B2 role
default-deny/allowlists and appends one local JSONL record (`event: would_deny`, agent_type,
rule, redacted command summary) to <framework root>/.claude/logs/bash-guard-would-deny.log
(git-ignored; override the path with CLAUDE_BASH_GUARD_DENY_LOG for tests). It is purely
observational: decide() and the hook's allow/deny/passthrough answers and exit status are
unchanged, logging failures are swallowed, and there is no network, daemon, poller or
telemetry. A call with no agent_type stays passthrough for B2 role policy (whether a main-thread
`claude --agent <role>` carries agent_type for the newly proposed roles is unprobed/Unavailable);
only the global B1 pattern simulation can match it. The summary never logs raw secrets:
sensitive flag values, secret-looking tokens and KEY=value assignments are redacted.
"""
import glob, hashlib, json, os, pwd, re, shlex, stat, sys, time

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
# Exact-form allow for marking a PR ready for review (visibility only; not approval, not merge).
# Literal 6-token form, fixed flag spelling, one repo; `--undo` and every other flag fall outside it.
READY_REPOS_PLAYBOOK = (OWNER + "/ai-engineering-playbook",)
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

# ai-task-board#276 (owner directive 2026-12-25): the privileged dispatch helper (which would run
# outside the sandbox through an excludedCommands entry) is disabled for every role. Because that
# entry sits outside the sandbox, the gate runs in decide() BEFORE the role-not-in-POLICY early
# return, for every role and for sessions with no agent_type. DISPATCH_CALLERS is intentionally
# empty, so no role (and no unlabelled session) may mention or reach the helper or its directory.
# .claude/settings.json also denies the directory to Read/Edit and in the sandbox denyRead/denyWrite.
# Tests patch DISPATCH_CALLERS with a fake caller against temporary files only, to keep the
# canonical input/pin path covered; re-enabling the capability needs a separate reviewed decision.
DISPATCH_CALLERS = frozenset()
try:
    _HOME = pwd.getpwuid(os.getuid()).pw_dir or os.path.expanduser("~")
except (KeyError, OSError):
    _HOME = os.path.expanduser("~")
DISPATCH_DIR = _HOME + "/.config/casino-dispatch"
DISPATCH_HELPER = DISPATCH_DIR + "/bin/uat-dispatch.sh"
DISPATCH_PIN = DISPATCH_DIR + "/helper.sha256"
DISPATCH_MARKERS = ("uat-dispatch.sh", "casino-dispatch")
# Tightened stems catch glob/character-class spellings of the same names (casino-dispat?, uat-disp*)
# without matching unrelated identifiers such as uat-display or casino-display.
DISPATCH_STEM_RE = re.compile(r"(?:uat|casino)[-_]dispa(?:tch)?|(?:uat|casino)[-_]disp(?![a-z])")
DISPATCH_STEM_BYTES_RE = re.compile(DISPATCH_STEM_RE.pattern.encode("ascii"))
# Shell expansion/indirection triggers only when BOTH casino and dispa fragments are present,
# catching variable-expanded and split-variable helper constructions without matching unrelated
# CASINO work or single-word mentions. Shell special parameters ($?, $#, $$, ...) and POSIX
# single-quoted spans are inert and ignored.
DISPATCH_INDIRECTION_MARKERS = ("casino", "dispa")
DISPATCH_INDIRECTION = re.compile(r"[$`]")
DISPATCH_SPECIAL_PARAMS = re.compile(r"\$(?:[?#!$@*-]|[0-9](?![0-9])|\{[?#!$@*-]|[0-9]\})")
DISPATCH_PATH_MAGIC = re.compile(r"[*?\[\]{}]")
# Content scanning is limited to executed shell scripts (wrapper scripts): the command word when
# it is a shell script, or a script operand of a shell interpreter/builtin. Non-executing arguments
# (git add, cat, grep, ...) and non-shell interpreter scripts are never read.
DISPATCH_SCRIPT_LIMIT = 65536
DISPATCH_SHELLS = frozenset({"sh", "bash", "zsh", "dash", "ksh", "mksh", "ash", "fish", "csh", "tcsh"})
DISPATCH_SHELL_BUILTINS = frozenset({"source", "."})
DISPATCH_COMMAND_PREFIXES = frozenset({"env", "command", "exec", "nohup", "time", "timeout", "xargs"})
DISPATCH_PREFIX_OPTION_ARGS = {
    "env": frozenset({"-u", "-C", "-S", "-P", "--unset", "--chdir", "--split-string"}),
    "exec": frozenset({"-a"}),
    "timeout": frozenset({"-s", "-k", "--signal", "--kill-after"}),
    "xargs": frozenset({"-a", "-d", "-E", "-I", "-L", "-n", "-P", "-s", "-R",
                        "--arg-file", "--delimiter", "--eof", "--replace", "--max-lines",
                        "--max-args", "--max-procs", "--max-chars"}),
}
DISPATCH_FIND_EXEC = frozenset({"-exec", "-execdir", "-ok", "-okdir"})
DISPATCH_NON_SHELL_INTERPRETERS = frozenset({
    "python", "python2", "python3", "pypy", "pypy3", "node", "nodejs", "deno", "bun",
    "perl", "ruby", "php", "lua", "tclsh", "osascript", "awk", "gawk", "mawk",
})
# Mirrors the helper's own allow-list exactly (same names, same value patterns, per workflow). force_rotate and every other workflow are denied.
DISPATCH_DIGEST = re.compile(r"sha256:[0-9a-f]{64}")
DISPATCH_INPUTS = {
    "base_url": re.compile(r"https://casino-uat-frontend(?:-[a-z0-9]{1,8})?\.onrender\.com"),
    "dry_run": re.compile(r"true|false"),
    "run_ip_probe": re.compile(r"true|false"),
    "backend_digest": DISPATCH_DIGEST,
    "frontend_digest": DISPATCH_DIGEST,
    "digest_provenance": re.compile(r"[A-Za-z0-9 ._:,;/#()+=@%-]{1,200}"),
}
DISPATCH_WORKFLOWS = {  # workflow -> (allowed input names, required input names)
    "uat-smoke.yml": (("base_url", "dry_run", "run_ip_probe"), ("base_url", "dry_run")),
    "uat-journeys.yml": (("base_url", "dry_run", "backend_digest", "frontend_digest", "digest_provenance"),
                         ("base_url", "dry_run", "backend_digest", "frontend_digest", "digest_provenance")),
}


def _read_owner_file(path, forbidden_bits, limit=1024 * 1024):
    """Read a regular non-symlink file owned by the current user with none of forbidden_bits set.

    Opens once with O_NOFOLLOW and checks the fstat of that same descriptor before reading, so there
    is no check-to-read TOCTOU inside the hook; a same-user replacement after the hook and before
    the executed command runs is outside the hook's control.
    """
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0)
    fd = os.open(path, flags)
    try:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode) or st.st_uid != os.getuid() or (st.st_mode & forbidden_bits):
            raise OSError("owner/type/mode check failed")
        chunks, remaining = [], limit + 1
        while remaining > 0:
            chunk = os.read(fd, min(65536, remaining))
            if not chunk:
                break
            chunks.append(chunk)
            remaining -= len(chunk)
        data = b"".join(chunks)
        if len(data) > limit:
            raise OSError("file too large")
        return data
    finally:
        os.close(fd)


def _dispatch_decision(argv):
    if len(argv) < 5 or argv[1] not in DISPATCH_WORKFLOWS or argv[2] != "main":
        return ("deny", "dispatch helper: only 'uat-smoke.yml|uat-journeys.yml main name=value ...' is allowed")
    allowed, required = DISPATCH_WORKFLOWS[argv[1]]
    seen = {}
    for a in argv[3:]:
        name, eq, val = a.partition("=")
        rx = DISPATCH_INPUTS.get(name)
        if not eq or rx is None or name not in allowed or name in seen or rx.fullmatch(val) is None:
            return ("deny", "dispatch helper: input not allowed or invalid: " + name[:20])
        seen[name] = val
    if any(r not in seen for r in required):
        return ("deny", "dispatch helper: required inputs missing for " + argv[1])
    try:
        helper_data = _read_owner_file(DISPATCH_HELPER, 0o222)
        pin = _read_owner_file(DISPATCH_PIN, 0o222).decode("ascii").strip()
    except (OSError, UnicodeDecodeError):
        return ("deny", "dispatch helper or pin file has the wrong type, owner or mode, or is unreadable (fail closed)")
    digest = hashlib.sha256(helper_data).hexdigest()
    if re.fullmatch(r"[0-9a-f]{64}", pin) is None or digest != pin:
        return ("deny", "dispatch helper sha256 does not match the pin (fail closed)")
    return ("allow", shlex.join(argv))


def _dispatch_script_mentions(path):
    """True if a small existing regular file's contents mention a dispatch helper marker stem."""
    try:
        st = os.stat(path)
        if not stat.S_ISREG(st.st_mode) or st.st_size == 0 or st.st_size > DISPATCH_SCRIPT_LIMIT:
            return False
        with open(path, "rb") as fh:
            data = fh.read(DISPATCH_SCRIPT_LIMIT + 1)
    except OSError:
        return False
    if len(data) > DISPATCH_SCRIPT_LIMIT:
        return False
    low = data.lower()
    return DISPATCH_STEM_BYTES_RE.search(low) is not None


def _dispatch_expand_path(token):
    """Expand $HOME/${HOME} and tilde against the canonical home before path resolution."""
    expanded = re.sub(r"\$\{HOME\}|\$HOME(?![A-Za-z0-9_])", lambda _m: _HOME, token)
    if expanded == "~":
        return _HOME
    if expanded.startswith("~/"):
        return _HOME + expanded[1:]
    return os.path.expanduser(expanded)


def _dispatch_under_config(expanded):
    config = os.path.join(_HOME, ".config")
    for base in (config, os.path.realpath(config)):
        if expanded == base or expanded.startswith(base + os.sep):
            return True
    return False


def _dispatch_resolve(token, limit=64, cwd=None):
    """Resolve an expanded path token to candidate paths, treating >limit matches under ~/.config as a match."""
    expanded = _dispatch_expand_path(token)
    if not expanded:
        return None, []
    if cwd and not os.path.isabs(expanded):
        expanded = os.path.normpath(os.path.join(cwd, expanded))
    if not glob.has_magic(expanded):
        return expanded, [expanded]
    matches = glob.glob(expanded)
    if len(matches) > limit:
        if _dispatch_under_config(expanded):
            return expanded, None
        matches = matches[:limit]
    return expanded, matches


def _dispatch_script_token_mentions(token, cwd=None):
    """True if a token naming an executed shell script resolves (tilde/glob) to a small file with a helper marker."""
    if not token or token.startswith("-"):
        return False
    try:
        _expanded, candidates = _dispatch_resolve(token, cwd=cwd)
        if candidates is None:
            return True
        return any(_dispatch_script_mentions(cand) for cand in candidates)
    except (OSError, ValueError):
        return False


def _dispatch_token_touches(token, helper_real=None, dir_real=None, cwd=None):
    """Resolve a path-like argv token (including symlinks and globs) against the helper and its directory."""
    if not token or token.startswith("-"):
        return False
    try:
        if helper_real is None:
            helper_real = os.path.realpath(DISPATCH_HELPER)
        if dir_real is None:
            dir_real = os.path.realpath(DISPATCH_DIR)
        _expanded, candidates = _dispatch_resolve(token, cwd=cwd)
        if candidates is None:
            return True
        for cand in candidates:
            real = os.path.realpath(cand)
            if real == helper_real or real == dir_real or real.startswith(dir_real + os.sep):
                return True
    except (OSError, ValueError):
        return False
    return False


def _dispatch_shell_script(path, cwd=None):
    """True unless path has a shebang naming a known non-shell interpreter (conservative for unreadable/no shebang)."""
    try:
        full = path
        if cwd and not os.path.isabs(full):
            full = os.path.join(cwd, full)
        with open(full, "rb") as fh:
            first = fh.readline(256)
    except OSError:
        return False
    if not first.startswith(b"#!"):
        return True
    words = first[2:].decode("ascii", "ignore").split()
    if not words:
        return True
    interp = os.path.basename(words[0])
    if interp == "env":
        operands = [w for w in words[1:] if not w.startswith("-")]
        interp = os.path.basename(operands[0]) if operands else ""
    return interp not in DISPATCH_NON_SHELL_INTERPRETERS


def _dispatch_effective_argv(argv):
    """Skip leading environment assignments and command prefixes to the executed command."""
    argv = list(argv)
    i = 0
    for _ in range(8):
        while i < len(argv):
            tok = argv[i]
            if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", tok, re.S):
                i += 1
                continue
            prog = os.path.basename(tok)
            if prog not in DISPATCH_COMMAND_PREFIXES:
                return argv[i:]
            i += 1
            opts = DISPATCH_PREFIX_OPTION_ARGS.get(prog, frozenset())
            split_next = False
            timeout_duration = prog == "timeout"
            while i < len(argv):
                arg = argv[i]
                if arg == "--":
                    i += 1
                    break
                if (arg.startswith("-") and len(arg) > 1
                        and not (prog == "env"
                                 and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", arg, re.S))):
                    i += 1
                    opt_name, attached = arg, None
                    if "=" in arg:
                        opt_name, attached = arg.split("=", 1)
                    else:
                        for opt in opts:
                            if len(opt) == 2 and arg.startswith(opt) and len(arg) > 2:
                                opt_name, attached = opt, arg[2:]
                                break
                    if opt_name in opts:
                        if attached is None and i < len(argv):
                            attached = argv[i]
                            i += 1
                        if prog == "env" and opt_name in ("-S", "--split-string") and attached:
                            try:
                                split_argv = shlex.split(attached, posix=True)
                            except ValueError:
                                split_argv = attached.split()
                            argv = split_argv + argv[i:]
                            i = 0
                            split_next = True
                            break
                    continue
                if prog == "env" and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", arg, re.S):
                    i += 1
                    continue
                if timeout_duration:
                    i += 1
                    timeout_duration = False
                    continue
                break
            if split_next:
                continue
        else:
            return argv[i:]
    return argv[i:]


def _dispatch_shell_script_operands(argv):
    """Script operand of a shell interpreter invocation (none for inline -c or stdin)."""
    i = 1
    while i < len(argv):
        a = argv[i]
        if a == "--":
            i += 1
            break
        if a in ("-c", "--command") or (len(a) > 1 and a[0] in "-+" and not a.startswith("--") and "c" in a[1:]):
            return ()
        if a in ("-s", "--stdin"):
            return ()
        if a in ("-o", "-O", "+o", "+O"):
            i += 2
            continue
        if a.startswith(("-", "+")):
            i += 1
            continue
        break
    return (argv[i],) if i < len(argv) else ()


def _dispatch_executed_scripts(argv, cwd=None):
    """Tokens naming shell scripts the command would execute (direct script or shell-interpreter operand)."""
    eff = _dispatch_effective_argv(argv)
    if not eff:
        return ()
    prog = os.path.basename(eff[0])
    if prog in DISPATCH_SHELLS:
        return _dispatch_shell_script_operands(eff)
    if prog in DISPATCH_SHELL_BUILTINS:
        return (eff[1],) if len(eff) > 1 and not eff[1].startswith("-") else ()
    return (eff[0],) if _dispatch_shell_script(eff[0], cwd) else ()


def _dispatch_shell_inline_command(argv):
    """Inline command string of a shell interpreter -c/--command invocation, if any."""
    i = 1
    while i < len(argv):
        a = argv[i]
        if a == "--":
            return argv[i + 1] if i + 1 < len(argv) else None
        if a in ("-c", "--command"):
            return argv[i + 1] if i + 1 < len(argv) else None
        if len(a) > 1 and a[0] in "-+" and not a.startswith("--") and "c" in a[1:]:
            return argv[i + 1] if i + 1 < len(argv) else None
        if a in ("-s", "--stdin"):
            return None
        if a in ("-o", "-O", "+o", "+O"):
            i += 2
            continue
        if a.startswith(("-", "+")):
            i += 1
            continue
        break
    return None


def _dispatch_strip_single_quotes(command):
    """Remove POSIX single-quoted spans (single quotes inside double quotes stay literal)."""
    out = []
    i, n, in_double = 0, len(command), False
    while i < n:
        c = command[i]
        if c == "\\" and i + 1 < n:
            out.append(command[i:i + 2])
            i += 2
            continue
        if c == '"':
            in_double = not in_double
            out.append(c)
            i += 1
            continue
        if c == "'" and not in_double:
            end = command.find("'", i + 1)
            if end != -1:
                i = end + 1
                continue
        out.append(c)
        i += 1
    return "".join(out)


def _dispatch_argv_segments(command):
    """Split a command line on shell control operators into simple-command argv lists (quotes respected)."""
    lex = shlex.shlex(command, posix=True, punctuation_chars=True)
    lex.whitespace_split = True
    tokens = list(lex)
    segments, current = [], []
    for tok in tokens:
        if tok and all(c in "();<>|&\n\r" for c in tok):
            if current:
                segments.append(current)
                current = []
        else:
            current.append(tok)
    if current:
        segments.append(current)
    return segments


def _dispatch_find_exec_argvs(argv):
    """Argv lists following find -exec/-execdir/-ok/-okdir actions within a simple command."""
    found, i = [], 0
    while i < len(argv):
        if argv[i] in DISPATCH_FIND_EXEC:
            i += 1
            sub = []
            while i < len(argv) and argv[i] not in (";", "+"):
                sub.append(argv[i])
                i += 1
            if sub:
                found.append(sub)
        else:
            i += 1
    return found


def _dispatch_glob_token_touches(token):
    """True for a path-like glob token spelling the helper/dir partially (both fragments, or .config + casino)."""
    if not token or "://" in token or not DISPATCH_PATH_MAGIC.search(token):
        return False
    if not ("/" in token or token.startswith(("~", "."))):
        return False
    low = token.lower()
    if all(frag in low for frag in DISPATCH_INDIRECTION_MARKERS):
        return True
    return ".config/" in low and "casino" in low


def _dispatch_touches_helper(command, depth=0):
    """True if the command text, a resolved argv path or an executed shell script could reach the helper/directory."""
    low = command.lower()
    flat = re.sub(r"[\s'\"\\]", "", low)
    if DISPATCH_STEM_RE.search(low) or DISPATCH_STEM_RE.search(flat):
        return True
    unquoted = DISPATCH_SPECIAL_PARAMS.sub("", _dispatch_strip_single_quotes(command))
    if (DISPATCH_INDIRECTION.search(unquoted)
            and all(any(m in s for s in (low, flat)) for m in DISPATCH_INDIRECTION_MARKERS)):
        return True
    try:
        segments = _dispatch_argv_segments(command)
    except ValueError:
        segments = [command.split()]
    helper_real = os.path.realpath(DISPATCH_HELPER)
    dir_real = os.path.realpath(DISPATCH_DIR)
    cwd = os.getcwd()
    for argv in segments:
        for tok in argv:
            if _dispatch_token_touches(tok, helper_real, dir_real, cwd):
                return True
            if _dispatch_glob_token_touches(tok):
                return True
        executed = [_dispatch_executed_scripts(argv, cwd)]
        executed.extend(_dispatch_executed_scripts(sub, cwd) for sub in _dispatch_find_exec_argvs(argv))
        for script_tokens in executed:
            for tok in script_tokens:
                if _dispatch_script_token_mentions(tok, cwd):
                    return True
        if depth < 4:
            inline = _dispatch_shell_inline_command(_dispatch_effective_argv(argv))
            if inline and _dispatch_touches_helper(inline, depth + 1):
                return True
        if argv and os.path.basename(argv[0]) in ("cd", "pushd") and len(argv) >= 2:
            target = argv[1]
            if not target.startswith("-") and "$" not in target and "`" not in target:
                expanded = _dispatch_expand_path(target)
                if expanded:
                    cwd = os.path.normpath(expanded if os.path.isabs(expanded)
                                           else os.path.join(cwd, expanded))
    return False


def _dispatch_gate(role, command):
    """None when the command cannot touch the helper or its directory; otherwise a final verdict (any role, any session).

    Applies to every role and to sessions with no agent_type. DISPATCH_CALLERS is empty, so every
    match is refused; with a test-patched fake caller only the canonical exact-helper argv path
    can be allowed. Glob/character-class, variable-expanded/split-variable, symlink and
    wrapper-script forms are detected and refused rather than passed through.
    """
    try:
        touches = _dispatch_touches_helper(command)
    except Exception:
        return ("deny", "dispatch helper scan failed (fail closed)")
    if not touches:
        return None
    if role not in DISPATCH_CALLERS:
        return ("deny", "dispatch helper and its directory are disabled for every role (no caller is allowlisted)")
    if len(command) > MAX_COMMAND or CONTROL.search(command):
        return ("deny", "command too long or contains control characters")
    try:
        argv = shlex.split(command, posix=True)
    except ValueError:
        return ("deny", "unparseable command")
    if not argv or command.strip(" ") != shlex.join(argv):
        return ("deny", "dispatch: raw command must equal canonical shell-inert argv (no ;, &&, pipes, VAR=x prefixes)")
    if argv[0] != DISPATCH_HELPER:
        return ("deny", "dispatch: only the exact helper path may be run or mentioned")
    return _dispatch_decision(argv)


POLICY = {
    "project-coordinator": {"gh": {**READ_GH, **PR_COMMENT}, "git": True, "exact": [], "ready_repos": READY_REPOS_PLAYBOOK},
    "task-coordinator": {"gh": {**BOARD_READ_ONLY_REPO, **BOARD_WRITE}, "git": False, "exact": [], "board_only": True},
    "platform-operator": {"gh": {**READ_GH}, "git": True, "exact": CLAUDE_EXACT},
}

# ---------------------------------------------------------------------------
# Log-only would-be-deny evaluation (PR A). None of this feeds a decision:
# decide() and main()'s hook output are unchanged. Records are appended locally
# and every failure is swallowed in main().
# ---------------------------------------------------------------------------
WOULD_DENY_LOG_ENV = "CLAUDE_BASH_GUARD_DENY_LOG"
DEFAULT_WOULD_DENY_LOG = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    ".claude", "logs", "bash-guard-would-deny.log")

# Proposed B1 additions to permissions.deny (anchored prefix/glob simulation of the
# Claude Code Bash(...) patterns; existing settings denies are already enforced and
# are not re-logged here).
B1_WOULD_DENY_PATTERNS = [
    ("b1_git_push_plus_head_main", re.compile(r"^git push\b.*\+HEAD:main")),
    ("b1_git_push_head_main", re.compile(r"^git push\b.*HEAD:main")),
    ("b1_git_push_refs_heads_main", re.compile(r"^git push\b.*refs/heads/main")),
    ("b1_git_push_force_with_lease", re.compile(r"^git push --force-with-lease\b")),
    ("b1_git_push_mirror", re.compile(r"^git push --mirror\b")),
    ("b1_git_push_delete", re.compile(r"^git push --delete\b")),
    ("b1_gh_api_x_delete", re.compile(r"^gh api -X DELETE\b")),
    ("b1_gh_api_method_delete", re.compile(r"^gh api --method DELETE\b")),
    ("b1_gh_api_method_eq_put", re.compile(r"^gh api --method=PUT\b")),
    ("b1_gh_api_method_eq_delete", re.compile(r"^gh api --method=DELETE\b")),
    ("b1_gh_api_xput", re.compile(r"^gh api -XPUT\b")),
    ("b1_gh_api_xdelete", re.compile(r"^gh api -XDELETE\b")),
    ("b1_git_c_push", re.compile(r"^git -C\b.* push\b")),
    ("b1_gh_r_pr_merge", re.compile(r"^gh -R\b.* pr merge\b")),
    ("b1_gh_api_x_patch", re.compile(r"^gh api -X PATCH\b")),
    ("b1_gh_api_method_patch", re.compile(r"^gh api --method PATCH\b")),
]

PROPOSED_BUILDER_ROLES = frozenset({
    "backend-developer", "frontend-developer", "devops-cicd", "project-scaffolder", "qa-engineer",
})
PROPOSED_REVIEWER_ROLES = frozenset({
    "code-reviewer", "principal-developer", "security-reviewer", "enterprise-reviewer",
    "human-assurance-reviewer", "product-qa",
})
PROPOSED_DESIGN_ROLES = frozenset({
    "ai-cost-optimizer", "api-designer", "architect", "business-analyst", "delivery-manager",
    "idea-validator", "playbook-curator", "process-analyst", "product-designer", "product-manager",
    "upgrade-advisor",
})

SENSITIVE_FLAG_NAMES = frozenset({
    "--body", "--body-file", "--token", "-f", "-F", "--field", "--raw-field", "--input",
    "--header", "-H", "--password", "--secret",
})
SENSITIVE_ASSIGNMENT = re.compile(r"(?i)(token|secret|password|passwd|key|credential|auth|cookie)")
SECRET_TOKEN = re.compile(
    r"(?:gh[pousr]_[A-Za-z0-9]{10,}|github_pat_[A-Za-z0-9_]{10,}|sk-[A-Za-z0-9_-]{10,}"
    r"|AKIA[0-9A-Z]{12,}|xox[baprs]-[A-Za-z0-9-]{10,})")
URL_USERINFO = re.compile(r"^[A-Za-z][A-Za-z0-9+.-]*://[^/]*@")
LONG_OPAQUE = re.compile(r"[A-Za-z0-9_\-+/=]{32,}")


def _log_path():
    return os.environ.get(WOULD_DENY_LOG_ENV) or DEFAULT_WOULD_DENY_LOG


def _redact_token(tok):
    tok = CONTROL.sub("?", tok)
    if "=" in tok and not tok.startswith("-"):
        key, _, val = tok.partition("=")
        if val and (SENSITIVE_ASSIGNMENT.search(key) or len(val) >= 20 or SECRET_TOKEN.search(val)):
            return key + "=<redacted>"
    if SECRET_TOKEN.search(tok) or URL_USERINFO.match(tok) or LONG_OPAQUE.search(tok):
        return "<redacted>"
    if len(tok) > 80:
        return tok[:80] + "..."
    return tok


def _command_summary(command):
    """Short, redacted single-line command summary for the local would-deny log."""
    try:
        toks = shlex.split(command, posix=True)
    except ValueError:
        toks = command.split()
    parts = []
    redact_next = False
    for tok in toks:
        if len(parts) >= 8:
            break
        if redact_next:
            parts.append("<redacted>")
            redact_next = False
            continue
        if tok in SENSITIVE_FLAG_NAMES:
            parts.append(tok)
            redact_next = True
            continue
        if tok.startswith("-") and "=" in tok:
            key = tok.split("=", 1)[0]
            if key in SENSITIVE_FLAG_NAMES:
                parts.append(key + "=<redacted>")
                continue
        parts.append(_redact_token(tok))
    summary = " ".join(parts)
    if len(toks) > len(parts):
        summary += " ..."
    return summary[:240]


def _canonical_argv(command):
    if len(command) > MAX_COMMAND or CONTROL.search(command):
        return None
    try:
        argv = shlex.split(command, posix=True)
    except ValueError:
        return None
    if not argv or command.strip(" ") != shlex.join(argv):
        return None
    return argv


def _builder_git_push_ok(argv):
    if len(argv) < 4 or argv[2] != "origin":
        return False
    for a in argv[3:]:
        if not a or a.startswith(("-", ":")) or not STRUCT.fullmatch(a):
            return False
        if "+" in a:
            return False
        dest = a.rsplit(":", 1)[-1] if ":" in a else a
        if dest in ("main", "refs/heads/main", "HEAD"):
            return False
    return True


def _builder_git_ok(argv):
    sub = argv[1]
    if sub in ("status", "diff", "log", "show"):
        return _parse_git(argv)[0] == "allow"
    if sub == "push":
        return _builder_git_push_ok(argv)
    if sub in ("add", "commit"):
        if len(argv) < 3:
            return False
        for a in argv[2:]:
            if not STRUCT.fullmatch(a) or not _git_value_ok(a) or _git_secret_path(a):
                return False
        return True
    if sub == "switch":
        return (len(argv) == 4 and argv[2] == "-c" and STRUCT.fullmatch(argv[3]) is not None
                and not _git_secret_path(argv[3]) and argv[3] not in ("main", "refs/heads/main"))
    return False


def _builder_gh_api_get_ok(argv):
    method, path, i = "GET", None, 2
    while i < len(argv):
        a = argv[i]
        if a in ("-X", "--method"):
            i += 1
            if i >= len(argv):
                return False
            method = argv[i].upper()
        elif a.startswith("--method="):
            method = a.split("=", 1)[1].upper()
        elif a.startswith("-X") and len(a) > 2:
            method = a[2:].upper()
        elif a in ("-f", "-F", "--field", "--raw-field", "--input"):
            return False
        elif a.startswith(("--field=", "--raw-field=", "--input=")):
            return False
        elif a.startswith("-"):
            return False
        else:
            if path is not None:
                return False
            path = a
        i += 1
    if method != "GET" or path is None:
        return False
    if ".." in path.split("/") or not STRUCT.fullmatch(path) or not _git_value_ok(path):
        return False
    segs = path.split("/")
    return len(segs) >= 3 and segs[0] == "repos" and segs[1] == OWNER and bool(segs[2])


def _builder_reason(argv):
    prog = argv[0]
    if prog in ("./gradlew", "gradlew", "npm", "docker"):
        return None
    if prog == "gh":
        if len(argv) < 3:
            return "b2_builder_not_allowlisted"
        key = (argv[1], argv[2])
        if key == ("pr", "merge"):
            return "b2_builder_denied_gh_pr_merge"
        if key == ("auth", "token"):
            return "b2_builder_denied_gh_auth_token"
        if argv[1] == "api":
            return None if _builder_gh_api_get_ok(argv) else "b2_builder_denied_gh_api_write"
        if key in {("pr", "create"), ("pr", "view"), ("pr", "checks"), ("pr", "diff"),
                   ("run", "view"), ("run", "list")}:
            return None
        return "b2_builder_not_allowlisted"
    if prog == "git":
        if len(argv) < 2:
            return "b2_builder_not_allowlisted"
        if argv[1] == "push":
            return None if _builder_git_push_ok(argv) else "b2_builder_denied_git_push"
        return None if _builder_git_ok(argv) else "b2_builder_not_allowlisted"
    return "b2_builder_not_allowlisted"


def _design_readonly_allowed(argv):
    if argv[0] == "git":
        return _parse_git(argv)[0] == "allow"
    if argv[0] == "gh" and len(argv) >= 3 and (argv[1], argv[2]) == ("pr", "view"):
        return _parse_gh(argv, {("pr", "view"): READ_GH[("pr", "view")]}, False)[0] == "allow"
    return False


def proposed_would_deny(data, verdict):
    """Rule id a PR B enforcement would deny, or None. Pure; never used for a decision."""
    if not isinstance(data, dict) or data.get("tool_name") != "Bash":
        return None
    if isinstance(verdict, tuple) and verdict and verdict[0] == "deny":
        return None  # already denied today; not a new would-be deny
    ti = data.get("tool_input")
    command = ti.get("command") if isinstance(ti, dict) else None
    if not isinstance(command, str) or not command.strip():
        return None
    for rule_id, rx in B1_WOULD_DENY_PATTERNS:
        if rx.search(command):
            return rule_id
    role = data.get("agent_type")
    if not isinstance(role, str) or not role or role in POLICY:
        return None
    if role in PROPOSED_BUILDER_ROLES:
        argv = _canonical_argv(command)
        if argv is None:
            return "b2_noncanonical_or_unparseable_command"
        return _builder_reason(argv)
    if role in PROPOSED_REVIEWER_ROLES:
        return "b2_reviewer_no_bash"
    if role in PROPOSED_DESIGN_ROLES:
        argv = _canonical_argv(command)
        if argv is None:
            return "b2_noncanonical_or_unparseable_command"
        return None if _design_readonly_allowed(argv) else "b2_design_role_bash_denied"
    return "b2_unlisted_role_default_deny"


def record_would_deny(data, verdict):
    rule = proposed_would_deny(data, verdict)
    if rule is None:
        return
    entry = {
        "ts": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "event": "would_deny",
        "mode": "log_only",
        "agent_type": data.get("agent_type") if isinstance(data.get("agent_type"), str) else None,
        "rule": rule,
        "command_summary": _command_summary(data["tool_input"]["command"]),
    }
    path = _log_path()
    parent = os.path.dirname(path)
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(path, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, ensure_ascii=True, separators=(",", ":")) + "\n")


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
    if data.get("tool_name") != "Bash":
        return None
    ti = data.get("tool_input")
    command = ti.get("command") if isinstance(ti, dict) else None
    if isinstance(command, str):
        verdict = _dispatch_gate(role, command)  # before the role check: applies to every role and to no agent_type
        if verdict is not None:
            return verdict
    if role not in POLICY:
        return None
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
        if argv[1:3] == ["pr", "ready"]:
            repos = pol.get("ready_repos", ())
            if (len(argv) == 6 and NUM.fullmatch(argv[3]) and argv[4] == "--repo" and argv[5] in repos):
                return ("allow", shlex.join(argv))
            return ("deny", "gh pr ready: only 'gh pr ready <number> --repo <allowed repo>' for this role")
        return _parse_gh(argv, pol["gh"], bool(pol.get("board_only")))
    if argv[0] == "git" and pol["git"]:
        return _parse_git(argv)
    return ("deny", "program not allowlisted for this role: " + argv[0][:40])


def main():
    data = None
    try:
        data = json.load(sys.stdin)
        verdict = decide(data)
    except Exception as exc:  # fail closed on anything unexpected
        verdict = ("deny", "guard error (fail closed): %s" % exc)
    try:
        if isinstance(data, dict):
            record_would_deny(data, verdict)
    except Exception:
        pass  # log-only: a logging failure never changes a decision or blocks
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
