#!/usr/bin/env bash
# Claude Code operating profile: show or select. State lives outside the repository in
# ~/.claude/gnovoa-profile (one word). Selecting never changes billing, plan, model access or
# any credential; only profiles whose status is ACTIVE can be selected. Usage:
#   scripts/claude-profile.sh status | list | set <profile>
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FILE="$DIR/adapters/claude/operating-profiles.json"
STATE="${CLAUDE_PROFILE_STATE:-$HOME/.claude/gnovoa-profile}"
cur() { cat "$STATE" 2>/dev/null || echo "claude-pro-eval"; }
case "${1:-status}" in
  list) jq -r '.profiles|to_entries[]|"\(.key)\t\(.value.status)\t\(.value.note // .value.funding_band)"' "$FILE" ;;
  status) P="$(cur)"; jq -r --arg p "$P" '.profiles[$p] as $x|"profile=\($p) status=\($x.status) default_model=\($x.default_model // "n/a") concurrent_ceiling=\($x.max_concurrent_sessions // "n/a") recommended_active=\($x.recommended_active_sessions // "n/a") paid_fallback=\($x.paid_fallback // false)"' "$FILE" ;;
  set)
    P="${2:-}"; [[ "$P" =~ ^[a-z0-9-]+$ ]] || { echo "Error: invalid profile name" >&2; exit 1; }
    S="$(jq -r --arg p "$P" '.profiles[$p].status // "missing"' "$FILE")"
    [[ "$S" == "ACTIVE" ]] || { echo "Error: profile '$P' is $S, not ACTIVE; refusing (no unsupported tier is configured)." >&2; exit 1; }
    mkdir -p "$(dirname "$STATE")"; printf '%s\n' "$P" > "$STATE"; echo "active profile: $P" ;;
  *) echo "Usage: $0 status|list|set <profile>" >&2; exit 1 ;;
esac
