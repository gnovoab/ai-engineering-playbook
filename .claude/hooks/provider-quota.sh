#!/usr/bin/env bash
# Protected shared provider quota helper for .claude/hooks/claude-statusline.sh and
# scripts/check-credit.sh (scripts/provider-quota.sh is a compatibility delegate).
# Usage: provider-quota.sh openrouter-free | opencode-go [--no-credits]
# Prints one safe JSON line (no credentials, no raw provider response) and exits 0; unavailable
# results use a fixed status/reason instead of guessing. Credentials come only from fixed
# /usr/bin/security Keychain items and travel to fixed /usr/bin/curl through stdin config, never
# argv, environment or files.
set -u
MODE="${1:-}"
NO_CREDITS=0
if [[ $# -eq 2 && "${2:-}" == "--no-credits" ]]; then NO_CREDITS=1
elif [[ $# -ne 1 ]]; then echo "Usage: $0 openrouter-free|opencode-go [--no-credits]" >&2; exit 2; fi
JQ=""
for candidate in /usr/bin/jq /usr/local/bin/jq /opt/homebrew/bin/jq; do
  [[ -x "$candidate" ]] && { JQ="$candidate"; break; }
done
SECURITY=/usr/bin/security
CURL=/usr/bin/curl
ENV_BIN=/usr/bin/env

unavailable() { printf '{"provider":"%s","status":"unavailable","reason":"%s"}\n' "$MODE" "$1"; exit 0; }
case "$MODE" in
  openrouter-free) SERVICE="openrouter-claude-code" ;;
  opencode-go) SERVICE="opencode-go-claude-code" ;;
  *) echo "Usage: $0 openrouter-free|opencode-go" >&2; exit 2 ;;
esac
for bin in "$JQ" "$SECURITY" "$CURL" "$ENV_BIN"; do
  [[ -n "$bin" && -x "$bin" ]] || unavailable missing_binary
done
[[ -n "${USER:-}" && ! "$USER" =~ [[:space:]] ]] || unavailable missing_user
KEY="$("$SECURITY" find-generic-password -a "$USER" -s "$SERVICE" -w 2>/dev/null)" || unavailable credential_absent
[[ "$KEY" =~ ^[A-Za-z0-9._~+/=-]{8,}$ ]] || unavailable invalid_credential
if [[ "$MODE" == "openrouter-free" && "$KEY" != sk-or-* ]]; then unavailable invalid_credential; fi

CURL_ENV=("PATH=/usr/bin:/bin:/usr/sbin:/sbin" "HOME=${HOME:-/nonexistent}")
fetch() {
  printf 'header = "Authorization: Bearer %s"\nheader = "Accept: application/json"\n' "$KEY" \
    | "$ENV_BIN" -i "${CURL_ENV[@]}" "$CURL" -q --proto '=https' --max-redirs 0 -sS --max-time 3 -K - "$1" 2>/dev/null
}
valid_object() { printf '%s' "$1" | "$JQ" -se 'length == 1 and (.[0] | type == "object")' >/dev/null 2>&1; }

if [[ "$MODE" == "openrouter-free" ]]; then
  KEY_JSON="$(fetch https://openrouter.ai/api/v1/key)" || unavailable request_failed
  valid_object "$KEY_JSON" || unavailable invalid_response
  if [[ "$NO_CREDITS" -eq 1 ]]; then
    CRED_JSON='{}'
  else
    CRED_JSON="$(fetch https://openrouter.ai/api/v1/credits)" || CRED_JSON='{}'
    valid_object "$CRED_JSON" || CRED_JSON='{}'
  fi
  printf '%s\n%s\n' "$KEY_JSON" "$CRED_JSON" | "$JQ" -sc '
    .[0] as $k | .[1] as $c
    | ($k.data // {}) as $d
    | ($d.free_model_daily_requests // {}) as $f
    | ($c.data // {}) as $cd
    | (($f|type) == "object" and ($f.used|type) == "number" and ($f.limit|type) == "number" and ($f.remaining|type) == "number") as $ok
    | {
        provider: "openrouter-free",
        status: (if $ok then "ok" else "unavailable" end),
        reason: (if $ok then null else "schema_mismatch" end),
        free_daily: (if $ok then {used: $f.used, limit: $f.limit, remaining: $f.remaining} else null end),
        credit_usd: (
          if ($cd.total_credits|type) == "number" and ($cd.total_usage|type) == "number"
          then ($cd.total_credits - $cd.total_usage)
          elif ($cd.balance|type) == "number" then $cd.balance
          else null end
        )
      }' 2>/dev/null || unavailable parse_failed
else
  GO_JSON="$(fetch https://opencode.ai/zen/go/v1/usage)" || unavailable request_failed
  valid_object "$GO_JSON" || unavailable invalid_response
  printf '%s' "$GO_JSON" | "$JQ" -c '
    def w($x):
      if ($x|type) == "object" and ($x.percent|type) == "number" then
        {percent: (if $x.status == "rate-limited" then 100 else ($x.percent | floor) end),
         resets_at: ((($x.resetsAt // "") | tostring) | .[0:40])}
      else null end;
    .usage as $u
    | if ($u|type) == "object" then
        ([w($u.rolling), w($u.weekly), w($u.monthly)]) as $ws
        | {provider: "opencode-go",
           status: (if ($ws | all(.[]; . != null)) then "ok" else "unavailable" end),
           reason: (if ($ws | all(.[]; . != null)) then null else "schema_mismatch" end),
           windows: {rolling: $ws[0], weekly: $ws[1], monthly: $ws[2]}}
      else {provider: "opencode-go", status: "unavailable", reason: "schema_mismatch"} end
  ' 2>/dev/null || unavailable parse_failed
fi
