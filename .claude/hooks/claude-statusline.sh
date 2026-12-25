#!/usr/bin/env bash
# Protected canonical Claude Code status line implementation (single implementation;
# scripts/claude-statusline.sh is a compatibility delegate). Renders provider/profile/model/context/elapsed/tokens, workspace/branch,
# cached UAT/PR status and bounded cached provider quota/reset windows. Portable bounded
# execution handles hosts without timeout/gtimeout (#251). Never prints prompts, credentials or
# file content; never runs unless reading local status cache except a bounded provider-quota
# query with short cache; always exits 0.
trap 'exit 0' EXIT
HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
QUOTA_HELPER="$HOOK_DIR/provider-quota.sh"
FAIL_BACKOFF=60
STATE_BASE="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE="$STATE_BASE/gnovoa"
BOUND_SECS=5
IN="$(cat 2>/dev/null || true)"

FIELDS="$(printf '%s' "$IN" | python3 -B -I -c '
import json, os, sys
from datetime import datetime, timezone
CONTROL = set(range(0x00, 0x20)) | {0x7f} | set(range(0x80, 0xa0))
def clean(v, cap=120):
    if v is None: return ""
    out = []
    for ch in str(v):
        o = ord(ch)
        if o < 0x20 or o == 0x7f or 0x80 <= o <= 0x9f or 0xd800 <= o <= 0xdfff:
            continue
        out.append(ch)
    return "".join(out)[:cap]
def num(v):
    try:
        f = float(v)
        return str(int(f))
    except Exception:
        return ""
def toks(d):
    cw = d.get("context_window") if isinstance(d.get("context_window"), dict) else {}
    def n(v):
        try:
            f = float(v)
            return int(f) if f >= 0 else None
        except Exception:
            return None
    a, b = n(cw.get("total_input_tokens")), n(cw.get("total_output_tokens"))
    if a is None and b is None: return ""
    total = (a or 0) + (b or 0)
    if total >= 1000000: return "%.1fM" % (total / 1000000.0)
    if total >= 1000: return "%.1fk" % (total / 1000.0)
    return str(total)
def elapsed(d):
    cost = d.get("cost") if isinstance(d.get("cost"), dict) else {}
    ms = None
    for key in ("total_duration_ms", "duration_ms", "elapsed_ms"):
        src = cost if key in cost else d
        try:
            v = float(src.get(key))
            if v >= 0:
                ms = v
                break
        except Exception:
            pass
    if ms is None: return ""
    s = int(ms // 1000)
    h, m = s // 3600, (s % 3600) // 60
    if h: return "%dh%dm" % (h, m)
    if m: return "%dm" % m
    return "%ds" % s
def rst(v):
    try:
        f = float(v)
        if f > 1000000000000: f = f / 1000.0
        return datetime.fromtimestamp(f, timezone.utc).strftime("%H:%MZ")
    except Exception:
        return clean(v, 24) if v is not None else ""
def provider():
    base = os.environ.get("ANTHROPIC_BASE_URL", "").strip()
    if not base: return "claude"
    try:
        from urllib.parse import urlsplit
        u = urlsplit(base)
    except Exception:
        return "other"
    if u.scheme != "https" or not u.netloc or u.username is not None or u.password is not None or u.query or u.fragment:
        return "other"
    if u.hostname == "api.anthropic.com" and u.port is None and u.path in ("", "/"):
        return "claude"
    if base == "https://openrouter.ai/api":
        return "openrouter-free"
    if base == "https://opencode.ai/inference/go/anthropic":
        return "opencode-go"
    return "other"
def profile():
    path = os.environ.get("CLAUDE_PROFILE_STATE") or os.path.join(os.path.expanduser("~"), ".claude", "gnovoa-profile")
    try:
        if os.path.islink(path) or not os.path.isfile(path): return "claude-pro-eval"
        v = open(path, "rb").read(65).decode("utf-8", "replace").strip()
        if 0 < len(v) <= 40 and all((c.islower() or c.isdigit() or c == "-") for c in v): return v
    except Exception:
        pass
    return "claude-pro-eval"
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
seven = rl.get("seven_day") if isinstance(rl.get("seven_day"), dict) else {}
vals = [
    clean(d.get("session_name") or "unnamed", 80),
    clean(agent.get("name") or "", 80),
    clean(model.get("display_name") or "?", 80),
    clean(ws.get("current_dir") or d.get("cwd") or "", 300),
    num(ctx.get("used_percentage")),
    num(five.get("used_percentage")),
    rst(five.get("resets_at")),
    num(seven.get("used_percentage")),
    rst(seven.get("resets_at")),
    toks(d),
    elapsed(d),
    provider(),
    profile(),
    sid,
]
sys.stdout.buffer.write(("\n".join(vals) + "\n").encode("utf-8"))
' 2>/dev/null || true)"

SESSION=""; AGENT=""; MODEL="?"; DIR=""; CTX=""; H5=""; H5R=""; D7=""; D7R=""; TOK=""; EL=""; PROVIDER="claude"; PROFILE="claude-pro-eval"; SID=""
{
  IFS= read -r SESSION || true
  IFS= read -r AGENT || true
  IFS= read -r MODEL || true
  IFS= read -r DIR || true
  IFS= read -r CTX || true
  IFS= read -r H5 || true
  IFS= read -r H5R || true
  IFS= read -r D7 || true
  IFS= read -r D7R || true
  IFS= read -r TOK || true
  IFS= read -r EL || true
  IFS= read -r PROVIDER || true
  IFS= read -r PROFILE || true
  IFS= read -r SID || true
} <<< "$FIELDS"
[ -n "$SESSION" ] || SESSION="unnamed"
[ -n "$MODEL" ] || MODEL="?"
[ -n "$PROVIDER" ] || PROVIDER="claude"
[ -n "$PROFILE" ] || PROFILE="claude-pro-eval"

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
sys.stdout.buffer.write(text.encode("utf-8", "replace"))
PY
}

run_bounded() {
  local secs="$1"; shift
  if command -v timeout >/dev/null 2>&1; then timeout "$secs" "$@"; return $?; fi
  if command -v gtimeout >/dev/null 2>&1; then gtimeout "$secs" "$@"; return $?; fi
  # Portable fallback (no timeout/gtimeout, e.g. stock macOS): run in its own session so a
  # timed-out process and its children are terminated and cannot hold the output pipe open.
  python3 -B -I -c '
import os, signal, subprocess, sys
secs = float(sys.argv[1]); cmd = sys.argv[2:]
try:
    p = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=sys.stdout, stderr=subprocess.DEVNULL, start_new_session=True)
except Exception:
    sys.exit(127)
try:
    rc = p.wait(timeout=secs)
except subprocess.TimeoutExpired:
    try: os.killpg(p.pid, signal.SIGTERM)
    except Exception: pass
    try:
        p.wait(timeout=0.5)
    except Exception:
        try: os.killpg(p.pid, signal.SIGKILL)
        except Exception: pass
    sys.exit(124)
except Exception:
    try: os.killpg(p.pid, signal.SIGKILL)
    except Exception: pass
    sys.exit(1)
sys.exit(rc if isinstance(rc, int) else 0)
' "$secs" "$@"
}

file_mtime() {
  # GNU stat uses -c; BSD/macOS stat uses -f. Try GNU first so GNU stat -f
  # (filesystem status, which succeeds with non-numeric output) is never misread.
  local v=""
  v="$(stat -c %Y "$1" 2>/dev/null)" || v="$(stat -f %m "$1" 2>/dev/null)" || v=""
  case "$v" in ''|*[!0-9]*) v=0 ;; esac
  printf '%s' "$v"
}

quota_text() {
  local provider="$1" dir="$STATE/quota" cache="$STATE/quota/$1.txt" failmark="$STATE/quota/$1.fail" now="" mtime="" raw="" parsed="" status="" text="" tmp="" fmtime="" skip_query=0
  now="$(date +%s 2>/dev/null || echo 0)"
  if [ -f "$cache" ] && [ ! -L "$cache" ]; then
    mtime="$(file_mtime "$cache")"
    if [ "$now" -gt 0 ] 2>/dev/null && [ "$mtime" -gt 0 ] 2>/dev/null && [ $((now - mtime)) -le 300 ]; then
      text="$(head -c 200 "$cache" 2>/dev/null | LC_ALL=C tr -d '\000-\037\177' 2>/dev/null || true)"
      if [ -n "$text" ]; then printf '%s' "$text"; return; fi
    fi
  fi
  if [ -f "$failmark" ] && [ ! -L "$failmark" ]; then
    fmtime="$(file_mtime "$failmark")"
    if [ "$now" -gt 0 ] 2>/dev/null && [ "$fmtime" -gt 0 ] 2>/dev/null && [ $((now - fmtime)) -le "$FAIL_BACKOFF" ]; then
      skip_query=1
    fi
  fi
  if [ "$skip_query" -eq 0 ]; then
    if [ -n "$QUOTA_HELPER" ] && [ -x "$QUOTA_HELPER" ]; then
      raw="$(run_bounded "$BOUND_SECS" "$QUOTA_HELPER" "$provider" --no-credits 2>/dev/null || true)"
    fi
    parsed="$(printf '%s' "$raw" | python3 -B -I -c '
import json, sys
from datetime import datetime, timezone, timedelta
CONTROL = set(range(0x00, 0x20)) | {0x7f} | set(range(0x80, 0xa0))
def clean(v, cap=160):
    if v is None: return ""
    out = []
    for ch in str(v):
        o = ord(ch)
        if o < 0x20 or o == 0x7f or 0x80 <= o <= 0x9f or 0xd800 <= o <= 0xdfff:
            continue
        out.append(ch)
    return "".join(out)[:cap]
def n(v):
    if isinstance(v, (int, float)) and not isinstance(v, bool): return int(v)
    return None
def dur(iso):
    try:
        s = str(iso).strip()
        if not s: return "?"
        dt = datetime.fromisoformat(s.replace("Z", "+00:00"))
        if dt.tzinfo is None: dt = dt.replace(tzinfo=timezone.utc)
        delta = (dt - datetime.now(timezone.utc)).total_seconds()
        if delta <= 0: return "now"
        mins = int(delta // 60)
        d, h, m = mins // 1440, (mins % 1440) // 60, mins % 60
        if d: return "%dd%dh" % (d, h)
        if h: return "%dh%dm" % (h, m)
        return "%dm" % m
    except Exception:
        return "?"
def midnight():
    now = datetime.now(timezone.utc)
    nxt = now.replace(hour=0, minute=0, second=0, microsecond=0) + timedelta(days=1)
    mins = int((nxt - now).total_seconds() // 60)
    return "%dh%dm" % (mins // 60, mins % 60)
try:
    d = json.load(sys.stdin)
    if not isinstance(d, dict): d = {}
except Exception:
    d = {}
p = d.get("provider")
status = "unavailable"
text = ""
if p == "openrouter-free":
    f = d.get("free_daily") if isinstance(d.get("free_daily"), dict) else {}
    rem, limit = n(f.get("remaining")), n(f.get("limit"))
    if d.get("status") == "ok" and rem is not None and limit is not None:
        status = "ok"
        text = "OR free daily %d/%d left (resets %s)" % (rem, limit, midnight())
elif p == "opencode-go":
    w = d.get("windows") if isinstance(d.get("windows"), dict) else {}
    if d.get("status") == "ok":
        parts = []
        for k, label in (("rolling", "5h"), ("weekly", "wk"), ("monthly", "mo")):
            x = w.get(k) if isinstance(w.get(k), dict) else {}
            pct = n(x.get("percent"))
            if pct is not None:
                parts.append("%s %d%%\u21bb%s" % (label, pct, dur(x.get("resets_at"))))
        if len(parts) == 3:
            status = "ok"
            text = "Go (provider) " + " ".join(parts)
sys.stdout.write(status + "\n" + clean(text, 160))
' 2>/dev/null || true)"
    status="$(printf '%s' "$parsed" | sed -n '1p')"
    text="$(printf '%s' "$parsed" | sed -n '2p')"
    if [ "$status" = "ok" ] && [ -n "$text" ]; then
      if [ ! -L "$STATE" ] && { [ -d "$STATE" ] || (umask 077; mkdir -p "$STATE" 2>/dev/null); }; then
        if [ ! -L "$STATE/quota" ] && { [ -d "$STATE/quota" ] || (umask 077; mkdir -p "$STATE/quota" 2>/dev/null); }; then
          tmp="$STATE/quota/.q.$$"
          if (umask 077; printf '%s' "$text" > "$tmp") 2>/dev/null && [ ! -L "$cache" ] && [ ! -L "$failmark" ]; then
            mv -f "$tmp" "$cache" 2>/dev/null || rm -f "$tmp" 2>/dev/null
            rm -f "$failmark" 2>/dev/null
          else
            rm -f "$tmp" 2>/dev/null
          fi
        fi
      fi
      printf '%s' "$text"; return
    fi
    # Unavailable/invalid result: do not touch the last-good cache; record a short failure backoff.
    if [ ! -L "$STATE" ] && { [ -d "$STATE" ] || (umask 077; mkdir -p "$STATE" 2>/dev/null); }; then
      if [ ! -L "$STATE/quota" ] && { [ -d "$STATE/quota" ] || (umask 077; mkdir -p "$STATE/quota" 2>/dev/null); }; then
        if [ ! -L "$failmark" ]; then (umask 077; : > "$failmark") 2>/dev/null || true; fi
      fi
    fi
  fi
  if [ -f "$cache" ] && [ ! -L "$cache" ]; then
    mtime="$(file_mtime "$cache")"
    if [ "$now" -gt 0 ] 2>/dev/null && [ "$mtime" -gt 0 ] 2>/dev/null && [ $((now - mtime)) -le 900 ]; then
      text="$(head -c 200 "$cache" 2>/dev/null | LC_ALL=C tr -d '\000-\037\177' 2>/dev/null || true)"
      [ -n "$text" ] && { printf '~ %s' "$text"; return; }
    fi
  fi
  if [ "$provider" = "openrouter-free" ]; then printf 'OR free daily n/a'; else printf 'Go n/a'; fi
}

UAT="$(sanitize_status_file "$STATE/status/uat.txt")"
PR="$(sanitize_status_file "$STATE/status/pr.txt")"

TIME="$(date +%H:%M 2>/dev/null || true)"

printf '%s' "$TIME"
printf ' | %s' "$SESSION"
if [ -n "$AGENT" ]; then printf ' | @%s' "$AGENT"; fi
printf ' | prov=%s prof=%s' "$PROVIDER" "$PROFILE"
printf ' | %s' "$MODEL"
if [ -n "$LOC" ]; then printf ' | %s' "$LOC"; fi
if [ -n "$BR" ]; then printf ' (%s)' "$BR"; fi
if [ -n "$TAB" ]; then printf ' | %s' "$TAB"; fi
if [ -n "$CTX" ]; then printf ' | ctx %s%%' "$CTX"; else printf ' | ctx ?'; fi
if [ -n "$TOK" ]; then printf ' | tok %s' "$TOK"; else printf ' | tok ?'; fi
if [ -n "$EL" ]; then printf ' | el %s' "$EL"; else printf ' | el ?'; fi
if [ -n "$H5" ] || [ -n "$D7" ]; then
  if [ -n "$H5" ]; then printf ' | 5h %s%%' "$H5"; if [ -n "$H5R" ]; then printf '→%s' "$H5R"; fi; fi
  if [ -n "$D7" ]; then printf ' | 7d %s%%' "$D7"; if [ -n "$D7R" ]; then printf '→%s' "$D7R"; fi; fi
elif [ "$PROVIDER" = "claude" ] || [ "$PROVIDER" = "other" ]; then
  printf ' | 5h ?'
fi
case "$PROVIDER" in
  openrouter-free|opencode-go)
    QT="$(quota_text "$PROVIDER")"
    if [ -n "$QT" ]; then printf ' | %s' "$QT"; fi ;;
esac
if [ -n "$UAT" ]; then printf ' | UAT %s' "$UAT"; fi
if [ -n "$PR" ]; then printf ' | PR %s' "$PR"; fi
printf '\n'
exit 0
