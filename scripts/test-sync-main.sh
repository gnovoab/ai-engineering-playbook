#!/usr/bin/env bash
# Behaviour test for scripts/sync-main.sh in throwaway repositories.
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/sync-main.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/sync-main.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

git init --quiet -b main "$tmp/origin"
mkdir "$tmp/origin/scripts"
cp "$script" "$tmp/origin/scripts/sync-main.sh"
printf 'a\n\n\n\n\n\nb\n' >"$tmp/origin/file"
git -C "$tmp/origin" add -A
git -C "$tmp/origin" commit --quiet -m one
git clone --quiet "$tmp/origin" "$tmp/clone"
git -C "$tmp/clone" switch --quiet -c topic
printf 'a\n\n\n\n\n\nlocal\n' >"$tmp/clone/file"
printf 'upstream\n\n\n\n\n\nb\n' >"$tmp/origin/file"
git -C "$tmp/origin" commit --quiet -am two

fail() { echo "FAIL: $1" >&2; exit 1; }

"$tmp/clone/scripts/sync-main.sh" 2>/dev/null && fail "off-main checkout must not report success"
[[ "$(git -C "$tmp/clone" symbolic-ref --short HEAD)" == topic ]] || fail "default mode must not switch branch"

"$tmp/clone/scripts/sync-main.sh" --catch-up 2>/dev/null || fail "catch-up failed"
[[ "$(git -C "$tmp/clone" symbolic-ref --short HEAD)" == main ]] || fail "not on main"
[[ "$(git -C "$tmp/clone" rev-parse HEAD)" == "$(git -C "$tmp/origin" rev-parse main)" ]] || fail "not current"
[[ "$(cat "$tmp/clone/file")" == "$(printf 'upstream\n\n\n\n\n\nlocal')" ]] || fail "local change lost"
[[ -n "$(git -C "$tmp/clone" stash list)" ]] || fail "safety stash missing"

git -C "$tmp/origin" commit --quiet --allow-empty -m three
"$tmp/clone/scripts/sync-main.sh" 2>/dev/null || fail "fast-forward failed"
[[ "$(git -C "$tmp/clone" rev-parse HEAD)" == "$(git -C "$tmp/origin" rev-parse main)" ]] || fail "fast-forward not applied"
echo "PASS: sync-main"
