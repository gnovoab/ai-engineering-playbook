#!/usr/bin/env python3
"""WorktreeCreate/WorktreeRemove hook helper for Claude Code.

Lives under protected `.claude/hooks/`. Creates isolated git worktrees in the
sibling `<framework-root>-worktrees/<name>` base, bound to the requesting
Claude `session_id` through ownership metadata under protected `.claude/logs/`
updated transactionally under a repository-level exclusive lock. Removes only
clean, session-owned worktrees whose branch is merged into the approved base.
Never uses a shell. Create prints only the worktree path on stdout; errors go
to stderr with a non-zero exit.
"""
import contextlib
import fcntl
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
import time

NAME_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}\Z")
SESSION_RE = re.compile(r"[A-Za-z0-9._:-]{1,128}\Z")
MAX_INPUT = 100000
TOTAL_DEADLINE_SECONDS = 20.0
MAX_GIT_SECONDS = 5.0
GIT_OPTS = ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "core.pager=cat"]
SAFE_ENV_KEYS = ("PATH", "HOME", "USER", "LOGNAME", "TMPDIR", "TMP", "TEMP", "SYSTEMROOT")
_FILTER_CACHE = {}
_DEADLINE = time.monotonic() + TOTAL_DEADLINE_SECONDS


class Refusal(Exception):
    """A validated refusal returned to Claude Code as a hook failure."""


def remaining_time(limit=MAX_GIT_SECONDS):
    left = _DEADLINE - time.monotonic()
    if left <= 0:
        raise Refusal("hook deadline exceeded")
    return min(limit, left)


def git_env():
    env = {key: os.environ[key] for key in SAFE_ENV_KEYS if key in os.environ}
    env.update({
        "GIT_TERMINAL_PROMPT": "0", "LC_ALL": "C", "LANG": "C",
        "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull,
        "GIT_CONFIG_NOSYSTEM": "1", "GIT_ATTR_NOSYSTEM": "1",
    })
    return env


def _git(args, check=True, extra=(), timeout=None):
    if timeout is None:
        timeout = remaining_time()
    try:
        proc = subprocess.run(
            ["git"] + GIT_OPTS + list(extra) + args,
            capture_output=True, text=True, timeout=max(0.2, timeout), env=git_env(),
        )
    except subprocess.TimeoutExpired:
        raise Refusal("git %s timed out within hook budget" % (" ".join(args[:2]) or "command"))
    if check and proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip().splitlines()
        raise Refusal("git %s failed: %s" % (" ".join(args[:2]), detail[0] if detail else "exit %d" % proc.returncode))
    return proc


def filter_opts(root):
    """Neutralize configured clean/smudge/process filter drivers for one repo."""
    if root in _FILTER_CACHE:
        return _FILTER_CACHE[root]
    proc = _git(["-C", root, "config", "--name-only", "--get-regexp",
                 r"^filter\..*\.(smudge|clean|process)$"], check=False)
    if proc.returncode not in (0, 1):
        raise Refusal("cannot inspect git filter configuration")
    drivers = set()
    for key in proc.stdout.splitlines():
        matched = re.fullmatch(r"filter\.(.+)\.(?:smudge|clean|process)", key)
        if matched and matched.group(1):
            drivers.add(matched.group(1))
    opts = []
    for driver in sorted(drivers):
        if "\n" in driver or "\0" in driver:
            continue
        opts += ["-c", "filter.%s.smudge=cat" % driver, "-c", "filter.%s.clean=cat" % driver,
                 "-c", "filter.%s.process=" % driver]
    _FILTER_CACHE[root] = opts
    return opts


def git(args, check=True, timeout=None):
    extra = filter_opts(args[1]) if len(args) >= 2 and args[0] == "-C" else ()
    return _git(args, check=check, extra=extra, timeout=timeout)


def main_root():
    # This script lives in <root>/.claude/hooks/, so climb three levels.
    script_root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
    proc = _git(["-C", script_root, "rev-parse", "--git-common-dir"], check=False)
    if proc.returncode != 0:
        raise Refusal("cannot locate the framework git repository")
    common = proc.stdout.strip()
    if not os.path.isabs(common):
        common = os.path.join(script_root, common)
    common = os.path.realpath(common)
    if os.path.basename(common) != ".git" or not os.path.isfile(os.path.join(common, "HEAD")):
        raise Refusal("unexpected git common-directory layout")
    root = os.path.realpath(os.path.dirname(common))
    if root == "/" or not os.path.isdir(root):
        raise Refusal("invalid framework root")
    return root


def worktree_base(root, create):
    base = root + "-worktrees"
    if os.path.lexists(base):
        if os.path.islink(base) or not os.path.isdir(base):
            raise Refusal("worktree base is not a real directory: %s" % base)
        if os.path.realpath(base) != base:
            raise Refusal("worktree base path contains a symlink")
    elif create:
        try:
            os.mkdir(base, 0o755)
        except OSError as exc:
            raise Refusal("cannot create worktree base: %s" % exc.strerror)
    else:
        raise Refusal("worktree base does not exist")
    if base == root or base.startswith(root + os.sep):
        raise Refusal("worktree base must be outside the main checkout")
    if "/.claude/" in base + "/" or base.endswith("/.claude"):
        raise Refusal("worktree base must be outside .claude")
    return base


def validate_name(name):
    if not isinstance(name, str) or not NAME_RE.fullmatch(name):
        raise Refusal("invalid worktree name")
    if ".." in name or name.endswith(".") or name.endswith(".lock"):
        raise Refusal("invalid worktree name")
    return name


def validate_session(data):
    sid = data.get("session_id")
    if not isinstance(sid, str) or not SESSION_RE.fullmatch(sid):
        raise Refusal("missing or invalid session_id in hook input")
    return sid


def protected_logs(root, create):
    claude = os.path.join(root, ".claude")
    logs = os.path.join(claude, "logs")
    if os.path.islink(claude) or os.path.islink(logs):
        raise Refusal("protected .claude logs path is a symlink")
    if create:
        try:
            os.makedirs(logs, mode=0o700, exist_ok=True)
        except OSError as exc:
            raise Refusal("cannot create protected .claude logs directory: %s" % exc.strerror)
    if not os.path.isdir(logs):
        return None
    if os.path.realpath(logs) != logs:
        raise Refusal("protected .claude logs path contains a symlink")
    return logs


def metadata_path(root, create):
    logs = protected_logs(root, create)
    if logs is None:
        return None
    path = os.path.join(logs, "worktree-owners.json")
    if os.path.islink(path):
        raise Refusal("ownership metadata file is a symlink")
    return path


@contextlib.contextmanager
def hook_lock(root):
    logs = protected_logs(root, create=True)
    lock_path = os.path.join(logs, "worktree-hook.lock")
    if os.path.islink(lock_path):
        raise Refusal("worktree hook lock is a symlink")
    flags = os.O_RDWR | os.O_CREAT | getattr(os, "O_NOFOLLOW", 0)
    try:
        fd = os.open(lock_path, flags, 0o600)
    except OSError as exc:
        raise Refusal("cannot open worktree hook lock: %s" % (exc.strerror or "error"))
    try:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            raise Refusal("worktree hook lock is not a regular file")
        os.fchmod(fd, 0o600)
        while True:
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                if _DEADLINE - time.monotonic() <= 0:
                    raise Refusal("timed out waiting for worktree hook lock")
                time.sleep(0.05)
        yield
    finally:
        try:
            fcntl.flock(fd, fcntl.LOCK_UN)
        except OSError:
            pass
        os.close(fd)


def load_owners(root):
    path = metadata_path(root, create=False)
    if path is None or not os.path.exists(path):
        return {}
    if not os.path.isfile(path):
        raise Refusal("ownership metadata is not a regular file")
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, ValueError):
        raise Refusal("invalid ownership metadata")
    if not isinstance(data, dict) or any(not isinstance(k, str) or not isinstance(v, str) for k, v in data.items()):
        raise Refusal("invalid ownership metadata")
    return data


def save_owners(root, owners):
    path = metadata_path(root, create=True)
    if path is None:
        raise Refusal("ownership metadata directory unavailable")
    fd, temp_path = tempfile.mkstemp(prefix=".worktree-owners.", dir=os.path.dirname(path))
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(owners, handle, sort_keys=True)
            handle.write("\n")
        os.replace(temp_path, path)
    except OSError as exc:
        try:
            os.unlink(temp_path)
        except OSError:
            pass
        raise Refusal("cannot write ownership metadata: %s" % (exc.strerror or "error"))


def list_worktrees(root):
    proc = git(["-C", root, "worktree", "list", "--porcelain", "-z"])
    entries, current = [], {}
    for token in proc.stdout.split("\0"):
        if token == "":
            if current:
                entries.append(current)
                current = {}
            continue
        key, sep, value = token.partition(" ")
        if sep:
            current[key] = value
    if current:
        entries.append(current)
    for entry in entries:
        if "worktree" in entry:
            entry["path"] = os.path.realpath(entry["worktree"])
    return entries


def approved_base_ref(root):
    if _git(["-C", root, "rev-parse", "--verify", "--quiet", "refs/remotes/origin/main^{commit}"], check=False).returncode == 0:
        return "refs/remotes/origin/main"
    if _git(["-C", root, "rev-parse", "--verify", "--quiet", "HEAD^{commit}"], check=False).returncode == 0:
        return "HEAD"
    raise Refusal("no origin/main or local HEAD commit")


def protected_reuse_ok(root, branch_ref, worktree_path=None):
    base_ref = approved_base_ref(root)
    merge_base = _git(["-C", root, "merge-base", base_ref, branch_ref], check=False)
    if merge_base.returncode != 0 or not merge_base.stdout.strip():
        raise Refusal("existing worktree branch is unrelated to the approved base; refusing reuse")
    diff = git(["-C", root, "diff", "--quiet", "--no-ext-diff", "--no-textconv",
                merge_base.stdout.strip(), branch_ref, "--", ".claude", "AGENTS.md", "agents"], check=False)
    if diff.returncode != 0:
        raise Refusal("existing worktree branch changes protected paths; refusing reuse")
    if worktree_path:
        status = git(["-C", worktree_path, "status", "--porcelain", "--untracked-files=normal",
                      "--", ".claude", "AGENTS.md", "agents"], check=False)
        if status.returncode != 0 or status.stdout.strip():
            raise Refusal("worktree has changes in protected paths; refusing reuse")
        ignored = git(["-C", worktree_path, "ls-files", "--others", "--ignored", "--exclude-standard", "-z",
                       "--", ".claude", "AGENTS.md", "agents"], check=False)
        if ignored.returncode != 0 or ignored.stdout.replace("\0", "").strip():
            raise Refusal("worktree has ignored files in protected paths; refusing reuse")


def rollback_new(root, target, branch, branch_existed, created_target, created_tip):
    notes = []
    branch_ref = "refs/heads/" + branch

    def run(args):
        try:
            return git(args, check=False, timeout=2.0)
        except Exception as exc:
            notes.append("rollback command failed (%s)" % type(exc).__name__)
            return None

    if created_target and os.path.lexists(target):
        if os.path.islink(target) or not os.path.isdir(target):
            notes.append("preserved non-directory path " + target)
        else:
            proc = run(["-C", root, "worktree", "remove", "--force", target])
            if proc is None or proc.returncode != 0:
                notes.append("path " + target)
    elif os.path.lexists(target):
        notes.append("preserved unverified path " + target)
    if not branch_existed:
        if not created_tip:
            proc = run(["-C", root, "show-ref", "--verify", "--quiet", branch_ref])
            if proc is not None and proc.returncode == 0:
                notes.append("preserved branch with unavailable provenance " + branch)
        else:
            ref = run(["-C", root, "rev-parse", "--verify", "--quiet", branch_ref])
            if ref is not None and ref.returncode == 0:
                if ref.stdout.strip() != created_tip:
                    notes.append("preserved branch with changed tip " + branch)
                else:
                    proc = run(["-C", root, "branch", "-D", branch])
                    if proc is None or proc.returncode != 0:
                        notes.append("branch " + branch)
    if os.path.lexists(target) and not any(target in note for note in notes):
        notes.append("path " + target)
    return ", ".join(notes)


def check_event(data, expected):
    event = data.get("hook_event_name")
    if event is not None and event != expected:
        raise Refusal("unexpected hook event name")


def handle_create(data, root):
    check_event(data, "WorktreeCreate")
    name = validate_name(data.get("name"))
    session_id = validate_session(data)
    with hook_lock(root):
        base = worktree_base(root, create=True)
        target = os.path.join(base, name)
        branch = "worktree-" + name
        branch_ref = "refs/heads/" + branch
        entries = list_worktrees(root)
        owners = load_owners(root)
        owner = owners.get(name)

        if os.path.lexists(target):
            if os.path.islink(target) or not os.path.isdir(target):
                raise Refusal("worktree target exists and is not a real directory: %s" % target)
            if os.path.realpath(target) != target:
                raise Refusal("worktree target path contains a symlink")
            matches = [entry for entry in entries if entry.get("path") == target]
            if len(matches) != 1 or matches[0].get("branch") != branch_ref:
                raise Refusal("refusing to reuse unrelated existing directory: %s" % target)
            if owner is None:
                raise Refusal("refusing unowned worktree reuse: %s" % target)
            if owner != session_id:
                raise Refusal("refusing worktree reuse: owned by another session")
            protected_reuse_ok(root, branch_ref, target)
            print(target)
            return 0

        if [entry for entry in entries if entry.get("branch") == branch_ref]:
            raise Refusal("branch %s is already checked out in another worktree" % branch)
        if owner is not None and owner != session_id:
            raise Refusal("worktree name is owned by another session")
        branch_existed = _git(["-C", root, "show-ref", "--verify", "--quiet", branch_ref], check=False).returncode == 0
        if branch_existed:
            if owner is None:
                raise Refusal("refusing unowned existing worktree branch: %s" % branch)
            protected_reuse_ok(root, branch_ref)

        created_target = False
        created_tip = None
        try:
            if branch_existed:
                git(["-C", root, "worktree", "add", target, branch])
            else:
                base_ref = approved_base_ref(root)
                git(["-C", root, "worktree", "add", "-b", branch, target, base_ref])
            created_target = True
            tip = _git(["-C", root, "rev-parse", "--verify", "--quiet", branch_ref], check=False)
            created_tip = tip.stdout.strip() if tip.returncode == 0 else None
            if os.path.islink(target) or not os.path.isdir(target) or os.path.realpath(target) != target:
                raise Refusal("created worktree path is not a real directory")
            matches = [entry for entry in list_worktrees(root) if entry.get("path") == target]
            if len(matches) != 1 or matches[0].get("branch") != branch_ref:
                raise Refusal("created worktree is not registered as expected")
            owners = load_owners(root)
            owners[name] = session_id
            save_owners(root, owners)
        except Exception as exc:
            note = rollback_new(root, target, branch, branch_existed, created_target, created_tip)
            if note:
                raise Refusal("%s; rollback incomplete: %s" % (exc, note))
            raise Refusal("%s; new worktree rolled back" % exc)
        print(target)
        return 0


def handle_remove(data, root):
    check_event(data, "WorktreeRemove")
    session_id = validate_session(data)
    path = data.get("worktree_path")
    if not isinstance(path, str) or not path or any(ord(ch) < 32 for ch in path) or "\x7f" in path:
        raise Refusal("invalid worktree path")
    if not os.path.isabs(path) or os.path.normpath(path) != path:
        raise Refusal("worktree path must be normalized and absolute")
    with hook_lock(root):
        base = worktree_base(root, create=False)
        name = os.path.basename(path)
        validate_name(name)
        if os.path.dirname(path) != base or path != os.path.join(base, name):
            raise Refusal("refusing removal outside the approved worktree base")
        if os.path.islink(base) or os.path.islink(path):
            raise Refusal("refusing removal through a symlink")
        if not os.path.isdir(path) or os.path.realpath(path) != path:
            raise Refusal("worktree path is not a real directory")

        branch = "worktree-" + name
        branch_ref = "refs/heads/" + branch
        owners = load_owners(root)
        owner = owners.get(name)
        if owner is None:
            raise Refusal("refusing removal of unowned worktree")
        if owner != session_id:
            raise Refusal("refusing removal: worktree is owned by another session")
        matches = [entry for entry in list_worktrees(root) if entry.get("path") == path]
        if len(matches) != 1 or matches[0].get("branch") != branch_ref:
            raise Refusal("refusing removal of a worktree not managed at the approved base")

        status = git(["-C", path, "status", "--porcelain", "--untracked-files=normal"], check=False)
        if status.returncode != 0:
            raise Refusal("cannot inspect worktree status")
        if status.stdout.strip():
            raise Refusal("worktree has uncommitted or untracked changes; refusing removal")
        ignored = git(["-C", path, "ls-files", "--others", "--ignored", "--exclude-standard", "-z"], check=False)
        if ignored.returncode != 0:
            raise Refusal("cannot inspect ignored files")
        if ignored.stdout.replace("\0", "").strip():
            raise Refusal("worktree has ignored files; refusing removal")
        base_ref = approved_base_ref(root)
        if _git(["-C", root, "merge-base", "--is-ancestor", branch_ref, base_ref], check=False).returncode != 0:
            raise Refusal("worktree branch %s has unmerged or unpushed commits; refusing removal" % branch)
        for current, _dirs, _files in os.walk(path, followlinks=False):
            if os.path.ismount(current):
                raise Refusal("worktree contains a mount point; refusing removal")

        git(["-C", root, "worktree", "remove", path])
        if os.path.lexists(path):
            raise Refusal("worktree directory still exists after removal")
        if [entry for entry in list_worktrees(root)
                if entry.get("branch") == branch_ref or entry.get("path") == path]:
            raise Refusal("worktree branch is still registered elsewhere")
        if _git(["-C", root, "show-ref", "--verify", "--quiet", branch_ref], check=False).returncode == 0:
            git(["-C", root, "branch", "-D", branch])
        owners = load_owners(root)
        owners.pop(name, None)
        save_owners(root, owners)
        return 0


def read_payload():
    raw = sys.stdin.read(MAX_INPUT + 1)
    if len(raw) > MAX_INPUT:
        raise Refusal("hook input too large")
    try:
        data = json.loads(raw)
    except ValueError:
        raise Refusal("invalid hook input JSON")
    if not isinstance(data, dict):
        raise Refusal("hook input must be a JSON object")
    return data


def main():
    action = sys.argv[1] if len(sys.argv) in (2, 3) else ""
    supplied_root = sys.argv[2] if len(sys.argv) == 3 else ""
    try:
        if action not in ("create", "remove"):
            raise Refusal("usage: claude-worktree-hook.py create|remove <generated-root>")
        root = main_root()
        if not supplied_root or os.path.realpath(supplied_root) != root:
            raise Refusal("refusing worktree operation without generated settings root; use scripts/claude-operator.sh or scripts/coordinate.sh --cli claude")
        data = read_payload()
        if action == "create":
            return handle_create(data, root)
        return handle_remove(data, root)
    except Refusal as exc:
        print("claude-worktree-hook: %s" % exc, file=sys.stderr)
        return 1
    except subprocess.TimeoutExpired:
        print("claude-worktree-hook: git command timed out", file=sys.stderr)
        return 1
    except OSError as exc:
        print("claude-worktree-hook: filesystem error: %s" % (exc.strerror or "operation failed"), file=sys.stderr)
        return 1
    except Exception as exc:
        print("claude-worktree-hook: unexpected error: %s" % type(exc).__name__, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
