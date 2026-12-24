#!/usr/bin/env bash
# Foreground, owner-started read-only refresh for the BOARD terminal tab.
# Clears the screen and runs scripts/board.py immediately, then every 300 seconds until
# interrupted or the tab closes. No background process, daemon, scheduler, state, cache,
# AI coordinator or model call is used.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" || exit 1

trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

cd "$ROOT" || exit 1
while :; do
  clear 2>/dev/null || printf '\033[2J\033[H'
  python3 -B -I scripts/board.py
  sleep 300
done
