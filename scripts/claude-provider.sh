#!/usr/bin/env bash
# Single explicit provider-profile launcher for Claude Code. Reads one manual-launch profile from
# adapters/claude/operating-profiles.json, retrieves its credential from the macOS Keychain
# through fixed /usr/bin/security, verifies the provider/model contract through fixed /usr/bin/curl,
# builds a minimal scrubbed child environment, and starts the named operator session through
# scripts/claude-operator.sh (which owns canonical settings/permission merge and validation).
# Usage:
#   scripts/claude-provider.sh --profile <profile-id> [--data-classification <class>] [--dry-run] TOOLING|FRAMEWORK
# Data classification vocabulary: public, synthetic, non-confidential-internal, confidential, restricted.
# Required for free profiles (only public, synthetic or non-confidential-internal are allowed); optional
# for non-free profiles, where it is validated and recorded. No automatic provider selection, fallback,
# paid balance, model override, routing alias or bypass is supported.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
JQ=""
for candidate in /usr/bin/jq /usr/local/bin/jq /opt/homebrew/bin/jq; do
  [[ -x "$candidate" ]] && { JQ="$candidate"; break; }
done
[[ -n "$JQ" ]] || { echo "Error: jq not found in fixed binary allowlist." >&2; exit 1; }
SECURITY=/usr/bin/security
CURL=/usr/bin/curl
ENV_BIN=/usr/bin/env
PROFILES="$ROOT/adapters/claude/operating-profiles.json"

for bin in "$SECURITY" "$CURL" "$ENV_BIN"; do
  [[ -x "$bin" ]] || { echo "Error: required fixed binary missing: $bin" >&2; exit 1; }
done
[[ -x "$ROOT/scripts/claude-operator.sh" && -x "$ROOT/scripts/claude-settings.sh" ]] || {
  echo "Error: required framework scripts are missing or not executable." >&2
  exit 1
}

usage() { echo "Usage: $0 --profile <profile-id> [--data-classification <class>] [--dry-run] TOOLING|FRAMEWORK" >&2; exit 2; }
is_valid_classification() { case "$1" in public|synthetic|non-confidential-internal|confidential|restricted) return 0 ;; esac; return 1; }
PROFILE=""; ROLE=""; CLASSIFICATION=""; DRY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)
      [[ $# -ge 2 && -z "$PROFILE" ]] || usage
      PROFILE="$2"; shift 2 ;;
    --profile=*)
      [[ -z "$PROFILE" ]] || usage
      PROFILE="${1#--profile=}"; shift ;;
    --data-classification)
      [[ $# -ge 2 && -z "$CLASSIFICATION" ]] || usage
      CLASSIFICATION="$2"; shift 2 ;;
    --data-classification=*)
      [[ -z "$CLASSIFICATION" ]] || usage
      CLASSIFICATION="${1#--data-classification=}"; shift ;;
    --dry-run)
      [[ $DRY -eq 0 ]] || usage
      DRY=1; shift ;;
    TOOLING|FRAMEWORK)
      [[ -z "$ROLE" ]] || usage
      ROLE="$1"; shift ;;
    *)
      echo "Error: unsupported argument (strict allowlist)." >&2
      usage ;;
  esac
done
[[ -n "$PROFILE" && -n "$ROLE" ]] || usage
[[ "$PROFILE" =~ ^[a-z0-9-]+$ ]] || { echo "Error: invalid profile name." >&2; exit 2; }
[[ -z "$CLASSIFICATION" ]] || is_valid_classification "$CLASSIFICATION" || {
  echo "Error: unsupported --data-classification value (allowed: public, synthetic, non-confidential-internal, confidential, restricted)." >&2; exit 2;
}

# Refuse unexpected caller route/model override variables and provider routes (child env is scrubbed too).
ROUTE_VARS="${CLAUDE_CODE_USE_BEDROCK:-}${CLAUDE_CODE_USE_VERTEX:-}${CLAUDE_CODE_USE_FOUNDRY:-}${CLAUDE_CODE_USE_ANTHROPIC_AWS:-}${CLAUDE_CODE_USE_OPENAI:-}${CLAUDE_CODE_USE_GEMINI:-}${ANTHROPIC_BEDROCK_BASE_URL:-}${ANTHROPIC_VERTEX_BASE_URL:-}${ANTHROPIC_FOUNDRY_BASE_URL:-}${ANTHROPIC_AWS_BASE_URL:-}${ANTHROPIC_BASE_URL:-}${ANTHROPIC_MODEL:-}${ANTHROPIC_DEFAULT_SONNET_MODEL:-}${ANTHROPIC_DEFAULT_OPUS_MODEL:-}${ANTHROPIC_DEFAULT_HAIKU_MODEL:-}${ANTHROPIC_DEFAULT_FABLE_MODEL:-}${ANTHROPIC_SMALL_FAST_MODEL:-}${CLAUDE_CODE_SUBAGENT_MODEL:-}"
[[ -z "$ROUTE_VARS" ]] || { echo "Error: unexpected provider route or model override variable is set; refusing." >&2; exit 1; }

"$JQ" -e --arg p "$PROFILE" '.profiles[$p] != null' "$PROFILES" >/dev/null 2>&1 || {
  echo "Error: unknown provider profile '$PROFILE'." >&2; exit 2;
}
field() { "$JQ" -r --arg p "$PROFILE" --arg k "$1" 'if (.profiles[$p] | has($k)) then (.profiles[$p][$k] | tostring) else "" end' "$PROFILES"; }
PROVIDER="$(field provider)"
MODEL="$(field model)"
PROFILE_BASE="$(field base_url)"
SERVICE="$(field credential_service)"
PAID_FALLBACK="$(field paid_fallback)"
MANUAL_ONLY="$(field manual_launch_only)"
FREE_ONLY="$(field free_only)"
STATUS="$(field status)"
REQUIRES_CLASS="$(field requires_data_classification)"
ALLOWED_CLASSES="$("$JQ" -r --arg p "$PROFILE" '.profiles[$p].allowed_data_classifications // [] | join(",")' "$PROFILES")"

[[ "$PAID_FALLBACK" == "false" ]] || { echo "Error: profile '$PROFILE' does not explicitly disable paid fallback." >&2; exit 1; }
[[ "$MANUAL_ONLY" == "true" ]] || { echo "Error: profile '$PROFILE' is not a manual-launch-only profile." >&2; exit 1; }
[[ "$STATUS" == "UNVERIFIED" || "$STATUS" == "VERIFIED" ]] || { echo "Error: profile '$PROFILE' status '$STATUS' is not permitted for manual launch." >&2; exit 1; }
[[ "$MODEL" =~ ^[A-Za-z0-9._/-]{3,80}(:free)?$ ]] || { echo "Error: invalid or missing pinned model in profile '$PROFILE'." >&2; exit 1; }
# Refuse routing aliases, wildcard model ids and fallback/plugin/router arrays in profile metadata.
case "$MODEL" in
  *'~'*|*'*'*|*'?'*|*'['*|*']'*|openrouter/free|openrouter/auto|*:online|*:nitro|*:floor)
    echo "Error: unsafe model id alias/wildcard in profile '$PROFILE'; refusing." >&2; exit 1 ;;
esac
"$JQ" -e --arg p "$PROFILE" '.profiles[$p] as $x | ["fallback_models","model_fallbacks","fallback","models","aliases","plugins","server_tools","web_search","fusion"] | map(. as $k | select($x | has($k))) | length == 0' "$PROFILES" >/dev/null 2>&1 || {
  echo "Error: profile '$PROFILE' contains unsupported fallback, alias, plugin or model-array metadata." >&2; exit 1;
}

# Data-classification metadata is enforced for every profile that declares it, not only free ones.
if [[ -n "$REQUIRES_CLASS" && "$REQUIRES_CLASS" != "true" && "$REQUIRES_CLASS" != "false" ]]; then
  echo "Error: profile '$PROFILE' has an invalid requires_data_classification value; refusing." >&2; exit 1;
fi
if [[ -n "$ALLOWED_CLASSES" ]]; then
  for allowed_class in ${ALLOWED_CLASSES//,/ }; do
    is_valid_classification "$allowed_class" || {
      echo "Error: profile '$PROFILE' declares unknown allowed data classification '$allowed_class'." >&2; exit 1;
    }
  done
fi
if [[ "$REQUIRES_CLASS" == "true" ]]; then
  [[ -n "$ALLOWED_CLASSES" ]] || {
    echo "Error: profile '$PROFILE' requires data classification but declares no allowed_data_classifications." >&2; exit 1;
  }
  [[ -n "$CLASSIFICATION" ]] || {
    echo "Error: profile '$PROFILE' requires --data-classification (allowed: $ALLOWED_CLASSES)." >&2; exit 2;
  }
fi
if [[ -n "$ALLOWED_CLASSES" && -n "$CLASSIFICATION" ]]; then
  case ",$ALLOWED_CLASSES," in *",$CLASSIFICATION,"*) ;; *)
    echo "Error: data classification '$CLASSIFICATION' is not permitted for profile '$PROFILE' (allowed: $ALLOWED_CLASSES); refusing." >&2; exit 1 ;;
  esac
fi

case "$PROVIDER" in
  opencode-go)
    BASE="https://opencode.ai/inference/go/anthropic"
    EXPECT_SERVICE="opencode-go-claude-code"
    [[ "$PROFILE_BASE" == "$BASE" && "$SERVICE" == "$EXPECT_SERVICE" && "$FREE_ONLY" == "false" ]] || {
      echo "Error: profile '$PROFILE' does not match the pinned OpenCode Go host/credential contract." >&2; exit 1;
    }
    ;;
  openrouter-free)
    BASE="https://openrouter.ai/api"
    EXPECT_SERVICE="openrouter-claude-code"
    [[ "$PROFILE_BASE" == "$BASE" && "$SERVICE" == "$EXPECT_SERVICE" && "$FREE_ONLY" == "true" ]] || {
      echo "Error: profile '$PROFILE' does not match the pinned free OpenRouter host/credential contract." >&2; exit 1;
    }
    [[ "$MODEL" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+:free$ ]] || { echo "Error: free OpenRouter profile requires an explicit vendor/model:free id." >&2; exit 1; }
    [[ "$REQUIRES_CLASS" == "true" && -n "$ALLOWED_CLASSES" ]] || {
      echo "Error: free profile '$PROFILE' must declare allowed_data_classifications and requires_data_classification=true." >&2; exit 1;
    }
    for allowed_class in ${ALLOWED_CLASSES//,/ }; do
      case "$allowed_class" in public|synthetic|non-confidential-internal) ;; *)
        echo "Error: free profile '$PROFILE' permits an unsafe data classification; refusing." >&2; exit 1 ;;
      esac
    done
    [[ -n "$CLASSIFICATION" ]] || {
      echo "Error: free profile '$PROFILE' requires --data-classification (allowed: $ALLOWED_CLASSES)." >&2; exit 2;
    }
    case ",$ALLOWED_CLASSES," in *",$CLASSIFICATION,"*) ;; *)
      echo "Error: data classification '$CLASSIFICATION' is not permitted for free profile '$PROFILE' (allowed: $ALLOWED_CLASSES); refusing." >&2; exit 1 ;;
    esac
    ;;
  *) echo "Error: unsupported provider '$PROVIDER' in profile '$PROFILE'." >&2; exit 1 ;;
esac

if [[ "$ROLE" == "FRAMEWORK" ]]; then
  [[ "$(cat "$ROOT/.claude/activation" 2>/dev/null)" == "coordinator=enabled" ]] || {
    echo "Error: coordinator activation is disabled (.claude/activation); not launching FRAMEWORK." >&2; exit 1;
  }
fi

[[ -n "${USER:-}" && ! "$USER" =~ [[:space:]] ]] || { echo "Error: USER is missing or malformed." >&2; exit 1; }
KEY="$("$SECURITY" find-generic-password -a "$USER" -s "$SERVICE" -w 2>/dev/null)" || {
  echo "Error: Keychain item '$SERVICE' not found; see adapters/claude/OPERATIONS.md one-time setup." >&2; exit 1;
}
[[ "$KEY" =~ ^[A-Za-z0-9._~+/=-]{8,}$ ]] || { echo "Error: stored credential for '$SERVICE' is empty or has an unsafe character set." >&2; exit 1; }
if [[ "$PROVIDER" == "openrouter-free" && "$KEY" != sk-or-* ]]; then
  echo "Error: stored OpenRouter credential does not have the expected sk-or-* format." >&2; exit 1;
fi

# Provider model contract preflight in a scrubbed curl environment (-q ignores curlrc; HTTPS only).
# Credentials, when needed, travel through stdin config only and never argv.
CURL_ENV=("PATH=/usr/bin:/bin:/usr/sbin:/sbin" "HOME=${HOME:-/nonexistent}")
if [[ "$PROVIDER" == "opencode-go" ]]; then
  LIST="$(printf 'header = "Authorization: Bearer %s"\nheader = "anthropic-version: 2023-06-01"\n' "$KEY" \
    | "$ENV_BIN" -i "${CURL_ENV[@]}" "$CURL" -q --proto '=https' --max-redirs 0 -sS --max-time 20 -K - "$BASE/v1/models" 2>/dev/null)" || {
    echo "Error: OpenCode Go model-list request failed." >&2; exit 1;
  }
  "$JQ" -e --arg m "$MODEL" '[(.data // [])[] | select(.id == $m)] | length == 1' <<<"$LIST" >/dev/null 2>&1 || {
    echo "Error: pinned model '$MODEL' is not served by the OpenCode Go gateway." >&2; exit 1;
  }
else
  LIST="$("$ENV_BIN" -i "${CURL_ENV[@]}" "$CURL" -q --proto '=https' --max-redirs 0 -sS --max-time 20 "$BASE/v1/models" 2>/dev/null)" || {
    echo "Error: OpenRouter model-list request failed." >&2; exit 1;
  }
  "$JQ" -e --arg m "$MODEL" '[(.data // [])[] | select(.id == $m and (.pricing | type == "object") and .pricing.prompt == "0" and .pricing.completion == "0" and ([.pricing | to_entries[] | select(.value != "0")] | length == 0))] | length == 1' <<<"$LIST" >/dev/null 2>&1 || {
    echo "Error: free model '$MODEL' is missing or no longer published at zero prompt/completion pricing." >&2; exit 1;
  }
fi

STATE=""
CONFIG_DIR=""
cleanup_state() {
  if [[ -n "$STATE" ]]; then rm -f "$STATE"; fi
  if [[ -n "$CONFIG_DIR" ]]; then rm -rf "$CONFIG_DIR"; fi
  return 0
}
trap cleanup_state EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
trap 'exit 131' QUIT
STATE="$(mktemp "${TMPDIR:-/tmp}/claude-provider-profile.XXXXXX")"
chmod 600 "$STATE"
printf '%s\n' "$PROFILE" > "$STATE"

# Free profiles isolate Claude Code user config and auto-memory per launch: a fresh 0700
# CLAUDE_CONFIG_DIR outside the repository, removed on exit, with auto-memory disabled.
if [[ "$FREE_ONLY" == "true" ]]; then
  CONFIG_DIR="$(mktemp -d "${TMPDIR:-/tmp}/claude-free-config.XXXXXX")" || {
    echo "Error: could not create isolated free-profile config directory." >&2; exit 1;
  }
  chmod 700 "$CONFIG_DIR"
  ROOT_REAL="$(cd "$ROOT" && pwd -P)"
  CONFIG_REAL="$(cd "$CONFIG_DIR" && pwd -P)"
  case "$CONFIG_REAL/" in
    "$ROOT_REAL"/*) echo "Error: isolated free-profile config directory must be outside the repository." >&2; exit 1 ;;
  esac
fi

SANITIZED_PATH="/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin:/opt/homebrew/bin:$HOME/.local/bin"
OP_ARGS=()
[[ $DRY -eq 1 ]] && OP_ARGS+=(--dry-run)
OP_ARGS+=("$ROLE")
CHILD_ENV=(
  "HOME=$HOME" "USER=$USER" "LOGNAME=$USER" "TMPDIR=${TMPDIR:-/tmp}" "TERM=${TERM:-xterm-256color}"
  "LANG=${LANG:-en_US.UTF-8}" "PATH=$SANITIZED_PATH" "SHELL=${SHELL:-/bin/bash}"
  "ANTHROPIC_BASE_URL=$BASE"
  "ANTHROPIC_MODEL=$MODEL" "ANTHROPIC_DEFAULT_SONNET_MODEL=$MODEL" "ANTHROPIC_DEFAULT_OPUS_MODEL=$MODEL"
  "ANTHROPIC_DEFAULT_HAIKU_MODEL=$MODEL" "ANTHROPIC_DEFAULT_FABLE_MODEL=$MODEL"
  "ANTHROPIC_SMALL_FAST_MODEL=$MODEL" "CLAUDE_CODE_SUBAGENT_MODEL=$MODEL"
  "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1" "CLAUDE_PROFILE_STATE=$STATE"
  "CLAUDE_FREE_PROVIDER=$([[ "$FREE_ONLY" == "true" ]] && echo 1 || echo 0)"
)
if [[ "$FREE_ONLY" == "true" ]]; then
  CHILD_ENV+=("CLAUDE_CODE_DISABLE_AUTO_MEMORY=1" "CLAUDE_CONFIG_DIR=$CONFIG_DIR")
fi
if [[ -n "$CLASSIFICATION" ]]; then
  CHILD_ENV+=("CLAUDE_DATA_CLASSIFICATION=$CLASSIFICATION")
fi
# Secret handoff over an inherited pipe on fd 3: no secret in argv, env assignment or file.
# The wrapper reads fd 3, closes it, exports the token and execs the operator; stdin/TTY untouched.
exec 3< <(printf '%s\n' "$KEY")
unset KEY
"$ENV_BIN" -i "${CHILD_ENV[@]}" /bin/bash -c '
  IFS= read -r ANTHROPIC_AUTH_TOKEN <&3 || exit 1
  exec 3<&-
  export ANTHROPIC_AUTH_TOKEN
  exec "$1" "${@:2}"
' claude-provider-child "$ROOT/scripts/claude-operator.sh" "${OP_ARGS[@]}"
