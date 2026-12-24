#!/usr/bin/env python3
"""WorktreeCreate/WorktreeRemove hook helper for Claude Code.

Creates isolated git worktrees in the sibling `<framework-root>-worktrees/<name>`
base, outside `.claude` and outside the main checkout, and removes only clean
managed worktrees inside that base. Names and paths are strictly validated;
git is invoked without a shell. Create prints only the worktree path on stdout;
errors go to stderr with a non-zero exit.
"""
import json
import os
import re
import subprocess
import sys

NAME_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}\Z")
MAX_INPUT = 100000
GIT_OPTS = ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "core.pager=cat"]


class Refusal(Exception):
    """A validated refusal returned to Claude Code as a hook failure."""


def git(args, check=True):
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0", LC_ALL="C")
    proc = subprocess.run(
        ["git"] + GIT_OPTS + args,
        capture_output=True,
        text=True,
        timeout=60,
        env=env,
    )
    if check and proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip().splitlines()
        reason = detail[0] if detail else "exit %d" % proc.returncode
        raise Refusal("git %s failed: %s" % (" ".join(args[:2]), reason))
    return proc


def main_root():
    """Return the real main checkout root for the repository containing this script."""
    script_root = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
    proc = git(["-C", script_root, "rev-parse", "--git-common-dir"], check=False)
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


def list_worktrees(root):
    proc = git(["-C", root, "worktree", "list", "--porcelain"])
    entries, current = [], {}
    for line in proc.stdout.splitlines():
        if not line.strip():
            if current:
                entries.append(current)
                current = {}
            continue
        key, sep, value = line.partition(" ")
        if sep:
            current[key] = value
    if current:
        entries.append(current)
    for entry in entries:
        if "worktree" in entry:
            entry["path"] = os.path.realpath(entry["worktree"])
    return entries


def check_event(data, expected):
    event = data.get("hook_event_name")
    if event is not None and event != expected:
        raise Refusal("unexpected hook event name")


def handle_create(data):
    check_event(data, "WorktreeCreate")
    name = validate_name(data.get("name"))
    root = main_root()
    base = worktree_base(root, create=True)
    target = os.path.join(base, name)
    branch = "worktree-" + name
    branch_ref = "refs/heads/" + branch
    entries = list_worktrees(root)

    if os.path.lexists(target):
        if os.path.islink(target) or not os.path.isdir(target):
            raise Refusal("worktree target exists and is not a real directory: %s" % target)
        if os.path.realpath(target) != target:
            raise Refusal("worktree target path contains a symlink")
        matches = [entry for entry in entries if entry.get("path") == target]
        if len(matches) != 1 or matches[0].get("branch") != branch_ref:
            raise Refusal("refusing to reuse unrelated existing directory: %s" % target)
        print(target)
        return 0

    checked_out = [entry for entry in entries if entry.get("branch") == branch_ref]
    if checked_out:
        raise Refusal("branch %s is already checked out in another worktree" % branch)

    if git(["-C", root, "show-ref", "--verify", "--quiet", branch_ref], check=False).returncode == 0:
        git(["-C", root, "worktree", "add", target, branch])
    else:
        origin_main = "refs/remotes/origin/main"
        has_origin = git(
            ["-C", root, "rev-parse", "--verify", "--quiet", origin_main + "^{commit}"], check=False
        ).returncode == 0
        if has_origin:
            base_ref = origin_main
        else:
            if git(["-C", root, "rev-parse", "--verify", "--quiet", "HEAD^{commit}"], check=False).returncode != 0:
                raise Refusal("no origin/main or local HEAD commit to branch from")
            base_ref = "HEAD"
        git(["-C", root, "worktree", "add", "-b", branch, target, base_ref])

    if os.path.islink(target) or not os.path.isdir(target) or os.path.realpath(target) != target:
        raise Refusal("created worktree path is not a real directory")
    matches = [entry for entry in list_worktrees(root) if entry.get("path") == target]
    if len(matches) != 1 or matches[0].get("branch") != branch_ref:
        raise Refusal("created worktree is not registered as expected")
    print(target)
    return 0


def handle_remove(data):
    check_event(data, "WorktreeRemove")
    path = data.get("worktree_path")
    if not isinstance(path, str) or not path or any(ord(ch) < 32 for ch in path) or "\x7f" in path:
        raise Refusal("invalid worktree path")
    if not os.path.isabs(path) or os.path.normpath(path) != path:
        raise Refusal("worktree path must be normalized and absolute")
    root = main_root()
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
    entries = list_worktrees(root)
    matches = [entry for entry in entries if entry.get("path") == path]
    if len(matches) != 1 or matches[0].get("branch") != branch_ref:
        raise Refusal("refusing removal of a worktree not managed at the approved base")

    status = git(["-C", path, "status", "--porcelain", "--untracked-files=normal"], check=False)
    if status.returncode != 0:
        raise Refusal("cannot inspect worktree status")
    if status.stdout.strip():
        raise Refusal("worktree has uncommitted or untracked changes; refusing removal")
    for current, _dirs, _files in os.walk(path, followlinks=False):
        if os.path.ismount(current):
            raise Refusal("worktree contains a mount point; refusing removal")

    git(["-C", root, "worktree", "remove", path])
    if os.path.lexists(path):
        raise Refusal("worktree directory still exists after removal")
    still_used = [
        entry for entry in list_worktrees(root)
        if entry.get("branch") == branch_ref or entry.get("path") == path
    ]
    if still_used:
        raise Refusal("worktree branch is still registered elsewhere")
    if git(["-C", root, "show-ref", "--verify", "--quiet", branch_ref], check=False).returncode == 0:
        git(["-C", root, "branch", "-D", branch])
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
    action = sys.argv[1] if len(sys.argv) == 2 else ""
    try:
        data = read_payload()
        if action == "create":
            return handle_create(data)
        if action == "remove":
            return handle_remove(data)
        raise Refusal("usage: claude-worktree-hook.py create|remove")
    except Refusal as exc:
        print("claude-worktree-hook: %s" % exc, file=sys.stderr)
        return 1
    except subprocess.TimeoutExpired:
        print("claude-worktree-hook: git command timed out", file=sys.stderr)
        return 1
    except OSError as exc:
        print("claude-worktree-hook: filesystem error: %s" % (exc.strerror or "operation failed"), file=sys.stderr)
        return 1
    except Exception as exc:  # fail closed, without leaking values
        print("claude-worktree-hook: unexpected error: %s" % type(exc).__name__, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
