#!/bin/sh
# Isolated evaluation status line: captures the native Claude Code JSON payload,
# then renders it through pinned ccstatusline 2.2.34 with an eval-local config.
set -u
ROOT="/private/var/folders/bt/277gf03167x9mhs_87433c680000gn/T/tmp.aCCWm7D5VS"
payload=$(cat)
CAPTURE_FILE="${CC_EVAL_CAPTURE_FILE:-$ROOT/.state/statusline-last.json}"
mkdir -p "$(dirname "$CAPTURE_FILE")" "$ROOT/.state"
printf '%s' "$payload" > "$CAPTURE_FILE"
NODE_BIN=$(command -v node 2>/dev/null || true)
if [ -z "$NODE_BIN" ]; then
  NODE_BIN=$(ls -d "$HOME"/Library/Caches/JetBrains/IntelliJ*/.runtimes/node/*/bin/node 2>/dev/null | head -1)
fi
if [ -z "$NODE_BIN" ]; then
  printf 'node-not-found'
  exit 0
fi
printf '%s' "$payload" | "$NODE_BIN" "$ROOT/.tools/ccstatusline/node_modules/ccstatusline/dist/ccstatusline.js" \
  --config "$ROOT/.config/ccstatusline/settings.json" 2>/dev/null
