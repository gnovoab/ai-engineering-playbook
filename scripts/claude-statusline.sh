#!/usr/bin/env bash
# Compatibility delegate only: the canonical protected implementation lives at
# .claude/hooks/claude-statusline.sh. Always exits 0.
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -n "$SELF_DIR" ] && [ -x "$SELF_DIR/../.claude/hooks/claude-statusline.sh" ]; then
  exec /bin/bash --norc --noprofile "$SELF_DIR/../.claude/hooks/claude-statusline.sh"
fi
exit 0
