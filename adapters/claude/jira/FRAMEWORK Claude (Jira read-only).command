#!/bin/bash
set -euo pipefail
# Claude Code with the shared Jira connector, coordinator role only: it can read files and read Jira.
# --restricted ignores user, project and local settings for this session only; settings.json here supplies the rules.
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd -P)"
cd "$ROOT" || exit 1
if [[ ! "$ROOT" =~ ^/[A-Za-z0-9_./+@:\ -]+$ || "$ROOT" == */ ]]; then
  echo "Error: framework root contains characters that cannot be rendered safely into Claude settings." >&2
  exit 1
fi
CLAUDE="${CLAUDE_BIN:-}"
if [[ -z "$CLAUDE" ]]; then
  CLAUDE="$(command -v claude || true)"
fi
if [[ -z "$CLAUDE" && -x "$HOME/.local/bin/claude" ]]; then
  CLAUDE="$HOME/.local/bin/claude"
fi
if [[ -z "$CLAUDE" ]]; then
  echo "Error: Claude CLI not found on PATH or at ~/.local/bin/claude." >&2
  exit 1
fi
SETTINGS_TMP="$(umask 077 && mktemp "${TMPDIR:-/tmp}/claude-jira-settings.XXXXXX")"
trap 'rm -f "$SETTINGS_TMP"' EXIT
TEMPLATE="$(cat "$HERE/settings.json")" || exit 1
printf '%s' "${TEMPLATE//__FRAMEWORK_ROOT__/$ROOT}" > "$SETTINGS_TMP"
"$CLAUDE" \
  --restricted --no-chrome --disable-slash-commands \
  --strict-mcp-config --mcp-config "$HERE/mcp.json" \
  --settings "$SETTINGS_TMP" \
  --tools "Read,Grep,Glob" \
  --permission-mode default \
  --append-system-prompt "You are the Software Factory Coordinator, read only. Follow workflows/software-factory.md. Do not work on any item: OpenCode owns work in progress." \
  --allowedTools "mcp__jira-coordinator__jira_status" "mcp__jira-coordinator__jira_search" "mcp__jira-coordinator__jira_get" "mcp__jira-coordinator__jira_access_check"
