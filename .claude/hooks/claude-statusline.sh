#!/usr/bin/env bash
# Protected Claude Code status line: local only, no network, no gh, always exit 0.
# Reads Claude JSON on stdin and prints one line. UAT/PR status-cache text is
# sanitised, capped at 40 characters, and passed only as a printf '%s' argument.
trap 'exit 0' EXIT
STATE_BASE="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE="$STATE_BASE/gnovoa"
IN="$(cat 2>/dev/null || true)"

FIELDS="$(printf '%s' "$IN" | python3 -B -I -c '
import json, sys
CONTROL = set(range(0x00, 0x20)) | {0x7f} | set(range(0x80, 0xa0))
def clean(v, cap=120):
    if v is None: return ""
    raw = str(v).encode("utf-8", "surrogatepass")
    out = bytes(b for b in raw if b not in CONTROL)
    return out.decode("utf-8", "replace")[:cap]
def num(v):
    try:
        return str(int(float(v)))
    except Exception:
        return ""
try:
    d = json.load(sys.stdin)
    if not isinstance(d, dict): d = {}
except Exception:
    d = {}
sid = clean(d.get("session_id"), 64)
if not (1 <= len(sid) <= 64) or any(not (c.isalnum() or c == "-") for c in sid):
    sid = ""
ws = d.get("workspace") if isinstance(d.get("workspace"), dict) else {}
agent = d.get("agent") if isinstance(d.get("agent"), dict) else {}
model = d.get("model") if isinstance(d.get("model"), dict) else {}
ctx = d.get("context_window") if isinstance(d.get("context_window"), dict) else {}
rl = d.get("rate_limits") if isinstance(d.get("rate_limits"), dict) else {}
five = rl.get("five_hour") if isinstance(rl.get("five_hour"), dict) else {}
vals = [
    clean(d.get("session_name") or "unnamed", 80),
    clean(agent.get("name") or "", 80),
    clean(model.get("display_name") or "?", 80),
    clean(ws.get("current_dir") or d.get("cwd") or "", 300),
    num(ctx.get("used_percentage")),
    num(five.get("used_percentage")),
    sid,
]
sys.stdout.write("\n".join(vals) + "\n")
' 2>/dev/null || true)"

SESSION=""; AGENT=""; MODEL="?"; DIR=""; CTX=""; H5=""; SID=""
{
  IFS= read -r SESSION || true
  IFS= read -r AGENT || true
  IFS= read -r MODEL || true
  IFS= read -r DIR || true
  IFS= read -r CTX || true
  IFS= read -r H5 || true
  IFS= read -r SID || true
} <<< "$FIELDS"
[ -n "$SESSION" ] || SESSION="unnamed"
[ -n "$MODEL" ] || MODEL="?"

LOC=""
if [ -n "$DIR" ]; then
  LOC="$(basename -- "$DIR" 2>/dev/null || true)"
  LOC="$(printf '%s' "$LOC" | LC_ALL=C tr -d '\000-\037\177\200-\237' 2>/dev/null || true)"
  LOC="${LOC:0:80}"
fi

BR=""
if [ -n "$DIR" ]; then
  BR="$(git -C "$DIR" branch --show-current 2>/dev/null || true)"
  BR="$(printf '%s' "$BR" | LC_ALL=C tr -d '\000-\037\177\200-\237' 2>/dev/null || true)"
  BR="${BR:0:80}"
fi

TAB=""
if [ -n "$SID" ] && [ -f "$STATE/tabs/$SID" ] && [ ! -L "$STATE/tabs/$SID" ]; then
  RAW="$(head -c 128 "$STATE/tabs/$SID" 2>/dev/null | LC_ALL=C tr -d '\000-\037\177\200-\237' 2>/dev/null || true)"
  case "$RAW" in
    working) TAB="◐ working" ;;
    waiting) TAB="▲ waiting" ;;
    done) TAB="✔ done" ;;
    blocked) TAB="■ blocked" ;;
  esac
fi

sanitize_status_file() {
  local f="$1"
  [ -f "$f" ] && [ ! -L "$f" ] || return 0
  python3 -B -I - "$f" <<'PY' 2>/dev/null || true
import os, sys, time
path = sys.argv[1]
try:
    raw = open(path, "rb").read()
except Exception:
    sys.exit(0)
out = bytes(b for b in raw if not (b < 0x20 or b == 0x7f or 0x80 <= b <= 0x9f))
text = out.decode("utf-8", "replace")[:40]
try:
    if time.time() - os.stat(path).st_mtime > 900:
        text += "?"
except Exception:
    pass
sys.stdout.write(text)
PY
}

UAT="$(sanitize_status_file "$STATE/status/uat.txt")"
PR="$(sanitize_status_file "$STATE/status/pr.txt")"

CTX_TXT=""
if [ -n "$CTX" ] && [ "$CTX" -ge 60 ] 2>/dev/null; then
  CTX_TXT="ctx ${CTX}%"
fi
if [ -n "$H5" ]; then H5_TXT="5h ${H5}%"; else H5_TXT="5h ?"; fi
TIME="$(date +%H:%M 2>/dev/null || true)"

printf '%s' "$TIME"
printf ' | %s' "$SESSION"
if [ -n "$AGENT" ]; then printf ' | @%s' "$AGENT"; fi
printf ' | %s' "$MODEL"
if [ -n "$LOC" ]; then printf ' | %s' "$LOC"; fi
if [ -n "$BR" ]; then printf ' (%s)' "$BR"; fi
if [ -n "$TAB" ]; then printf ' | %s' "$TAB"; fi
if [ -n "$CTX_TXT" ]; then printf ' | %s' "$CTX_TXT"; fi
printf ' | %s' "$H5_TXT"
if [ -n "$UAT" ]; then printf ' | UAT %s' "$UAT"; fi
if [ -n "$PR" ]; then printf ' | PR %s' "$PR"; fi
printf '\n'
exit 0
