#!/usr/bin/env bash
# Operator launcher for named Claude Code sessions. Merges the validated framework settings with
# an operator overlay (status line + owner-intervention notification hook), writes it 0600 to a
# temp file, and starts the named session from the framework root. Usage:
#   scripts/claude-operator.sh [--dry-run] TOOLING|FRAMEWORK
# TOOLING   -> platform-operator (global runtime role; not a coordinator)
# FRAMEWORK -> project-coordinator; refused while .claude/activation != coordinator=enabled.
# Nothing here changes credentials, plans, billing or activation.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DRY=0; [[ "${1:-}" == "--dry-run" ]] && { DRY=1; shift; }
case "${1:-}" in
  TOOLING) AGENT=platform-operator ;;
  FRAMEWORK)
    AGENT=project-coordinator
    [[ "$(cat "$ROOT/.claude/activation" 2>/dev/null)" == "coordinator=enabled" ]] || { echo "Error: coordinator activation is disabled (.claude/activation); not launching FRAMEWORK." >&2; exit 1; } ;;
  *) echo "Usage: $0 [--dry-run] TOOLING|FRAMEWORK" >&2; exit 1 ;;
esac
NAME="$1"
OVERLAY="$(jq -n --arg sl "$ROOT/scripts/claude-statusline.sh" --arg nt "$ROOT/scripts/claude-notify.sh" \
  '{statusLine:{type:"command",command:$sl,refreshInterval:60},
    hooks:{Notification:[{matcher:"permission_prompt|elicitation_dialog|idle_prompt",hooks:[{type:"command",command:$nt,timeout:10}]}]}}')"
TMP="$(mktemp "${TMPDIR:-/tmp}/claude-op-settings.XXXXXX")"; chmod 600 "$TMP"
# Merge, never replace: the base settings may already carry hooks (the Bash guard) that the overlay must not drop.
"$ROOT/scripts/claude-settings.sh" "$ROOT" | jq --argjson o "$OVERLAY" '.statusLine = $o.statusLine | .hooks = ((.hooks // {}) + $o.hooks)' > "$TMP"
jq -e '.hooks.Notification' "$TMP" >/dev/null || { echo "Error: overlay lost the notification hook." >&2; exit 1; }
if [[ $DRY -eq 1 ]]; then jq -c '{model,statusLine,hooks:(.hooks|keys),deny_count:(.permissions.deny|length)}' "$TMP"; echo "would run: claude --agent $AGENT --name $NAME --settings <tmp> --add-dir $ROOT"; rm -f "$TMP"; exit 0; fi
trap 'rm -f "$TMP"' EXIT
cd "$ROOT"
printf '\033]0;%s (Claude)\007' "$NAME"
claude --agent "$AGENT" --name "$NAME" --settings "$TMP" --add-dir "$ROOT"
