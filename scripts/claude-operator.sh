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
PY=""
for candidate in /usr/bin/python3 /usr/local/bin/python3 /opt/homebrew/bin/python3; do
  [[ -x "$candidate" ]] && { PY="$candidate"; break; }
done
[[ -n "$PY" ]] || { echo "Error: python3 not found in fixed binary allowlist." >&2; exit 1; }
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

# Data-classification context passed by scripts/claude-provider.sh. Free-provider sessions must carry a
# validated free-safe classification and receive an appended system-prompt restriction.
CLASSIFICATION="${CLAUDE_DATA_CLASSIFICATION:-}"
FREE_PROVIDER="${CLAUDE_FREE_PROVIDER:-0}"
BASE_URL="${ANTHROPIC_BASE_URL:-}"
FREE_BASE_URL="https://openrouter.ai/api"
APPEND_PROMPT=""
if [[ -n "$CLASSIFICATION" ]]; then
  case "$CLASSIFICATION" in
    public|synthetic|non-confidential-internal|confidential|restricted) ;;
    *) echo "Error: unsupported CLAUDE_DATA_CLASSIFICATION value; refusing launch." >&2; exit 1 ;;
  esac
fi
if [[ "$FREE_PROVIDER" != "0" && "$FREE_PROVIDER" != "1" ]]; then
  echo "Error: unsupported CLAUDE_FREE_PROVIDER value; refusing launch." >&2; exit 1
fi
# Direct operator invocation must not bypass the provider launcher's free-profile contract.
if [[ "$BASE_URL" == "$FREE_BASE_URL" && "$FREE_PROVIDER" != "1" ]]; then
  echo "Error: OpenRouter free base URL requires CLAUDE_FREE_PROVIDER=1; refusing direct launch." >&2
  exit 1
fi
if [[ "$FREE_PROVIDER" == "1" ]]; then
  if [[ "$BASE_URL" != "$FREE_BASE_URL" ]]; then
    echo "Error: CLAUDE_FREE_PROVIDER=1 requires the pinned OpenRouter free base URL; refusing launch." >&2
    exit 1
  fi
  case "$CLASSIFICATION" in
    public|synthetic|non-confidential-internal) ;;
    *) echo "Error: free-provider session requires a free-safe data classification; refusing launch." >&2; exit 1 ;;
  esac
  APPEND_PROMPT="Free-provider data-handling restriction: this session uses a free third-party model provider that may retain or train on prompts. Data classification for this session is $CLASSIFICATION; send only public, synthetic or explicitly approved non-confidential-internal information consistent with that declared non-confidential class. Never send confidential, restricted, proprietary, client-confidential, personal, security-sensitive material or credentials."
elif [[ -n "$CLASSIFICATION" ]]; then
  APPEND_PROMPT="Data classification for this session is $CLASSIFICATION. Do not send material above the declared classification to providers without suitable data-handling guarantees; never send credentials."
fi

SL_CMD="r='$ROOT'; case \"\$r\" in /*) exec /bin/bash --norc --noprofile '$ROOT/.claude/hooks/claude-statusline.sh';; *) exec /bin/bash --norc --noprofile \"\${CLAUDE_PROJECT_DIR:?}/.claude/hooks/claude-statusline.sh\";; esac"
NT_CMD="$(printf '%q' "$ROOT/scripts/claude-notify.sh")"
# Waiting-state writer: same silent wrapper form as the settings state hooks, state "waiting".
WT_CMD="r='$ROOT'; case \"\$r\" in /*) python3 -B -I '$ROOT/.claude/hooks/terminal-state.py' waiting >/dev/null 2>&1;; *) python3 -B -I \"\${CLAUDE_PROJECT_DIR:-/nonexistent}/.claude/hooks/terminal-state.py\" waiting >/dev/null 2>&1;; esac; exit 0"
OVERLAY="$("$JQ" -n --arg sl "$SL_CMD" --arg nt "$NT_CMD" --arg wt "$WT_CMD" \
  '{statusLine:{type:"command",command:$sl,refreshInterval:60},
    hooks:{Notification:[{matcher:"permission_prompt|elicitation_dialog|idle_prompt",hooks:[{type:"command",command:$nt,timeout:10},{type:"command",command:$wt,timeout:1}]}]}}')"
BASE_JSON="$("$ROOT/scripts/claude-settings.sh" "$ROOT")"
TMP=""; TMP_BASE=""
cleanup_settings() { rm -f "${TMP:-}" "${TMP_BASE:-}"; }
trap cleanup_settings EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
trap 'exit 131' QUIT
TMP="$(mktemp "${TMPDIR:-/tmp}/claude-op-settings.XXXXXX")"
TMP_BASE="$(mktemp "${TMPDIR:-/tmp}/claude-op-base.XXXXXX")"
chmod 600 "$TMP" "$TMP_BASE"
printf '%s' "$BASE_JSON" > "$TMP_BASE"
# Fail closed before merge if the canonical template or generated settings violate policy.
if ! "$PY" -B -I "$ROOT/scripts/validate-claude-settings.py" "$ROOT/.claude/settings.json" "$TMP_BASE" "$ROOT" >/dev/null 2>&1; then
  echo "Error: canonical Claude settings failed policy validation; refusing to launch." >&2
  exit 1
fi
printf '%s' "$BASE_JSON" | "$JQ" --argjson o "$OVERLAY" '
  . as $base
  | ($base + $o)
  | .hooks = (($base.hooks // {}) * ($o.hooks // {}))
' > "$TMP"
# Merged settings must equal validated base for every security-relevant field; overlay may add
# only statusLine + Notification, with no plugins or extra top-level/hook events.
if ! "$JQ" -e --argjson b "$BASE_JSON" --argjson o "$OVERLAY" --arg sl "$SL_CMD" --arg wt "$WT_CMD" '
  . as $m
  | ((keys | sort) == ((($b | keys) + ["statusLine"]) | unique | sort))
    and .model == $b.model
    and .env == $b.env
    and .permissions == $b.permissions
    and .sandbox == $b.sandbox
    and .hooks.PreToolUse == $b.hooks.PreToolUse
    and .hooks.UserPromptSubmit == $b.hooks.UserPromptSubmit
    and .hooks.Stop == $b.hooks.Stop
    and .hooks.Notification == $o.hooks.Notification
    and .statusLine == {type:"command",command:$sl,refreshInterval:60}
    and ([.hooks.Notification[].hooks[] | select(.command == $wt and .timeout == 1)] | length) == 1
    and ((.hooks | keys | sort) == ((($b.hooks // {} | keys) + ["Notification"]) | unique | sort))
    and ((.enabledPlugins // null) == null)
' "$TMP" >/dev/null; then
  echo "Error: merged operator settings failed security validation; refusing to launch." >&2
  exit 1
fi

if [[ $DRY -eq 1 ]]; then
  "$JQ" -c --arg dc "$CLASSIFICATION" --arg fp "$FREE_PROVIDER" '{model,statusLine,hooks:(.hooks|keys),pre_tool_use:(.hooks.PreToolUse[0] // null),pre_tool_use_len:(.hooks.PreToolUse|length),user_prompt_submit:(.hooks.UserPromptSubmit != null),stop:(.hooks.Stop != null),notification:(.hooks.Notification[0] // null),notification_commands:[.hooks.Notification[0].hooks[]?.command],deny_count:(.permissions.deny|length),default_mode:.permissions.defaultMode,allow_count:(.permissions.allow|length),auto_allow:.sandbox.autoAllowBashIfSandboxed,data_classification:$dc,free_provider:$fp}' "$TMP"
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
if [[ -n "$APPEND_PROMPT" ]]; then
  "$CLAUDE_BIN" --agent "$AGENT" --name "$NAME" --settings "$TMP" --add-dir "$ROOT" --append-system-prompt "$APPEND_PROMPT"
else
  "$CLAUDE_BIN" --agent "$AGENT" --name "$NAME" --settings "$TMP" --add-dir "$ROOT"
fi
