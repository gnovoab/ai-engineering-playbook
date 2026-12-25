#!/usr/bin/env bash
# Protected hook entry point: delegates to the single implementation in scripts/claude-statusline.sh.
# Kept at this path because .claude/settings.json wires it; always exits 0.
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." 2>/dev/null && pwd || true)"
if [ -n "$SELF_DIR" ] && [ -x "$SELF_DIR/scripts/claude-statusline.sh" ]; then
  exec /bin/bash --norc --noprofile "$SELF_DIR/scripts/claude-statusline.sh"
fi
exit 0
