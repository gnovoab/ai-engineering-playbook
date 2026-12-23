#!/usr/bin/env bash
# Offline tests for scripts/terminal-setup.sh. Everything runs in a throwaway fixture: a fixture
# HOME, a fixture XDG_STATE_HOME, a fixture git repository with a local origin/main ref, a stub
# `defaults` and no it2. The real iTerm2, real HOME and real preferences are never touched.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
JQ=""
for c in /usr/bin/jq /opt/homebrew/bin/jq /usr/local/bin/jq; do [[ -x "$c" ]] && { JQ="$c"; break; }; done
[[ -n "$JQ" ]] || { echo "test-terminal-setup: jq not found" >&2; exit 1; }
FAILS=0
bad() { echo "FAIL: $*" >&2; FAILS=$((FAILS + 1)); }
ok() { echo "ok: $*"; }

F="$(mktemp -d "${TMPDIR:-/tmp}/terminal-setup-test.XXXXXX")" || exit 1
trap 'rm -rf -- "$F"' EXIT
F="$(cd "$F" && pwd -P)"

mkfixture() {
  rm -rf -- "$F/home" "$F/state" "$F/repo" "$F/bin" "$F/db"
  mkdir -p "$F/home" "$F/state" "$F/bin" "$F/repo/scripts" "$F/repo/adapters/claude/iterm2" "$F/repo/.claude"
  cp "$ROOT/scripts/terminal-setup.sh" "$F/repo/scripts/"
  cp "$ROOT/adapters/claude/iterm2/gnovoa-profiles.template.json" "$F/repo/adapters/claude/iterm2/"
  chmod +x "$F/repo/scripts/terminal-setup.sh"
  git -C "$F/repo" init -q -b main
  git -C "$F/repo" add -A
  git -C "$F/repo" -c user.name=t -c user.email=t@example.invalid commit -q -m fixture
  git -C "$F/repo" update-ref refs/remotes/origin/main HEAD
  cat > "$F/bin/defaults" <<'STUB'
#!/usr/bin/env bash
db="${FIXTURE_DEFAULTS_DB:?}"
case "$1" in
  read) [[ -f "$db" ]] || exit 1
        n="$(wc -l < "$db" | tr -d ' ')"; i=0; echo "("
        while IFS= read -r l; do i=$((i + 1)); if [[ $i -lt $n ]]; then echo "    \"$l\","; else echo "    \"$l\""; fi; done < "$db"
        echo ")" ;;
  write) shift 3; [[ "$1" == "-array" ]] && shift; printf '%s\n' "$@" > "$db" ;;
  delete) rm -f "$db" ;;
  *) exit 1 ;;
esac
STUB
  chmod +x "$F/bin/defaults"
}
ts() {
  env -i PATH="/usr/bin:/bin" HOME="$F/home" XDG_STATE_HOME="$F/state" TMPDIR="$F" \
    GNOVOA_DEFAULTS_BIN="$F/bin/defaults" GNOVOA_IT2_BIN="" FIXTURE_DEFAULTS_DB="$F/db" \
    "$F/repo/scripts/terminal-setup.sh" "$@"
}
LIVE="$F/home/Library/Application Support/iTerm2/DynamicProfiles/0-gnovoa-workstations.json"
BK="$F/state/gnovoa/terminal-backup"
SL="$F/repo/.claude/settings.local.json"

bash -n "$ROOT/scripts/terminal-setup.sh" || bad "bash -n terminal-setup.sh"

# 1. Clean machine: no profile, no toolbelt, no settings.local.json. Backup, apply, revert.
mkfixture
ts backup >"$F/out" 2>&1 || bad "backup on clean machine failed: $(cat "$F/out")"
d="$(find "$BK" -mindepth 1 -maxdepth 1 -type d | head -n1)"
[[ -n "$d" && -f "$d/manifest.txt" && -f "$d/ORIGINAL" ]] || bad "clean backup lacks manifest or ORIGINAL"
grep -q $'^file\t.*\tABSENT\tdelete$' "$d/manifest.txt" || bad "absent profile not recorded as ABSENT"
[[ -z "$(find "$BK" -mindepth 1 -maxdepth 1 -type d ! -name '[0-9]*')" ]] || bad "stray directory after backup"
ok "clean-machine backup"

ts apply >"$F/out" 2>&1 || bad "apply on clean machine failed: $(cat "$F/out")"
[[ -f "$LIVE" ]] || bad "apply did not write the live profile"
"$JQ" -e '.Profiles | length == 7' "$LIVE" >/dev/null || bad "rendered profile is not 7 profiles"
if grep -q '__REPO_ROOT__\|__HOME__' "$LIVE"; then bad "placeholders left in rendered profile"; fi
"$JQ" -e --arg r "$F/repo" '[.Profiles[].Command | select(contains("cd \"" + $r + "\"") or contains("cd \"" + $r + "/"))] | length == 7' "$LIVE" >/dev/null || bad "REPO_ROOT not double-quoted in all 7 commands"
[[ "$(tr -d '[:space:]"' < "$F/db")" == "SessionStatus" ]] || bad "toolbelt not set"
ok "clean-machine apply and renderer"

ts revert ORIGINAL >"$F/out" 2>&1 || bad "revert to ORIGINAL failed: $(cat "$F/out")"
[[ ! -e "$LIVE" ]] || bad "revert did not delete the absent-state profile"
[[ ! -f "$F/db" ]] || bad "revert did not restore absent toolbelt"
ok "clean-machine revert round trip"

# 2. Existing state: profile content, toolbelt, statusLine object plus other keys.
mkfixture
mkdir -p "$(dirname "$LIVE")"
printf '{"Profiles":[{"Name":"old","Guid":"x"}]}\n' > "$LIVE"
printf '%s\n' Profiles Jobs > "$F/db"
cp "$LIVE" "$F/live.orig"; cp "$F/db" "$F/db.orig"
printf '{"model":"opus","statusLine":{"type":"command","command":"echo \\"hi\\" # q","refreshInterval":30,"padding":2}}\n' > "$SL"
"$JQ" -S . "$SL" > "$F/sl.orig"
ts apply >"$F/out" 2>&1 || bad "apply with existing state failed: $(cat "$F/out")"
"$JQ" -e 'has("statusLine") | not' "$SL" >/dev/null || bad "apply did not remove statusLine"
"$JQ" -e '.model == "opus"' "$SL" >/dev/null || bad "apply changed other settings keys"
ts revert latest >"$F/out" 2>&1 || bad "revert latest failed: $(cat "$F/out")"
cmp -s "$LIVE" "$F/live.orig" || bad "profile not restored byte-for-byte"
cmp -s "$F/db" "$F/db.orig" || bad "toolbelt not restored"
[[ "$("$JQ" -S . "$SL")" == "$(cat "$F/sl.orig")" ]] || bad "statusLine object or other keys not restored exactly"
ok "existing-state round trip"

# 2b. Revert with settings.local.json deleted in between must still finish.
ts apply >/dev/null 2>&1; rm -f "$SL"
ts revert latest >"$F/out" 2>&1 || bad "revert with missing settings.local.json stopped halfway: $(cat "$F/out")"
"$JQ" -e '.statusLine.refreshInterval == 30' "$SL" >/dev/null 2>&1 || bad "statusLine not recreated when file was missing"
ok "revert with missing settings.local.json"

# 3. Reviewed-checkout guard on apply.
mkfixture
echo "// local edit" >> "$F/repo/scripts/terminal-setup.sh"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a dirty script"; fi
[[ ! -e "$LIVE" ]] || bad "dirty apply still wrote the profile"
git -C "$F/repo" checkout -q -- scripts/terminal-setup.sh
echo more > "$F/repo/other.txt"; git -C "$F/repo" add other.txt
git -C "$F/repo" -c user.name=t -c user.email=t@example.invalid commit -q -m ahead
if ts apply >"$F/out" 2>&1; then bad "apply accepted HEAD not contained in origin/main"; fi
ok "apply refuses unreviewed checkout"

# 4. Symlinked state directory is refused, and a failed backup leaves no stray directory.
mkfixture
mkdir -p "$F/elsewhere"; ln -s "$F/elsewhere" "$F/state/gnovoa"
if ts backup >"$F/out" 2>&1; then bad "backup followed a symlinked state dir"; fi
[[ -z "$(ls -A "$F/elsewhere")" ]] || bad "symlink target was written to"
rm -f "$F/state/gnovoa"
mkdir -p "$(dirname "$LIVE")"; ln -s "$F/elsewhere" "$LIVE"
if ts backup >"$F/out" 2>&1; then bad "backup accepted a symlink live profile"; fi
[[ -z "$(find "$BK" -mindepth 1 -maxdepth 1 -type d 2>/dev/null)" ]] || bad "failed backup left a stray directory"
ok "symlink and failure hygiene"

if [[ $FAILS -ne 0 ]]; then echo "test-terminal-setup: $FAILS failure(s)" >&2; exit 1; fi
echo "test-terminal-setup: all tests passed"
