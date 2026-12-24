#!/usr/bin/env bash
# Foreground, owner-started read-only refresh for the BOARD terminal tab.
# Clears the screen and runs scripts/board.py immediately, then every 300 seconds until
# interrupted or the tab closes. No background process, daemon, scheduler, state, cache,
# AI coordinator or model call is used.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1

trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

# board.py sits beside this script, so the same wrapper runs from the checkout and from the
# durable installed copy (for example ~/.local/share/gnovoa/board).
while :; do
  clear 2>/dev/null || printf '\033[2J\033[H'
  python3 -B -I "$HERE/board.py"
  sleep 300
done
