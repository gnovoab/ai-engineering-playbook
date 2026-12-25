#!/usr/bin/env bash
# Offline tests for the protected .claude/hooks/provider-quota.sh helper, scripts/check-credit.sh
# and the protected .claude/hooks/claude-statusline.sh implementation (plus the thin scripts/
# compatibility delegates). Fixed binaries are replaced only in a temporary copy; no real
# Keychain, network, credential or provider call is made.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/test-provider-quota.XXXXXX")"
trap 'rm -rf "$T"' EXIT
JQ="$(command -v jq || true)"
[[ -n "$JQ" ]] || { echo "provider-quota: jq unavailable; cannot run offline tests" >&2; exit 1; }
FAIL=0
bad() { echo "  - $1" >&2; FAIL=1; }
SECRET_OR="sk-or-$(printf '%s' dummy-test-value)"
SECRET_GO="go-$(printf '%s' dummy-test-value)"

R="$T/repo"
mkdir -p "$R/scripts" "$R/.claude/hooks" "$R/.opencode" "$T/bin" "$T/home" "$T/state"
cp "$ROOT/scripts/provider-quota.sh" "$ROOT/scripts/check-credit.sh" "$ROOT/scripts/claude-statusline.sh" "$R/scripts/"
cp "$ROOT/.claude/hooks/claude-statusline.sh" "$ROOT/.claude/hooks/provider-quota.sh" "$R/.claude/hooks/"
[[ -f "$ROOT/.opencode/mode-state.json" ]] && cp "$ROOT/.opencode/mode-state.json" "$R/.opencode/"
[[ -f "$ROOT/.opencode/budget.json" ]] && cp "$ROOT/.opencode/budget.json" "$R/.opencode/"
chmod +x "$R/scripts/provider-quota.sh" "$R/scripts/check-credit.sh" "$R/scripts/claude-statusline.sh" "$R/.claude/hooks/claude-statusline.sh" "$R/.claude/hooks/provider-quota.sh"

python3 - "$T" "$R" "$ROOT" <<'PY'
import pathlib, sys
T, R, ROOT = (pathlib.Path(x) for x in sys.argv[1:4])
p = R / ".claude/hooks/provider-quota.sh"
s = p.read_text().replace("/usr/bin/security", str(T / "bin/security")).replace("/usr/bin/curl", str(T / "bin/curl")).replace("ENV_BIN=/usr/bin/env", "ENV_BIN=" + str(T / "bin/env"))
p.write_text(s)
p = R / ".claude/hooks/claude-statusline.sh"
p.write_text(p.read_text().replace("BOUND_SECS=5", "BOUND_SECS=1", 1))
write = lambda path, text: (path.write_text(text), path.chmod(0o755))
write(T / "bin/security", f'''#!/bin/sh
printf '%s\\n' "$*" >> "{T}/security-calls"
case "$*" in
  *openrouter-claude-code*) cat "{T}/key-or" 2>/dev/null || exit 44 ;;
  *opencode-go-claude-code*) cat "{T}/key-go" 2>/dev/null || exit 44 ;;
  *) exit 44 ;;
esac
''')
write(T / "bin/curl", f'''#!/bin/sh
printf '%s\\n' "$*" >> "{T}/curl-calls"
env | sort > "{T}/curl-env"
cat >> "{T}/curl-stdin" 2>/dev/null || true
mode="$(cat "{T}/curl-mode" 2>/dev/null || echo or-ok)"
case "$*" in
  *"/api/v1/key"*)
    case "$mode" in
      or-fail) exit 22 ;;
      or-badjson) printf 'not-json' ;;
      or-schema) cat "{T}/key-schema.json" ;;
      *) cat "{T}/key.json" ;;
    esac ;;
  *"/api/v1/credits"*)
    case "$mode" in
      credits-fail) exit 22 ;;
      *) cat "{T}/credits.json" ;;
    esac ;;
  *"/zen/go/v1/usage"*)
    case "$mode" in
      go-fail) exit 22 ;;
      go-badjson) printf 'not-json' ;;
      go-schema) cat "{T}/go-schema.json" ;;
      go-rate) cat "{T}/go-rate.json" ;;
      *) cat "{T}/go.json" ;;
    esac ;;
  *) exit 22 ;;
esac
''')
write(T / "bin/env", "#!/bin/sh\nexec /usr/bin/env \"$@\"\n")
PY

reset_stubs() {
  rm -f "$T/curl-calls" "$T/curl-env" "$T/curl-stdin" "$T/security-calls" "$T/stdout" "$T/stderr"
  printf '%s' "$SECRET_OR" > "$T/key-or"; chmod 600 "$T/key-or"
  printf '%s' "$SECRET_GO" > "$T/key-go"; chmod 600 "$T/key-go"
  printf '%s' '{"data":{"free_model_daily_requests":{"used":2,"limit":1000,"remaining":998}}}' > "$T/key.json"
  printf '%s' '{"data":{"usage":5,"note":"provider-raw-should-not-print"}}' > "$T/key-schema.json"
  printf '%s' '{"data":{"total_credits":15.5,"total_usage":3.25}}' > "$T/credits.json"
  printf '%s' '{"usage":{"rolling":{"percent":0,"resetsAt":"2026-12-25T12:00:00Z"},"weekly":{"percent":33,"resetsAt":"2026-12-26T00:00:00Z"},"monthly":{"percent":4,"resetsAt":"2027-01-25T00:00:00Z"}}}' > "$T/go.json"
  printf '%s' '{"usage":{"rolling":{"percent":0,"status":"rate-limited","resetsAt":"2026-12-25T12:00:00Z"},"weekly":{"percent":33,"resetsAt":"2026-12-26T00:00:00Z"},"monthly":{"percent":4,"resetsAt":"2027-01-25T00:00:00Z"}}}' > "$T/go-rate.json"
  printf '%s' '{"usage":{"rolling":{"percent":"bad"}}}' > "$T/go-schema.json"
  printf '%s' "${1:-or-ok}" > "$T/curl-mode"
}
helper() {
  env HOME="$T/home" USER="testuser" TMPDIR="$T" OPENROUTER_API_KEY="leak-env" ANTHROPIC_AUTH_TOKEN="leak-env" "$R/.claude/hooks/provider-quota.sh" "$@" >"$T/stdout" 2>"$T/stderr"
}
expect_helper_status() {
  local status="$1" reason="$2" mode="$3" provider="$4"
  reset_stubs "$mode"
  if [[ "$mode" == "or-missing-key" ]]; then rm -f "$T/key-or"; fi
  if [[ "$mode" == "go-missing-key" ]]; then rm -f "$T/key-go"; fi
  if [[ "$mode" == "or-badkey" ]]; then printf '%s' 'bad key' > "$T/key-or"; fi
  if [[ "$mode" == "or-wrongprefix" ]]; then printf '%s' "$SECRET_GO" > "$T/key-or"; fi
  local actual_mode="$mode"
  case "$mode" in
    or-missing-key|or-badkey|or-wrongprefix) actual_mode="or-ok" ;;
  esac
  printf '%s' "$actual_mode" > "$T/curl-mode"
  if ! helper "$provider"; then bad "helper $provider/$mode exited nonzero"; fi
  local out; out="$(cat "$T/stdout")"
  [[ "$out" == *"\"status\":\"$status\""* ]] || bad "helper $provider/$mode status expected $status: $out"
  [[ -z "$reason" || "$out" == *"\"reason\":\"$reason\""* ]] || bad "helper $provider/$mode reason expected $reason: $out"
}
check_no_secret() {
  local f
  for f in "$T/stdout" "$T/stderr" "$T/curl-calls" "$T/curl-env" "$T/security-calls"; do
    [[ -f "$f" ]] || continue
    if grep -q -- "$SECRET_OR\|$SECRET_GO\|leak-env" "$f"; then bad "secret leaked to ${f##*/}"; fi
  done
}

# 1. Shared helper: OpenRouter free happy path, zero pricing-safe labels, no secret in argv/output/env.
reset_stubs or-ok
if helper openrouter-free; then
  "$JQ" -e '.provider=="openrouter-free" and .status=="ok" and .free_daily.used==2 and .free_daily.limit==1000 and .free_daily.remaining==998 and .credit_usd==12.25' "$T/stdout" >/dev/null || bad "openrouter helper parsed fields wrong: $(cat "$T/stdout")"
  grep -q -- '-q --proto =https --max-redirs 0 -sS --max-time 3 -K -' "$T/curl-calls" || bad "quota helper curl not hardened"
  grep -q -- 'Authorization: Bearer' "$T/curl-stdin" || bad "quota helper did not send credential via stdin config"
  if grep -q -- "$SECRET_OR" "$T/curl-calls"; then bad "credential present in curl argv"; fi
  check_no_secret
else bad "openrouter helper failed: $(cat "$T/stderr")"; fi

# 1b. --no-credits (status-line mode) skips /api/v1/credits; scripts/ delegates are thin.
reset_stubs or-ok
if helper openrouter-free --no-credits; then
  "$JQ" -e '.status=="ok" and .free_daily.remaining==998 and .credit_usd==null' "$T/stdout" >/dev/null || bad "openrouter --no-credits parse wrong: $(cat "$T/stdout")"
  grep -q '/api/v1/key' "$T/curl-calls" || bad "--no-credits did not query key endpoint"
  if grep -q '/api/v1/credits' "$T/curl-calls"; then bad "--no-credits still queried /credits"; fi
else bad "openrouter --no-credits failed: $(cat "$T/stderr")"; fi
reset_stubs or-ok
if env HOME="$T/home" USER="testuser" TMPDIR="$T" "$R/scripts/provider-quota.sh" openrouter-free >"$T/stdout" 2>"$T/stderr"; then
  "$JQ" -e '.status=="ok" and .free_daily.remaining==998' "$T/stdout" >/dev/null || bad "scripts/provider-quota.sh delegate did not delegate"
else bad "scripts/provider-quota.sh delegate failed"; fi
# Unexpected second argument (not --no-credits) is refused before any credential/network access.
reset_stubs or-ok
if helper openrouter-free --bogus; then bad "helper accepted unexpected second argument"; fi
grep -q 'Usage:' "$T/stderr" || bad "helper unexpected second argument did not print usage"
[[ ! -s "$T/security-calls" && ! -s "$T/curl-calls" ]] || bad "helper unexpected second argument accessed security/curl"
reset_stubs or-ok
if helper openrouter-free --no-credits extra; then bad "helper accepted extra argument"; fi
grep -q 'Usage:' "$T/stderr" || bad "helper extra argument did not print usage"
[[ ! -s "$T/security-calls" && ! -s "$T/curl-calls" ]] || bad "helper extra argument accessed security/curl"

# 2. Credential absence/malformation and schema/request failures fail safe (exit 0, fixed labels).
expect_helper_status unavailable credential_absent or-missing-key openrouter-free
[[ ! -f "$T/curl-calls" ]] || bad "helper called curl without credential"
expect_helper_status unavailable invalid_credential or-badkey openrouter-free
expect_helper_status unavailable invalid_credential or-wrongprefix openrouter-free
expect_helper_status unavailable request_failed or-fail openrouter-free
expect_helper_status unavailable invalid_response or-badjson openrouter-free
expect_helper_status unavailable schema_mismatch or-schema openrouter-free
grep -q 'provider-raw-should-not-print' "$T/stdout" && bad "helper leaked raw provider response"
check_no_secret

# 3. OpenCode Go helper fixtures (window parsing, rate-limit 100%, absent/failure).
reset_stubs go-ok
if helper opencode-go; then
  "$JQ" -e '.provider=="opencode-go" and .status=="ok" and .windows.rolling.percent==0 and .windows.weekly.percent==33 and .windows.monthly.percent==4 and (.windows.rolling.resets_at|length>0)' "$T/stdout" >/dev/null || bad "go helper parsed fields wrong: $(cat "$T/stdout")"
  check_no_secret
else bad "go helper failed: $(cat "$T/stderr")"; fi
reset_stubs go-rate
helper opencode-go && true
"$JQ" -e '.status=="ok" and .windows.rolling.percent==100' "$T/stdout" >/dev/null || bad "go rate-limited window not capped to 100%"
expect_helper_status unavailable credential_absent go-missing-key opencode-go
expect_helper_status unavailable request_failed go-fail opencode-go
expect_helper_status unavailable invalid_response go-badjson opencode-go
expect_helper_status unavailable schema_mismatch go-schema opencode-go

# 4. check-credit.sh: Keychain-only, new fields, honest labels, .env/env not used, exit 0 absent.
reset_stubs or-ok
printf 'OPENROUTER_API_KEY=leak-dotenv\n' > "$R/.env"
mkdir -p "$T/minbin"
for c in bash python3 date grep cat dirname env; do p="$(command -v "$c" 2>/dev/null || true)"; [[ -n "$p" ]] && ln -sf "$p" "$T/minbin/$c"; done
if env HOME="$T/home" USER="testuser" TMPDIR="$T" PATH="$T/minbin" OPENROUTER_API_KEY="leak-env" "$R/scripts/check-credit.sh" >"$T/stdout" 2>"$T/stderr"; then
  grep -q '2 / 1,000 used (998 remaining; free daily limit, resets 00:00 UTC)' "$T/stdout" || bad "check-credit missing actual free daily fields/label"
  grep -q '\$12.25 (provider-reported credit; not spend)' "$T/stdout" || bad "check-credit missing provider-reported credit label"
  grep -q 'free daily limit' "$T/stdout" || bad "check-credit labels not preserved"
  if grep -q 'leak-dotenv\|leak-env\|OPENROUTER_API_KEY=' "$T/stdout" "$T/stderr"; then bad "check-credit leaked env/dotenv value"; fi
  if grep -q 'leak-dotenv' "$T/curl-stdin" "$T/curl-calls"; then bad "check-credit used .env credential"; fi
else bad "check-credit happy path failed: $(cat "$T/stderr")"; fi
check_no_secret
rm -f "$T/key-or" "$T/curl-calls" "$T/curl-env" "$T/curl-stdin"
if env HOME="$T/home" USER="testuser" TMPDIR="$T" PATH="$T/minbin" OPENROUTER_API_KEY="leak-env" "$R/scripts/check-credit.sh" >"$T/stdout" 2>"$T/stderr"; then
  grep -q 'Unavailable (Keychain credential openrouter-claude-code not found)' "$T/stdout" || bad "check-credit absent credential label wrong"
  [[ ! -f "$T/curl-calls" ]] || bad "check-credit queried API without credential"
else bad "check-credit absent credential should exit 0"; fi
check_no_secret
reset_stubs or-schema
if env HOME="$T/home" USER="testuser" TMPDIR="$T" PATH="$T/minbin" "$R/scripts/check-credit.sh" >"$T/stdout" 2>"$T/stderr"; then
  grep -q 'Unavailable (schema_mismatch)' "$T/stdout" || bad "check-credit schema mismatch not reported"
else bad "check-credit schema mismatch should exit 0"; fi
check_no_secret

# 5. Status line: payload fields, provider/profile, quota/cache, labels, privacy, exit 0.
status_payload='{"session_name":"Sess","agent":{"name":"devops-cicd"},"model":{"display_name":"z-ai/glm-5.3:free"},"workspace":{"current_dir":"'"$R"'"},"context_window":{"used_percentage":42,"total_input_tokens":1200,"total_output_tokens":34},"cost":{"total_duration_ms":125000},"rate_limits":{"five_hour":{"used_percentage":10,"resets_at":1782000000},"seven_day":{"used_percentage":20,"resets_at":1782086400}},"prompt":"PROMPT_SECRET_DO_NOT_PRINT"}'
run_status() {
  local payload="$1"; shift
  printf '%s' "$payload" | /usr/bin/env HOME="$T/home" USER="testuser" XDG_STATE_HOME="$T/state" TERM=xterm LANG=C ANTHROPIC_AUTH_TOKEN="$SECRET_OR" "$@" >"$T/stdout" 2>"$T/stderr"
}
rm -rf "$T/state/gnovoa"; mkdir -p "$T/state/gnovoa/status"
printf 'uat-ok' > "$T/state/gnovoa/status/uat.txt"
printf '#42 pass ci:pass' > "$T/state/gnovoa/status/pr.txt"
printf 'openrouter-free\n' > "$T/profile"
reset_stubs or-ok
if run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/scripts/claude-statusline.sh"; then
  out="$(cat "$T/stdout")"
  [[ "$out" == *"prov=openrouter-free prof=openrouter-free"* ]] || bad "statusline provider/profile missing: $out"
  [[ "$out" == *"z-ai/glm-5.3:free"* ]] || bad "statusline model missing: $out"
  [[ "$out" == *"ctx 42%"* && "$out" == *"tok 1.2k"* && "$out" == *"el 2m"* ]] || bad "statusline context/tokens/elapsed missing: $out"
  [[ "$out" == *"5h 10%"* && "$out" == *"7d 20%"* ]] || bad "statusline rate limits missing: $out"
  [[ "$out" == *"OR free daily 998/1000 left"* ]] || bad "statusline openrouter free quota missing: $out"
  [[ "$out" == *"UAT uat-ok"* && "$out" == *"PR #42 pass ci:pass"* ]] || bad "statusline status cache missing: $out"
  if grep -q -- "$SECRET_OR\|PROMPT_SECRET_DO_NOT_PRINT\|leak-env" "$T/stdout"; then bad "statusline leaked secret/prompt"; fi
  cache="$T/state/gnovoa/quota/openrouter-free.txt"
  [[ -f "$cache" ]] || bad "statusline quota cache not written"
  python3 - "$cache" <<'PY' || bad "statusline quota cache permissions not 0600"
import os, stat, sys
p = sys.argv[1]
m = stat.S_IMODE(os.stat(p).st_mode)
sys.exit(0 if m == 0o600 else 1)
PY
  if grep -q '/api/v1/credits' "$T/curl-calls"; then bad "statusline queried /credits (must be skipped)"; fi
  before="$(wc -l < "$T/curl-calls" 2>/dev/null | tr -d ' ')"
  run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/scripts/claude-statusline.sh" || bad "statusline second run failed"
  after="$(wc -l < "$T/curl-calls" 2>/dev/null | tr -d ' ')"
  [[ "$before" == "$after" ]] || bad "statusline did not reuse fresh quota cache"
  if grep -q -- "$SECRET_OR" "$T/stdout"; then bad "statusline cached output leaked secret"; fi
else bad "statusline openrouter path failed: $(cat "$T/stderr")"; fi
check_no_secret

# Wrapper hook path delegates to the protected implementation; scripts/ is a thin delegate.
run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline protected hook failed"
[[ "$(cat "$T/stdout")" == *"prov=openrouter-free"* ]] || bad "statusline protected hook did not render"
run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/scripts/claude-statusline.sh" || bad "statusline compatibility delegate failed"
[[ "$(cat "$T/stdout")" == *"prov=openrouter-free"* ]] || bad "statusline compatibility delegate did not delegate"

# 5b. Cache only ok results; failure backoff; stale ~ fallback within 15 minutes only.
cache="$T/state/gnovoa/quota/openrouter-free.txt"
failmark="$T/state/gnovoa/quota/openrouter-free.fail"
reset_stubs or-fail
rm -rf "$T/state/gnovoa/quota"
run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/scripts/claude-statusline.sh" || bad "statusline failure path crashed"
[[ "$(cat "$T/stdout")" == *"OR free daily n/a"* ]] || bad "statusline failure without cache did not show n/a"
[[ ! -f "$cache" ]] || bad "statusline cached an unavailable result"
[[ -f "$failmark" ]] || bad "statusline did not record failure backoff"
# Failure backoff skips a second provider call within the backoff window.
cp "$T/curl-calls" "$T/curl-before" 2>/dev/null || : > "$T/curl-before"
run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline backoff path crashed"
[[ "$(cat "$T/curl-calls")" == "$(cat "$T/curl-before")" ]] || bad "statusline failure backoff did not skip provider query"
# Seed a last-good cache, then fail and verify it is not overwritten and shows ~ within 15 min.
reset_stubs or-ok
rm -rf "$T/state/gnovoa/quota"
run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline seed cache run failed"
saved="$(cat "$cache")"
reset_stubs or-fail
python3 - "$cache" <<'PY'
import os, sys, time
p = sys.argv[1]
t = time.time() - 600
os.utime(p, (t, t))
PY
rm -f "$failmark"
run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline stale-failure run crashed"
[[ "$(cat "$T/stdout")" == *"~ OR free daily 998/1000 left"* ]] || bad "statusline did not show stale '~ ' fallback within 15 min: $(cat "$T/stdout")"
[[ "$(cat "$cache")" == "$saved" ]] || bad "statusline overwrote last-good cache with unavailable result"
# Older than 15 minutes: stale fallback is suppressed.
python3 - "$cache" <<'PY'
import os, sys, time
p = sys.argv[1]
t = time.time() - 1000
os.utime(p, (t, t))
PY
rm -f "$failmark"
run_status "$status_payload" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline expired-stale run crashed"
[[ "$(cat "$T/stdout")" != *"~ OR free daily"* ]] || bad "statusline showed stale fallback beyond 15 min"
[[ "$(cat "$T/stdout")" == *"OR free daily n/a"* ]] || bad "statusline beyond 15 min did not show n/a"
# Exact URL provider detection (no substring matching).
rm -rf "$T/state/gnovoa/quota"
for pair in \
  "https://openrouter.ai/api|openrouter-free" \
  "https://openrouter.ai.evil/api|other" \
  "https://evil-openrouter.ai/api|other" \
  "https://opencode.ai/inference/go/anthropic|opencode-go" \
  "https://api.anthropic.com|claude" \
  "https://api.anthropic.com.evil|other"; do
  url="${pair%%|*}"; want="${pair##*|}"
  reset_stubs or-ok
  run_status "$status_payload" ANTHROPIC_BASE_URL="$url" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline exact-host test crashed for $url"
  [[ "$(cat "$T/stdout")" == *"prov=$want "* ]] || bad "statusline provider detection wrong for $url: $(cat "$T/stdout")"
done
# Empty base URL is claude even when profile state says openrouter-free.
reset_stubs or-ok
run_status "$status_payload" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline empty-base test crashed"
[[ "$(cat "$T/stdout")" == *"prov=claude "* ]] || bad "statusline empty base URL not detected as claude: $(cat "$T/stdout")"

# 6. Status line: Go quota windows and default Anthropic rate limits.
reset_stubs go-ok
printf 'opencode-go-via-claude-code\n' > "$T/profile"
rm -rf "$T/state/gnovoa/quota"
if run_status '{"session_name":"S2","model":{"display_name":"deepseek-v4.1-flash"},"workspace":{"current_dir":"'"$R"'"},"context_window":{"used_percentage":15}}' ANTHROPIC_BASE_URL="https://opencode.ai/inference/go/anthropic" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/scripts/claude-statusline.sh"; then
  out="$(cat "$T/stdout")"
  [[ "$out" == *"prov=opencode-go prof=opencode-go-via-claude-code"* ]] || bad "statusline Go provider/profile missing: $out"
  [[ "$out" == *"Go (provider) 5h 0%↻"* && "$out" == *"wk 33%↻"* && "$out" == *"mo 4%↻"* ]] || bad "statusline Go quota windows missing: $out"
  [[ "$out" == *"tok ?"* && "$out" == *"el ?"* ]] || bad "statusline missing-value labels missing: $out"
else bad "statusline Go path failed: $(cat "$T/stderr")"; fi
check_no_secret
rm -rf "$T/state/gnovoa/quota"; rm -f "$T/profile"; : > "$T/curl-calls"
if run_status '{"session_name":"S3","model":{"display_name":"sonnet"},"workspace":{"current_dir":"'"$R"'"},"context_window":{"used_percentage":70},"rate_limits":{"five_hour":{"used_percentage":25,"resets_at":1782000000},"seven_day":{"used_percentage":40,"resets_at":1782086400}}}' /bin/bash "$R/scripts/claude-statusline.sh"; then
  out="$(cat "$T/stdout")"
  [[ "$out" == *"prov=claude prof=claude-pro-eval"* ]] || bad "statusline default provider/profile wrong: $out"
  [[ "$out" == *"5h 25%→00:00Z"* && "$out" == *"7d 40%"* ]] || bad "statusline default rate limits wrong: $out"
  [[ ! -s "$T/curl-calls" ]] || bad "statusline queried quota helper for default profile"
else bad "statusline default path failed: $(cat "$T/stderr")"; fi

# 7. Portable timeout selection/fallback (#251): timeout, gtimeout, and safe fallback without either.
make_minbin() {
  local dir="$1"; rm -rf "$dir"; mkdir -p "$dir"
  local c p
  for c in bash cat date git basename tr sed head python3 mkdir mv rm chmod stat sleep dirname env; do
    p="$(command -v "$c" 2>/dev/null || true)"; [[ -n "$p" ]] && ln -sf "$p" "$dir/$c"
  done
}
make_minbin "$T/minbin2"
printf '#!/bin/sh\nprintf "timeout %%s\\n" "$*" >> "%s/timeout-calls"\nshift\nexec "$@"\n' "$T" > "$T/minbin2/timeout"
printf '#!/bin/sh\nprintf "gtimeout %%s\\n" "$*" >> "%s/gtimeout-calls"\nshift\nexec "$@"\n' "$T" > "$T/minbin2/gtimeout"
chmod +x "$T/minbin2/timeout" "$T/minbin2/gtimeout"
rm -f "$T/timeout-calls" "$T/gtimeout-calls"
reset_stubs or-ok
rm -rf "$T/state/gnovoa/quota"
run_status "$status_payload" PATH="$T/minbin2" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/scripts/claude-statusline.sh" || bad "statusline timeout-selection run failed"
grep -q '^timeout ' "$T/timeout-calls" 2>/dev/null || bad "statusline did not prefer timeout when available"
[[ "$(cat "$T/stdout")" == *"OR free daily 998/1000 left"* ]] || bad "statusline timeout run did not render quota output: $(cat "$T/stdout")"
# gtimeout is used only when timeout is absent.
rm -f "$T/minbin2/timeout" "$T/gtimeout-calls"; rm -rf "$T/state/gnovoa/quota"
run_status "$status_payload" PATH="$T/minbin2" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/scripts/claude-statusline.sh" || bad "statusline gtimeout run failed"
grep -q '^gtimeout ' "$T/gtimeout-calls" 2>/dev/null || bad "statusline did not use gtimeout when timeout absent"
[[ "$(cat "$T/stdout")" == *"OR free daily 998/1000 left"* ]] || bad "statusline gtimeout run did not render quota output: $(cat "$T/stdout")"
# Neither wrapper: slow helper is bounded and killed; status line still exits 0 quickly.
rm -f "$T/minbin2/gtimeout"; rm -rf "$T/state/gnovoa/quota"
cp "$R/.claude/hooks/provider-quota.sh" "$T/helper.real"
cat > "$R/.claude/hooks/provider-quota.sh" <<'EOF'
#!/bin/sh
sleep 10
printf '%s' '{"provider":"openrouter-free","status":"ok","free_daily":{"used":1,"limit":10,"remaining":9}}'
EOF
chmod +x "$R/.claude/hooks/provider-quota.sh"
start="$(python3 -c 'import time; print(time.monotonic())')"
run_status "$status_payload" PATH="$T/minbin2" ANTHROPIC_BASE_URL="https://openrouter.ai/api" CLAUDE_PROFILE_STATE="$T/profile" /bin/bash "$R/.claude/hooks/claude-statusline.sh" || bad "statusline fallback-bounded run failed"
end="$(python3 -c 'import time; print(time.monotonic())')"
mv "$T/helper.real" "$R/.claude/hooks/provider-quota.sh"
python3 - "$start" "$end" <<'PY' || bad "statusline fallback did not bound slow helper"
import sys
start, end = float(sys.argv[1]), float(sys.argv[2])
s = end - start
sys.exit(0 if s <= 6.0 else 1)
PY
[[ "$(cat "$T/stdout")" == *"OR free daily n/a"* ]] || bad "statusline fallback did not render unavailable quota: $(cat "$T/stdout")"

# 8. Static hardening contracts (implementation lives only under protected .claude/hooks/).
! grep -q 'ROOT_DIR/\.env\|if.*\.env\|OPENROUTER_API_KEY' "$ROOT/scripts/check-credit.sh" || bad "check-credit still references plaintext .env/OPENROUTER_API_KEY"
grep -q '.claude/hooks/provider-quota.sh' "$ROOT/scripts/check-credit.sh" || bad "check-credit does not use protected quota helper"
grep -q 'SECURITY=/usr/bin/security' "$ROOT/.claude/hooks/provider-quota.sh" || bad "quota helper security path not fixed"
grep -Fq 'Usage: $0 openrouter-free|opencode-go [--no-credits]' "$ROOT/.claude/hooks/provider-quota.sh" || bad "quota helper usage guard missing"
# check-credit.sh python invocations must be isolated (-B -I).
python3 - "$ROOT/scripts/check-credit.sh" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
for m in re.finditer(r"\bpython3\b[^\n]*", s):
    if "-B -I" not in m.group(0):
        print("unhardened python3 invocation: " + m.group(0), file=sys.stderr)
        sys.exit(1)
PY
if [[ $? -ne 0 ]]; then bad "check-credit python3 invocations must use -B -I"; fi
grep -q 'CURL=/usr/bin/curl' "$ROOT/.claude/hooks/provider-quota.sh" || bad "quota helper curl path not fixed"
grep -q -- '-K -' "$ROOT/.claude/hooks/provider-quota.sh" || bad "quota helper stdin config missing"
! grep -q 'SECURITY=/usr/bin/security' "$ROOT/scripts/provider-quota.sh" || bad "scripts/provider-quota.sh still contains implementation"
! grep -q 'quota_text()' "$ROOT/scripts/claude-statusline.sh" || bad "scripts/claude-statusline.sh still contains implementation"
grep -q 'append-system-prompt' "$ROOT/scripts/claude-operator.sh" || bad "operator appended classification instruction missing"
grep -q 'gtimeout' "$ROOT/.claude/hooks/claude-statusline.sh" && grep -q 'command -v timeout' "$ROOT/.claude/hooks/claude-statusline.sh" || bad "statusline portable timeout chain missing"
# No protected hook/helper executes a file outside .claude/hooks/ in non-comment code.
python3 - "$ROOT" <<'PY' || bad "protected hook references a path outside .claude/hooks/"
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
for p in sorted((root / ".claude/hooks").iterdir()):
    if p.suffix not in (".sh", ".py") or not p.is_file():
        continue
    for n, line in enumerate(p.read_text().splitlines(), 1):
        if line.lstrip().startswith("#"):
            continue
        if re.search(r"(?<![A-Za-z0-9_.-])scripts/[A-Za-z0-9_.-]+\.(?:sh|py)", line):
            print("%s:%d references unprotected scripts/" % (p.name, n), file=sys.stderr)
            sys.exit(1)
PY

if [[ "$FAIL" -eq 0 ]]; then echo "provider-quota: all behavioural tests passed"; else exit 1; fi
