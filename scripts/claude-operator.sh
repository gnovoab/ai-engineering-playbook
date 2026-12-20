#!/usr/bin/env bash
# Operator launcher for named Claude Code sessions. Merges the validated canonical framework
# settings (which now carry Accept Edits, sandbox auto-allow and the reviewed narrow read-only
# GitHub allow rules under the #229 permission proposal) with an operator overlay (status line +
# owner-intervention notification hook), deep-merging hooks so the wired PreToolUse Bash guard is
# preserved, validates merged security invariants fail-closed, writes it 0600 to a temp file,
# and starts the named session from the framework root. Usage:
#   scripts/claude-operator.sh [--dry-run] TOOLING|FRAMEWORK
# TOOLING   -> platform-operator (global runtime role; not a coordinator)
# FRAMEWORK -> project-coordinator; refused while .claude/activation != coordinator=enabled.
# Nothing here changes credentials, plans, billing or activation.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
JQ=""
for candidate in /usr/bin/jq /usr/local/bin/jq /opt/homebrew/bin/jq; do
  [[ -x "$candidate" ]] && { JQ="$candidate"; break; }
done
[[ -n "$JQ" ]] || { echo "Error: jq not found in fixed binary allowlist." >&2; exit 1; }
DRY=0
NAME=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      [[ $DRY -eq 0 ]] || { echo "Error: duplicate --dry-run." >&2; exit 1; }
      DRY=1; shift ;;
    TOOLING|FRAMEWORK)
      [[ -z "$NAME" ]] || { echo "Error: role already given." >&2; exit 1; }
      NAME="$1"; shift ;;
    *) echo "Usage: $0 [--dry-run] TOOLING|FRAMEWORK" >&2; exit 1 ;;
  esac
done
[[ -n "$NAME" ]] || { echo "Usage: $0 [--dry-run] TOOLING|FRAMEWORK" >&2; exit 1; }
case "$NAME" in
  TOOLING) AGENT=platform-operator ;;
  FRAMEWORK)
    AGENT=project-coordinator
    [[ "$(cat "$ROOT/.claude/activation" 2>/dev/null)" == "coordinator=enabled" ]] || { echo "Error: coordinator activation is disabled (.claude/activation); not launching FRAMEWORK." >&2; exit 1; } ;;
esac

OVERLAY="$("$JQ" -n --arg sl "$ROOT/scripts/claude-statusline.sh" --arg nt "$ROOT/scripts/claude-notify.sh" \
  '{statusLine:{type:"command",command:$sl,refreshInterval:60},
    hooks:{Notification:[{matcher:"permission_prompt|elicitation_dialog|idle_prompt",hooks:[{type:"command",command:$nt,timeout:10}]}]}}')"
BASE_JSON="$("$ROOT/scripts/claude-settings.sh" "$ROOT")"
TMP="$(mktemp "${TMPDIR:-/tmp}/claude-op-settings.XXXXXX")"
chmod 600 "$TMP"
trap 'rm -f "$TMP"' EXIT
printf '%s' "$BASE_JSON" | "$JQ" --argjson o "$OVERLAY" '
  . as $base
  | ($base + $o)
  | .hooks = (($base.hooks // {}) * ($o.hooks // {}))
' > "$TMP"

# Security invariants: canonical permission/sandbox/deny/model/env/hook policy preserved and only
# the reviewed narrow read-only GitHub allow rules present; no Auto/bypass, no plugin overlay.
if ! "$JQ" -e --argjson b "$BASE_JSON" --arg sl "$ROOT/scripts/claude-statusline.sh" --arg root "$ROOT" '
  . as $m
  | .model == "sonnet"
    and .env == {"CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH":"1"}
    and .permissions.disableBypassPermissionsMode == "disable"
    and .permissions.defaultMode == "acceptEdits"
    and .permissions.deny == $b.permissions.deny
    and (.permissions.deny | type == "array" and length >= 20)
    and (.permissions.deny | index("Agent(general-purpose)") != null)
    and (.permissions.deny | index("Agent(Explore)") != null)
    and (.permissions.deny | index("Agent(Plan)") != null)
    and (.permissions.deny | index("Bash(gh pr merge:*)") != null)
    and (.permissions.deny | index("Bash(git push --force:*)") != null)
    and (.permissions.deny | index("Bash(git push -f:*)") != null)
    and (.permissions.deny | index("Bash(git push origin main:*)") != null)
    and (.permissions.deny | index("Bash(git push origin +main:*)") != null)
    and (.permissions.deny | index("Bash(gh api -X PUT:*)") != null)
    and (.permissions.deny | index("Bash(gh api --method PUT:*)") != null)
    and (.permissions.deny | index("Read(**/.env)") != null)
    and (.permissions.deny | index("Read(**/*.pem)") != null)
    and (.permissions.deny | index("Read(**/*.key)") != null)
    and (.permissions.deny | index("Read(**/credentials.json)") != null)
    and .sandbox.enabled == true
    and .sandbox.failIfUnavailable == true
    and .sandbox.allowUnsandboxedCommands == false
    and .sandbox.enableWeakerNetworkIsolation == true
    and .sandbox.autoAllowBashIfSandboxed == true
    and .sandbox.network == {"allowedDomains":["github.com","api.github.com"]}
    and .sandbox.filesystem == $b.sandbox.filesystem
    and (.sandbox.filesystem.denyWrite | length >= 3)
    and (.sandbox.filesystem.denyRead | length >= 10)
    and .permissions.allow == [
      "Bash(gh pr view:*)", "Bash(gh pr list:*)", "Bash(gh pr diff:*)", "Bash(gh pr checks:*)",
      "Bash(gh issue view:*)", "Bash(gh issue list:*)", "Bash(gh run view:*)", "Bash(gh repo view:*)"
    ]
    and .statusLine.type == "command"
    and .statusLine.command == $sl
    and .hooks.Notification != null
    and .hooks.PreToolUse != null
    and .hooks.PreToolUse[0].matcher == "Bash"
    and .hooks.PreToolUse[0].hooks[0].onFailure == "block"
    and ((.enabledPlugins // null) == null)
' "$TMP" >/dev/null; then
  echo "Error: merged operator settings failed security validation; refusing to launch." >&2
  exit 1
fi

# Capture PreToolUse hook only through a string test so the validation is independent of jq
# object equality semantics; the generated hook command must reference this root's guard.
if ! "$JQ" -e --arg root "$ROOT" '.hooks.PreToolUse[0].hooks[0].command | contains($root + "/.claude/hooks/bash-guard.py")' "$TMP" >/dev/null; then
  echo "Error: operator merge lost the absolute Bash-guard hook path; refusing to launch." >&2
  exit 1
fi
if ! "$JQ" -e --argjson b "$BASE_JSON" '
  . as $m
  | (($b.hooks // {}) | keys) as $hk
  | [$hk[] | select(. != "Notification") | . as $k | ($b.hooks[$k] == $m.hooks[$k])] | all
' "$TMP" >/dev/null; then
  echo "Error: operator merge did not preserve base hooks; refusing to launch." >&2
  exit 1
fi

if [[ $DRY -eq 1 ]]; then
  "$JQ" -c '{model,statusLine,hooks:(.hooks|keys),pre_tool_use:(.hooks.PreToolUse[0] // null),notification:(.hooks.Notification[0] // null),deny_count:(.permissions.deny|length),default_mode:.permissions.defaultMode,allow_count:(.permissions.allow|length),auto_allow:.sandbox.autoAllowBashIfSandboxed}' "$TMP"
  echo "would run: claude --agent $AGENT --name $NAME --settings <tmp> --add-dir $ROOT"
  exit 0
fi

CLAUDE_BIN=""
for candidate in "$HOME/.local/bin/claude" /usr/local/bin/claude /opt/homebrew/bin/claude; do
  [[ -x "$candidate" ]] && { CLAUDE_BIN="$candidate"; break; }
done
[[ -n "$CLAUDE_BIN" ]] || { echo "Error: Claude CLI not found in fixed candidate paths." >&2; exit 1; }
cd "$ROOT"
printf '\033]0;%s (Claude)\007' "$NAME"
"$CLAUDE_BIN" --agent "$AGENT" --name "$NAME" --settings "$TMP" --add-dir "$ROOT"
