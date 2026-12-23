#!/usr/bin/env bash
# Keep the main checkout current with origin/main.
#
#   scripts/sync-main.sh             fast-forward main; never merges, rebases or discards
#   scripts/sync-main.sh --catch-up  one-time: move a checkout on another branch to current
#                                    main, carrying uncommitted changes across
#
# Run outside a Claude sandbox: an update can write protected paths (.claude/, agents/).
set -euo pipefail

cd "$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
mode="${1:-}"
say() { echo "sync-main: $*" >&2; }

if [[ -n "$mode" && "$mode" != "--catch-up" ]]; then
  say "usage: sync-main.sh [--catch-up]"
  exit 2
fi
# Linked worktrees have .git as a file; only the main checkout is kept current.
if [[ ! -d .git ]]; then
  exit 0
fi

git fetch --quiet origin main || { say "fetch failed; checkout not updated"; exit 1; }
branch="$(git symbolic-ref --quiet --short HEAD || echo detached)"

if [[ "$mode" != "--catch-up" ]]; then
  if [[ "$branch" != "main" ]]; then
    say "WARNING: main checkout is on '$branch', $(git rev-list --count HEAD..origin/main) commits behind origin/main; run --catch-up"
    exit 1
  fi
  git merge --ff-only --quiet origin/main || { say "WARNING: cannot fast-forward (local commits or conflicting changes)"; exit 1; }
  exit 0
fi

backup=""
stash=""
if ! git diff --quiet HEAD; then
  backup=".git/sync-main-backup-$(date -u +%Y%m%dT%H%M%SZ).patch"
  git diff --binary HEAD >"$backup"
  git stash push --quiet -m "sync-main catch-up from $branch"
  stash="$(git rev-parse 'stash@{0}')"
  say "saved uncommitted changes: stash $stash and $backup"
fi
restore_hint() { [[ -z "$stash" ]] || say "your changes are safe in stash $stash and $backup"; }
trap restore_hint ERR

git switch --quiet main
git merge --ff-only --quiet origin/main
if [[ -n "$stash" ]]; then
  # The stash entry is kept on purpose, so nothing is lost if the result is wrong.
  git stash apply --quiet --index "$stash" || { say "conflict while restoring"; restore_hint; exit 1; }
fi
say "now on main at $(git rev-parse --short HEAD); previous branch '$branch' is unchanged"
