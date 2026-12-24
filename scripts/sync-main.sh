#!/usr/bin/env bash
# Keep the main checkout current with origin/main.
#
#   scripts/sync-main.sh             fast-forward main; never merges, rebases or discards
#   scripts/sync-main.sh --catch-up  one-time: move a checkout on another branch to current
#                                    main, carrying uncommitted changes across
#
# Run outside a Claude sandbox: an update can write protected paths (.claude/, agents/).
# May be called from any worktree; it always acts on the main checkout.
set -euo pipefail

say() { echo "sync-main: $*" >&2; }
mode="${1:-}"
if [[ -n "$mode" && "$mode" != "--catch-up" ]]; then
  say "usage: sync-main.sh [--catch-up]"
  exit 2
fi

here="$(dirname "${BASH_SOURCE[0]}")"
common="$(cd "$here" && cd "$(git rev-parse --git-common-dir)" && pwd -P)"
cd "$(dirname "$common")"

export GIT_TERMINAL_PROMPT=0
# No repository hooks or fsmonitor: this runs unsandboxed. Abort a stalled fetch.
g() { git -c core.hooksPath=/dev/null -c core.fsmonitor=false -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 "$@"; }
# Full ref names, so a tag or branch called "origin/main" cannot stand in for the remote.
upstream=refs/remotes/origin/main

g fetch --quiet --no-tags origin "+refs/heads/main:$upstream" || { say "fetch failed; checkout not updated"; exit 1; }
target="$(g rev-parse --verify "$upstream^{commit}")"
branch="$(g symbolic-ref --quiet --short HEAD || true)"

# Refuse before touching anything.
if g show-ref --verify --quiet refs/heads/main && ! g merge-base --is-ancestor refs/heads/main "$target"; then
  say "WARNING: local main has commits that are not on origin/main; nothing changed"
  exit 1
fi

fast_forward() {
  g merge --ff-only --no-overwrite-ignore --quiet "$target" && [[ "$(g rev-parse HEAD)" == "$target" ]]
}

if [[ "$mode" != "--catch-up" ]]; then
  if [[ "$branch" != "main" ]]; then
    say "WARNING: main checkout is on '${branch:-a detached HEAD}', $(g rev-list --count "HEAD..$target") commits behind origin/main; run --catch-up"
    exit 1
  fi
  fast_forward || { say "WARNING: cannot fast-forward (conflicting local changes or files)"; exit 1; }
  exit 0
fi

if [[ -z "$branch" ]]; then
  say "detached HEAD: put it on a branch first; nothing changed"
  exit 1
fi
for marker in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
  if [[ -e "$common/$marker" ]]; then
    say "a merge, rebase or cherry-pick is in progress; nothing changed"
    exit 1
  fi
done
if [[ "$branch" != "main" ]] && g worktree list --porcelain | grep -qx 'branch refs/heads/main'; then
  say "main is checked out in another worktree; nothing changed"
  exit 1
fi

stash=""
backup=""
restoring=""
start="$(g rev-parse HEAD)"
umask_was="$(umask)"
if ! g diff --quiet HEAD; then
  backup="$common/sync-main-backup-$(date -u +%Y%m%dT%H%M%SZ)-$$.patch"
  umask 077
  g diff --binary --no-ext-diff --no-textconv HEAD >"$backup"
  umask "$umask_was"
  tag="sync-main-$$-$(date -u +%s)"
  g stash push --quiet -m "$tag"
  # The stash stack is shared by all worktrees, so find our own entry by its tag.
  stash="$(g stash list --format='%H %gs' | awk -v t="$tag" '$NF == t { print $1; exit }')"
  [[ -n "$stash" ]] || { say "could not find the saved stash; changes are in $backup"; exit 1; }
  say "saved uncommitted changes: stash $stash and $backup"
fi

restore() {
  g stash apply --quiet --index "$stash" 2>/dev/null || g stash apply --quiet "$stash"
}

# Any failure from here puts the original branch and changes back.
rollback() {
  local status=$?
  trap - EXIT
  [[ $status -eq 0 ]] && return
  # Reset only after our own restore half-applied. An edit that appeared for any other
  # reason belongs to someone else and must not be discarded.
  if [[ -n "$restoring" ]]; then
    (umask 077; g diff --binary --no-ext-diff --no-textconv HEAD >"$backup.half-restored")
    g reset --quiet --hard HEAD
    # Catch-up started on main: undo the fast-forward so the changes fit again.
    [[ "$branch" != "main" ]] || g reset --quiet --hard "$start"
  fi
  if ! g checkout --quiet --no-overwrite-ignore "$branch"; then
    say "could not switch back to '$branch'${stash:+; your changes are in stash $stash and $backup}"
    exit "$status"
  fi
  if [[ -n "$stash" ]]; then
    restore || say "restore failed: apply stash $stash or $backup by hand"
  fi
  say "catch-up failed; returned to '$branch'"
  exit "$status"
}
trap rollback EXIT

g checkout --quiet --no-overwrite-ignore main
fast_forward
if [[ -n "$stash" ]]; then
  # The stash entry is kept on purpose, so nothing is lost if the result is wrong.
  restoring=1
  restore
fi
trap - EXIT
say "now on main at $(g rev-parse --short HEAD); previous branch '$branch' is unchanged"
