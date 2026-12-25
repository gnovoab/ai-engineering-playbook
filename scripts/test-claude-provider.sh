#!/usr/bin/env bash
# Offline behavioural tests for scripts/claude-provider.sh and the operator settings/permission
# merge. Stubs replace fixed /usr/bin/security and /usr/bin/curl in a temporary copy of the scripts,
# and a temporary HOME provides a fake Claude CLI. No real Keychain, network, credential or model
# call is used. Run by validate-agents.sh.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/test-claude-provider.XXXXXX")"
trap 'rm -rf "$T"' EXIT
JQ="$(command -v jq || true)"
[[ -n "$JQ" ]] || { echo "claude-provider: jq unavailable; cannot run offline tests" >&2; exit 1; }
FAIL=0
bad() { echo "  - $1" >&2; FAIL=1; }
SECRET_GO="$(printf '%s' go-test-dummy-value)"
SECRET_OR="sk-or-$(printf '%s' dummy-test-value)"

R="$T/repo"
rm -rf "$R"; mkdir -p "$R/scripts" "$R/adapters/claude" "$R/.claude" "$T/bin" "$T/home/.local/bin" "$T/tmp"
cp "$ROOT/scripts/claude-operator.sh" "$ROOT/scripts/claude-settings.sh" "$ROOT/scripts/claude-statusline.sh" "$ROOT/scripts/claude-notify.sh" "$ROOT/scripts/validate-claude-settings.py" "$R/scripts/"
cp "$ROOT/adapters/claude/operating-profiles.json" "$R/adapters/claude/operating-profiles.json"
cp "$ROOT/.claude/settings.json" "$R/.claude/settings.json"
printf 'coordinator=disabled\n' > "$R/.claude/activation"
chmod +x "$R/scripts/claude-operator.sh" "$R/scripts/claude-settings.sh"

python3 - "$T" "$R" "$ROOT" <<'PY'
import os, pathlib, stat, sys
T, R, ROOT = sys.argv[1:4]
T = pathlib.Path(T); R = pathlib.Path(R); ROOT = pathlib.Path(ROOT)
# Patch only the temporary copy's fixed binary paths to offline stubs; source remains fixed.
src = (ROOT / "scripts/claude-provider.sh").read_text()
src = src.replace("/usr/bin/security", str(T / "bin/security")).replace("/usr/bin/curl", str(T / "bin/curl")).replace("ENV_BIN=/usr/bin/env", "ENV_BIN=" + str(T / "bin/env"))
(R / "scripts/claude-provider.sh").write_text(src)
os.chmod(R / "scripts/claude-provider.sh", 0o755)

def write(path, text):
    path.write_text(text)
    os.chmod(path, 0o755)

write(T / "bin/security", f'''#!/bin/sh
case "$*" in
  *opencode-go-claude-code*) cat "{T}/key-go" 2>/dev/null || exit 44 ;;
  *openrouter-claude-code*) cat "{T}/key-or" 2>/dev/null || exit 44 ;;
  *) exit 44 ;;
esac
''')
write(T / "bin/env", f'''#!/bin/sh
printf '%s\\n' "$*" >> "{T}/env-calls"
exec /usr/bin/env "$@"
''')
write(T / "bin/curl", f'''#!/bin/sh
printf '%s\\n' "$*" >> "{T}/curl-calls"
env | sort > "{T}/curl-env"
case " $* " in *" -K "*) cat >/dev/null 2>/dev/null || true ;; esac
mode="$(cat "{T}/curl-mode" 2>/dev/null || echo fail)"
case "$*" in
  *opencode.ai*)
    case "$mode" in
      go-ok) echo '{{"data":[{{"id":"deepseek-v4.1-flash"}}]}}' ;;
      go-missing) echo '{{"data":[{{"id":"other-model"}}]}}' ;;
      *) exit 22 ;;
    esac ;;
  *openrouter.ai*)
    case "$mode" in
      or-ok) echo '{{"data":[{{"id":"z-ai/glm-5.3:free","pricing":{{"prompt":"0","completion":"0"}}}}]}}' ;;
      or-paid) echo '{{"data":[{{"id":"z-ai/glm-5.3:free","pricing":{{"prompt":"0.000001","completion":"0"}}}}]}}' ;;
      or-missing) echo '{{"data":[{{"id":"other:free","pricing":{{"prompt":"0","completion":"0"}}}}]}}' ;;
      *) exit 22 ;;
    esac ;;
  *) exit 22 ;;
esac
''')
write(T / "home/.local/bin/claude", f'''#!/bin/sh
settings=""; prev=""
for a in "$@"; do
  [ "$prev" = "--settings" ] && settings="$a"
  prev="$a"
done
[ -n "$settings" ] && cp "$settings" "{T}/settings.json"
{{
  echo "ARGS:$*"
  echo "BASE:${{ANTHROPIC_BASE_URL:-}}"
  echo "TOKEN_SET:$([ -n "${{ANTHROPIC_AUTH_TOKEN:-}}" ] && echo yes || echo no)"
  printf '%s' "${{ANTHROPIC_AUTH_TOKEN:-}}" > "{T}/claude-token"
  echo "APIKEY_SET:$([ -n "${{ANTHROPIC_API_KEY:-}}" ] && echo yes || echo no)"
  echo "OPENAI_SET:$([ -n "${{OPENAI_API_KEY:-}}" ] && echo yes || echo no)"
  echo "OPENROUTER_SET:$([ -n "${{OPENROUTER_API_KEY:-}}" ] && echo yes || echo no)"
  echo "BASHENV_SET:$([ -n "${{BASH_ENV:-}}" ] && echo yes || echo no)"
  echo "OAUTH_SET:$([ -n "${{CLAUDE_CODE_OAUTH_TOKEN:-}}" ] && echo yes || echo no)"
  echo "NESTED_SET:$([ -n "${{CLAUDECODE:-}}" ] && echo yes || echo no)"
  echo "MODEL:${{ANTHROPIC_MODEL:-}}|${{ANTHROPIC_DEFAULT_SONNET_MODEL:-}}|${{ANTHROPIC_DEFAULT_OPUS_MODEL:-}}|${{ANTHROPIC_DEFAULT_HAIKU_MODEL:-}}|${{ANTHROPIC_DEFAULT_FABLE_MODEL:-}}|${{ANTHROPIC_SMALL_FAST_MODEL:-}}|${{CLAUDE_CODE_SUBAGENT_MODEL:-}}"
  echo "NONESS:${{CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC:-}}"
  echo "PROFILE:$(cat "${{CLAUDE_PROFILE_STATE:-/nonexistent}}" 2>/dev/null || true)"
  echo "CLASS:${{CLAUDE_DATA_CLASSIFICATION:-}}"
  echo "FREEPROV:${{CLAUDE_FREE_PROVIDER:-}}"
  echo "PWD:$PWD"
}} > "{T}/out"
''')
PY
chmod +x "$T/bin/security" "$T/bin/curl" "$T/bin/env" "$T/home/.local/bin/claude" "$R/scripts/claude-provider.sh"

reset_ok() {
  rm -f "$T/out" "$T/settings.json" "$T/claude-token" "$T/stdout" "$T/stderr" "$T/curl-calls" "$T/curl-env" "$T/env-calls"
  printf '%s' "$SECRET_GO" > "$T/key-go"; chmod 600 "$T/key-go"
  printf '%s' "$SECRET_OR" > "$T/key-or"; chmod 600 "$T/key-or"
  printf '%s' "${1:-go-ok}" > "$T/curl-mode"
  mkdir -p "$R"; cp "$ROOT/adapters/claude/operating-profiles.json" "$R/adapters/claude/operating-profiles.json"
  cp "$ROOT/.claude/settings.json" "$R/.claude/settings.json"
}
run_provider() {
  rm -f "$T/out" "$T/settings.json" "$T/claude-token" "$T/stdout" "$T/stderr"
  env HOME="$T/home" USER="testuser" TMPDIR="$T/tmp" TERM=xterm LANG=C \
      OPENAI_API_KEY="leak-openai" OPENROUTER_API_KEY="leak-openrouter" ANTHROPIC_API_KEY="leak-anthropic" BASH_ENV="$T/evil" \
      CLAUDE_CODE_OAUTH_TOKEN="leak-oauth" CLAUDECODE=1 HTTPS_PROXY="http://leak-proxy" ALL_PROXY="http://leak-proxy" CURL_HOME="$T/evil" SSL_CERT_FILE="$T/evil" CURL_CA_BUNDLE="$T/evil" \
      "$R/scripts/claude-provider.sh" "$@" >"$T/stdout" 2>"$T/stderr"
}
expect_fail() {
  rm -f "$T/out" "$T/settings.json" "$T/claude-token"
  if run_provider "$@"; then bad "should have failed: $*"; fi
  [[ ! -f "$T/out" ]] || bad "claude started despite failure: $*"
}
R_REAL="$(cd "$T" 2>/dev/null && pwd || printf '%s' "$T")/repo"
EXPECTED_SL="r='$R_REAL'; case \"\$r\" in /*) exec /bin/bash --norc --noprofile '$R_REAL/.claude/hooks/claude-statusline.sh';; *) exec /bin/bash --norc --noprofile \"\${CLAUDE_PROJECT_DIR:?}/.claude/hooks/claude-statusline.sh\";; esac"
EXPECTED_WT="r='$R_REAL'; case \"\$r\" in /*) python3 -B -I '$R_REAL/.claude/hooks/terminal-state.py' waiting >/dev/null 2>&1;; *) python3 -B -I \"\${CLAUDE_PROJECT_DIR:-/nonexistent}/.claude/hooks/terminal-state.py\" waiting >/dev/null 2>&1;; esac; exit 0"
check_common_settings() {
  "$JQ" -e --arg sl "$EXPECTED_SL" --arg wt "$EXPECTED_WT" '
    .model == "sonnet"
    and .env == {"CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH":"1"}
    and .permissions.defaultMode == "acceptEdits"
    and .permissions.disableBypassPermissionsMode == "disable"
    and (.permissions.deny | length >= 20)
    and (.permissions.deny | index("Bash(gh pr merge:*)") != null)
    and (.permissions.deny | index("Bash(git push --force:*)") != null)
    and (.permissions.deny | index("Edit(~/.colima/**)") != null)
    and (.permissions.deny | index("Edit(~/.docker-agent/**)") != null)
    and (.permissions.deny | index("Read(~/.colima/_lima/_config/**)") != null)
    and (.permissions.deny | index("Edit(~/.colima-agents-setup/**)") != null)
    and (.permissions.deny | index("Edit(~/.colima-agents-empty/**)") != null)
    and (.permissions.deny | index("Edit(~/agents-setup/**)") != null)
    and .sandbox.enabled == true
    and .sandbox.failIfUnavailable == true
    and .sandbox.allowUnsandboxedCommands == false
    and .sandbox.enableWeakerNetworkIsolation == true
    and .sandbox.autoAllowBashIfSandboxed == true
    and .sandbox.network == {"allowedDomains":["github.com","api.github.com","registry.npmjs.org","services.gradle.org"],"allowLocalBinding":true}
    and (.sandbox.filesystem.denyWrite | length >= 3)
    and (.sandbox.filesystem.denyRead | length >= 10)
    and (.sandbox.filesystem.denyWrite | index("~/.colima") != null)
    and (.sandbox.filesystem.denyWrite | index("~/.docker-agent") != null)
    and (.sandbox.filesystem.denyWrite | index("~/.colima-agents-setup") != null)
    and (.sandbox.filesystem.denyWrite | index("~/.colima-agents-empty") != null)
    and (.sandbox.filesystem.denyWrite | index("~/agents-setup") != null)
    and (.sandbox.filesystem.denyRead | index("~/.colima/_lima/_config") != null)
    and (.permissions.allow | length == 8)
    and ([.permissions.allow[] | test("^Bash\\(gh (pr view|pr list|pr diff|pr checks|issue view|issue list|run view|repo view):\\*\\)$")] | all)
    and .hooks.Notification != null
    and ([.hooks.Notification[].hooks[] | select(.command == $wt)] | length == 1)
    and (.hooks.PreToolUse | length == 2)
    and .hooks.PreToolUse[0].matcher == "Bash"
    and .hooks.PreToolUse[0].hooks[0].onFailure == "block"
    and .hooks.PreToolUse[1].matcher == ".*"
    and .hooks.UserPromptSubmit != null
    and .hooks.Stop != null
    and .statusLine.type == "command"
    and .statusLine.refreshInterval == 60
    and .statusLine.command == $sl
  ' "$T/settings.json" >/dev/null || bad "merged settings security invariants failed"
}
check_no_secret_leak() {
  local secret="$1" f
  for f in "$T/stdout" "$T/stderr" "$T/out" "$T/settings.json" "$T/curl-calls" "$T/env-calls"; do
    if [[ -f "$f" ]] && grep -q -- "$secret" "$f"; then bad "credential leaked to ${f##*/}"; fi
  done
  if find "$T/tmp" -maxdepth 1 -name 'claude-provider-key.*' -print 2>/dev/null | grep -q .; then bad "temporary key file persisted"; fi
}

# 1. Go profile happy path and env/settings/credential checks.
reset_ok go-ok
if run_provider --profile opencode-go-via-claude-code TOOLING; then
  [[ -f "$T/out" && -f "$T/settings.json" ]] || bad "Go launch did not reach stub claude/settings"
  grep -q '^BASE:https://opencode.ai/inference/go/anthropic$' "$T/out" || bad "Go base URL not pinned"
  grep -q '^TOKEN_SET:yes$' "$T/out" || bad "Go token not exported"
  cmp -s "$T/claude-token" "$T/key-go" || bad "Go token mismatch"
  grep -q '^APIKEY_SET:no$' "$T/out" || bad "ANTHROPIC_API_KEY not scrubbed"
  grep -q '^OPENAI_SET:no$' "$T/out" || bad "OPENAI_API_KEY not scrubbed"
  grep -q '^OPENROUTER_SET:no$' "$T/out" || bad "OPENROUTER_API_KEY not scrubbed"
  grep -q '^BASHENV_SET:no$' "$T/out" || bad "BASH_ENV not scrubbed"
  grep -q '^OAUTH_SET:no$' "$T/out" || bad "CLAUDE_CODE_OAUTH_TOKEN not scrubbed"
  grep -q '^NESTED_SET:no$' "$T/out" || bad "nested CLAUDECODE marker not scrubbed"
  if grep -qE 'HTTPS_PROXY|ALL_PROXY|CURL_HOME|SSL_CERT_FILE|CURL_CA_BUNDLE' "$T/curl-env"; then bad "curl preflight inherited environment"; fi
  grep -q -- '-q --proto =https --max-redirs 0' "$T/curl-calls" || bad "curl preflight not hardened"
  grep -q '^MODEL:deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash$' "$T/out" || bad "Go model pins wrong"
  grep -q '^NONESS:1$' "$T/out" || bad "nonessential traffic not disabled"
  grep -q '^PROFILE:opencode-go-via-claude-code$' "$T/out" || bad "profile state not isolated"
  grep -q -- '--agent platform-operator --name TOOLING --settings' "$T/out" || bad "operator role/args wrong"
  check_common_settings
  check_no_secret_leak "$SECRET_GO"
else bad "Go happy path failed: $(cat "$T/stderr")"; fi

# 2. OpenRouter free profile happy path (classification required/recorded + appended instruction).
reset_ok or-ok
if run_provider --profile openrouter-free --data-classification public TOOLING; then
  [[ -f "$T/out" && -f "$T/settings.json" ]] || bad "OpenRouter launch did not reach stub claude/settings"
  grep -q '^BASE:https://openrouter.ai/api$' "$T/out" || bad "OpenRouter base URL not pinned"
  cmp -s "$T/claude-token" "$T/key-or" || bad "OpenRouter token mismatch"
  grep -q '^MODEL:z-ai/glm-5.3:free|z-ai/glm-5.3:free|z-ai/glm-5.3:free|z-ai/glm-5.3:free|z-ai/glm-5.3:free|z-ai/glm-5.3:free|z-ai/glm-5.3:free$' "$T/out" || bad "OpenRouter model pins wrong"
  grep -q '^NONESS:1$' "$T/out" || bad "OpenRouter nonessential traffic not disabled"
  grep -q '^PROFILE:openrouter-free$' "$T/out" || bad "OpenRouter profile state not isolated"
  grep -q '^CLASS:public$' "$T/out" || bad "OpenRouter data classification not passed to child env"
  grep -q '^FREEPROV:1$' "$T/out" || bad "OpenRouter free-provider marker missing"
  grep -q -- '--append-system-prompt Free-provider data-handling restriction' "$T/out" || bad "OpenRouter appended free-provider system-prompt instruction missing"
  grep -q 'Never send confidential, restricted, proprietary' "$T/out" || bad "OpenRouter instruction does not forbid confidential/restricted material"
  check_common_settings
  check_no_secret_leak "$SECRET_OR"
else bad "OpenRouter happy path failed: $(cat "$T/stderr")"; fi

# 2b. Free profile accepts the other free-safe class; Go accepts classification optionally and records it.
reset_ok or-ok
if run_provider --profile openrouter-free --data-classification=non-confidential-internal TOOLING; then
  grep -q '^CLASS:non-confidential-internal$' "$T/out" || bad "free-safe classification not recorded for OpenRouter"
  grep -q -- '--append-system-prompt Free-provider data-handling restriction' "$T/out" || bad "free instruction missing for non-confidential-internal"
else bad "OpenRouter non-confidential-internal happy path failed: $(cat "$T/stderr")"; fi
reset_ok go-ok
if run_provider --profile opencode-go-via-claude-code --data-classification confidential TOOLING; then
  grep -q '^CLASS:confidential$' "$T/out" || bad "optional non-free classification not recorded"
  grep -q '^FREEPROV:0$' "$T/out" || bad "non-free provider marker wrong"
  grep -q -- '--append-system-prompt Data classification for this session is confidential' "$T/out" || bad "non-free classification instruction missing"
else bad "Go optional classification path failed: $(cat "$T/stderr")"; fi

# 3. Fail-closed cases: stub claude must not run.
reset_ok go-ok
rm -f "$T/key-go"; expect_fail --profile opencode-go-via-claude-code TOOLING
reset_ok go-ok
printf 'bad key' > "$T/key-go"; expect_fail --profile opencode-go-via-claude-code TOOLING
reset_ok go-missing; expect_fail --profile opencode-go-via-claude-code TOOLING
reset_ok fail; expect_fail --profile opencode-go-via-claude-code TOOLING
reset_ok or-paid; expect_fail --profile openrouter-free --data-classification public TOOLING
reset_ok or-missing; expect_fail --profile openrouter-free --data-classification public TOOLING
reset_ok fail; expect_fail --profile openrouter-free --data-classification public TOOLING
reset_ok or-ok; printf 'not-an-openrouter-key' > "$T/key-or"; expect_fail --profile openrouter-free --data-classification public TOOLING
reset_ok go-ok; expect_fail --profile unknown-profile TOOLING
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code FRAMEWORK
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING --model sonnet
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING --dangerously-skip-permissions
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code --profile openrouter-free TOOLING
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING TOOLING
reset_ok go-ok
if env HOME="$T/home" USER="testuser" TMPDIR="$T/tmp" CLAUDE_CODE_USE_BEDROCK=1 "$R/scripts/claude-provider.sh" --profile opencode-go-via-claude-code TOOLING >"$T/stdout" 2>"$T/stderr"; then bad "route env override should fail"; fi
[[ ! -f "$T/out" ]] || bad "route env override started claude"
# 3b. Classification gate and free-only/alias/override hardening (fail closed).
reset_ok or-ok; expect_fail --profile openrouter-free TOOLING
reset_ok or-ok; expect_fail --profile openrouter-free --data-classification confidential TOOLING
reset_ok or-ok; expect_fail --profile openrouter-free --data-classification restricted TOOLING
reset_ok or-ok; expect_fail --profile openrouter-free --data-classification secret TOOLING
reset_ok or-ok; expect_fail --profile openrouter-free --data-classification public --data-classification synthetic TOOLING
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code --data-classification bogus TOOLING
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code --data-classification confidential TOOLING --model sonnet
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING --settings /tmp/x
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING --fallback model
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING --provider openrouter-free
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING --permission-mode bypassPermissions
reset_ok go-ok; expect_fail --profile opencode-go-via-claude-code TOOLING --allow-dangerously-skip-permissions
reset_ok or-ok; expect_fail --profile openrouter-free --data-classification public TOOLING --model z-ai/glm-5.3:free
reset_ok go-ok
if env HOME="$T/home" USER="testuser" TMPDIR="$T/tmp" ANTHROPIC_BASE_URL="https://evil.example" "$R/scripts/claude-provider.sh" --profile openrouter-free --data-classification public TOOLING >"$T/stdout" 2>"$T/stderr"; then bad "base-url env override should fail"; fi
[[ ! -f "$T/out" ]] || bad "base-url env override started claude"
reset_ok go-ok
if env HOME="$T/home" USER="testuser" TMPDIR="$T/tmp" ANTHROPIC_MODEL="paid-model" "$R/scripts/claude-provider.sh" --profile opencode-go-via-claude-code TOOLING >"$T/stdout" 2>"$T/stderr"; then bad "model env override should fail"; fi
[[ ! -f "$T/out" ]] || bad "model env override started claude"
reset_ok go-ok
if env HOME="$T/home" USER="testuser" TMPDIR="$T/tmp" CLAUDE_CODE_USE_VERTEX=1 "$R/scripts/claude-provider.sh" --profile openrouter-free --data-classification public TOOLING >"$T/stdout" 2>"$T/stderr"; then bad "vertex route env override should fail"; fi
[[ ! -f "$T/out" ]] || bad "vertex route env override started claude"
reset_ok go-ok
if env HOME="$T/home" USER="testuser" TMPDIR="$T/tmp" CLAUDE_FREE_PROVIDER=1 CLAUDE_DATA_CLASSIFICATION=confidential "$R/scripts/claude-operator.sh" --dry-run TOOLING >"$T/stdout" 2>"$T/stderr"; then bad "operator accepted confidential free-provider classification"; fi

# 4. Mutated profile contracts fail closed.
reset_ok go-ok
"$JQ" '.profiles["opencode-go-via-claude-code"].base_url = "https://evil.example"' "$ROOT/adapters/claude/operating-profiles.json" > "$R/adapters/claude/operating-profiles.json"
expect_fail --profile opencode-go-via-claude-code TOOLING
reset_ok go-ok
"$JQ" '.profiles["opencode-go-via-claude-code"].paid_fallback = true' "$ROOT/adapters/claude/operating-profiles.json" > "$R/adapters/claude/operating-profiles.json"
expect_fail --profile opencode-go-via-claude-code TOOLING
reset_ok go-ok
"$JQ" '.profiles["openrouter-free"].model = "z-ai/paid-model"' "$ROOT/adapters/claude/operating-profiles.json" > "$R/adapters/claude/operating-profiles.json"
printf 'or-ok' > "$T/curl-mode"
expect_fail --profile openrouter-free --data-classification public TOOLING
reset_ok or-ok
"$JQ" '.profiles["openrouter-free"].manual_launch_only = false' "$ROOT/adapters/claude/operating-profiles.json" > "$R/adapters/claude/operating-profiles.json"
expect_fail --profile openrouter-free --data-classification public TOOLING
for mutation in \
  '.profiles["openrouter-free"].model = "openrouter/free"' \
  '.profiles["openrouter-free"].model = "z-ai/glm-5.3:free:free"' \
  '.profiles["openrouter-free"].model = "~z-ai/glm-latest:free"' \
  '.profiles["openrouter-free"].model = "z-ai/glm-*:free"' \
  '.profiles["openrouter-free"].requires_data_classification = false' \
  '.profiles["openrouter-free"].allowed_data_classifications = ["public","confidential"]' \
  '.profiles["openrouter-free"].allowed_data_classifications = []' \
  '.profiles["openrouter-free"].allowed_data_classifications = ["public","restricted"]' \
  '.profiles["openrouter-free"].fallback_models = ["paid/model"]' \
  '.profiles["openrouter-free"].plugins = ["web"]' \
  '.profiles["openrouter-free"].aliases = ["glm"]' \
  '.profiles["opencode-go-via-claude-code"].fallback_models = ["paid/model"]'; do
  reset_ok or-ok
  "$JQ" "$mutation" "$ROOT/adapters/claude/operating-profiles.json" > "$R/adapters/claude/operating-profiles.json"
  if [[ "$mutation" == *'opencode-go'* ]]; then expect_fail --profile opencode-go-via-claude-code TOOLING; else expect_fail --profile openrouter-free --data-classification public TOOLING; fi
done

# 5. Operator settings validation preserves the wired Bash-guard hook and rejects weakened settings.
reset_ok go-ok
if run_provider --profile opencode-go-via-claude-code TOOLING; then
  "$JQ" -e --arg sl "$EXPECTED_SL" --arg wt "$EXPECTED_WT" '([.hooks.Notification[].hooks[] | select(.command == $wt)] | length == 1) and (.hooks.PreToolUse | length == 2) and .hooks.PreToolUse[0].hooks[0].onFailure == "block" and .hooks.UserPromptSubmit != null and .hooks.Stop != null and .hooks.Notification != null and .statusLine.command == $sl' "$T/settings.json" >/dev/null || bad "operator merge dropped or weakened the Bash-guard hook/Notification/state hooks or status line"
else bad "hook preservation run failed"; fi
# Weakened canonical settings must fail closed before Claude starts.
for mutation in "s['permissions']['deny'].pop(0)" "s['permissions']['deny'].remove('Read(~/.ssh/**)')" "s['permissions']['deny'].remove('Bash(gh api --method PUT:*)')" "s['permissions']['deny'].append('Read(~/.config/gh/**)')" "s['permissions']['allow'].append('Bash(*)')" "s['permissions']['defaultMode']='default'" "s['permissions']['deny'].append(7)" "s['sandbox']['autoAllowBashIfSandboxed']=False" "s['sandbox']['filesystem']['denyWrite'].remove('.claude')" "s['sandbox']['filesystem']['denyRead'].remove('~/.ssh')" "s['sandbox']['filesystem']['allow']=['/']" "s['sandbox']['allowUnsandboxedCommands']=True" "s['hooks'].pop('PreToolUse')" "s['hooks']['PreToolUse'][0].__setitem__('extra','x')" "s['hooks']['PreToolUse'][0]['hooks'][0].__setitem__('timeout',3600)" "s['hooks']['PreToolUse'][0]['hooks'][0].__setitem__('command','true')" "s['hooks']['PreToolUse'].reverse()" "s['hooks']['UserPromptSubmit'][0]['hooks'][0]['onFailure']='block'" "s['hooks']['Stop'][0]['hooks'][0].__setitem__('command','true')" "s['hooks'].__setitem__('PostToolUse',[])" "s['hooks']['Notification']=[]" "s['hooks']['PreToolUse'].append(s['hooks']['PreToolUse'][1])" "s['hooks']['PreToolUse'][1].__setitem__('matcher','Write')" "s['hooks']['Stop'][0]['hooks'].append(s['hooks']['Stop'][0]['hooks'][0])" "s['statusLine']['command']='true'" "s['statusLine']['type']='text'" "s['statusLine']['refreshInterval']=30" "s.__setitem__('apiKeyHelper','/bin/true')" "s['permissions'].__setitem__('ask',['Bash(*)'])"; do
  reset_ok go-ok
  MUT="$mutation" python3 - "$R/.claude/settings.json" <<'PY'
import json, os, sys
p = sys.argv[1]; s = json.load(open(p)); exec(os.environ["MUT"], {"s": s}); json.dump(s, open(p, "w"))
PY
  expect_fail --profile opencode-go-via-claude-code TOOLING
done

reset_ok go-ok
printf 'bad"key1234' > "$T/key-go"; expect_fail --profile opencode-go-via-claude-code TOOLING
reset_ok go-ok
printf 'bad\\key1234' > "$T/key-go"; expect_fail --profile opencode-go-via-claude-code TOOLING
# Provider --dry-run validates contract without starting Claude; still must not leak or pass bare argv secret.
reset_ok go-ok
if run_provider --profile opencode-go-via-claude-code --dry-run TOOLING; then
  [[ ! -f "$T/out" ]] || bad "provider dry-run started Claude"
  grep -q 'would run: claude --agent platform-operator' "$T/stdout" || bad "dry-run summary missing"
  check_no_secret_leak "$SECRET_GO"
else bad "dry-run path failed: $(cat "$T/stderr")"; fi
# 6. Static hardening contracts in the actual source.
grep -q 'SECURITY=/usr/bin/security' "$ROOT/scripts/claude-provider.sh" || bad "provider security path not fixed"
grep -q 'CURL=/usr/bin/curl' "$ROOT/scripts/claude-provider.sh" || bad "provider curl path not fixed"
! grep -qE 'GO_SECURITY_BIN|GO_CURL_BIN|GO_KEYCHAIN' "$ROOT/scripts/claude-provider.sh" || bad "provider still has env binary override"
! grep -qE '"enabledPlugins"[[:space:]]*:' "$ROOT/scripts/claude-provider.sh" "$ROOT/scripts/claude-operator.sh" || bad "unexpected plugin overlay remains"
grep -q '/usr/bin/env' "$ROOT/scripts/claude-provider.sh" || bad "provider does not use env -i scrub"
! grep -q 'ANTHROPIC_AUTH_TOKEN=$KEY' "$ROOT/scripts/claude-provider.sh" || bad "provider still passes token in env argv"
grep -q 'read -r ANTHROPIC_AUTH_TOKEN <&3' "$ROOT/scripts/claude-provider.sh" || bad "provider fd-3 pipe handoff missing"
! grep -q 'KEYFILE\|claude-provider-key' "$ROOT/scripts/claude-provider.sh" || bad "provider still uses a key file"
grep -q 'CLAUDE_DATA_CLASSIFICATION' "$ROOT/scripts/claude-provider.sh" "$ROOT/scripts/claude-operator.sh" || bad "classification context missing"
grep -q 'allowed_data_classifications' "$ROOT/scripts/claude-provider.sh" "$ROOT/adapters/claude/operating-profiles.json" || bad "classification profile metadata missing"
grep -q -- '--append-system-prompt' "$ROOT/scripts/claude-operator.sh" || bad "appended system-prompt classification restriction missing"
grep -q 'ANTHROPIC_BASE_URL' "$ROOT/scripts/claude-provider.sh" || bad "route env override refusal missing"
! grep -q 'ROOT_DIR/\.env\|if.*\.env\|OPENROUTER_API_KEY' "$ROOT/scripts/check-credit.sh" || bad "check-credit still references .env/plaintext key path"
grep -q 'SECURITY=/usr/bin/security' "$ROOT/scripts/provider-quota.sh" || bad "quota helper security path not fixed"
grep -q 'CURL=/usr/bin/curl' "$ROOT/scripts/provider-quota.sh" || bad "quota helper curl path not fixed"
grep -q -- '-K -' "$ROOT/scripts/provider-quota.sh" || bad "quota helper does not pass token via stdin config"
! grep -qE 'Authorization: Bearer \$KEY.*curl|curl.*Bearer \$KEY' "$ROOT/scripts/provider-quota.sh" || bad "quota helper passes token in argv"
grep -q 'gtimeout' "$ROOT/scripts/claude-statusline.sh" && grep -q 'command -v timeout' "$ROOT/scripts/claude-statusline.sh" || bad "statusline portable timeout fallback missing"

if [[ "$FAIL" -eq 0 ]]; then echo "claude-provider: all behavioural tests passed"; else exit 1; fi
