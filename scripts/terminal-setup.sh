#!/usr/bin/env bash
# Premium terminal setup: backup, apply [--dry-run], revert [latest|<ts>|ORIGINAL]
# Portable: paths resolve from the git common dir and $HOME. It never quits,
# kills or restarts iTerm2.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
FRAMEWORK_ROOT="$(dirname "$(git -C "$REPO_ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)")"
SAFE_ROOT='^/[A-Za-z0-9_./+@: -]+$'
if [[ -z "$FRAMEWORK_ROOT" || ! "$FRAMEWORK_ROOT" =~ $SAFE_ROOT || "$FRAMEWORK_ROOT" == */ ]]; then
  echo "Error: invalid framework root: ${FRAMEWORK_ROOT:-<empty>}" >&2
  exit 2
fi

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/gnovoa"
case "$STATE" in
  */gnovoa) ;;
  *) echo "Error: state directory must end in /gnovoa" >&2; exit 2 ;;
esac
BACKUP_ROOT="$STATE/terminal-backup"
LIVE_DIR="$HOME/Library/Application Support/iTerm2/DynamicProfiles"
LIVE_PROFILE="$LIVE_DIR/0-gnovoa-workstations.json"
SETTINGS_LOCAL="$FRAMEWORK_ROOT/.claude/settings.local.json"
TEMPLATE="$REPO_ROOT/adapters/claude/iterm2/gnovoa-profiles.template.json"
DEFAULTS_DOMAIN="com.googlecode.iterm2"

JQ=""
for candidate in /usr/bin/jq /opt/homebrew/bin/jq /usr/local/bin/jq; do
  [[ -x "$candidate" ]] && { JQ="$candidate"; break; }
done
[[ -n "$JQ" ]] || { echo "Error: jq not found in fixed allowlist" >&2; exit 1; }

# Test seams (used only by scripts/test-terminal-setup.sh): GNOVOA_DEFAULTS_BIN replaces
# /usr/bin/defaults and GNOVOA_IT2_BIN replaces the it2 lookup (empty disables config-reload).
DEFAULTS_BIN="${GNOVOA_DEFAULTS_BIN:-/usr/bin/defaults}"
IT2=""
if [[ -n "${GNOVOA_IT2_BIN+x}" ]]; then
  IT2="$GNOVOA_IT2_BIN"
else
  for candidate in "$HOME/.config/iterm2/it2" "/Applications/iTerm.app/Contents/Resources/utilities/it2"; do
    [[ -x "$candidate" ]] && { IT2="$candidate"; break; }
  done
fi

die() { echo "Error: $*" >&2; exit 1; }

# Same rule as .claude/hooks/terminal-state.py safe_dir: never follow a symlink, must be a directory.
safe_dir() {
  local path="$1"
  if [[ -L "$path" ]]; then echo "Error: refusing symlink: $path" >&2; return 1; fi
  if [[ -e "$path" && ! -d "$path" ]]; then echo "Error: not a directory: $path" >&2; return 1; fi
  if [[ ! -d "$path" ]]; then mkdir -m 700 "$path" || return 1; fi
  chmod 700 "$path" || return 1
}

ensure_state_dirs() {
  mkdir -p "$(dirname "$STATE")" || return 1
  safe_dir "$STATE" || return 1
  safe_dir "$BACKUP_ROOT" || return 1
}

# apply writes live profiles from the working tree, so refuse unless the checkout is reviewed
# code: HEAD must be contained in local origin/main and the two inputs must be clean.
require_reviewed_checkout() {
  local rel_t="adapters/claude/iterm2/gnovoa-profiles.template.json" rel_s="scripts/terminal-setup.sh"
  git -C "$REPO_ROOT" rev-parse --verify -q refs/remotes/origin/main >/dev/null \
    || die "apply refused: no local origin/main ref (run git fetch)"
  git -C "$REPO_ROOT" merge-base --is-ancestor HEAD refs/remotes/origin/main \
    || die "apply refused: HEAD is not an ancestor of origin/main (check out merged main)"
  git -C "$REPO_ROOT" diff --quiet HEAD -- "$rel_t" "$rel_s" \
    || die "apply refused: template or script has uncommitted changes"
  [[ -z "$(git -C "$REPO_ROOT" ls-files --others -- "$rel_t" "$rel_s")" ]] \
    || die "apply refused: untracked files at template or script path"
}

utc_ts() { date -u +%Y%m%dT%H%M%SZ; }

sha_file() { shasum -a 256 "$1" | awk '{print $1}'; }

scan_token_like() {
  local f="$1"
  [[ -f "$f" ]] || return 0
  if LC_ALL=C grep -Eq \
    'ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}' "$f"; then
    echo "Error: token-like string detected in $f; stopping" >&2
    return 1
  fi
  return 0
}

render_profile_stdout() {
  python3 -B -I - "$TEMPLATE" "$FRAMEWORK_ROOT" "$HOME" <<'PY'
import json, sys
template, root, home = sys.argv[1:4]
with open(template, encoding="utf-8") as fh:
    data = json.load(fh)
def repl(value):
    if isinstance(value, str):
        return value.replace("__REPO_ROOT__", root).replace("__HOME__", home)
    if isinstance(value, list):
        return [repl(v) for v in value]
    if isinstance(value, dict):
        return {k: repl(v) for k, v in value.items()}
    return value
sys.stdout.write(json.dumps(repl(data), indent=2, ensure_ascii=False) + "\n")
PY
}

profile_matches_target() {
  python3 -B -I - "$LIVE_PROFILE" "$TEMPLATE" "$FRAMEWORK_ROOT" "$HOME" <<'PY'
import json, os, sys
live, template, root, home = sys.argv[1:5]
if not os.path.isfile(live):
    sys.exit(1)
def repl(value):
    if isinstance(value, str):
        return value.replace("__REPO_ROOT__", root).replace("__HOME__", home)
    if isinstance(value, list):
        return [repl(v) for v in value]
    if isinstance(value, dict):
        return {k: repl(v) for k, v in value.items()}
    return value
try:
    a = json.load(open(live, encoding="utf-8"))
    b = repl(json.load(open(template, encoding="utf-8")))
except Exception:
    sys.exit(1)
sys.exit(0 if a == b else 1)
PY
}

toolbelt_is_target() {
  local raw cleaned
  raw="$("$DEFAULTS_BIN" read "$DEFAULTS_DOMAIN" ToolbeltTools 2>/dev/null || true)"
  cleaned="$(printf '%s' "$raw" | tr -d '[:space:]"')"
  [[ "$cleaned" == "(SessionStatus)" ]]
}

statusline_present() {
  [[ -f "$SETTINGS_LOCAL" ]] || return 1
  "$JQ" -e 'has("statusLine")' "$SETTINGS_LOCAL" >/dev/null 2>&1
}

state_is_target() {
  profile_matches_target && toolbelt_is_target && ! statusline_present
}

check_manifest() {
  local dir="$1" m="$1/manifest.txt" lines last count
  [[ -f "$m" ]] || return 1
  head -n1 "$m" | grep -q '^MANIFEST v1 ' || return 1
  last="$(tail -n1 "$m")"
  [[ "$last" =~ ^END\ ([0-9]+)$ ]] || return 1
  count="${BASH_REMATCH[1]}"
  lines="$(wc -l < "$m" | tr -d ' ')"
  [[ "$lines" -eq "$((count + 2))" ]] || return 1
  return 0
}

create_backup() {
  local marker="${1:-}" ts dir n original=0 rc
  ts="$(utc_ts)"
  scan_token_like "$LIVE_PROFILE" || return 1
  ensure_state_dirs || return 1
  dir="$BACKUP_ROOT/$ts"
  n=1
  while [[ -e "$dir" ]]; do
    dir="$BACKUP_ROOT/${ts}-$n"
    n=$((n + 1))
  done
  if ! find "$BACKUP_ROOT" -mindepth 2 -maxdepth 2 -name ORIGINAL -print -quit 2>/dev/null | grep -q .; then
    original=1
  fi
  mkdir -m 700 "$dir" || return 1
  build_backup "$dir" "$original" "$marker"
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    rm -rf -- "${dir:?}"
    return 1
  fi
  printf '%s\n' "$dir"
}

# Fills $1 (a fresh, empty directory). Markers are created only after the manifest is complete.
# An absent live profile is a valid saved state (manifest ABSENT; revert deletes the file).
build_backup() {
  local dir="$1" original="$2" marker="$3" profsha tbsha slsha tbfile slfile m
  if [[ -f "$LIVE_PROFILE" && ! -L "$LIVE_PROFILE" ]]; then
    mkdir -p "$dir/DynamicProfiles" || return 1
    cp "$LIVE_PROFILE" "$dir/DynamicProfiles/0-gnovoa-workstations.json" || return 1
    chmod 600 "$dir/DynamicProfiles/0-gnovoa-workstations.json"
    profsha="$(sha_file "$dir/DynamicProfiles/0-gnovoa-workstations.json")" || return 1
  elif [[ -e "$LIVE_PROFILE" || -L "$LIVE_PROFILE" ]]; then
    echo "Error: live profile is not a regular file: $LIVE_PROFILE" >&2
    return 1
  else
    profsha="ABSENT"
  fi

  tbfile="$dir/ToolbeltTools.txt"
  if "$DEFAULTS_BIN" read "$DEFAULTS_DOMAIN" ToolbeltTools > "$tbfile" 2>/dev/null; then
    chmod 600 "$tbfile"
    tbsha="$(sha_file "$tbfile")" || return 1
  else
    rm -f "$tbfile"
    tbsha="ABSENT"
  fi

  slfile="$dir/statusline-previous.json"
  slsha="ABSENT"
  if statusline_present; then
    "$JQ" -c '.statusLine' "$SETTINGS_LOCAL" > "$slfile" 2>/dev/null || return 1
    chmod 600 "$slfile"
    scan_token_like "$slfile" || return 1
    slsha="$(sha_file "$slfile")" || return 1
  fi

  m="$dir/manifest.txt"
  {
    printf 'MANIFEST v1 %s%s\n' "$(basename "$dir")" "$([[ "$original" -eq 1 ]] && printf ' [ORIGINAL]')"
    printf 'file\tDynamicProfiles/0-gnovoa-workstations.json\t%s\t%s\n' "$profsha" "$([[ "$profsha" == ABSENT ]] && echo delete || echo copy-back)"
    printf 'defaults\tToolbeltTools\t%s\trestore-toolbelt\n' "$tbsha"
    printf 'statusline\tstatusLine\t%s\trestore-statusline\n' "$slsha"
    printf 'END 3\n'
  } > "$m" || return 1
  chmod 600 "$m"
  check_manifest "$dir" || return 1
  if [[ "$original" -eq 1 ]]; then
    : > "$dir/ORIGINAL" && chmod 600 "$dir/ORIGINAL" || return 1
  fi
  if [[ "$marker" == "revert" ]]; then
    : > "$dir/REVERT" && chmod 600 "$dir/REVERT" || return 1
  fi
  return 0
}

remove_statusline_key() {
  local tmp ok
  [[ -f "$SETTINGS_LOCAL" ]] || { printf 'false\n'; return 0; }
  if ! statusline_present; then
    printf 'false\n'
    return 0
  fi
  tmp="$(mktemp "$(dirname "$SETTINGS_LOCAL")/.settings.local.XXXXXX")" || return 1
  chmod 600 "$tmp"
  if ! "$JQ" 'del(.statusLine)' "$SETTINGS_LOCAL" > "$tmp" 2>/dev/null; then
    rm -f "$tmp"
    printf 'false\n'
    return 1
  fi
  if [[ "$("$JQ" -S 'del(.statusLine)' "$SETTINGS_LOCAL" 2>/dev/null)" == "$("$JQ" -S . "$tmp" 2>/dev/null)" ]]; then
    ok=true
  else
    ok=false
  fi
  printf '%s\n' "$ok"
  if [[ "$ok" != true ]]; then
    rm -f "$tmp"
    return 1
  fi
  mv "$tmp" "$SETTINGS_LOCAL" || return 1
  chmod 600 "$SETTINGS_LOCAL"
  return 0
}

apply_set() {
  local dry="${1:-0}"
  local dir tmp profile_changed=1 tb_changed=0 sl_changed=0
  if profile_matches_target; then profile_changed=0; fi
  if ! toolbelt_is_target; then tb_changed=1; fi
  if statusline_present; then sl_changed=1; fi
  if [[ "$dry" == "1" ]]; then
    if [[ "$profile_changed" -eq 1 ]]; then
      printf -- '--- %s\n+++ rendered target\n' "$LIVE_PROFILE"
      diff -u "$([[ -f "$LIVE_PROFILE" ]] && echo "$LIVE_PROFILE" || echo /dev/null)" <(render_profile_stdout) || true
    else
      printf 'profile: unchanged\n'
    fi
    if [[ "$tb_changed" -eq 1 ]]; then
      printf 'defaults %s ToolbeltTools: would set to (Session Status)\n' "$DEFAULTS_DOMAIN"
    else
      printf 'defaults %s ToolbeltTools: unchanged\n' "$DEFAULTS_DOMAIN"
    fi
    printf 'settings.local.json statusLine: would remove (present=%s)\n' "$([[ "$sl_changed" -eq 1 ]] && echo true || echo false)"
    return 0
  fi
  require_reviewed_checkout
  if state_is_target; then
    printf 'state already equals target; skipping backup\n'
  else
    dir="$(create_backup apply)" || return 1
    check_manifest "$dir" || die "backup incomplete"
    printf 'backup: %s\n' "$dir"
  fi
  mkdir -p "$LIVE_DIR" || return 1
  if [[ -L "$LIVE_PROFILE" ]]; then
    die "refusing symlink live profile"
  fi
  tmp="$(mktemp "$LIVE_DIR/.0-gnovoa.XXXXXX")" || return 1
  if ! render_profile_stdout > "$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  chmod 644 "$tmp"
  mv "$tmp" "$LIVE_PROFILE" || return 1
  "$DEFAULTS_BIN" write "$DEFAULTS_DOMAIN" ToolbeltTools -array "Session Status" || return 1
  if ! remove_statusline_key; then
    die "failed to remove statusLine key safely"
  fi
  if [[ -n "$IT2" ]]; then
    "$IT2" config-reload >/dev/null 2>&1 || true
  fi
  return 0
}

restore_toolbelt() {
  local dir="$1" manifest="$1/manifest.txt" key sha file raw
  raw="$(awk -F '\t' '$1=="defaults"{print $2"\t"$3}' "$manifest" | head -n1)"
  key="${raw%%$'\t'*}"
  sha="${raw#*$'\t'}"
  [[ -n "$key" ]] || return 1
  if [[ "$sha" == "ABSENT" ]]; then
    "$DEFAULTS_BIN" delete "$DEFAULTS_DOMAIN" "$key" >/dev/null 2>&1 || true
    return 0
  fi
  file="$dir/$key.txt"
  [[ -f "$file" && "$(sha_file "$file")" == "$sha" ]] || return 1
  python3 -B -I - "$file" "$DEFAULTS_DOMAIN" "$key" "$DEFAULTS_BIN" <<'PY'
import subprocess, sys
path, domain, key, defaults_bin = sys.argv[1:5]
raw = open(path, encoding="utf-8").read().strip()
body = raw
if body.startswith("(") and body.endswith(")"):
    body = body[1:-1]
items, buf, quote, esc = [], [], False, False
for ch in body:
    if esc:
        buf.append(ch); esc = False; continue
    if quote:
        if ch == "\\":
            esc = True
        elif ch == '"':
            quote = False
        else:
            buf.append(ch)
        continue
    if ch == '"':
        quote = True
    elif ch == ",":
        s = "".join(buf).strip()
        if s: items.append(s)
        buf = []
    else:
        buf.append(ch)
s = "".join(buf).strip()
if s: items.append(s)
subprocess.run([defaults_bin, "write", domain, key, "-array"] + items, check=True)
PY
}

restore_statusline() {
  local dir="$1" manifest="$1/manifest.txt" sha file tmp expect
  sha="$(awk -F '\t' '$1=="statusline"{print $3}' "$manifest" | head -n1)"
  if [[ "$sha" == "ABSENT" ]]; then
    remove_statusline_key >/dev/null 2>&1 || true
    return 0
  fi
  file="$dir/statusline-previous.json"
  [[ -f "$file" && "$(sha_file "$file")" == "$sha" ]] || return 1
  "$JQ" -e 'type == "object"' "$file" >/dev/null 2>&1 || return 1
  mkdir -p "$(dirname "$SETTINGS_LOCAL")" || return 1
  tmp="$(mktemp "$(dirname "$SETTINGS_LOCAL")/.settings.local.XXXXXX")" || return 1
  chmod 600 "$tmp"
  if [[ -f "$SETTINGS_LOCAL" ]]; then
    "$JQ" --argjson sl "$(cat "$file")" '.statusLine = $sl' "$SETTINGS_LOCAL" > "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  else
    "$JQ" -n --argjson sl "$(cat "$file")" '{statusLine:$sl}' > "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  fi
  # Independent expectation: the saved object equals what landed, and every other key is unchanged.
  expect="$("$JQ" -S . "$file" 2>/dev/null)"
  if [[ "$("$JQ" -S '.statusLine' "$tmp" 2>/dev/null)" != "$expect" ]]; then rm -f "$tmp"; return 1; fi
  if [[ -f "$SETTINGS_LOCAL" ]]; then
    [[ "$("$JQ" -S 'del(.statusLine)' "$tmp" 2>/dev/null)" == "$("$JQ" -S 'del(.statusLine)' "$SETTINGS_LOCAL" 2>/dev/null)" ]] || { rm -f "$tmp"; return 1; }
  fi
  mv "$tmp" "$SETTINGS_LOCAL" || { rm -f "$tmp"; return 1; }
  chmod 600 "$SETTINGS_LOCAL"
  return 0
}

restore_profile() {
  local dir="$1" manifest="$1/manifest.txt" sha src tmp
  sha="$(awk -F '\t' '$1=="file"{print $3}' "$manifest" | head -n1)"
  src="$dir/DynamicProfiles/0-gnovoa-workstations.json"
  if [[ "$sha" == "ABSENT" ]]; then
    [[ -L "$LIVE_PROFILE" ]] && return 1
    rm -f -- "$LIVE_PROFILE"
    return 0
  fi
  [[ -f "$src" && "$(sha_file "$src")" == "$sha" ]] || return 1
  mkdir -p "$LIVE_DIR" || return 1
  tmp="$(mktemp "$LIVE_DIR/.0-gnovoa.XXXXXX")" || return 1
  cp "$src" "$tmp" || { rm -f "$tmp"; return 1; }
  chmod 644 "$tmp"
  mv "$tmp" "$LIVE_PROFILE" || return 1
}

select_backup() {
  local want="${1:-latest}" d found
  [[ -d "$BACKUP_ROOT" ]] || return 1
  case "$want" in
    ORIGINAL)
      while IFS= read -r d; do
        if [[ -f "$d/ORIGINAL" && -f "$d/manifest.txt" ]]; then printf '%s\n' "$d"; return 0; fi
      done < <(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort -r)
      ;;
    latest)
      while IFS= read -r d; do
        if [[ -f "$d/manifest.txt" && ! -f "$d/REVERT" ]]; then printf '%s\n' "$d"; return 0; fi
      done < <(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort -r)
      ;;
    *)
      case "$want" in
        */*|.*|'') return 1 ;;
      esac
      d="$BACKUP_ROOT/$want"
      if [[ -f "$d/manifest.txt" ]]; then printf '%s\n' "$d"; return 0; fi
      ;;
  esac
  return 1
}

revert_set() {
  local want="${1:-latest}" target dir
  target="$(select_backup "$want")" || die "no backup found for: $want"
  check_manifest "$target" || die "selected backup manifest incomplete: $target"
  dir="$(create_backup revert)" || die "backup before revert failed"
  check_manifest "$dir" || die "backup before revert incomplete"
  printf 'backup: %s\n' "$dir"
  restore_profile "$target" || die "restore profile failed"
  printf 'restored profile from %s\n' "$target"
  restore_toolbelt "$target" || die "restore defaults failed"
  printf 'restored defaults from %s\n' "$target"
  restore_statusline "$target" || die "restore statusLine failed"
  case "$STATE" in
    */gnovoa)
      rm -rf -- "${STATE:?}/status" "${STATE:?}/tabs"
      ;;
    *) die "state directory does not end in /gnovoa" ;;
  esac
  if [[ -n "$IT2" ]]; then
    "$IT2" config-reload >/dev/null 2>&1 || true
  fi
  return 0
}

cmd="${1:-}"
case "$cmd" in
  backup)
    dir="$(create_backup explicit)" || die "backup failed"
    check_manifest "$dir" || die "backup incomplete"
    printf 'BACKUP %s\nENTRIES %s\n' "$dir" "$(tail -n1 "$dir/manifest.txt" | awk '{print $2}')"
    ;;
  apply)
    dry=0
    if [[ $# -ge 2 ]]; then
      if [[ "$2" == "--dry-run" && $# -eq 2 ]]; then dry=1
      else die "Usage: $0 apply [--dry-run]"; fi
    fi
    apply_set "$dry" || die "apply failed"
    ;;
  revert)
    want="${2:-latest}"
    [[ $# -le 2 ]] || die "Usage: $0 revert [latest|<ts>|ORIGINAL]"
    revert_set "$want" || die "revert failed"
    ;;
  *)
    echo "Usage: $0 backup | apply [--dry-run] | revert [latest|<ts>|ORIGINAL]" >&2
    exit 2
    ;;
esac
