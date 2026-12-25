#!/usr/bin/env bash
# Compatibility delegate only: the canonical protected quota helper lives at
# .claude/hooks/provider-quota.sh. Prints one safe JSON line and exits 0.
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -n "$SELF_DIR" ] && [ -x "$SELF_DIR/../.claude/hooks/provider-quota.sh" ]; then
  exec /bin/bash --norc --noprofile "$SELF_DIR/../.claude/hooks/provider-quota.sh" "$@"
fi
printf '{"provider":"%s","status":"unavailable","reason":"missing_binary"}\n' "${1:-unknown}"
exit 0
