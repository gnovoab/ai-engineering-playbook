#!/usr/bin/env python3
"""WorktreeCreate/WorktreeRemove hook helper for Claude Code.

Lives under protected `.claude/hooks/`. Creates isolated git worktrees in the
sibling `<framework-root>-worktrees/<name>` base, bound to the requesting
Claude `session_id` through ownership metadata under protected `.claude/logs/`
updated transactionally under a repository-level exclusive lock. Removes only
clean, session-owned worktrees whose branch is merged into the verified
approved base. Never uses a shell. Create prints only the worktree path on
stdout; errors go to stderr with a non-zero exit.
"""
import contextlib
import fcntl
import hashlib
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
FILTER_DRIVER_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}\Z")
COMMIT_RE = re.compile(r"[0-9a-f]{40,64}\Z")
PROTECTED_PATHS = (".claude", "AGENTS.md", "agents")
FILTER_LEAVES = (".smudge", ".clean", ".process", ".required")
MAX_INPUT = 100000
TOTAL_DEADLINE_SECONDS = 20.0
MAX_GIT_SECONDS = 5.0
GIT_OPTS = ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "core.pager=cat"]
SAFE_ENV_KEYS = ("PATH", "HOME", "USER", "LOGNAME", "TMPDIR", "TMP", "TEMP", "SYSTEMROOT")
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
        "GIT_NO_REPLACE_OBJECTS": "1",
    })
    return env


def _git(args, check=True, extra=(), timeout=None, env=None, cwd=None):
    if timeout is None:
        timeout = remaining_time()
    run_env = git_env()
    if env:
        run_env.update(env)
    try:
        proc = subprocess.run(
            ["git"] + GIT_OPTS + list(extra) + args,
            capture_output=True, text=True, timeout=max(0.2, timeout), env=run_env, cwd=cwd,
        )
    except subprocess.TimeoutExpired:
        raise Refusal("git %s timed out within hook budget" % (" ".join(args[:2]) or "command"))
    if check and proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip().splitlines()
        raise Refusal("git %s failed: %s" % (" ".join(args[:2]), detail[0] if detail else "exit %d" % proc.returncode))
    return proc


def parse_filter_drivers(output):
    """Parse effective config keys; reject worktreeConfig and unsafe/unknown filters."""
    drivers = set()
    for key in output.split("\0"):
        if not key:
            continue
        had_control = any(ord(ch) < 32 or ord(ch) == 127 for ch in key)
        lower = key.lower()
        if lower == "extensions.worktreeconfig":
            raise Refusal("git extensions.worktreeConfig is not supported; refusing unsafe configuration")
        if not lower.startswith("filter."):
            if had_control:
                raise Refusal("unsafe git configuration key")
            continue
        if had_control:
            raise Refusal("unsafe git filter driver name")
        for suffix in FILTER_LEAVES:
            if lower.endswith(suffix):
                driver = key[len("filter."):-len(suffix)]
                if not driver or not FILTER_DRIVER_RE.fullmatch(driver):
                    raise Refusal("unsafe git filter driver name")
                if suffix != ".required":
                    drivers.add(driver)
                break
        else:
            raise Refusal("unknown git filter configuration key")
    return drivers


def filter_opts_for(root, git_dir=None, work_tree=None):
    """Inspect effective config for the exact repo/worktree on every call (no cache)."""
    if git_dir is None:
        env = {"GIT_DIR": os.path.join(root, ".git"), "GIT_WORK_TREE": root}
        cwd = root
    else:
        env = {"GIT_DIR": git_dir, "GIT_WORK_TREE": work_tree}
        cwd = work_tree
    proc = _git(["config", "--null", "--name-only", "--list"], check=False, env=env, cwd=cwd)
    if proc.returncode != 0:
        raise Refusal("cannot inspect effective git configuration")
    drivers = parse_filter_drivers(proc.stdout)
    opts = []
    for driver in sorted(drivers):
        opts += ["-c", "filter.%s.smudge=cat" % driver, "-c", "filter.%s.clean=cat" % driver,
                 "-c", "filter.%s.process=" % driver]
    return opts


def filter_opts(root):
    """Neutralize configured clean/smudge/process filter drivers for one repo."""
    return filter_opts_for(root)


def git(args, check=True, timeout=None):
    extra = filter_opts(args[1]) if len(args) >= 2 and args[0] == "-C" else ()
    return _git(args, check=check, extra=extra, timeout=timeout)


def main_root():
    """Resolve root from this protected script location.

    Same-user manual invocation remains possible only with the exact generated
    root argument; the hook is not a same-user containment boundary.
    """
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


def read_bytes(path, limit=4096):
    """Read a small regular, non-symlink file without following links."""
    try:
        st = os.lstat(path)
    except OSError:
        raise Refusal("missing hook path metadata: %s" % os.path.basename(path))
    if not stat.S_ISREG(st.st_mode) or stat.S_ISLNK(st.st_mode):
        raise Refusal("hook path is not a regular file: %s" % os.path.basename(path))
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0)
    try:
        fd = os.open(path, flags)
    except OSError:
        raise Refusal("cannot open hook path: %s" % os.path.basename(path))
    try:
        raw = os.read(fd, limit + 1)
    finally:
        os.close(fd)
    if len(raw) > limit:
        raise Refusal("hook path content is too large: %s" % os.path.basename(path))
    return raw


def git_common_dir_from_cwd(cwd):
    """Resolve cwd's git common dir by walking parents, never running git in cwd."""
    current = os.path.realpath(cwd)
    while True:
        dotgit = os.path.join(current, ".git")
        if os.path.lexists(dotgit):
            if os.path.islink(dotgit):
                raise Refusal("cwd .git path is a symlink")
            if os.path.isdir(dotgit):
                return os.path.realpath(dotgit)
            raw = read_bytes(dotgit)
            if not raw.endswith(b"\n") or b"\0" in raw:
                raise Refusal("invalid cwd .git gitdir pointer")
            line = raw[:-1]
            if b"\n" in line or b"\r" in line:
                raise Refusal("invalid cwd .git gitdir pointer")
            try:
                text = line.decode("utf-8")
            except UnicodeDecodeError:
                raise Refusal("invalid cwd .git gitdir pointer")
            if not text.startswith("gitdir: ") or len(text) <= len("gitdir: "):
                raise Refusal("invalid cwd .git gitdir pointer")
            pointer = text[len("gitdir: "):]
            if not os.path.isabs(pointer):
                pointer = os.path.join(current, pointer)
            git_dir = os.path.realpath(pointer)
            if not os.path.isdir(git_dir):
                raise Refusal("cwd gitdir target does not exist")
            commondir_file = os.path.join(git_dir, "commondir")
            if os.path.lexists(commondir_file):
                raw_common = read_bytes(commondir_file)
                if not raw_common.endswith(b"\n") or b"\0" in raw_common:
                    raise Refusal("invalid cwd git commondir file")
                try:
                    common_text = raw_common[:-1].decode("utf-8")
                except UnicodeDecodeError:
                    raise Refusal("invalid cwd git commondir file")
                if not common_text or "\n" in common_text or "\r" in common_text:
                    raise Refusal("invalid cwd git commondir file")
                common = common_text if os.path.isabs(common_text) else os.path.join(git_dir, common_text)
                return os.path.realpath(common)
            return git_dir
        parent = os.path.dirname(current)
        if parent == current:
            break
        current = parent
    raise Refusal("cwd is not inside a git repository")


def validate_cwd(data, root):
    cwd = data.get("cwd")
    if not isinstance(cwd, str) or not cwd or any(ord(ch) < 32 for ch in cwd) or "\x7f" in cwd:
        raise Refusal("missing or invalid cwd in hook input")
    if not os.path.isabs(cwd):
        raise Refusal("hook cwd must be absolute")
    if not os.path.isdir(cwd):
        raise Refusal("hook cwd is not an existing directory")
    common = git_common_dir_from_cwd(cwd)
    framework_common = os.path.realpath(os.path.join(root, ".git"))
    if common != framework_common:
        raise Refusal("worktree create refused: cwd is not the framework repository (independent project repos are not routed)")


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


def expected_worktree_gitdir(root, name, path):
    admin_root = os.path.join(root, ".git", "worktrees")
    if os.path.islink(admin_root):
        raise Refusal("worktree metadata path is a symlink")
    git_dir = os.path.join(admin_root, name)
    if os.path.islink(git_dir) or not os.path.isdir(git_dir) or os.path.realpath(git_dir) != git_dir:
        raise Refusal("worktree gitdir pointer is missing or invalid")
    dotgit = os.path.join(path, ".git")
    raw = read_bytes(dotgit)
    expected = ("gitdir: %s\n" % git_dir).encode("utf-8")
    if raw != expected:
        raise Refusal("worktree .git pointer does not match the expected gitdir pointer")
    return git_dir


def worktree_git(root, path, name, args, check=True, timeout=None):
    # Never run git -C inside the agent-writable worktree: pass the verified
    # admin gitdir and worktree explicitly so git cannot trust worktree .git.
    git_dir = expected_worktree_gitdir(root, name, path)
    extra = filter_opts_for(root, git_dir, path)
    return _git(args, check=check, extra=extra, timeout=timeout,
                env={"GIT_DIR": git_dir, "GIT_WORK_TREE": path}, cwd=path)


def blob_oid(data, algo):
    digest = hashlib.sha1() if algo == "sha1" else hashlib.sha256()
    digest.update(("blob %d\0" % len(data)).encode("ascii"))
    digest.update(data)
    return digest.hexdigest()


def verify_main_checkout_protected(root, commit):
    if not COMMIT_RE.fullmatch(commit):
        raise Refusal("approved base commit is not a valid commit id")
    algo = "sha1" if len(commit) == 40 else "sha256"
    tree = _git(["-C", root, "ls-tree", "-r", "-z", commit, "--", *PROTECTED_PATHS], check=False)
    if tree.returncode != 0:
        raise Refusal("cannot inspect approved base protected paths")
    entries = {}
    for record in tree.stdout.split("\0"):
        if not record:
            continue
        meta, sep, rel = record.partition("\t")
        parts = meta.split()
        if not sep or len(parts) != 3:
            raise Refusal("invalid approved base protected-path tree entry")
        mode, objtype, oid = parts
        if objtype != "blob" or mode not in ("100644", "100755"):
            raise Refusal("unexpected protected-path type in approved base")
        segments = rel.split("/")
        if not rel or os.path.isabs(rel) or any(seg in ("", ".", "..") for seg in segments):
            raise Refusal("unsafe protected path in approved base")
        entries[rel] = oid
    if not entries:
        raise Refusal("approved base has no protected paths to verify")
    for rel, oid in sorted(entries.items()):
        file_path = os.path.join(root, *rel.split("/"))
        try:
            st = os.lstat(file_path)
        except OSError:
            raise Refusal("approved base protected paths differ from the main checkout")
        if not stat.S_ISREG(st.st_mode) or stat.S_ISLNK(st.st_mode):
            raise Refusal("approved base protected paths differ from the main checkout")
        try:
            with open(file_path, "rb") as handle:
                content = handle.read()
        except OSError:
            raise Refusal("cannot read main checkout protected path")
        if blob_oid(content, algo) != oid:
            raise Refusal("approved base protected paths differ from the main checkout")
    index = _git(["-C", root, "ls-files", "-v", "-z", "--", *PROTECTED_PATHS], check=False)
    if index.returncode != 0:
        raise Refusal("cannot inspect main checkout protected paths")
    for entry in index.stdout.split("\0"):
        if not entry:
            continue
        if len(entry) < 2 or entry[1] != " " or entry[0] != "H":
            raise Refusal("main checkout protected paths have hidden index bits")
    status = git(["-C", root, "status", "--porcelain", "--untracked-files=normal",
                  "--", *PROTECTED_PATHS], check=False)
    if status.returncode != 0:
        raise Refusal("cannot inspect main checkout protected paths")
    if status.stdout.strip():
        raise Refusal("main checkout protected paths have local changes")


def approved_base_commit(root):
    for ref in ("refs/remotes/origin/main", "HEAD"):
        proc = _git(["-C", root, "rev-parse", "--verify", "--quiet", ref + "^{commit}"], check=False)
        if proc.returncode == 0 and proc.stdout.strip():
            commit = proc.stdout.strip()
            verify_main_checkout_protected(root, commit)
            return commit
    raise Refusal("no origin/main or local HEAD commit")


def check_worktree_clean(root, name, path, protected_only=False):
    index = worktree_git(root, path, name, ["ls-files", "-v", "-z"], check=False)
    if index.returncode != 0:
        raise Refusal("cannot inspect worktree index")
    for entry in index.stdout.split("\0"):
        if not entry:
            continue
        if len(entry) < 2 or entry[1] != " " or entry[0] != "H":
            raise Refusal("worktree has hidden index bits; refusing unsafe worktree operation")
    args = ["status", "--porcelain", "--untracked-files=normal"]
    if protected_only:
        args += ["--", *PROTECTED_PATHS]
    status = worktree_git(root, path, name, args, check=False)
    if status.returncode != 0:
        raise Refusal("cannot inspect worktree status")
    if status.stdout.strip():
        if protected_only:
            raise Refusal("worktree has changes in protected paths; refusing reuse")
        raise Refusal("worktree has uncommitted or untracked changes; refusing removal")
    ignored_args = ["ls-files", "--others", "--ignored", "--exclude-standard", "-z"]
    if protected_only:
        ignored_args += ["--", *PROTECTED_PATHS]
    ignored = worktree_git(root, path, name, ignored_args, check=False)
    if ignored.returncode != 0:
        raise Refusal("cannot inspect ignored files")
    if ignored.stdout.replace("\0", "").strip():
        if protected_only:
            raise Refusal("worktree has ignored files in protected paths; refusing reuse")
        raise Refusal("worktree has ignored files; refusing removal")


def protected_reuse_ok(root, branch_ref, base_commit, worktree_path=None, name=None):
    merge_base = _git(["-C", root, "merge-base", base_commit, branch_ref], check=False)
    if merge_base.returncode != 0 or not merge_base.stdout.strip():
        raise Refusal("existing worktree branch is unrelated to the approved base; refusing reuse")
    diff = git(["-C", root, "diff", "--quiet", "--no-ext-diff", "--no-textconv",
                base_commit, branch_ref, "--", *PROTECTED_PATHS], check=False)
    if diff.returncode == 1:
        raise Refusal("existing worktree branch changes protected paths; refusing reuse")
    if diff.returncode != 0:
        raise Refusal("cannot compare existing worktree protected paths")
    if worktree_path:
        if not name:
            raise Refusal("missing worktree name for reuse validation")
        check_worktree_clean(root, name, worktree_path, protected_only=True)


def branch_contained(root, tip, base_commit):
    ancestor = _git(["-C", root, "merge-base", "--is-ancestor", tip, base_commit], check=False)
    if ancestor.returncode == 0:
        return True
    if ancestor.returncode != 1:
        raise Refusal("cannot verify branch containment in the approved base")
    # A squash-merged branch is not an ancestor but its tree equals the base tree.
    tree = _git(["-C", root, "diff", "--quiet", "--no-ext-diff", "--no-textconv",
                 tip, base_commit], check=False)
    if tree.returncode == 0:
        return True
    if tree.returncode != 1:
        raise Refusal("cannot compare branch tree with the approved base")
    return False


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
            ref = run(["-C", root, "rev-parse", "--verify", "--quiet", branch_ref + "^{commit}"])
            if ref is not None and ref.returncode == 0:
                if ref.stdout.strip() != created_tip:
                    notes.append("preserved branch with changed tip " + branch)
                else:
                    proc = run(["-C", root, "update-ref", "-d", branch_ref, created_tip])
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
    validate_cwd(data, root)
    with hook_lock(root):
        base = worktree_base(root, create=True)
        target = os.path.join(base, name)
        branch = "worktree-" + name
        branch_ref = "refs/heads/" + branch
        entries = list_worktrees(root)
        owners = load_owners(root)
        owner = owners.get(name)
        branch_existed = _git(["-C", root, "show-ref", "--verify", "--quiet", branch_ref], check=False).returncode == 0
        registered = any(entry.get("branch") == branch_ref or entry.get("path") == target for entry in entries)
        if owner is not None and not os.path.lexists(target) and not branch_existed and not registered:
            # Ownership entry is stale after manual cleanup; clear it safely under the lock.
            owners.pop(name, None)
            save_owners(root, owners)
            owner = None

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
            base_commit = approved_base_commit(root)
            protected_reuse_ok(root, branch_ref, base_commit, target, name)
            print(target)
            return 0

        if [entry for entry in entries if entry.get("branch") == branch_ref]:
            raise Refusal("branch %s is already checked out in another worktree" % branch)
        if owner is not None and owner != session_id:
            raise Refusal("worktree name is owned by another session")
        base_commit = approved_base_commit(root)
        if branch_existed:
            if owner is None:
                raise Refusal("refusing unowned existing worktree branch: %s" % branch)
            protected_reuse_ok(root, branch_ref, base_commit)

        created_target = False
        created_tip = None
        try:
            if branch_existed:
                git(["-C", root, "worktree", "add", target, branch])
            else:
                git(["-C", root, "worktree", "add", "-b", branch, target, base_commit])
            created_target = True
            tip = _git(["-C", root, "rev-parse", "--verify", "--quiet", branch_ref + "^{commit}"], check=False)
            created_tip = tip.stdout.strip() if tip.returncode == 0 else None
            if os.path.islink(target) or not os.path.isdir(target) or os.path.realpath(target) != target:
                raise Refusal("created worktree path is not a real directory")
            expected_worktree_gitdir(root, name, target)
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

        # Validate the exact worktree gitdir pointer before any worktree git use.
        expected_worktree_gitdir(root, name, path)
        check_worktree_clean(root, name, path)

        base_commit = approved_base_commit(root)
        branch_tip = _git(["-C", root, "rev-parse", "--verify", "--quiet", branch_ref + "^{commit}"], check=False)
        if branch_tip.returncode != 0 or not branch_tip.stdout.strip():
            raise Refusal("managed worktree branch is missing")
        tip = branch_tip.stdout.strip()
        head = worktree_git(root, path, name, ["rev-parse", "--verify", "HEAD"], check=False)
        if head.returncode != 0 or head.stdout.strip() != tip:
            raise Refusal("worktree HEAD does not match the managed branch")
        if not branch_contained(root, tip, base_commit):
            raise Refusal("worktree branch %s has unmerged or unpushed commits; refusing removal" % branch)
        for current, _dirs, _files in os.walk(path, followlinks=False):
            if os.path.ismount(current):
                raise Refusal("worktree contains a mount point; refusing removal")

        if os.path.islink(path) or not os.path.isdir(path) or os.path.realpath(path) != path:
            raise Refusal("worktree path changed before removal")
        expected_worktree_gitdir(root, name, path)
        matches = [entry for entry in list_worktrees(root) if entry.get("path") == path]
        if len(matches) != 1 or matches[0].get("branch") != branch_ref:
            raise Refusal("worktree registration changed before removal")
        git(["-C", root, "worktree", "remove", path])
        if os.path.lexists(path):
            raise Refusal("worktree directory still exists after removal")
        if [entry for entry in list_worktrees(root)
                if entry.get("branch") == branch_ref or entry.get("path") == path]:
            raise Refusal("worktree branch is still registered elsewhere")
        still = _git(["-C", root, "rev-parse", "--verify", "--quiet", branch_ref + "^{commit}"], check=False)
        if still.returncode == 0:
            still_tip = still.stdout.strip()
            if still_tip != tip or not branch_contained(root, still_tip, base_commit):
                owners = load_owners(root)
                owners.pop(name, None)
                save_owners(root, owners)
                raise Refusal("worktree removed but branch %s preserved because it is not safely contained" % branch)
            proc = _git(["-C", root, "update-ref", "-d", branch_ref, still_tip], check=False)
            if proc.returncode != 0:
                owners = load_owners(root)
                owners.pop(name, None)
                save_owners(root, owners)
                raise Refusal("worktree removed but managed branch %s was not deleted" % branch)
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
