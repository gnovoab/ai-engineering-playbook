#!/usr/bin/env bash
# Behaviour test for scripts/sync-main.sh in throwaway repositories.
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/sync-main.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/sync-main.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

fail() { echo "FAIL: $1" >&2; exit 1; }
body() { printf '%s\n\n\n\n\n\n%s\n' "$1" "$2"; }

# new_pair <name>: origin with two commits, clone made at the first, on branch topic with a local edit.
new_pair() {
  o="$tmp/$1-origin"; c="$tmp/$1-clone"
  git init --quiet -b main "$o"
  mkdir "$o/scripts"
  cp "$script" "$o/scripts/sync-main.sh"
  body a b >"$o/file"
  git -C "$o" add -A
  git -C "$o" commit --quiet -m one
  git clone --quiet "$o" "$c"
  git -C "$c" switch --quiet -c topic
  body a local >"$c/file"
  body upstream b >"$o/file"
  git -C "$o" commit --quiet -am two
}
on() { git -C "$c" symbolic-ref --short HEAD 2>/dev/null || echo detached; }
head_is_origin() { [[ "$(git -C "$c" rev-parse HEAD)" == "$(git -C "$o" rev-parse main)" ]]; }
sync() { "$c/scripts/sync-main.sh" "$@" >/dev/null 2>&1; }
untouched() { [[ "$(on)" == topic && "$(cat "$c/file")" == "$(body a local)" ]] || fail "$1: checkout was changed"; }

new_pair happy
sync && fail "off-main checkout must not report success"
untouched "default mode off main"
sync --catch-up || fail "catch-up failed"
[[ "$(on)" == main ]] && head_is_origin || fail "not on current main"
[[ "$(cat "$c/file")" == "$(body upstream local)" ]] || fail "local change lost"
[[ -n "$(git -C "$c" stash list)" ]] || fail "safety stash missing"
git -C "$o" commit --quiet --allow-empty -m three
sync && head_is_origin || fail "fast-forward failed"

new_pair ahead
git -C "$c" branch -f main "$(git -C "$c" commit-tree -p main -m extra 'main^{tree}')"
sync --catch-up && fail "local main ahead must be refused"
untouched "local main ahead"

new_pair detached
git -C "$c" checkout --quiet --detach
sync --catch-up && fail "detached HEAD must be refused"
[[ "$(cat "$c/file")" == "$(body a local)" ]] || fail "detached: changes moved"

new_pair conflict
body mine b >"$c/file"
sync --catch-up && fail "conflicting change must fail"
[[ "$(on)" == topic && "$(cat "$c/file")" == "$(body mine b)" ]] || fail "conflict: not rolled back"

new_pair onmain
git -C "$c" checkout --quiet -- file
git -C "$c" switch --quiet main
body mine b >"$c/file"
before="$(git -C "$c" rev-parse HEAD)"
sync --catch-up && fail "conflicting change on main must fail"
[[ "$(on)" == main && "$(git -C "$c" rev-parse HEAD)" == "$before" ]] || fail "on main: fast-forward not undone"
[[ "$(cat "$c/file")" == "$(body mine b)" ]] || fail "on main: change not restored"

new_pair untracked
echo theirs >"$o/new"; git -C "$o" add new; git -C "$o" commit --quiet -m new
echo mine >"$c/new"
sync --catch-up && fail "untracked file in the way must fail"
untouched "untracked file"
[[ "$(cat "$c/new")" == mine ]] || fail "untracked file overwritten"

new_pair spoof
git -C "$c" tag origin/main "$(git -C "$c" commit-tree -p HEAD -m evil 'HEAD^{tree}')"
sync --catch-up || fail "spoof: catch-up failed"
head_is_origin || fail "a tag named origin/main was followed"

new_pair linked
git -C "$c" checkout --quiet -- file
git -C "$c" switch --quiet main
git -C "$c" worktree add --quiet "$tmp/linked-wt" topic
"$tmp/linked-wt/scripts/sync-main.sh" >/dev/null 2>&1 || fail "sync from a worktree failed"
head_is_origin || fail "sync from a worktree left main stale"

echo "PASS: sync-main"
