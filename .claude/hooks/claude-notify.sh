#!/bin/bash
# Project-scoped owner notification for Claude Code `Notification` hook events.
# Fires only for genuine owner interventions (permission prompt, elicitation, idle-waiting-for-input).
# Content is generic by design: no tool names, commands, paths, or message text from the event.
# De-dupes per session per kind within WINDOW seconds. Never fails the session (always exit 0).
# Env overrides (tests): TN_BIN, NOTIFY_STATE_DIR, NOTIFY_WINDOW.
set -u
TN="${TN_BIN:-terminal-notifier}"
STATE="${NOTIFY_STATE_DIR:-${TMPDIR:-/tmp}/claude-owner-notify}"
WINDOW="${NOTIFY_WINDOW:-300}"
IN="$(cat)"
read -r KIND SID CWD < <(printf '%s' "$IN" | python3 -I -c '
import json,sys,re
try: d=json.load(sys.stdin)
except Exception: d={}
if not isinstance(d,dict): d={}
k=str(d.get("notification_type",""))
s=re.sub(r"[^A-Za-z0-9-]","",str(d.get("session_id","")))[:40] or "none"
c=re.sub(r"[^A-Za-z0-9._-]","_",str(d.get("cwd","")).rstrip("/").split("/")[-1])[:40] or "unknown"
print((k or "none"),s,c)' 2>/dev/null) || exit 0
case "$KIND" in
  permission_prompt) TEXT="needs your approval" ;;
  elicitation_dialog) TEXT="is asking you a question" ;;
  idle_prompt) TEXT="is waiting for your input" ;;
  *) exit 0 ;;   # routine / unknown types: silent
esac
mkdir -p "$STATE" && chmod 700 "$STATE" 2>/dev/null
STAMP="$STATE/$SID.$KIND"; NOW=$(date +%s)
if [ -f "$STAMP" ] && [ $((NOW - $(cat "$STAMP" 2>/dev/null || echo 0))) -lt "$WINDOW" ]; then exit 0; fi
echo "$NOW" > "$STAMP"
"$TN" -title "Claude Code" -subtitle "$CWD" -message "Session $TEXT" -group "claude-$SID-$KIND" >/dev/null 2>&1 || true
exit 0
