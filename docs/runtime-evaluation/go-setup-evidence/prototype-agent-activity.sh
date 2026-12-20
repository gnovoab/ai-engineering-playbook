#!/bin/sh
set -u
ROOT="/private/var/folders/bt/277gf03167x9mhs_87433c680000gn/T/tmp.aCCWm7D5VS"
NODE_BIN=$(command -v node 2>/dev/null || true)
if [ -z "$NODE_BIN" ]; then
  NODE_BIN=$(ls -d "$HOME"/Library/Caches/JetBrains/IntelliJ*/.runtimes/node/*/bin/node 2>/dev/null | head -1)
fi
[ -n "$NODE_BIN" ] || { printf 'Agents: n/a'; exit 0; }
exec "$NODE_BIN" "$ROOT/bin/agent-activity.mjs"
