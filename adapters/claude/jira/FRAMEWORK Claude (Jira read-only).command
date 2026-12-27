#!/bin/bash
set -euo pipefail
# Claude Code with the shared Jira connector, coordinator role only: it can read files and read Jira.
# --restricted ignores user, project and local settings for this session only; settings.json here supplies the rules.
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd -P)"
cd "$ROOT" || exit 1
exec adapters/claude/jira/ro-launch.sh \
  --restricted --no-chrome --disable-slash-commands \
  --strict-mcp-config --mcp-config adapters/claude/jira/mcp.json \
  --settings adapters/claude/jira/settings.json \
  --tools "Read,Grep,Glob" \
  --permission-mode default \
  --append-system-prompt "You are the Software Factory Coordinator, read only. Follow workflows/software-factory.md. Do not work on any item: OpenCode owns work in progress." \
  --allowedTools "mcp__jira-coordinator__jira_status" "mcp__jira-coordinator__jira_search" "mcp__jira-coordinator__jira_get" "mcp__jira-coordinator__jira_access_check"
