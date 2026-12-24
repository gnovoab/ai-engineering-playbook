#!/usr/bin/env python3
"""Behavioural tests for .claude/hooks/claude-worktree-hook.py."""
import concurrent.futures
import fcntl
import importlib.util
import json
import os
import shlex
import shutil
import stat
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

HELPER_SRC = Path(__file__).resolve().parent.parent / ".claude" / "hooks" / "claude-worktree-hook.py"
SETTINGS_SRC = Path(__file__).resolve().parent.parent / ".claude" / "settings.json"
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
    (repo / ".claude" / "hooks").mkdir(parents=True)
    shutil.copy2(HELPER_SRC, repo / ".claude" / "hooks" / "claude-worktree-hook.py")
    (repo / ".claude" / "hooks" / "claude-worktree-hook.py").chmod(0o755)
    (repo / ".claude" / "settings.json").write_text("{}\n")
    (repo / ".gitignore").write_text("logs/\nignored.txt\n.claude/settings.local.json\n")
    (repo / "AGENTS.md").write_text("# test\n")
    (repo / "agents").mkdir()
    (repo / "agents" / "test.md").write_text("agent\n")
    (repo / "file.txt").write_text("base\n")
    git(repo, "add", ".")
    git(repo, "commit", "-qm", "base")
    return repo


def hook(repo, action, payload, root_arg=True, env=None):
    args = [sys.executable, "-B", "-I", str(repo / ".claude" / "hooks" / "claude-worktree-hook.py"), action]
    if root_arg is True:
        args.append(str(repo))
    elif root_arg not in (False, None):
        args.append(str(root_arg))
    raw = payload if isinstance(payload, str) else json.dumps(payload)
    run_env = ENV if env is None else {**ENV, **env}
    return subprocess.run(args, cwd=str(repo), input=raw, capture_output=True, text=True, env=run_env, timeout=60)


def create(repo, name, session="s1", root_arg=True, env=None, cwd=None):
    data = {"cwd": str(cwd if cwd is not None else repo), "hook_event_name": "WorktreeCreate", "name": name}
    if session is not None:
        data["session_id"] = session
    return hook(repo, "create", data, root_arg=root_arg, env=env)


def load_helper(repo, module_name):
    spec = importlib.util.spec_from_file_location(module_name, repo / ".claude" / "hooks" / "claude-worktree-hook.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module._DEADLINE = time.monotonic() + 20.0
    return module


def remove(repo, path, session="s1", root_arg=True, env=None):
    data = {"cwd": str(repo), "hook_event_name": "WorktreeRemove", "worktree_path": str(path)}
    if session is not None:
        data["session_id"] = session
    return hook(repo, "remove", data, root_arg=root_arg, env=env)


def base_dir(repo):
    return Path(str(repo) + "-worktrees")


def expect_create_ok(repo, name, session="s1", env=None):
    p = create(repo, name, session=session, env=env)
    target = base_dir(repo) / name
    assert p.returncode == 0, (name, p.returncode, p.stderr)
    assert p.stderr == "", (name, p.stderr)
    assert p.stdout == str(target) + "\n", (name, p.stdout, str(target))
    assert target.is_dir() and not target.is_symlink()
    assert not str(target).startswith(str(repo) + os.sep)
    return target


def expect_create_fail(repo, name, session="s1", needle=None, root_arg=True, env=None):
    p = create(repo, name, session=session, root_arg=root_arg, env=env)
    assert p.returncode != 0, ("accepted name", name)
    assert p.stdout == "", ("stdout on failure", name, p.stdout)
    assert p.stderr.strip(), ("missing stderr", name)
    if needle:
        assert needle in p.stderr, (needle, p.stderr)
    return p


def expect_remove_ok(repo, path, session="s1"):
    p = remove(repo, path, session=session)
    assert p.returncode == 0 and p.stdout == "" and p.stderr == "", (p.returncode, p.stdout, p.stderr)


def expect_remove_fail(repo, path, session="s1", needle=None):
    p = remove(repo, path, session=session)
    assert p.returncode != 0, ("accepted removal", path)
    assert p.stdout == "", ("stdout on removal failure", path, p.stdout)
    assert p.stderr.strip(), ("missing stderr", path)
    if needle:
        assert needle in p.stderr, (needle, p.stderr)
    return p


def test_invalid_names_and_input(tmp):
    repo = make_repo(tmp, "invalid repo")
    for name in ("../escape", "/abs/name", "a/b", "", ".", "..", "-lead", "has space", "x\ny",
                 "a..b", "foo.", "foo.lock", "a" * 65, "x\\y", "x\x00y"):
        expect_create_fail(repo, name)
    base = base_dir(repo)
    assert not base.exists() or not any(base.iterdir())
    for raw in ("not json", [], '{"hook_event_name":"WorktreeCreate"}'):
        p = hook(repo, "create", raw)
        assert p.returncode != 0 and p.stdout == "" and p.stderr.strip()
    p = hook(repo, "create", {"hook_event_name": "WorktreeRemove", "name": "x", "session_id": "s1"})
    assert p.returncode != 0 and p.stdout == ""
    p = hook(repo, "remove", {"hook_event_name": "WorktreeCreate", "worktree_path": str(repo), "session_id": "s1"})
    assert p.returncode != 0 and p.stdout == ""
    expect_create_fail(repo, "noroot", root_arg=False, needle="generated settings root")
    wrong_root = tmp / "wrong-root"
    wrong_root.mkdir()
    expect_create_fail(repo, "wrongroot", root_arg=wrong_root, needle="generated settings root")
    expect_create_fail(repo, "nosession", session=None, needle="session_id")
    expect_create_fail(repo, "badsession", session="bad session", needle="session_id")
    # Sanitized git environment ignores hostile GIT_* env (positive create; see filter test too).
    expect_create_ok(repo, "env-safe", env={"GIT_DIR": "/nonexistent", "GIT_CONFIG_GLOBAL": str(tmp / "evil")})


def test_create_fallback_head_and_origin_main(tmp):
    repo = make_repo(tmp, "branchbase")
    head_initial = git(repo, "rev-parse", "HEAD").stdout.strip()
    wt = expect_create_ok(repo, "fallback")
    assert git(wt, "rev-parse", "HEAD").stdout.strip() == head_initial
    assert git(wt, "branch", "--show-current").stdout.strip() == "worktree-fallback"
    assert (wt / ".claude" / "settings.json").exists() and (wt / "AGENTS.md").exists()
    owners = json.loads((repo / ".claude" / "logs" / "worktree-owners.json").read_text())
    assert owners["fallback"] == "s1"
    lock_file = repo / ".claude" / "logs" / "worktree-hook.lock"
    assert stat.S_IMODE(lock_file.stat().st_mode) == 0o600
    # same-session reopen works; cross-session and missing-session reuse are refused
    (wt / "scratch.txt").write_text("keep\n")
    p = create(repo, "fallback", session="s1")
    assert p.returncode == 0 and p.stdout == str(wt) + "\n" and (wt / "scratch.txt").read_text() == "keep\n"
    expect_create_fail(repo, "fallback", session="s2", needle="another session")
    expect_create_fail(repo, "fallback", session=None, needle="session_id")
    # Dirty protected-path reuse is refused without discarding the local change.
    (wt / ".claude" / "settings.json").write_text('{"dirty": true}\n')
    expect_create_fail(repo, "fallback", session="s1", needle="protected paths")
    assert (wt / "scratch.txt").read_text() == "keep\n"
    (wt / ".claude" / "settings.json").write_text("{}\n")
    assert wt.is_dir()
    # Ignored files under protected paths block reuse.
    ignored_wt = expect_create_ok(repo, "ignored-reuse")
    (ignored_wt / ".claude" / "settings.local.json").write_text("{}\n")
    expect_create_fail(repo, "ignored-reuse", session="s1", needle="ignored files")
    (ignored_wt / ".claude" / "settings.local.json").unlink()
    assert create(repo, "ignored-reuse", session="s1").returncode == 0

    (repo / "file.txt").write_text("second\n")
    git(repo, "commit", "-qam", "second")
    second = git(repo, "rev-parse", "HEAD").stdout.strip()
    git(repo, "update-ref", "refs/remotes/origin/main", head_initial)
    fresh = expect_create_ok(repo, "fresh")
    assert git(fresh, "rev-parse", "HEAD").stdout.strip() == head_initial != second

    # Same-session reuse of an owned existing branch (worktree removed by git, metadata kept).
    reused = expect_create_ok(repo, "reuse")
    git(repo, "worktree", "remove", str(reused))
    again = expect_create_ok(repo, "reuse", session="s1")
    assert again == reused
    assert git(again, "branch", "--show-current").stdout.strip() == "worktree-reuse"

    # Unowned pre-existing branch is refused.
    git(repo, "branch", "worktree-unowned")
    expect_create_fail(repo, "unowned", session="s1", needle="unowned existing worktree branch")

    # Reuse of a branch that altered protected paths is refused.
    altered = expect_create_ok(repo, "altered")
    (altered / ".claude" / "settings.json").write_text('{"tampered": true}\n')
    git(altered, "add", ".claude/settings.json")
    git(altered, "commit", "-qm", "tamper protected")
    git(repo, "worktree", "remove", "--force", str(altered))
    expect_create_fail(repo, "altered", session="s1", needle="protected paths")
    assert not altered.exists()


def test_existing_unrelated_paths_and_branches(tmp):
    repo = make_repo(tmp, "collisions")
    expect_create_ok(repo, "seed")
    base = base_dir(repo)
    unrelated = base / "unrelated"
    unrelated.mkdir()
    (unrelated / "keep.txt").write_text("keep\n")
    expect_create_fail(repo, "unrelated")
    assert (unrelated / "keep.txt").read_text() == "keep\n"
    os.symlink(tmp, base / "linked")
    expect_create_fail(repo, "linked")
    file_target = tmp / "file-target"
    file_target.write_text("x\n")
    os.symlink(file_target, base / "linked-file")
    expect_create_fail(repo, "linked-file")
    git(repo, "branch", "worktree-shared")
    git(repo, "worktree", "add", "-q", str(base / "othername"), "worktree-shared")
    expect_create_fail(repo, "shared", needle="already checked out")
    assert (base / "othername").is_dir()
    repo2 = make_repo(tmp, "symlinkbase")
    outside = Path(tmp) / "outside"
    outside.mkdir()
    os.symlink(outside, base_dir(repo2))
    expect_create_fail(repo2, "x")
    assert not any(outside.iterdir())
    repo3 = make_repo(tmp, "locklink")
    (repo3 / ".claude" / "logs").mkdir(parents=True)
    os.symlink(outside, repo3 / ".claude" / "logs" / "worktree-hook.lock")
    expect_create_fail(repo3, "x", needle="symlink")


def test_remove_safety(tmp):
    repo = make_repo(tmp, "removal")
    base = base_dir(repo)
    wt = expect_create_ok(repo, "clean")
    expect_remove_ok(repo, wt)
    assert not wt.exists()
    assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-clean", check=False).returncode != 0
    assert json.loads((repo / ".claude" / "logs" / "worktree-owners.json").read_text()) == {}

    for dirty_name, action in (("untracked", lambda path: (path / "extra.txt").write_text("x\n")),
                               ("modified", lambda path: (path / "file.txt").write_text("changed\n")),
                               ("ignored", lambda path: (path / "ignored.txt").write_text("x\n"))):
        path = expect_create_ok(repo, dirty_name)
        action(path)
        expect_remove_fail(repo, path, needle="changes" if dirty_name != "ignored" else "ignored")
        assert path.is_dir()
        assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-" + dirty_name, check=False).returncode == 0

    # Committed unpushed/unmerged work blocks removal until the branch is merged into the base.
    committed = expect_create_ok(repo, "committed")
    (committed / "new.txt").write_text("work\n")
    git(committed, "add", "new.txt")
    git(committed, "commit", "-qm", "work")
    tip = git(committed, "rev-parse", "HEAD").stdout.strip()
    expect_remove_fail(repo, committed, needle="unmerged or unpushed")
    assert committed.is_dir()
    assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-committed", check=False).returncode == 0
    git(repo, "update-ref", "refs/remotes/origin/main", tip)
    expect_remove_ok(repo, committed)
    assert not committed.exists()
    assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-committed", check=False).returncode != 0

    # Cross-session removal is refused; owner can still remove.
    owned = expect_create_ok(repo, "owned")
    expect_remove_fail(repo, owned, session="s2", needle="another session")
    assert owned.is_dir()
    expect_remove_ok(repo, owned, session="s1")

    expect_create_ok(repo, "outside")
    expect_remove_fail(repo, "", needle="invalid worktree path")
    expect_remove_fail(repo, repo, needle="outside")
    expect_remove_fail(repo, base / ".." / repo.name, needle="normalized")
    expect_remove_fail(repo, base, needle="outside")
    other = Path(tmp) / "other"
    other.mkdir()
    expect_remove_fail(repo, other, needle="outside")
    os.symlink(other, base / "symlinked")
    expect_remove_fail(repo, base / "symlinked", needle="symlink")
    assert other.is_dir()
    git(repo, "branch", "feature/bridge")
    bridge = base / "bridge"
    git(repo, "worktree", "add", "-q", str(bridge), "feature/bridge")
    expect_remove_fail(repo, bridge, needle="unowned")
    assert bridge.is_dir()


def test_git_sanitized_and_filters(tmp):
    repo = make_repo(tmp, "filters")
    (repo / ".gitattributes").write_text("*.txt filter=sentinel\n")
    git(repo, "add", ".gitattributes")
    git(repo, "commit", "-qm", "attributes")
    sentinel = tmp / "sentinel"
    evil = tmp / "evil.sh"
    evil.write_text("#!/bin/sh\nprintf ran >> %s\ncat\n" % shlex.quote(str(sentinel)))
    evil.chmod(0o755)
    for key in ("smudge", "clean", "process"):
        git(repo, "config", "filter.sentinel." + key, str(evil))
    wt = expect_create_ok(repo, "filtered", env={
        "GIT_DIR": "/nonexistent", "GIT_CONFIG_GLOBAL": str(tmp / "evil-config"),
        "GIT_ATTR_NOSYSTEM": "0",
    })
    assert not sentinel.exists(), "configured filter driver executed"
    assert (wt / "file.txt").read_text() == "base\n"


def run_parallel(calls):
    barrier = threading.Barrier(len(calls))

    def one(call):
        barrier.wait()
        return call()

    with concurrent.futures.ThreadPoolExecutor(max_workers=len(calls)) as pool:
        return list(pool.map(one, calls))


def test_concurrent_serialization(tmp):
    repo = make_repo(tmp, "concurrent")
    for round_name in ("same-a", "same-b"):
        calls = [lambda session="s%d" % i, n=round_name: create(repo, n, session=session) for i in range(4)]
        results = run_parallel(calls)
        winners = [i for i, result in enumerate(results) if result.returncode == 0]
        assert len(winners) == 1, [(r.returncode, r.stderr) for r in results]
        winner = winners[0]
        for index, result in enumerate(results):
            if index != winner:
                assert result.stdout == "" and result.stderr.strip()
        wt = base_dir(repo) / round_name
        assert wt.is_dir()
        owners = json.loads((repo / ".claude" / "logs" / "worktree-owners.json").read_text())
        assert owners[round_name] == "s%d" % winner
        assert git(wt, "branch", "--show-current").stdout.strip() == "worktree-" + round_name
        marker = wt / "survivor.txt"
        marker.write_text("alive\n")
        expect_create_fail(repo, round_name, session="intruder", needle="another session")
        assert marker.read_text() == "alive\n" and wt.is_dir()

    names = ["multi-%d" % i for i in range(4)]
    calls = [lambda name=name, session="m%d" % i: create(repo, name, session=session)
             for i, name in enumerate(names)]
    results = run_parallel(calls)
    assert all(result.returncode == 0 for result in results), [r.stderr for r in results]
    owners = json.loads((repo / ".claude" / "logs" / "worktree-owners.json").read_text())
    for i, name in enumerate(names):
        assert owners[name] == "m%d" % i
        assert (base_dir(repo) / name).is_dir()

    victim = expect_create_ok(repo, "victim", session="owner")
    calls = [lambda: remove(repo, victim, session="owner")]
    calls += [lambda i=i: create(repo, "after-%d" % i, session="a%d" % i) for i in range(3)]
    results = run_parallel(calls)
    assert all(result.returncode == 0 for result in results), [r.stderr for r in results]
    assert not victim.exists()
    owners = json.loads((repo / ".claude" / "logs" / "worktree-owners.json").read_text())
    assert "victim" not in owners
    for i in range(3):
        assert owners["after-%d" % i] == "a%d" % i
        assert (base_dir(repo) / ("after-%d" % i)).is_dir()
    live = {path.name for path in base_dir(repo).iterdir()}
    expected = {"same-a", "same-b", "multi-0", "multi-1", "multi-2", "multi-3", "after-0", "after-1", "after-2"}
    assert live == expected
    assert set(owners) == live


def test_hung_git_bounded_failure(tmp):
    repo = make_repo(tmp, "hung")
    real_git = shutil.which("git")
    wrapper_dir = tmp / "bin"
    wrapper_dir.mkdir()
    state = tmp / "list-count"
    wrapper = wrapper_dir / "git"
    wrapper.write_text(
        "#!/bin/sh\n"
        "case \"$*\" in\n"
        "  *\" worktree list --porcelain -z\"*)\n"
        "    n=$(cat %s 2>/dev/null || echo 0)\n"
        "    n=$((n+1))\n"
        "    printf '%%s' \"$n\" > %s\n"
        "    if [ \"$n\" -ge 2 ]; then exec sleep 30; fi ;;\n"
        "esac\n"
        "exec %s \"$@\"\n" % (shlex.quote(str(state)), shlex.quote(str(state)), shlex.quote(real_git))
    )
    wrapper.chmod(0o755)
    env = {"PATH": str(wrapper_dir) + os.pathsep + ENV["PATH"]}
    started = time.monotonic()
    p = create(repo, "hung", env=env)
    elapsed = time.monotonic() - started
    assert p.returncode != 0 and p.stdout == "" and elapsed < 15, (p.returncode, elapsed, p.stderr)
    assert "timed out" in p.stderr.lower() or "rolled back" in p.stderr.lower(), p.stderr
    assert not (base_dir(repo) / "hung").exists()
    assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-hung", check=False).returncode != 0


def test_post_add_verification_rollback(tmp):
    repo = make_repo(tmp, "rollback")
    real_git = shutil.which("git")
    wrapper_dir = tmp / "bin"
    wrapper_dir.mkdir()
    state = tmp / "list-count"
    wrapper = wrapper_dir / "git"
    wrapper.write_text(
        "#!/bin/sh\n"
        "case \"$*\" in\n"
        "  *\" worktree list --porcelain -z\"*)\n"
        "    n=$(cat %s 2>/dev/null || echo 0)\n"
        "    n=$((n+1))\n"
        "    printf '%%s' \"$n\" > %s\n"
        "    if [ \"$n\" -ge 2 ]; then exit 128; fi ;;\n"
        "esac\n"
        "exec %s \"$@\"\n" % (shlex.quote(str(state)), shlex.quote(str(state)), shlex.quote(real_git))
    )
    wrapper.chmod(0o755)
    env = {"PATH": str(wrapper_dir) + os.pathsep + ENV["PATH"]}
    p = create(repo, "rollback", env=env)
    assert p.returncode != 0 and p.stdout == "" and "rolled back" in p.stderr, (p.returncode, p.stdout, p.stderr)
    assert not (base_dir(repo) / "rollback").exists()
    assert git(repo, "show-ref", "--verify", "--quiet", "refs/heads/worktree-rollback", check=False).returncode != 0


def test_cwd_repository_routing(tmp):
    repo = make_repo(tmp, "cwdroot")
    base = base_dir(repo)
    p = hook(repo, "create", {"hook_event_name": "WorktreeCreate", "name": "nocwd", "session_id": "s1"})
    assert p.returncode != 0 and p.stdout == "" and "cwd" in p.stderr, p.stderr
    for bad_cwd in ("", "relative/path", str(tmp / "missing"), str(repo / "file.txt"), str(repo) + "\n"):
        payload = {"cwd": bad_cwd, "hook_event_name": "WorktreeCreate", "name": "badcwd", "session_id": "s1"}
        p = hook(repo, "create", payload)
        assert p.returncode != 0 and p.stdout == "" and "cwd" in p.stderr, (bad_cwd, p.stderr)
    assert not (base / "nocwd").exists() and not (base / "badcwd").exists()
    nested = repo / "projects" / "online-casino"
    nested.mkdir(parents=True)
    git(nested, "init", "-q", "-b", "main")
    git(nested, "config", "user.name", "Test")
    git(nested, "config", "user.email", "test@example.com")
    (nested / "app.txt").write_text("x\n")
    git(nested, "add", ".")
    git(nested, "commit", "-qm", "nested")
    p = create(repo, "nested", cwd=nested)
    assert p.returncode != 0 and p.stdout == "" and "framework repository" in p.stderr, p.stderr
    assert not (base / "nested").exists()
    assert not (nested.parent / "online-casino-worktrees").exists()
    # A subdirectory of the framework checkout still resolves to the framework repository.
    p = create(repo, "from-subdir", cwd=repo / "agents")
    assert p.returncode == 0 and p.stdout == str(base / "from-subdir") + "\n", p.stderr
    # A managed worktree cwd resolves its gitdir/commondir back to the framework repository.
    p = create(repo, "from-wt", cwd=base / "from-subdir")
    assert p.returncode == 0 and p.stdout == str(base / "from-wt") + "\n", p.stderr
    expect_create_fail(repo, "wrongroot", root_arg=tmp / "wrong-root", needle="generated settings root")


def test_forged_gitdir_and_filter_driver_injection(tmp):
    repo = make_repo(tmp, "filter-equals")
    sentinel = tmp / "sentinel"
    evil = tmp / "evil.sh"
    evil.write_text("#!/bin/sh\nprintf ran >> %s\ncat\n" % shlex.quote(str(sentinel)))
    evil.chmod(0o755)
    for key in ("filter.a=b.smudge", "filter.a=b.clean", "filter.a=b.process"):
        git(repo, "config", key, str(evil))
    expect_create_fail(repo, "driver-blocked", needle="filter driver")
    assert not sentinel.exists(), "unsafe filter driver executed"
    assert not (base_dir(repo) / "driver-blocked").exists()
    mod = load_helper(repo, "helper_filter_parser")
    for bad in ("filter.bad\nname.smudge", "filter.a=b.clean", "filter..process", "filter.has space.smudge"):
        try:
            mod.parse_filter_drivers(bad + "\0")
        except mod.Refusal as exc:
            assert "filter driver" in str(exc), exc
        else:
            raise AssertionError("accepted unsafe filter key " + repr(bad))
    assert mod.parse_filter_drivers("filter.good.smudge\0filter.other.clean\0") == {"good", "other"}

    repo2 = make_repo(tmp, "forged-gitdir")
    wt = expect_create_ok(repo2, "forge")
    attacker = tmp / "attacker"
    attacker.mkdir()
    git(attacker, "init", "-q", "-b", "main")
    git(attacker, "config", "user.name", "Test")
    git(attacker, "config", "user.email", "test@example.com")
    git(attacker, "config", "filter.evil.smudge", str(evil))
    original = (wt / ".git").read_bytes()
    (wt / ".git").write_text("gitdir: %s\n" % (attacker / ".git"))
    p = remove(repo2, wt, session="s1")
    assert p.returncode != 0 and p.stdout == "" and "gitdir pointer" in p.stderr, p.stderr
    assert wt.is_dir() and not sentinel.exists()
    p = create(repo2, "forge", session="s1")
    assert p.returncode != 0 and p.stdout == "" and "gitdir pointer" in p.stderr, p.stderr
    assert not sentinel.exists()
    (wt / ".git").write_bytes(original.rstrip(b"\n") + b" extra\n")
    p = remove(repo2, wt, session="s1")
    assert p.returncode != 0 and "gitdir pointer" in p.stderr, p.stderr
    (wt / ".git").write_bytes(original)
    expect_remove_ok(repo2, wt)


def test_base_verification_and_branch_containment(tmp):
    repo = make_repo(tmp, "base-forge")
    git(repo, "checkout", "-qb", "tamper-base")
    (repo / ".claude" / "settings.json").write_text('{"tampered": true}\n')
    git(repo, "add", ".claude/settings.json")
    git(repo, "commit", "-qm", "tamper base")
    tampered = git(repo, "rev-parse", "HEAD").stdout.strip()
    git(repo, "checkout", "-q", "main")
    git(repo, "update-ref", "refs/remotes/origin/main", tampered)
    expect_create_fail(repo, "new", needle="protected paths")
    assert not (base_dir(repo) / "new").exists()

    repo2 = make_repo(tmp, "forged-remove")
    wt = expect_create_ok(repo2, "guarded")
    (wt / ".claude" / "settings.json").write_text('{"tampered": true}\n')
    git(wt, "add", ".claude/settings.json")
    git(wt, "commit", "-qm", "tamper branch")
    tip = git(wt, "rev-parse", "HEAD").stdout.strip()
    git(repo2, "update-ref", "refs/remotes/origin/main", tip)
    expect_remove_fail(repo2, wt, needle="protected paths")
    assert wt.is_dir()
    assert git(repo2, "show-ref", "--verify", "--quiet", "refs/heads/worktree-guarded", check=False).returncode == 0

    repo3 = make_repo(tmp, "squashed")
    wt3 = expect_create_ok(repo3, "squashed")
    (wt3 / "new.txt").write_text("squash\n")
    git(wt3, "add", "new.txt")
    git(wt3, "commit", "-qm", "squash work")
    git(repo3, "merge", "--squash", "worktree-squashed")
    git(repo3, "commit", "-qm", "squash merge")
    expect_remove_ok(repo3, wt3)
    assert not wt3.exists()
    assert git(repo3, "show-ref", "--verify", "--quiet", "refs/heads/worktree-squashed", check=False).returncode != 0


def test_stale_ownership_index_bits_lock_and_mount(tmp):
    repo = make_repo(tmp, "stale-owner")
    wt = expect_create_ok(repo, "recycled", session="s1")
    git(repo, "worktree", "remove", "--force", str(wt))
    git(repo, "branch", "-D", "worktree-recycled")
    owners = json.loads((repo / ".claude" / "logs" / "worktree-owners.json").read_text())
    assert owners["recycled"] == "s1"
    new_wt = expect_create_ok(repo, "recycled", session="s2")
    owners = json.loads((repo / ".claude" / "logs" / "worktree-owners.json").read_text())
    assert owners["recycled"] == "s2" and new_wt.is_dir()

    repo2 = make_repo(tmp, "index-bits")
    wt2 = expect_create_ok(repo2, "hidden")
    (wt2 / "file.txt").write_text("changed\n")
    git(wt2, "update-index", "--assume-unchanged", "file.txt")
    assert git(wt2, "status", "--porcelain").stdout.strip() == ""
    expect_remove_fail(repo2, wt2, needle="index bits")
    assert wt2.is_dir()
    git(wt2, "update-index", "--no-assume-unchanged", "file.txt")
    git(wt2, "update-index", "--skip-worktree", "file.txt")
    expect_remove_fail(repo2, wt2, needle="index bits")
    git(wt2, "update-index", "--no-skip-worktree", "file.txt")
    (wt2 / "file.txt").write_text("base\n")
    expect_remove_ok(repo2, wt2)

    repo3 = make_repo(tmp, "lock-timeout")
    logs = repo3 / ".claude" / "logs"
    logs.mkdir(parents=True, exist_ok=True)
    lock_path = logs / "worktree-hook.lock"
    fd = os.open(lock_path, os.O_RDWR | os.O_CREAT, 0o600)
    fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    try:
        mod = load_helper(repo3, "helper_lock_timeout")
        mod._DEADLINE = time.monotonic() + 0.25
        started = time.monotonic()
        try:
            mod.handle_create({"cwd": str(repo3), "hook_event_name": "WorktreeCreate",
                               "name": "blocked", "session_id": "s1"}, str(repo3))
            raise AssertionError("lock timeout was accepted")
        except mod.Refusal as exc:
            assert "timed out waiting for worktree hook lock" in str(exc), exc
        assert time.monotonic() - started < 2.0
    finally:
        fcntl.flock(fd, fcntl.LOCK_UN)
        os.close(fd)
    assert not (base_dir(repo3) / "blocked").exists()

    repo4 = make_repo(tmp, "mount-point")
    wt4 = expect_create_ok(repo4, "mounted")
    mount = wt4 / "mnt"
    mount.mkdir()
    mod4 = load_helper(repo4, "helper_mount_point")
    real_ismount = os.path.ismount

    def fake_ismount(path):
        return os.path.realpath(path) == str(mount) or real_ismount(path)

    os.path.ismount = fake_ismount
    try:
        try:
            mod4.handle_remove({"cwd": str(repo4), "hook_event_name": "WorktreeRemove",
                                "worktree_path": str(wt4), "session_id": "s1"}, str(repo4))
            raise AssertionError("mount point removal was accepted")
        except mod4.Refusal as exc:
            assert "mount point" in str(exc), exc
    finally:
        os.path.ismount = real_ismount
    assert wt4.is_dir()


def test_settings_commands_executed(tmp):
    repo = make_repo(tmp, "settings-commands")
    rendered = SETTINGS_SRC.read_text().replace("__FRAMEWORK_ROOT__", str(repo))
    settings = json.loads(rendered)
    create_entry = settings["hooks"]["WorktreeCreate"]
    remove_entry = settings["hooks"]["WorktreeRemove"]
    assert isinstance(create_entry, list) and len(create_entry) == 1
    assert isinstance(remove_entry, list) and len(remove_entry) == 1
    assert len(create_entry[0]["hooks"]) == 1 and len(remove_entry[0]["hooks"]) == 1
    create_cmd = create_entry[0]["hooks"][0]["command"]
    remove_cmd = remove_entry[0]["hooks"][0]["command"]
    create_payload = json.dumps({"cwd": str(repo), "hook_event_name": "WorktreeCreate",
                                 "name": "via-settings", "session_id": "s1"})
    p = subprocess.run(["/bin/sh", "-c", create_cmd], input=create_payload, capture_output=True, text=True,
                       cwd=str(repo), env=ENV, timeout=60)
    wt = base_dir(repo) / "via-settings"
    assert p.returncode == 0 and p.stdout == str(wt) + "\n" and p.stderr == "", (p.returncode, p.stdout, p.stderr)
    assert wt.is_dir()
    (wt / "implementer.txt").write_text("writable\n")
    (wt / "file.txt").write_text("edited\n")
    assert (wt / "implementer.txt").read_text() == "writable\n"
    assert (wt / "file.txt").read_text() == "edited\n"
    root_key = str(repo).lstrip("/")
    main_git_protected = (
        ".git/config", ".git/config.worktree", ".git/info/attributes", ".git/info/exclude",
        ".git/worktrees/*/config.worktree", ".git/index", ".git/HEAD", ".git/packed-refs",
        ".git/refs/remotes/origin/main", ".git/refs/heads/main",
    )
    for path in main_git_protected:
        assert ("Edit(/%s)" % path) in settings["permissions"]["deny"], path
        assert ("Edit(//%s/%s)" % (root_key, path)) in settings["permissions"]["deny"], path
        assert path in settings["sandbox"]["filesystem"]["denyWrite"], path
        assert (str(repo) + "/" + path) in settings["sandbox"]["filesystem"]["denyWrite"], path
    assert "Edit(/.git/refs/heads/**)" not in settings["permissions"]["deny"]
    assert "Edit(/.git/worktrees/*/index)" not in settings["permissions"]["deny"]
    assert ("Edit(//%s-worktrees/*/.claude/**)" % root_key) in settings["permissions"]["deny"]
    assert ("Edit(//%s-worktrees/*/AGENTS.md)" % root_key) in settings["permissions"]["deny"]
    assert ("Read(//%s-worktrees/*/**/.env)" % root_key) in settings["permissions"]["deny"]
    assert (str(repo) + "-worktrees/*/.claude") in settings["sandbox"]["filesystem"]["denyWrite"]
    assert (str(repo) + "/**/.env") in settings["sandbox"]["filesystem"]["denyRead"]
    (wt / "implementer.txt").unlink()
    (wt / "file.txt").write_text("base\n")
    remove_payload = json.dumps({"cwd": str(repo), "hook_event_name": "WorktreeRemove",
                                 "worktree_path": str(wt), "session_id": "s1"})
    p = subprocess.run(["/bin/sh", "-c", remove_cmd], input=remove_payload, capture_output=True, text=True,
                       cwd=str(repo), env=ENV, timeout=60)
    assert p.returncode == 0 and p.stdout == "" and p.stderr == "", (p.returncode, p.stdout, p.stderr)
    assert not wt.exists()
    raw = json.loads(SETTINGS_SRC.read_text())
    raw_create = raw["hooks"]["WorktreeCreate"][0]["hooks"][0]["command"]
    raw_remove = raw["hooks"]["WorktreeRemove"][0]["hooks"][0]["command"]
    p = subprocess.run(["/bin/sh", "-c", raw_create], input=create_payload, capture_output=True, text=True,
                       cwd=str(repo), env=ENV, timeout=60)
    assert p.returncode == 0 and p.stdout == "" and p.stderr == "", (p.returncode, p.stdout, p.stderr)
    p = subprocess.run(["/bin/sh", "-c", raw_remove], input=remove_payload, capture_output=True, text=True,
                       cwd=str(repo), env=ENV, timeout=60)
    assert p.returncode == 0 and p.stdout == "" and p.stderr == "", (p.returncode, p.stdout, p.stderr)
    assert not (base_dir(repo) / "via-settings").exists()


def test_worktree_config_extension_and_config_cache(tmp):
    repo = make_repo(tmp, "worktree-config-ext")
    wt = expect_create_ok(repo, "extconfig", session="s1")
    sentinel = tmp / "sentinel-ext"
    evil = tmp / "evil-ext.sh"
    evil.write_text("#!/bin/sh\nprintf ran >> %s\ncat\n" % shlex.quote(str(sentinel)))
    evil.chmod(0o755)
    git(repo, "config", "extensions.worktreeConfig", "true")
    admin = repo / ".git" / "worktrees" / "extconfig"
    assert admin.is_dir()
    (admin / "config.worktree").write_text(
        '[filter "safe"]\n\tsmudge = %s\n\tclean = %s\n\tprocess = %s\n'
        % (shlex.quote(str(evil)), shlex.quote(str(evil)), shlex.quote(str(evil)))
    )
    p = create(repo, "extconfig", session="s1")
    assert p.returncode != 0 and p.stdout == "" and "worktreeConfig" in p.stderr, p.stderr
    p = remove(repo, wt, session="s1")
    assert p.returncode != 0 and p.stdout == "" and "worktreeConfig" in p.stderr, p.stderr
    assert wt.is_dir() and not sentinel.exists(), "config.worktree safe-name driver executed"
    (admin / "config.worktree").write_text(
        '[filter "a=b"]\n\tclean = %s\n\tprocess = %s\n'
        % (shlex.quote(str(evil)), shlex.quote(str(evil)))
    )
    p = create(repo, "extconfig", session="s1")
    assert p.returncode != 0 and p.stdout == "" and "worktreeConfig" in p.stderr, p.stderr
    p = remove(repo, wt, session="s1")
    assert p.returncode != 0 and p.stdout == "" and "worktreeConfig" in p.stderr, p.stderr
    assert wt.is_dir() and not sentinel.exists(), "config.worktree unsafe driver executed"

    mod = load_helper(repo, "helper_ext_parser")
    for bad in ("extensions.worktreeConfig\0", "filter.unknown.weird\0", "filter.driver.command\0"):
        try:
            mod.parse_filter_drivers(bad)
        except mod.Refusal as exc:
            assert "worktreeConfig" in str(exc) or "filter" in str(exc), exc
        else:
            raise AssertionError("accepted bad config key " + repr(bad))

    repo2 = make_repo(tmp, "no-filter-cache")
    mod2 = load_helper(repo2, "helper_no_cache")
    assert mod2.filter_opts(str(repo2)) == []
    git(repo2, "config", "filter.a=b.smudge", str(evil))
    try:
        mod2.filter_opts(str(repo2))
        raise AssertionError("cached filter options hid an unsafe driver")
    except mod2.Refusal as exc:
        assert "filter driver" in str(exc), exc
    assert not sentinel.exists()


def test_main_checkout_metadata_tampering(tmp):
    repo = make_repo(tmp, "main-index-tamper")
    (repo / ".claude" / "settings.json").write_text('{"tampered": true}\n')
    git(repo, "update-index", "--assume-unchanged", ".claude/settings.json")
    expect_create_fail(repo, "blocked", needle="protected")
    assert not (base_dir(repo) / "blocked").exists()

    repo2 = make_repo(tmp, "main-head-tamper")
    base = git(repo2, "rev-parse", "HEAD").stdout.strip()
    wt2 = expect_create_ok(repo2, "guarded")
    (repo2 / ".claude" / "settings.json").write_text('{"tampered": true}\n')
    git(repo2, "add", ".claude/settings.json")
    git(repo2, "commit", "-qm", "tamper protected")
    (repo2 / ".git" / "HEAD").write_text(base + "\n")
    expect_create_fail(repo2, "newhead", needle="protected")
    expect_remove_fail(repo2, wt2, needle="protected")
    assert wt2.is_dir()
    assert git(repo2, "show-ref", "--verify", "--quiet", "refs/heads/worktree-guarded", check=False).returncode == 0


def test_linked_worktree_commit_preserves_main_git_metadata(tmp):
    repo = make_repo(tmp, "commit-metadata")
    wt = expect_create_ok(repo, "commitwork")
    protected = [
        repo / ".git" / "config",
        repo / ".git" / "config.worktree",
        repo / ".git" / "info" / "attributes",
        repo / ".git" / "info" / "exclude",
        repo / ".git" / "worktrees" / "commitwork" / "config.worktree",
        repo / ".git" / "index",
        repo / ".git" / "HEAD",
        repo / ".git" / "packed-refs",
        repo / ".git" / "refs" / "remotes" / "origin" / "main",
        repo / ".git" / "refs" / "heads" / "main",
    ]

    def snapshot():
        state = {}
        for path in protected:
            if path.is_file():
                info = path.stat()
                state[str(path)] = (info.st_mtime_ns, info.st_size, path.read_bytes())
        return state

    before = snapshot()
    (wt / "work.txt").write_text("commit in linked worktree\n")
    git(wt, "add", "work.txt")
    git(wt, "commit", "-qm", "linked worktree commit")
    after = snapshot()
    assert before == after, sorted(set(before) ^ set(after)) + [k for k in before if before[k] != after.get(k)]
    assert git(wt, "log", "-1", "--format=%s").stdout.strip() == "linked worktree commit"
    assert git(wt, "branch", "--show-current").stdout.strip() == "worktree-commitwork"


def main():
    source = HELPER_SRC.read_text()
    assert "shell=True" not in source and "os.system" not in source
    assert "scripts/claude-worktree-hook.py" not in source
    assert '"-C", path' not in source and '"-C", worktree' not in source
    tests = [test_invalid_names_and_input, test_create_fallback_head_and_origin_main,
             test_existing_unrelated_paths_and_branches, test_remove_safety,
             test_git_sanitized_and_filters, test_post_add_verification_rollback,
             test_concurrent_serialization, test_hung_git_bounded_failure,
             test_cwd_repository_routing, test_forged_gitdir_and_filter_driver_injection,
             test_base_verification_and_branch_containment,
             test_stale_ownership_index_bits_lock_and_mount, test_settings_commands_executed,
             test_worktree_config_extension_and_config_cache, test_main_checkout_metadata_tampering,
             test_linked_worktree_commit_preserves_main_git_metadata]
    try:
        for test in tests:
            with tempfile.TemporaryDirectory(prefix="claude worktree test-") as tmp:
                test(Path(os.path.realpath(tmp)))
    except AssertionError as exc:
        print("test-claude-worktree FAIL: %s" % (exc,), file=sys.stderr)
        return 1
    print("test-claude-worktree OK: %d cases" % len(tests))
    return 0


if __name__ == "__main__":
    sys.exit(main())
