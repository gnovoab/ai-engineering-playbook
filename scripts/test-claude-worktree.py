#!/usr/bin/env python3
"""Behavioural tests for scripts/claude-worktree-hook.py (Claude WorktreeCreate/Remove helper)."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HELPER_SRC = Path(__file__).resolve().parent / "claude-worktree-hook.py"
GIT = ["git", "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "core.pager=cat"]
ENV = dict(os.environ, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_SYSTEM="/dev/null",
           GIT_TERMINAL_PROMPT="0", LC_ALL="C")


def git(cwd, *args, check=True):
    proc = subprocess.run(GIT + list(args), cwd=str(cwd), capture_output=True, text=True, env=ENV, timeout=60)
    if check and proc.returncode != 0:
        raise RuntimeError("git %r failed: %s" % (args, proc.stderr.strip()))
    return proc


def make_repo(parent, name="repo"):
    repo = Path(parent) / name
    repo.mkdir()
    git(repo, "init", "-q", "-b", "main")
    git(repo, "config", "user.name", "Test")
    git(repo, "config", "user.email", "test@example.com")
    (repo / "scripts").mkdir()
    shutil.copy2(HELPER_SRC, repo / "scripts" / "claude-worktree-hook.py")
    (repo / "scripts" / "claude-worktree-hook.py").chmod(0o755)
    (repo / ".claude").mkdir()
    (repo / ".claude" / "settings.json").write_text("{}\n")
    (repo / "AGENTS.md").write_text("# test\n")
    (repo / "agents").mkdir()
    (repo / "agents" / "test.md").write_text("agent\n")
    (repo / "file.txt").write_text("base\n")
    git(repo, "add", ".")
    git(repo, "commit", "-qm", "base")
    return repo


def hook(repo, action, payload):
    raw = payload if isinstance(payload, str) else json.dumps(payload)
    return subprocess.run(
        [sys.executable, "-B", "-I", str(repo / "scripts" / "claude-worktree-hook.py"), action],
        cwd=str(repo), input=raw, capture_output=True, text=True, env=ENV, timeout=60,
    )


def create(repo, name):
    return hook(repo, "create", {"session_id": "s", "cwd": str(repo),
                                 "hook_event_name": "WorktreeCreate", "name": name})


def remove(repo, path):
    return hook(repo, "remove", {"session_id": "s", "cwd": str(repo),
                                 "hook_event_name": "WorktreeRemove", "worktree_path": str(path)})


def expect_create_ok(repo, name):
    p = create(repo, name)
    target = str(Path(str(repo) + "-worktrees") / name)
    assert p.returncode == 0, (name, p.returncode, p.stderr)
    assert p.stderr == "", (name, p.stderr)
    assert p.stdout == target + "\n", (name, p.stdout, target)
    assert Path(target).is_dir() and not Path(target).is_symlink()
    assert not str(Path(target)).startswith(str(repo) + os.sep)
    return Path(target)


def expect_create_fail(repo, name):
    p = create(repo, name)
    assert p.returncode != 0, ("accepted name", name)
    assert p.stdout == "", ("stdout on failure", name, p.stdout)
    assert p.stderr.strip(), ("missing stderr", name)
    return p


def expect_remove_fail(repo, path, needle=None):
    p = remove(repo, path)
    assert p.returncode != 0, ("accepted removal", path)
    assert p.stdout == "", ("stdout on removal failure", path, p.stdout)
    assert p.stderr.strip(), ("missing stderr", path)
    if needle:
        assert needle in p.stderr, (needle, p.stderr)
    return p


def test_invalid_names_and_input(tmp):
    repo = make_repo(tmp, "invalid")
    base = Path(str(repo) + "-worktrees")
    for name in ("../escape", "/abs/name", "a/b", "", ".", "..", "-lead", "has space", "x\ny",
                 "a..b", "foo.", "foo.lock", "a" * 65, "x\\y", "x\x00y"):
        expect_create_fail(repo, name)
    assert not base.exists() or not any(base.iterdir())
    for raw in ("not json", [], '{"hook_event_name":"WorktreeCreate"}'):
        p = hook(repo, "create", raw)
        assert p.returncode != 0 and p.stdout == "" and p.stderr.strip()
    p = hook(repo, "create", {"hook_event_name": "WorktreeRemove", "name": "x"})
    assert p.returncode != 0 and p.stdout == ""
    p = hook(repo, "remove", {"hook_event_name": "WorktreeCreate", "worktree_path": str(repo)})
    assert p.returncode != 0 and p.stdout == ""


def test_create_fallback_head_and_origin_main(tmp):
    repo = make_repo(tmp, "branchbase")
    head_initial = git(repo, "rev-parse", "HEAD").stdout.strip()
    wt = expect_create_ok(repo, "fallback")
    assert git(wt, "rev-parse", "HEAD").stdout.strip() == head_initial
    assert git(wt, "branch", "--show-current").stdout.strip() == "worktree-fallback"
    assert (wt / ".claude" / "settings.json").exists() and (wt / "AGENTS.md").exists()
    git(repo, "branch", "worktree-existing", head_initial)
    (repo / "file.txt").write_text("second\n")
    git(repo, "commit", "-qam", "second")
    second = git(repo, "rev-parse", "HEAD").stdout.strip()
    git(repo, "update-ref", "refs/remotes/origin/main", head_initial)
    fresh = expect_create_ok(repo, "fresh")
    assert git(fresh, "rev-parse", "HEAD").stdout.strip() == head_initial != second
    reused = expect_create_ok(repo, "existing")
    assert git(reused, "rev-parse", "HEAD").stdout.strip() == head_initial
    assert git(reused, "branch", "--show-current").stdout.strip() == "worktree-existing"
    # Reopening the same managed name returns the same path without resetting work.
    (wt / "scratch.txt").write_text("keep\n")
    assert create(repo, "fallback").stdout == str(wt) + "\n"
    assert (wt / "scratch.txt").read_text() == "keep\n"


def test_existing_unrelated_paths_and_branches(tmp):
    repo = make_repo(tmp, "collisions")
    expect_create_ok(repo, "seed")
    base = Path(str(repo) + "-worktrees")
    unrelated = base / "unrelated"
    unrelated.mkdir()
    (unrelated / "keep.txt").write_text("keep\n")
    expect_create_fail(repo, "unrelated")
    assert (unrelated / "keep.txt").read_text() == "keep\n"
    os.symlink(tmp, base / "linked")
    expect_create_fail(repo, "linked")
    os.symlink(tmp, base / "linked-existing")
    expect_create_fail(repo, "linked-existing")
    git(repo, "branch", "worktree-shared")
    git(repo, "worktree", "add", "-q", str(base / "othername"), "worktree-shared")
    expect_create_fail(repo, "shared")
    assert (base / "othername").is_dir()
    # A symlinked worktree base is refused.
    repo2 = make_repo(tmp, "symlinkbase")
    outside = Path(tmp) / "outside"
    outside.mkdir()
    os.symlink(outside, Path(str(repo2) + "-worktrees"))
    expect_create_fail(repo2, "x")
    assert not any(outside.iterdir())


def test_remove_safety(tmp):
    repo = make_repo(tmp, "removal")
    base = Path(str(repo) + "-worktrees")
    wt = expect_create_ok(repo, "clean")
    p = remove(repo, wt)
    assert p.returncode == 0 and p.stdout == "" and p.stderr == "", (p.returncode, p.stdout, p.stderr)
    assert not wt.exists()
    assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-clean", check=False).returncode != 0
    assert str(wt) not in git(repo, "worktree", "list", "--porcelain").stdout

    for dirty_name, action in (("untracked", lambda path: (path / "extra.txt").write_text("x\n")),
                               ("modified", lambda path: (path / "file.txt").write_text("changed\n"))):
        path = expect_create_ok(repo, dirty_name)
        action(path)
        expect_remove_fail(repo, path, "changes")
        assert path.is_dir()
        assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-" + dirty_name, check=False).returncode == 0

    expect_create_ok(repo, "outside")
    expect_remove_fail(repo, repo, "outside")
    expect_remove_fail(repo, base / ".." / repo.name, "normalized")
    expect_remove_fail(repo, base, "outside")
    other = Path(tmp) / "other"
    other.mkdir()
    expect_remove_fail(repo, other, "outside")
    os.symlink(other, base / "symlinked")
    expect_remove_fail(repo, base / "symlinked", "symlink")
    assert other.is_dir()
    git(repo, "branch", "feature/bridge")
    bridge = base / "bridge"
    git(repo, "worktree", "add", "-q", str(bridge), "feature/bridge")
    expect_remove_fail(repo, bridge, "not managed")
    assert bridge.is_dir()


def main():
    source = HELPER_SRC.read_text()
    assert "shell=True" not in source and "os.system" not in source
    tests = [test_invalid_names_and_input, test_create_fallback_head_and_origin_main,
             test_existing_unrelated_paths_and_branches, test_remove_safety]
    try:
        for test in tests:
            with tempfile.TemporaryDirectory(prefix="claude-worktree-test-") as tmp:
                test(Path(os.path.realpath(tmp)))
    except AssertionError as exc:
        print("test-claude-worktree FAIL: %s" % (exc,), file=sys.stderr)
        return 1
    print("test-claude-worktree OK: %d cases" % len(tests))
    return 0


if __name__ == "__main__":
    sys.exit(main())
