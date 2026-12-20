#!/usr/bin/env bash
# Offline behavioural tests for scripts/claude-go.sh and the operator settings merge. Stubs replace the Keychain,
# the gateway and the claude binary; no network, no credential, no model call. Run by validate-agents.sh.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/test-claude-go.XXXXXX")"; trap 'rm -rf "$T"' EXIT
FAIL=0; bad() { echo "  - $1" >&2; FAIL=1; }
SECRET="test-secret-value-123"
mkdir -p "$T/bin"
cat > "$T/bin/sec-ok" <<S
#!/bin/sh
echo "$SECRET"
S
printf '#!/bin/sh\nexit 44\n' > "$T/bin/sec-missing"
printf '#!/bin/sh\necho "   "\n' > "$T/bin/sec-blank"
cat > "$T/bin/curl-ok" <<'S'
#!/bin/sh
for a in "$@"; do case "$a" in *test-secret*) echo LEAK-IN-ARGV >> "$LEAKLOG";; esac; done
cat > /dev/null
echo '{"data":[{"id":"deepseek-v4.1-flash"},{"id":"other"}]}'
S
cat > "$T/bin/curl-nomodel" <<'S'
#!/bin/sh
cat > /dev/null
echo '{"data":[{"id":"other"}]}'
S
printf '#!/bin/sh\nexit 22\n' > "$T/bin/curl-fail"
mkdir -p "$T/path"
cat > "$T/path/claude" <<'S'
#!/bin/sh
{ echo "ARGS:$*"; echo "BASE:${ANTHROPIC_BASE_URL:-}"; echo "TOKEN_SET:$([ -n "${ANTHROPIC_AUTH_TOKEN:-}" ] && echo yes || echo no)"; echo "APIKEY_SET:$([ -n "${ANTHROPIC_API_KEY:-}" ] && echo yes || echo no)"
  echo "MODEL:$ANTHROPIC_MODEL|$ANTHROPIC_DEFAULT_SONNET_MODEL|$ANTHROPIC_DEFAULT_OPUS_MODEL|$ANTHROPIC_DEFAULT_HAIKU_MODEL|$CLAUDE_CODE_SUBAGENT_MODEL"
  echo "PROFILE:$(cat "$CLAUDE_PROFILE_STATE" 2>/dev/null)"; echo "NONESS:${CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC:-}"; } > "$OUTLOG"
S
chmod +x "$T"/bin/* "$T"/path/claude
export PATH="$T/path:$PATH" OUTLOG="$T/out" LEAKLOG="$T/leak"
run() { GO_SECURITY_BIN="$1" GO_CURL_BIN="$2" "$ROOT/scripts/claude-go.sh" TOOLING >"$T/stdout" 2>"$T/stderr"; }
# 1 happy path
: > "$T/leak"; rm -f "$T/out"
run "$T/bin/sec-ok" "$T/bin/curl-ok" || bad "happy path failed: $(cat "$T/stderr")"
if [[ -f "$T/out" ]]; then
  grep -q '^BASE:https://opencode.ai/inference/go/anthropic$' "$T/out" || bad "base URL not pinned"
  grep -q '^TOKEN_SET:yes$' "$T/out" || bad "gateway credential not set"
  grep -q '^APIKEY_SET:no$' "$T/out" || bad "ANTHROPIC_API_KEY must be unset"
  grep -q '^MODEL:deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash$' "$T/out" || bad "model pins (incl. subagents) wrong"
  grep -q '^PROFILE:opencode-go-via-claude-code$' "$T/out" || bad "profile state not set per process"
  grep -q '^NONESS:1$' "$T/out" || bad "nonessential traffic not disabled"
  grep -q -- '--agent platform-operator' "$T/out" || bad "role not launched through the operator"
else bad "claude stub was not started"; fi
[[ ! -s "$T/leak" ]] || bad "credential reached curl argv"
grep -q "$SECRET" "$T/stdout" "$T/stderr" "$T/out" 2>/dev/null && bad "credential appeared in output"
# 2 fail-closed cases (claude must not start)
expect_fail() { rm -f "$T/out"; if "$@" >"$T/stdout" 2>"$T/stderr"; then bad "should have failed: $*"; fi; [[ ! -f "$T/out" ]] || bad "claude started despite failure: $*"; }
expect_fail env GO_SECURITY_BIN="$T/bin/sec-missing" GO_CURL_BIN="$T/bin/curl-ok" "$ROOT/scripts/claude-go.sh" TOOLING
expect_fail env GO_SECURITY_BIN="$T/bin/sec-blank" GO_CURL_BIN="$T/bin/curl-ok" "$ROOT/scripts/claude-go.sh" TOOLING
expect_fail env GO_SECURITY_BIN="$T/bin/sec-ok" GO_CURL_BIN="$T/bin/curl-nomodel" "$ROOT/scripts/claude-go.sh" TOOLING
expect_fail env GO_SECURITY_BIN="$T/bin/sec-ok" GO_CURL_BIN="$T/bin/curl-fail" "$ROOT/scripts/claude-go.sh" TOOLING
expect_fail env CLAUDE_CODE_USE_BEDROCK=1 GO_SECURITY_BIN="$T/bin/sec-ok" GO_CURL_BIN="$T/bin/curl-ok" "$ROOT/scripts/claude-go.sh" TOOLING
expect_fail env ANTHROPIC_VERTEX_BASE_URL=https://x GO_SECURITY_BIN="$T/bin/sec-ok" GO_CURL_BIN="$T/bin/curl-ok" "$ROOT/scripts/claude-go.sh" TOOLING
expect_fail env GO_SECURITY_BIN="$T/bin/sec-ok" GO_CURL_BIN="$T/bin/curl-ok" "$ROOT/scripts/claude-go.sh" FRAMEWORK   # activation interlock still applies
expect_fail env GO_SECURITY_BIN="$T/bin/sec-ok" GO_CURL_BIN="$T/bin/curl-ok" "$ROOT/scripts/claude-go.sh" nonsense
# 3 the operator overlay must merge hooks, never replace the base hooks
BASE_HAS_HOOKS="$(jq -r 'has("hooks")' "$ROOT/.claude/settings.json")"
OUT="$("$ROOT/scripts/claude-operator.sh" --dry-run TOOLING 2>&1)"
grep -q '"hooks":\["Notification"' <<<"$OUT" || grep -q 'Notification' <<<"$OUT" || bad "operator dry-run lost the Notification hook"
if [[ "$BASE_HAS_HOOKS" == "true" ]]; then grep -q 'PreToolUse' <<<"$OUT" || bad "operator overlay dropped the base PreToolUse (Bash guard) hook"; fi
[[ $FAIL -eq 0 ]] && echo "claude-go: all behavioural tests passed" || exit 1
