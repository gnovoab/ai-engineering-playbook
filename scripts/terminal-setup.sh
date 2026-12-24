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

if [[ -z "${HOME:-}" || "$HOME" != /* || "$HOME" == "/" || ! "$HOME" =~ $SAFE_ROOT ]]; then
  echo "Error: HOME must be an absolute, non-root, plain path" >&2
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
BOARD_DIR="$HOME/.local/share/gnovoa/board"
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
# They are honoured only in test mode: GNOVOA_TERMINAL_SETUP_TEST=1, HOME resolved under resolved
# TMPDIR, and every seam value an absolute path outside REPO_ROOT and FRAMEWORK_ROOT. If either
# variable is set otherwise the script stops, so an inherited variable cannot swap the binaries.
resolve_dir() { (cd "$1" 2>/dev/null && pwd -P); }

seam_path_ok() {
  local value="$1" dir base real r f
  [[ "$value" == /* && "$value" != */ && -x "$value" && ! -d "$value" ]] || return 1
  dir="$(resolve_dir "$(dirname "$value")")" || return 1
  base="$(basename "$value")"
  real="$dir/$base"
  for r in "$REPO_ROOT" "$FRAMEWORK_ROOT"; do
    f="$(resolve_dir "$r")" || return 1
    [[ "$real" != "$f" && "$real" != "$f"/* ]] || return 1
  done
  return 0
}

enforce_test_seams() {
  local home_real tmp_real
  [[ -n "${GNOVOA_DEFAULTS_BIN+x}" || -n "${GNOVOA_IT2_BIN+x}" ]] || return 0
  [[ "${GNOVOA_TERMINAL_SETUP_TEST:-}" == "1" ]] || return 1
  [[ -n "${TMPDIR:-}" ]] || return 1
  home_real="$(resolve_dir "$HOME")" || return 1
  tmp_real="$(resolve_dir "$TMPDIR")" || return 1
  [[ "$home_real" == "$tmp_real"/* ]] || return 1
  if [[ -n "${GNOVOA_DEFAULTS_BIN+x}" ]]; then seam_path_ok "$GNOVOA_DEFAULTS_BIN" || return 1; fi
  if [[ -n "${GNOVOA_IT2_BIN:-}" ]]; then seam_path_ok "$GNOVOA_IT2_BIN" || return 1; fi
  return 0
}

if ! enforce_test_seams; then
  echo "Error: test seam set outside test mode" >&2
  exit 2
fi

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

# apply writes live profiles and the durable BOARD runtime from the working tree, so refuse unless
# the checkout is reviewed code: HEAD must be contained in local origin/main and the template,
# scripts and board files must be byte-identical to the blobs committed at HEAD
# (git hash-object --no-filters against git rev-parse HEAD:<path>). This guards against accidental
# drift (a local edit, a stale or unmerged branch), not against a hostile local actor who can
# rewrite local refs, the object store or this script. It makes no network call, so origin/main is
# the last fetched ref.
require_reviewed_checkout() {
  local rel_t="adapters/claude/iterm2/gnovoa-profiles.template.json" rel_s="scripts/terminal-setup.sh"
  local rel_bp="scripts/board.py" rel_bt="scripts/board-tab.sh"
  local rel disk head
  if [[ -n "${GIT_DIR+x}" || -n "${GIT_WORK_TREE+x}" || -n "${GIT_COMMON_DIR+x}" ]]; then
    die "apply refused: GIT_DIR, GIT_WORK_TREE or GIT_COMMON_DIR is set"
  fi
  git -C "$REPO_ROOT" rev-parse --verify -q refs/remotes/origin/main >/dev/null \
    || die "apply refused: no local origin/main ref (run git fetch)"
  git -C "$REPO_ROOT" merge-base --is-ancestor HEAD refs/remotes/origin/main \
    || die "apply refused: HEAD is not an ancestor of origin/main (check out merged main)"
  for rel in "$rel_t" "$rel_s" "$rel_bp" "$rel_bt"; do
    [[ -f "$REPO_ROOT/$rel" && ! -L "$REPO_ROOT/$rel" ]] \
      || die "apply refused: $rel is missing or a symlink"
    disk="$(git -C "$REPO_ROOT" hash-object --no-filters -- "$REPO_ROOT/$rel" 2>/dev/null)" \
      || die "apply refused: cannot hash $rel"
    head="$(git -C "$REPO_ROOT" rev-parse -q --verify "HEAD:$rel" 2>/dev/null)" \
      || die "apply refused: $rel is not committed at HEAD"
    [[ -n "$disk" && "$disk" == "$head" ]] \
      || die "apply refused: $rel differs from the committed blob at HEAD"
  done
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
  python3 -B -I - "$TEMPLATE" "$FRAMEWORK_ROOT" "$BOARD_DIR" <<'PY'
import json, sys
template, root, board = sys.argv[1:4]
with open(template, encoding="utf-8") as fh:
    data = json.load(fh)
def repl(value):
    if isinstance(value, str):
        return value.replace("__REPO_ROOT__", root).replace("__BOARD_DIR__", board)
    if isinstance(value, list):
        return [repl(v) for v in value]
    if isinstance(value, dict):
        return {k: repl(v) for k, v in value.items()}
    return value
sys.stdout.write(json.dumps(repl(data), indent=2, ensure_ascii=False) + "\n")
PY
}

profile_matches_target() {
  python3 -B -I - "$LIVE_PROFILE" "$TEMPLATE" "$FRAMEWORK_ROOT" "$BOARD_DIR" <<'PY'
import json, os, sys
live, template, root, board = sys.argv[1:5]
if not os.path.isfile(live):
    sys.exit(1)
def repl(value):
    if isinstance(value, str):
        return value.replace("__REPO_ROOT__", root).replace("__BOARD_DIR__", board)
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

board_runtime_paths_ok() {
  local d
  for d in "$HOME/.local" "$HOME/.local/share" "$HOME/.local/share/gnovoa" "$BOARD_DIR"; do
    [[ -L "$d" || ( -e "$d" && ! -d "$d" ) ]] && return 1
  done
  return 0
}

board_runtime_matches() {
  local f
  board_runtime_paths_ok || return 1
  [[ -x "$BOARD_DIR/board-tab.sh" && ! -L "$BOARD_DIR/board-tab.sh" ]] || return 1
  for f in board.py board-tab.sh; do
    [[ -f "$BOARD_DIR/$f" && ! -L "$BOARD_DIR/$f" ]] || return 1
    cmp -s "$REPO_ROOT/scripts/$f" "$BOARD_DIR/$f" || return 1
  done
}

# Preflights both runtime files, stages both before replacing either, and restores the previous
# board.py if the second rename fails on a best-effort basis. A preflight failure changes nothing;
# a signal or kill during the renames is not covered.
install_board_runtime() {
  local f src tmp d
  local tmp_py="" tmp_tab="" bak_py="" bak_tab=""
  local had_py=0 had_tab=0
  if ! board_runtime_paths_ok; then
    for d in "$HOME/.local" "$HOME/.local/share" "$HOME/.local/share/gnovoa" "$BOARD_DIR"; do
      if [[ -L "$d" || ( -e "$d" && ! -d "$d" ) ]]; then
        echo "Error: refusing board runtime path: $d (must be a real directory, not a symlink)" >&2
        break
      fi
    done
    return 1
  fi
  for f in board.py board-tab.sh; do
    src="$REPO_ROOT/scripts/$f"
    [[ -f "$src" && ! -L "$src" ]] || { echo "Error: $src is missing or a symlink" >&2; return 1; }
    if [[ -L "$BOARD_DIR/$f" || ( -e "$BOARD_DIR/$f" && ! -f "$BOARD_DIR/$f" ) ]]; then
      echo "Error: refusing board runtime file: $BOARD_DIR/$f" >&2
      return 1
    fi
  done
  mkdir -p "$BOARD_DIR" || return 1
  chmod 700 "$BOARD_DIR" || return 1
  tmp_py="$(mktemp "$BOARD_DIR/.board.py.new.XXXXXX")" || return 1
  if ! cp "$REPO_ROOT/scripts/board.py" "$tmp_py" || ! chmod 755 "$tmp_py"; then
    rm -f "$tmp_py"
    return 1
  fi
  tmp_tab="$(mktemp "$BOARD_DIR/.board-tab.sh.new.XXXXXX")" || { rm -f "$tmp_py"; return 1; }
  if ! cp "$REPO_ROOT/scripts/board-tab.sh" "$tmp_tab" || ! chmod 755 "$tmp_tab"; then
    rm -f "$tmp_py" "$tmp_tab"
    return 1
  fi
  if [[ -f "$BOARD_DIR/board.py" ]]; then
    had_py=1
    bak_py="$(mktemp "$BOARD_DIR/.board.py.old.XXXXXX")" || { rm -f "$tmp_py" "$tmp_tab"; return 1; }
    cp "$BOARD_DIR/board.py" "$bak_py" || { rm -f "$tmp_py" "$tmp_tab" "$bak_py"; return 1; }
  fi
  if [[ -f "$BOARD_DIR/board-tab.sh" ]]; then
    had_tab=1
    bak_tab="$(mktemp "$BOARD_DIR/.board-tab.sh.old.XXXXXX")" || { rm -f "$tmp_py" "$tmp_tab" "$bak_py"; return 1; }
    cp "$BOARD_DIR/board-tab.sh" "$bak_tab" || { rm -f "$tmp_py" "$tmp_tab" "$bak_py" "$bak_tab"; return 1; }
  fi
  if ! mv "$tmp_py" "$BOARD_DIR/board.py"; then
    if [[ "$had_py" -eq 1 && -f "$bak_py" ]]; then cp "$bak_py" "$BOARD_DIR/board.py" 2>/dev/null || true; fi
    rm -f "$tmp_py" "$tmp_tab" "$bak_py" "$bak_tab"
    return 1
  fi
  if ! mv "$tmp_tab" "$BOARD_DIR/board-tab.sh"; then
    if [[ "$had_py" -eq 1 && -f "$bak_py" ]]; then
      mv "$bak_py" "$BOARD_DIR/board.py" || true
    else
      rm -f "$BOARD_DIR/board.py"
    fi
    if [[ "$had_tab" -eq 1 && -f "$bak_tab" ]]; then
      cp "$bak_tab" "$BOARD_DIR/board-tab.sh" 2>/dev/null || true
      chmod 755 "$BOARD_DIR/board-tab.sh" 2>/dev/null || true
    fi
    rm -f "$tmp_tab" "$bak_py" "$bak_tab"
    return 1
  fi
  rm -f "$bak_py" "$bak_tab"
  return 0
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
  profile_matches_target && toolbelt_is_target && ! statusline_present && board_runtime_matches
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
  local dir="$1" original="$2" marker="$3" profsha tbsha slsha tbfile slfile m f rpsha rbtsha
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

  board_runtime_paths_ok || {
    echo "Error: refusing board runtime path: $BOARD_DIR (not a regular directory chain)" >&2
    return 1
  }
  rpsha="ABSENT"
  rbtsha="ABSENT"
  for f in board.py board-tab.sh; do
    if [[ -f "$BOARD_DIR/$f" && ! -L "$BOARD_DIR/$f" ]]; then
      mkdir -p "$dir/runtime" || return 1
      chmod 700 "$dir/runtime" || return 1
      cp "$BOARD_DIR/$f" "$dir/runtime/$f" || return 1
      chmod 600 "$dir/runtime/$f" || return 1
      if [[ "$f" == "board.py" ]]; then
        rpsha="$(sha_file "$dir/runtime/$f")" || return 1
      else
        rbtsha="$(sha_file "$dir/runtime/$f")" || return 1
      fi
    elif [[ -e "$BOARD_DIR/$f" || -L "$BOARD_DIR/$f" ]]; then
      echo "Error: board runtime file is not a regular file: $BOARD_DIR/$f" >&2
      return 1
    fi
  done

  m="$dir/manifest.txt"
  {
    printf 'MANIFEST v1 %s%s\n' "$(basename "$dir")" "$([[ "$original" -eq 1 ]] && printf ' [ORIGINAL]')"
    printf 'file\tDynamicProfiles/0-gnovoa-workstations.json\t%s\t%s\n' "$profsha" "$([[ "$profsha" == ABSENT ]] && echo delete || echo copy-back)"
    printf 'defaults\tToolbeltTools\t%s\trestore-toolbelt\n' "$tbsha"
    printf 'statusline\tstatusLine\t%s\trestore-statusline\n' "$slsha"
    printf 'runtime\tboard.py\t%s\trestore-runtime\n' "$rpsha"
    printf 'runtime\tboard-tab.sh\t%s\trestore-runtime\n' "$rbtsha"
    printf 'END 5\n'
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

# Warns (file names only, never content) when another DynamicProfiles file reuses a profile GUID
# from the template: iTerm2 would then see duplicate GUIDs and one definition would win.
warn_guid_conflicts() {
  local guid f name args=() found=0
  while IFS= read -r guid; do
    [[ -n "$guid" ]] && args+=(-e "$guid")
  done < <("$JQ" -r '.Profiles[]?.Guid // empty' "$TEMPLATE" 2>/dev/null)
  [[ "${#args[@]}" -gt 0 ]] || return 0
  [[ -d "$LIVE_DIR" && ! -L "$LIVE_DIR" ]] || return 0
  for f in "$LIVE_DIR"/*; do
    [[ -f "$f" && ! -L "$f" && "$f" != "$LIVE_PROFILE" ]] || continue
    if LC_ALL=C grep -aqF "${args[@]}" -- "$f" 2>/dev/null; then
      name="$(basename "$f")"
      echo "warning: DynamicProfiles file '$name' uses a profile GUID from the template; remove the duplicate profile there" >&2
      found=1
    fi
  done
  return 0
}

apply_set() {
  local dry="${1:-0}"
  local dir tmp profile_changed=1 tb_changed=0 sl_changed=0
  if profile_matches_target; then profile_changed=0; fi
  if ! toolbelt_is_target; then tb_changed=1; fi
  if statusline_present; then sl_changed=1; fi
  warn_guid_conflicts
  if [[ "$dry" == "1" ]]; then
    if [[ "$profile_changed" -eq 1 ]]; then
      printf -- '--- %s\n+++ rendered target\n' "$LIVE_PROFILE"
      diff -u "$([[ -f "$LIVE_PROFILE" ]] && echo "$LIVE_PROFILE" || echo /dev/null)" <(render_profile_stdout) || true
    else
      printf 'profile: unchanged\n'
    fi
    printf 'board runtime %s: %s\n' "$BOARD_DIR" "$(board_runtime_matches && echo unchanged || echo 'would install')"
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
  install_board_runtime || die "board runtime install failed"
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

manifest_field() { # <manifest> <kind> <column>
  awk -F '\t' -v k="$2" -v c="$3" '$1==k{print $c}' "$1" | head -n1
}

manifest_entry_field() { # <manifest> <kind> <key> <column>
  awk -F '\t' -v k="$2" -v key="$3" -v c="$4" '$1==k && $2==key {print $c}' "$1" | head -n1
}

# Parses a saved `defaults read` array and either only checks it ("check") or writes it ("write").
toolbelt_python() { # <file> <key> <mode>
  python3 -B -I - "$1" "$DEFAULTS_DOMAIN" "$2" "$DEFAULTS_BIN" "$3" <<'PY'
import subprocess, sys
path, domain, key, defaults_bin, mode = sys.argv[1:6]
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
if quote or esc:
    sys.exit(1)
if mode == "write":
    subprocess.run([defaults_bin, "write", domain, key, "-array"] + items, check=True)
PY
}

restore_toolbelt() {
  local dir="$1" manifest="$1/manifest.txt" key sha
  key="$(manifest_field "$manifest" defaults 2)"
  sha="$(manifest_field "$manifest" defaults 3)"
  [[ -n "$key" ]] || return 1
  if [[ "$sha" == "ABSENT" ]]; then
    "$DEFAULTS_BIN" delete "$DEFAULTS_DOMAIN" "$key" >/dev/null 2>&1 || true
    return 0
  fi
  toolbelt_python "$dir/$key.txt" "$key" write
}

# Prints the statusLine JSON object to restore, from either backup format:
#  - current: statusline-previous.json holds the whole statusLine object (jq -c .statusLine).
#  - merged #136: statusline-previous.txt holds the command string only (jq -r .statusLine.command,
#    one trailing newline). It is rebuilt as {"type":"command","command":<string>} with
#    jq --rawfile (the file is read directly, no temp file); refreshInterval and padding were
#    never saved by #136, so they stay absent.
# The file must match the manifest sha. Fails (prints nothing) on any mismatch.
statusline_object() { # <backup dir> <sha>
  local dir="$1" sha="$2" json="$1/statusline-previous.json" legacy="$1/statusline-previous.txt"
  if [[ -f "$json" && ! -L "$json" ]]; then
    [[ "$(sha_file "$json")" == "$sha" ]] || return 1
    "$JQ" -e 'type == "object"' "$json" >/dev/null 2>&1 || return 1
    "$JQ" -c . "$json"
  elif [[ -f "$legacy" && ! -L "$legacy" ]]; then
    [[ "$(sha_file "$legacy")" == "$sha" ]] || return 1
    "$JQ" -c -n --rawfile c "$legacy" '($c | sub("\n+$"; "")) as $cmd
      | if ($cmd | length) > 0 then {type: "command", command: $cmd} else error("empty command") end' 2>/dev/null
  else
    return 1
  fi
}

restore_statusline() {
  local dir="$1" manifest="$1/manifest.txt" sha obj tmp rc=1
  sha="$(manifest_field "$manifest" statusline 3)"
  if [[ "$sha" == "ABSENT" ]]; then
    remove_statusline_key >/dev/null 2>&1 || return 1
    return 0
  fi
  obj="$(statusline_object "$dir" "$sha")" || return 1
  [[ -n "$obj" ]] || return 1
  mkdir -p "$(dirname "$SETTINGS_LOCAL")" || return 1
  tmp="$(mktemp "$(dirname "$SETTINGS_LOCAL")/.settings.local.XXXXXX")" || return 1
  chmod 600 "$tmp" || { rm -f "$tmp"; return 1; }
  if [[ -f "$SETTINGS_LOCAL" ]]; then
    "$JQ" --argjson sl "$obj" '.statusLine = $sl' "$SETTINGS_LOCAL" > "$tmp" 2>/dev/null
  else
    "$JQ" -n --argjson sl "$obj" '{statusLine:$sl}' > "$tmp" 2>/dev/null
  fi
  # Independent expectation: the saved object equals what landed, and every other key is unchanged.
  if [[ "$("$JQ" -S '.statusLine' "$tmp" 2>/dev/null)" == "$(printf '%s' "$obj" | "$JQ" -S . 2>/dev/null)" ]] \
    && { [[ ! -f "$SETTINGS_LOCAL" ]] \
         || [[ "$("$JQ" -S 'del(.statusLine)' "$tmp" 2>/dev/null)" == "$("$JQ" -S 'del(.statusLine)' "$SETTINGS_LOCAL" 2>/dev/null)" ]]; }; then
    if mv "$tmp" "$SETTINGS_LOCAL"; then
      chmod 600 "$SETTINGS_LOCAL"
      rc=0
    fi
  fi
  rm -f "$tmp"
  return "$rc"
}

restore_profile() {
  local dir="$1" manifest="$1/manifest.txt" sha src tmp rc=1
  sha="$(manifest_field "$manifest" file 3)"
  src="$dir/DynamicProfiles/0-gnovoa-workstations.json"
  if [[ "$sha" == "ABSENT" ]]; then
    [[ -L "$LIVE_PROFILE" ]] && return 1
    rm -f -- "$LIVE_PROFILE" || return 1
    [[ ! -e "$LIVE_PROFILE" ]] || return 1
    return 0
  fi
  [[ -f "$src" && ! -L "$src" && "$(sha_file "$src")" == "$sha" ]] || return 1
  mkdir -p "$LIVE_DIR" || return 1
  tmp="$(mktemp "$LIVE_DIR/.0-gnovoa.XXXXXX")" || return 1
  if cp "$src" "$tmp" && chmod 644 "$tmp" && mv "$tmp" "$LIVE_PROFILE"; then rc=0; fi
  rm -f "$tmp"
  return "$rc"
}

restore_runtime_files() {
  local dir="$1" manifest="$1/manifest.txt" f sha src dest tmp rc=0
  grep -q $'^runtime\t' "$manifest" || return 0
  for f in board.py board-tab.sh; do
    sha="$(manifest_entry_field "$manifest" runtime "$f" 3)"
    dest="$BOARD_DIR/$f"
    if [[ "$sha" == "ABSENT" ]]; then
      rm -f -- "$dest" || return 1
      [[ ! -e "$dest" && ! -L "$dest" ]] || return 1
    else
      src="$dir/runtime/$f"
      [[ -f "$src" && ! -L "$src" && "$(sha_file "$src")" == "$sha" ]] || return 1
      mkdir -p "$BOARD_DIR" || return 1
      chmod 700 "$BOARD_DIR" || return 1
      tmp="$(mktemp "$BOARD_DIR/.$f.XXXXXX")" || return 1
      if cp "$src" "$tmp" && chmod 755 "$tmp" && mv "$tmp" "$dest"; then :; else rc=1; fi
      rm -f "$tmp"
      [[ "$rc" -eq 0 ]] || return 1
    fi
  done
  rmdir "$BOARD_DIR" 2>/dev/null || true
  return 0
}

# Checks every restore input (profile source sha, toolbelt file sha and parse, statusLine file
# sha and type, runtime files and their directory path, settings.local.json shape, symlinks)
# before anything is changed, so a revert either runs to the end or changes nothing.
validate_restore_inputs() {
  local dir="$1" manifest="$1/manifest.txt" sha key f
  sha="$(manifest_field "$manifest" file 3)"
  if [[ "$sha" == "ABSENT" ]]; then
    [[ ! -L "$LIVE_PROFILE" ]] || { echo "Error: live profile is a symlink" >&2; return 1; }
  else
    [[ -f "$dir/DynamicProfiles/0-gnovoa-workstations.json" && ! -L "$dir/DynamicProfiles/0-gnovoa-workstations.json" \
       && "$(sha_file "$dir/DynamicProfiles/0-gnovoa-workstations.json")" == "$sha" ]] \
      || { echo "Error: saved profile missing or sha mismatch" >&2; return 1; }
  fi
  [[ ! -L "$LIVE_DIR" ]] || { echo "Error: live profile directory is a symlink" >&2; return 1; }
  key="$(manifest_field "$manifest" defaults 2)"
  sha="$(manifest_field "$manifest" defaults 3)"
  [[ -n "$key" && -n "$sha" ]] || { echo "Error: manifest has no toolbelt entry" >&2; return 1; }
  if [[ "$sha" != "ABSENT" ]]; then
    [[ -f "$dir/$key.txt" && ! -L "$dir/$key.txt" && "$(sha_file "$dir/$key.txt")" == "$sha" ]] \
      || { echo "Error: saved toolbelt missing or sha mismatch" >&2; return 1; }
    toolbelt_python "$dir/$key.txt" "$key" check || { echo "Error: saved toolbelt does not parse" >&2; return 1; }
  fi
  sha="$(manifest_field "$manifest" statusline 3)"
  [[ -n "$sha" ]] || { echo "Error: manifest has no statusLine entry" >&2; return 1; }
  if [[ "$sha" != "ABSENT" ]]; then
    statusline_object "$dir" "$sha" >/dev/null \
      || { echo "Error: saved statusLine missing, sha mismatch or not a usable object" >&2; return 1; }
  fi
  if grep -q $'^runtime\t' "$manifest"; then
    board_runtime_paths_ok || { echo "Error: refusing board runtime path: $BOARD_DIR (not a regular directory chain)" >&2; return 1; }
    for f in board.py board-tab.sh; do
      sha="$(manifest_entry_field "$manifest" runtime "$f" 3)"
      [[ -n "$sha" ]] || { echo "Error: manifest has no runtime entry for $f" >&2; return 1; }
      [[ ! -L "$BOARD_DIR/$f" && ! ( -e "$BOARD_DIR/$f" && ! -f "$BOARD_DIR/$f" ) ]] \
        || { echo "Error: live board runtime file is not a regular file: $f" >&2; return 1; }
      if [[ "$sha" != "ABSENT" ]]; then
        [[ -f "$dir/runtime/$f" && ! -L "$dir/runtime/$f" && "$(sha_file "$dir/runtime/$f")" == "$sha" ]] \
          || { echo "Error: saved board runtime $f missing or sha mismatch" >&2; return 1; }
      fi
    done
  fi
  if [[ -e "$SETTINGS_LOCAL" || -L "$SETTINGS_LOCAL" ]]; then
    [[ -f "$SETTINGS_LOCAL" && ! -L "$SETTINGS_LOCAL" ]] \
      || { echo "Error: settings.local.json is not a regular file" >&2; return 1; }
    "$JQ" -e 'type == "object"' "$SETTINGS_LOCAL" >/dev/null 2>&1 \
      || { echo "Error: settings.local.json is not a JSON object" >&2; return 1; }
  fi
  return 0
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
  validate_restore_inputs "$target" || die "restore inputs invalid; nothing was changed"
  dir="$(create_backup revert)" || die "backup before revert failed"
  check_manifest "$dir" || die "backup before revert incomplete"
  printf 'backup: %s\n' "$dir"
  restore_profile "$target" || die "restore profile failed"
  printf 'restored profile from %s\n' "$target"
  restore_runtime_files "$target" || die "restore board runtime failed"
  printf 'restored board runtime from %s\n' "$target"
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
