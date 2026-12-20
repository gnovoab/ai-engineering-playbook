#!/bin/bash
# Offline behavioural tests for bin/claude-openrouter-free. Uses dummy sk-or-* key and a stub
# claude binary; no real credential, no network and no model call.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/test-claude-or-free.XXXXXX")"
trap 'rm -rf "$T"' EXIT
FAIL=0
bad() { echo "  - $1" >&2; FAIL=1; }
SECRET="sk-or-$(printf '%s' test-secret-value-123)"
MODEL="z-ai/glm-5.3:free"

mkdir -p "$T/path"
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
chmod +x "$T/path/claude"
export PATH="$T/path:$PATH" OUTLOG="$T/out" SETLOG="$T/settings.json"
LAUNCH="$ROOT/bin/claude-openrouter-free"

# 1. Happy path: existing sk-or-* key in OPENAI_API_KEY, unrelated OPENROUTER_API_KEY ignored.
rm -f "$OUTLOG" "$SETLOG"
if OPENROUTER_API_KEY="not-openrouter" OPENAI_API_KEY="$SECRET" "$LAUNCH" -p hi >"$T/stdout" 2>"$T/stderr"; then
  if [ -f "$OUTLOG" ] && [ -f "$SETLOG" ]; then
    grep -q '^BASE:https://openrouter.ai/api$' "$OUTLOG" || bad "base URL wrong or not pinned"
    grep -q '^TOKEN_SET:yes$' "$OUTLOG" || bad "credential not exported"
    grep -q '^APIKEY_SET:no$' "$OUTLOG" || bad "ANTHROPIC_API_KEY must be unset"
    grep -q '^OAUTH_SET:no$' "$OUTLOG" || bad "claude.ai OAuth token must be unset"
    grep -q '^OPENAI_KEY_SET:no$' "$OUTLOG" || bad "OPENAI_API_KEY must be unset before launch"
    grep -q '^OPENROUTER_KEY_SET:no$' "$OUTLOG" || bad "OPENROUTER_API_KEY must be unset before launch"
    grep -q "^MODEL:$MODEL|$MODEL|$MODEL|$MODEL|$MODEL|$MODEL|$MODEL$" "$OUTLOG" || bad "model aliases/subagent pin wrong"
    grep -q '^NONESS:1$' "$OUTLOG" || bad "nonessential traffic not disabled"
    grep -q -- "--model $MODEL" "$OUTLOG" || bad "pinned free model flag missing"
    grep -q -- '--permission-mode acceptEdits' "$OUTLOG" || bad "Accept Edits not passed"
    grep -q -- '-p hi' "$OUTLOG" || bad "caller args not forwarded"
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
if grep -R "$SECRET" "$T/stdout" "$T/stderr" "$OUTLOG" "$SETLOG" 2>/dev/null; then bad "credential leaked to output"; fi

# 2. Fail-closed cases: stub claude must not run.
expect_fail() {
  rm -f "$OUTLOG" "$SETLOG"
  if env -u OPENAI_API_KEY -u OPENROUTER_API_KEY "$@" >"$T/stdout" 2>"$T/stderr"; then bad "should have failed: $*"; fi
  [ ! -f "$OUTLOG" ] || bad "claude started despite failure: $*"
}
expect_fail "$LAUNCH" -p hi
expect_fail env OPENAI_API_KEY="not-a-key" "$LAUNCH" -p hi
expect_fail env OPENROUTER_API_KEY="not-a-key" "$LAUNCH" -p hi
expect_fail env OPENAI_API_KEY="sk-or-bad key" "$LAUNCH" -p hi
expect_fail env CLAUDE_CODE_USE_BEDROCK=1 OPENAI_API_KEY="$SECRET" "$LAUNCH" -p hi
expect_fail env ANTHROPIC_VERTEX_BASE_URL=https://x OPENAI_API_KEY="$SECRET" "$LAUNCH" -p hi
for arg in --model --model=other -m --fallback-model --fallback-model=other --permission-mode --permission-mode=bypassPermissions --dangerously-skip-permissions --allow-dangerously-skip-permissions --settings --settings=other.json; do
  expect_fail env OPENAI_API_KEY="$SECRET" "$LAUNCH" "$arg" x
done

if [ "$FAIL" -eq 0 ]; then echo "claude-openrouter-free: all behavioural tests passed"; else exit 1; fi
