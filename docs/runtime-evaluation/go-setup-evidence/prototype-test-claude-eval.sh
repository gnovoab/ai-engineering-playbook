#!/bin/bash
# Offline behavioural tests for bin/claude-eval. Stubs replace Keychain and claude so no
# credential is read and no model call is made. Run inside the sandbox: only $TMPDIR is written.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/test-claude-eval.XXXXXX")"
trap 'rm -rf "$T"' EXIT
FAIL=0
bad() { echo "  - $1" >&2; FAIL=1; }
SECRET="$(printf '%s' test-secret-value-123)"

mkdir -p "$T/bin" "$T/path"
cat > "$T/bin/sec-ok" <<S
#!/bin/sh
echo "$SECRET"
S
printf '#!/bin/sh\nexit 44\n' > "$T/bin/sec-missing"
printf '#!/bin/sh\necho "   "\n' > "$T/bin/sec-blank"
printf '#!/bin/sh\necho "bad key"\n' > "$T/bin/sec-ws"
cat > "$T/path/claude" <<'S'
#!/bin/sh
settings=""
prev=""
for a in "$@"; do
  [ "$prev" = "--settings" ] && settings="$a"
  prev="$a"
done
[ -n "$settings" ] && cp "$settings" "$SETLOG"
{
  echo "ARGS:$*"
  echo "BASE:${ANTHROPIC_BASE_URL:-}"
  echo "TOKEN_SET:$([ -n "${ANTHROPIC_AUTH_TOKEN:-}" ] && echo yes || echo no)"
  echo "APIKEY_SET:$([ -n "${ANTHROPIC_API_KEY:-}" ] && echo yes || echo no)"
  echo "OAUTH_SET:$([ -n "${CLAUDE_CODE_OAUTH_TOKEN:-}" ] && echo yes || echo no)"
  echo "OPENAI_KEY_SET:$([ -n "${OPENAI_API_KEY:-}" ] && echo yes || echo no)"
  echo "OPENROUTER_KEY_SET:$([ -n "${OPENROUTER_API_KEY:-}" ] && echo yes || echo no)"
  echo "MODEL:${ANTHROPIC_MODEL:-}|${ANTHROPIC_DEFAULT_SONNET_MODEL:-}|${ANTHROPIC_DEFAULT_OPUS_MODEL:-}|${ANTHROPIC_DEFAULT_HAIKU_MODEL:-}|${ANTHROPIC_DEFAULT_FABLE_MODEL:-}|${ANTHROPIC_SMALL_FAST_MODEL:-}|${CLAUDE_CODE_SUBAGENT_MODEL:-}"
  echo "NONESS:${CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC:-}"
  echo "PWD:$PWD"
} > "$OUTLOG"
S
chmod +x "$T/bin/"* "$T/path/claude"
export PATH="$T/path:$PATH" OUTLOG="$T/out" SETLOG="$T/settings.json"

run() {
  rm -f "$OUTLOG" "$SETLOG"
  GO_KEYCHAIN_SECURITY_BIN="$1" "$ROOT/bin/claude-eval" "${@:2}" >"$T/stdout" 2>"$T/stderr"
}

# 1. Happy path
if run "$T/bin/sec-ok" --name TEST; then
  if [ -f "$OUTLOG" ] && [ -f "$SETLOG" ]; then
    grep -q '^BASE:https://opencode.ai/inference/go/anthropic$' "$OUTLOG" || bad "base URL wrong or not pinned"
    grep -q '^TOKEN_SET:yes$' "$OUTLOG" || bad "Go credential not exported"
    grep -q '^APIKEY_SET:no$' "$OUTLOG" || bad "ANTHROPIC_API_KEY must be unset"
    grep -q '^OAUTH_SET:no$' "$OUTLOG" || bad "claude.ai OAuth token must be unset"
    grep -q '^OPENAI_KEY_SET:no$' "$OUTLOG" || bad "OPENAI_API_KEY must be unset before Go launch"
    grep -q '^OPENROUTER_KEY_SET:no$' "$OUTLOG" || bad "OPENROUTER_API_KEY must be unset before Go launch"
    grep -q '^MODEL:deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash|deepseek-v4.1-flash$' "$OUTLOG" || bad "model aliases/subagent pin wrong"
    grep -q '^NONESS:1$' "$OUTLOG" || bad "nonessential traffic not disabled"
    grep -q '^PWD:.*/tmp.aCCWm7D5VS$' "$OUTLOG" || bad "workspace root not current dir"
    grep -q -- '--permission-mode acceptEdits' "$OUTLOG" || bad "Accept Edits not passed"
    grep -q -- '--name TEST' "$OUTLOG" || bad "caller args not forwarded"
    jq -e '.permissions.defaultMode == "acceptEdits" and (.permissions.deny | length > 0)
      and .permissions.disableBypassPermissionsMode == "disable"
      and .sandbox.enabled == true and .sandbox.failIfUnavailable == true
      and .sandbox.allowUnsandboxedCommands == false and .sandbox.autoAllowBashIfSandboxed == true
      and .statusLine.command == "'"$ROOT"'/bin/statusline.sh"' "$SETLOG" >/dev/null || bad "merged settings security controls wrong"
  else
    bad "stub claude did not receive settings or did not run"
  fi
else
  bad "happy path failed: $(cat "$T/stderr")"
fi
# Credential must never appear in any captured output or settings file.
if grep -R "$SECRET" "$T/stdout" "$T/stderr" "$OUTLOG" "$SETLOG" 2>/dev/null; then bad "credential leaked to output"; fi

# 2. Fail-closed cases: stub claude must not run
expect_fail() {
  rm -f "$OUTLOG" "$SETLOG"
  if "$@" >"$T/stdout" 2>"$T/stderr"; then bad "should have failed: $*"; fi
  [ ! -f "$OUTLOG" ] || bad "claude started despite failure: $*"
}
LAUNCH="$ROOT/bin/claude-eval"
expect_fail env GO_KEYCHAIN_SECURITY_BIN="$T/bin/sec-missing" "$LAUNCH" --name X
expect_fail env GO_KEYCHAIN_SECURITY_BIN="$T/bin/sec-blank" "$LAUNCH" --name X
expect_fail env GO_KEYCHAIN_SECURITY_BIN="$T/bin/sec-ws" "$LAUNCH" --name X
expect_fail env CLAUDE_CODE_USE_BEDROCK=1 GO_KEYCHAIN_SECURITY_BIN="$T/bin/sec-ok" "$LAUNCH" --name X
expect_fail env ANTHROPIC_VERTEX_BASE_URL=https://x GO_KEYCHAIN_SECURITY_BIN="$T/bin/sec-ok" "$LAUNCH" --name X
for arg in --model --model=other -m --fallback-model --fallback-model=other --permission-mode --permission-mode=bypassPermissions --dangerously-skip-permissions --allow-dangerously-skip-permissions --settings --settings=other.json; do
  expect_fail env GO_KEYCHAIN_SECURITY_BIN="$T/bin/sec-ok" "$LAUNCH" "$arg" x
done

if [ "$FAIL" -eq 0 ]; then echo "claude-eval: all behavioural tests passed"; else exit 1; fi
