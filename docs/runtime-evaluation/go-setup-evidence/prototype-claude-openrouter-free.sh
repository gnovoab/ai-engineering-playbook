#!/bin/bash
# Isolated free-only OpenRouter profile for Claude Code.
# Uses an existing sk-or-* credential already exported in the environment; stores no credentials.
# Pins every model alias and subagent to one explicit :free model variant, rejects overrides and
# never enables paid fallback. Applies canonical framework settings plus Accept Edits.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FWROOT="/Users/gnovoab/Development/ai-engineering-playbook"
BASE="https://openrouter.ai/api"
FREE_MODEL="z-ai/glm-5.3:free"

case "$FREE_MODEL" in
  *:free) ;;
  *) echo "claude-openrouter-free: refusing non-free model id: $FREE_MODEL" >&2; exit 3 ;;
esac

# Refuse unexpected cloud-provider routes.
for v in CLAUDE_CODE_USE_BEDROCK CLAUDE_CODE_USE_VERTEX CLAUDE_CODE_USE_FOUNDRY CLAUDE_CODE_USE_ANTHROPIC_AWS \
         ANTHROPIC_BEDROCK_BASE_URL ANTHROPIC_VERTEX_BASE_URL ANTHROPIC_FOUNDRY_BASE_URL ANTHROPIC_AWS_BASE_URL; do
  [[ -z "${!v:-}" ]] || { echo "claude-openrouter-free: $v is set; refusing an unexpected provider route." >&2; exit 1; }
done

# Refuse model/fallback overrides, alternate settings, permission-mode overrides and bypass flags.
for arg in "$@"; do
  case "$arg" in
    --model|--model=*|-m|--fallback-model|--fallback-model=*|--permission-mode|--permission-mode=*|\
    --dangerously-skip-permissions|--allow-dangerously-skip-permissions|--settings|--settings=*)
      echo "claude-openrouter-free: overriding model, fallback, settings or permission controls is disabled." >&2
      exit 2
      ;;
  esac
done

KEY=""
for candidate in "${OPENROUTER_API_KEY:-}" "${OPENAI_API_KEY:-}"; do
  if [[ "$candidate" == sk-or-* ]]; then KEY="$candidate"; break; fi
done
if [ -z "$KEY" ]; then
  echo "claude-openrouter-free: no valid OpenRouter key (sk-or-*) found in OPENROUTER_API_KEY or OPENAI_API_KEY." >&2
  exit 2
fi
[[ ! "$KEY" =~ [[:space:]] ]] || { echo "claude-openrouter-free: stored credential is malformed." >&2; exit 1; }

# Build one isolated settings file: canonical framework settings + eval console + Accept Edits.
OVERLAY="$(jq -n --arg sl "$ROOT/bin/statusline.sh" '{
  statusLine: {type:"command", command:$sl, padding:0, refreshInterval:5},
  permissions: {defaultMode:"acceptEdits"},
  sandbox: {autoAllowBashIfSandboxed:true},
  enabledPlugins: {"session-report@claude-plugins-official": true}
}')"
TMP="$(mktemp "${TMPDIR:-/tmp}/claude-eval-settings.XXXXXX")"
chmod 600 "$TMP"
trap 'rm -f "$TMP"' EXIT
"$FWROOT/scripts/claude-settings.sh" "$FWROOT" | jq --argjson o "$OVERLAY" '
  .permissions = ((.permissions // {}) + $o.permissions)
  | .sandbox = ((.sandbox // {}) + $o.sandbox)
  | .statusLine = $o.statusLine
  | .enabledPlugins = ((.enabledPlugins // {}) + $o.enabledPlugins)
' > "$TMP"
jq -e --arg sl "$ROOT/bin/statusline.sh" '
  .permissions.defaultMode == "acceptEdits"
  and .permissions.disableBypassPermissionsMode == "disable"
  and (.permissions.deny | length > 0)
  and .sandbox.enabled == true
  and .sandbox.failIfUnavailable == true
  and .sandbox.allowUnsandboxedCommands == false
  and .sandbox.autoAllowBashIfSandboxed == true
  and .statusLine.command == $sl
' "$TMP" >/dev/null || { echo "claude-openrouter-free: merged security settings failed validation; refusing to launch." >&2; exit 1; }

# Nested-session markers and prior provider hints must not leak into a new console.
unset CLAUDECODE CLAUDE_CODE_ENTRYPOINT CLAUDE_CODE_SESSION_ID CLAUDE_CODE_CHILD_SESSION \
      CLAUDE_CODE_MESSAGING_SOCKET CLAUDE_CODE_MESSAGING_TOKEN CLAUDE_CODE_SESSION_ATTENDED \
      CLAUDE_PID CLAUDE_CODE_EXECPATH CLAUDE_CODE_CHILD_NOTES_DIR CLAUDE_EFFORT \
      ANTHROPIC_CUSTOM_MODEL_OPTION CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY 2>/dev/null || true

export ANTHROPIC_BASE_URL="$BASE"
export ANTHROPIC_AUTH_TOKEN="$KEY"
unset ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN OPENAI_API_KEY OPENROUTER_API_KEY
export ANTHROPIC_MODEL="$FREE_MODEL"
export ANTHROPIC_DEFAULT_SONNET_MODEL="$FREE_MODEL"
export ANTHROPIC_DEFAULT_OPUS_MODEL="$FREE_MODEL"
export ANTHROPIC_DEFAULT_HAIKU_MODEL="$FREE_MODEL"
export ANTHROPIC_DEFAULT_FABLE_MODEL="$FREE_MODEL"
export ANTHROPIC_SMALL_FAST_MODEL="$FREE_MODEL"
export CLAUDE_CODE_SUBAGENT_MODEL="$FREE_MODEL"
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
unset KEY

cd "$ROOT"
claude --permission-mode acceptEdits --settings "$TMP" --model "$FREE_MODEL" "$@"
