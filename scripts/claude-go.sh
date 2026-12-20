#!/usr/bin/env bash
# Starts a named Claude Code session on the OpenCode Go allowance (same-model runtime comparison).
# Isolated, per-process, reversible: nothing is written to ~/.claude, ~/.config/opencode or shared settings,
# and Claude Pro (the default profile) is untouched. Fails closed. Usage: scripts/claude-go.sh [--dry-run] TOOLING|FRAMEWORK
#
# One-time owner setup (value is typed at the prompt, never on a command line):
#   security add-generic-password -a "$USER" -s opencode-go-claude-code -T /usr/bin/security -w
# Refuses to start when: the Keychain item is missing; a cloud-provider routing variable is set; the gateway does not
# answer the model list with the pinned model; or the base URL is not the pinned OpenCode Go host. It cannot see the
# Console "Use balance" toggle: the owner keeps it off (documented limitation; no automatic fallback is implemented).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DRY=""; [[ "${1:-}" == "--dry-run" ]] && { DRY="--dry-run"; shift; }
[[ "${1:-}" == "TOOLING" || "${1:-}" == "FRAMEWORK" ]] || { echo "Usage: $0 [--dry-run] TOOLING|FRAMEWORK" >&2; exit 1; }
BASE="https://opencode.ai/inference/go/anthropic"          # Doc + inferred path; verified at launch by the model-list request
MODEL="$(jq -r '.profiles["opencode-go-via-claude-code"].go_model // empty' "$ROOT/adapters/claude/operating-profiles.json")"
[[ "$MODEL" =~ ^[A-Za-z0-9._/-]{3,80}$ ]] || { echo "Error: no valid pinned Go model in operating-profiles.json." >&2; exit 1; }
for v in CLAUDE_CODE_USE_BEDROCK CLAUDE_CODE_USE_VERTEX CLAUDE_CODE_USE_FOUNDRY CLAUDE_CODE_USE_ANTHROPIC_AWS ANTHROPIC_BEDROCK_BASE_URL ANTHROPIC_VERTEX_BASE_URL ANTHROPIC_FOUNDRY_BASE_URL ANTHROPIC_AWS_BASE_URL; do
  [[ -z "${!v:-}" ]] || { echo "Error: $v is set; refusing an unexpected provider route." >&2; exit 1; }
done
SEC="${GO_SECURITY_BIN:-/usr/bin/security}"; CURL="${GO_CURL_BIN:-curl}"
KEY="$("$SEC" find-generic-password -a "$USER" -s opencode-go-claude-code -w 2>/dev/null)" || { echo "Error: Keychain item opencode-go-claude-code not found; see the one-time setup in this file." >&2; exit 1; }
[[ -n "$KEY" && ! "$KEY" =~ [[:space:]] ]] || { echo "Error: stored credential is empty or malformed." >&2; exit 1; }
# Model list through the gateway: proves host, path, credential and that the pinned model is served. Key goes via stdin config, never argv.
LIST="$(printf 'header = "Authorization: Bearer %s"\nheader = "anthropic-version: 2023-06-01"\n' "$KEY" | "$CURL" -sS --max-time 20 -K - "$BASE/v1/models" 2>/dev/null)" || { echo "Error: gateway model list request failed." >&2; exit 1; }
jq -e --arg m "$MODEL" '[(.data // [])[] | .id] | index($m) != null' <<<"$LIST" >/dev/null 2>&1 || { echo "Error: pinned model '$MODEL' is not served by the gateway (unsupported model); not launching." >&2; exit 1; }
STATE="$(mktemp "${TMPDIR:-/tmp}/claude-go-profile.XXXXXX")"; chmod 600 "$STATE"; echo "opencode-go-via-claude-code" > "$STATE"
trap 'rm -f "$STATE"' EXIT
export CLAUDE_PROFILE_STATE="$STATE"
export ANTHROPIC_BASE_URL="$BASE" ANTHROPIC_AUTH_TOKEN="$KEY"
unset ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN
export ANTHROPIC_MODEL="$MODEL" ANTHROPIC_DEFAULT_SONNET_MODEL="$MODEL" ANTHROPIC_DEFAULT_OPUS_MODEL="$MODEL" ANTHROPIC_DEFAULT_HAIKU_MODEL="$MODEL" CLAUDE_CODE_SUBAGENT_MODEL="$MODEL"
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
unset KEY LIST
"$ROOT/scripts/claude-operator.sh" ${DRY:+$DRY} "$1"
