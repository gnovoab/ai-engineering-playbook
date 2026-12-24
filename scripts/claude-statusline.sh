#!/usr/bin/env bash
# Compatibility stub: runs the protected status line under .claude/hooks/.
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -n "$SELF_DIR" ] && [ -f "$SELF_DIR/../.claude/hooks/claude-statusline.sh" ]; then
  exec /bin/bash --norc --noprofile "$SELF_DIR/../.claude/hooks/claude-statusline.sh"
fi
exit 0
