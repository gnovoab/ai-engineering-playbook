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
  rm -rf -- "$F/home" "$F/state" "$F/repo" "$F/bin" "$F/db" "$F/db.fail"
  mkdir -p "$F/home" "$F/state" "$F/bin" "$F/repo/scripts" "$F/repo/adapters/claude/iterm2" "$F/repo/.claude"
  cp "$ROOT/scripts/terminal-setup.sh" "$F/repo/scripts/"
  cp "$ROOT/scripts/board.py" "$ROOT/scripts/board-tab.sh" "$F/repo/scripts/"
  cp "$ROOT/adapters/claude/iterm2/gnovoa-profiles.template.json" "$F/repo/adapters/claude/iterm2/"
  chmod +x "$F/repo/scripts/terminal-setup.sh" "$F/repo/scripts/board-tab.sh"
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
  write) [[ -f "${FIXTURE_DEFAULTS_DB:?}.fail" ]] && exit 1
         shift 3; [[ "$1" == "-array" ]] && shift; printf '%s\n' "$@" > "$db" ;;
  delete) rm -f "$db" ;;
  *) exit 1 ;;
esac
STUB
  chmod +x "$F/bin/defaults"
}
ts() {
  env -i PATH="/usr/bin:/bin" HOME="$F/home" XDG_STATE_HOME="$F/state" TMPDIR="$F" \
    GNOVOA_TERMINAL_SETUP_TEST=1 GNOVOA_DEFAULTS_BIN="$F/bin/defaults" GNOVOA_IT2_BIN="" FIXTURE_DEFAULTS_DB="$F/db" \
    "$F/repo/scripts/terminal-setup.sh" "$@"
}
board_profile_assert() {
  "$JQ" -e --arg b "$BDR" --arg r "$F/repo" '
    [.Profiles[] | select(.Name == "BOARD")
     | select((.Command | contains("\"" + $b + "/board-tab.sh\""))
         and ."Working Directory" == $b
         and ."Prevent Opening in a Tab" == true
         and ((.Command | contains($r)) | not))] | length == 1' "$1"
}
LIVE="$F/home/Library/Application Support/iTerm2/DynamicProfiles/0-gnovoa-workstations.json"
BK="$F/state/gnovoa/terminal-backup"
SL="$F/repo/.claude/settings.local.json"

bash -n "$ROOT/scripts/terminal-setup.sh" || bad "bash -n terminal-setup.sh"
bash -n "$ROOT/scripts/board-tab.sh" || bad "bash -n board-tab.sh"

# 1. Clean machine: no profile, no toolbelt, no settings.local.json. Backup, apply, revert.
mkfixture
ts backup >"$F/out" 2>&1 || bad "backup on clean machine failed: $(cat "$F/out")"
d="$(find "$BK" -mindepth 1 -maxdepth 1 -type d | head -n1)"
[[ -n "$d" && -f "$d/manifest.txt" && -f "$d/ORIGINAL" ]] || bad "clean backup lacks manifest or ORIGINAL"
grep -q $'^file\t.*\tABSENT\tdelete$' "$d/manifest.txt" || bad "absent profile not recorded as ABSENT"
grep -q $'^runtime\tboard.py\tABSENT\trestore-runtime$' "$d/manifest.txt" || bad "absent board.py not recorded in manifest"
grep -q $'^runtime\tboard-tab.sh\tABSENT\trestore-runtime$' "$d/manifest.txt" || bad "absent board-tab.sh not recorded in manifest"
[[ -z "$(find "$BK" -mindepth 1 -maxdepth 1 -type d ! -name '[0-9]*')" ]] || bad "stray directory after backup"
ok "clean-machine backup"

ts apply >"$F/out" 2>&1 || bad "apply on clean machine failed: $(cat "$F/out")"
BDR="$F/home/.local/share/gnovoa/board"
[[ -f "$LIVE" ]] || bad "apply did not write the live profile"
"$JQ" -e '.Profiles | length == 8' "$LIVE" >/dev/null || bad "rendered profile is not 8 profiles"
if grep -q '__REPO_ROOT__\|__BOARD_DIR__\|__HOME__' "$LIVE"; then bad "placeholders left in rendered profile"; fi
"$JQ" -e --arg r "$F/repo" '[.Profiles[] | select(.Name != "BOARD") | .Command | select(contains("cd \"" + $r + "\"") or contains("cd \"" + $r + "/"))] | length == 7' "$LIVE" >/dev/null || bad "REPO_ROOT not double-quoted in the 7 non-BOARD commands"
"$JQ" -e '[.Profiles[] | select(.Name == "BOARD" and ."Badge Text" == "BOARD" and .Guid == "7c1f0a10-board-0003")] | length == 1' "$LIVE" >/dev/null || bad "BOARD profile missing or invalid"
"$JQ" -e '[.Profiles[].Guid] | length == (unique | length)' "$LIVE" >/dev/null || bad "profile GUIDs are not unique"
board_profile_assert "$LIVE" >/dev/null || bad "BOARD must run the durable installed runtime in its own window, not the repo checkout"
"$JQ" --arg r "$F/repo" '(.Profiles[] | select(.Name == "BOARD") | .Command) = ("/bin/zsh -lic \u0027cd \"" + $r + "\" && ./scripts/board-tab.sh; exec zsh -l\u0027")' "$LIVE" > "$F/live.bad"
if board_profile_assert "$F/live.bad" >/dev/null 2>&1; then bad "BOARD assertion accepted the old repo-root command"; fi
"$JQ" --arg r "$F/repo" '(.Profiles[] | select(.Name == "BOARD") | ."Working Directory") = $r' "$LIVE" > "$F/live.bad"
if board_profile_assert "$F/live.bad" >/dev/null 2>&1; then bad "BOARD assertion accepted the repo-root working directory"; fi
"$JQ" '(.Profiles[] | select(.Name == "BOARD") | ."Prevent Opening in a Tab") = false' "$LIVE" > "$F/live.bad"
if board_profile_assert "$F/live.bad" >/dev/null 2>&1; then bad "BOARD assertion accepted opening in a tab"; fi
for f in board.py board-tab.sh; do
  cmp -s "$F/repo/scripts/$f" "$BDR/$f" || bad "durable BOARD runtime $f not installed byte-identical"
done
[[ -x "$BDR/board-tab.sh" ]] || bad "durable BOARD wrapper is not executable"
[[ -z "$(find "$BDR" -maxdepth 1 -name '.*' -print)" ]] || bad "temporary runtime file leaked"
[[ "$(tr -d '[:space:]"' < "$F/db")" == "SessionStatus" ]] || bad "toolbelt not set"
ok "clean-machine apply and renderer"

# CR-5: dry-run detects a non-executable installed wrapper; apply restores the executable bit.
ts apply --dry-run >"$F/out" 2>&1 || bad "dry-run after apply failed"
grep -q 'board runtime .*: unchanged' "$F/out" || bad "dry-run did not report unchanged runtime: $(cat "$F/out")"
chmod -x "$BDR/board-tab.sh"
ts apply --dry-run >"$F/out" 2>&1 || bad "dry-run with non-executable wrapper failed"
grep -q 'board runtime .*: would install' "$F/out" || bad "dry-run missed a non-executable wrapper: $(cat "$F/out")"
ts apply >"$F/out" 2>&1 || bad "apply did not repair non-executable wrapper: $(cat "$F/out")"
[[ -x "$BDR/board-tab.sh" ]] || bad "apply left the wrapper non-executable"
ok "dry-run detects non-executable wrapper"

ts revert ORIGINAL >"$F/out" 2>&1 || bad "revert to ORIGINAL failed: $(cat "$F/out")"
[[ ! -e "$LIVE" ]] || bad "revert did not delete the absent-state profile"
[[ ! -f "$F/db" ]] || bad "revert did not restore absent toolbelt"
[[ ! -e "$BDR/board.py" && ! -e "$BDR/board-tab.sh" ]] || bad "revert did not remove installed runtime files"
[[ ! -d "$BDR" ]] || bad "revert left an empty runtime directory"
ok "clean-machine revert round trip"

# 2. Existing state: profile content, toolbelt, statusLine object plus other keys, old runtime files.
mkfixture
mkdir -p "$(dirname "$LIVE")"
printf '{"Profiles":[{"Name":"old","Guid":"x"}]}\n' > "$LIVE"
printf '%s\n' Profiles Jobs > "$F/db"
cp "$LIVE" "$F/live.orig"; cp "$F/db" "$F/db.orig"
printf '{"model":"opus","statusLine":{"type":"command","command":"echo \\"hi\\" # q","refreshInterval":30,"padding":2}}\n' > "$SL"
"$JQ" -S . "$SL" > "$F/sl.orig"
BDR="$F/home/.local/share/gnovoa/board"
mkdir -p "$BDR"
printf 'old board.py\n' > "$BDR/board.py"; printf 'old board-tab.sh\n' > "$BDR/board-tab.sh"; chmod 755 "$BDR/board-tab.sh"
cp "$BDR/board.py" "$F/rt-py.orig"; cp "$BDR/board-tab.sh" "$F/rt-tab.orig"
ts apply >"$F/out" 2>&1 || bad "apply with existing state failed: $(cat "$F/out")"
bdir="$(sed -n 's/^backup: //p' "$F/out" | head -n1)"
[[ -n "$bdir" && -f "$bdir/runtime/board.py" && -f "$bdir/runtime/board-tab.sh" ]] || bad "backup did not save existing runtime files"
[[ "$(shasum -a 256 "$bdir/runtime/board.py" | awk '{print $1}')" == "$(shasum -a 256 "$F/rt-py.orig" | awk '{print $1}')" ]] || bad "backup board.py copy hash mismatch"
[[ "$(shasum -a 256 "$bdir/runtime/board-tab.sh" | awk '{print $1}')" == "$(shasum -a 256 "$F/rt-tab.orig" | awk '{print $1}')" ]] || bad "backup board-tab.sh copy hash mismatch"
grep -q $'^runtime\tboard.py\t'"$(shasum -a 256 "$F/rt-py.orig" | awk '{print $1}')"$'\trestore-runtime$' "$bdir/manifest.txt" || bad "manifest board.py hash not recorded"
grep -q $'^runtime\tboard-tab.sh\t'"$(shasum -a 256 "$F/rt-tab.orig" | awk '{print $1}')"$'\trestore-runtime$' "$bdir/manifest.txt" || bad "manifest board-tab.sh hash not recorded"
"$JQ" -e 'has("statusLine") | not' "$SL" >/dev/null || bad "apply did not remove statusLine"
"$JQ" -e '.model == "opus"' "$SL" >/dev/null || bad "apply changed other settings keys"
ts revert latest >"$F/out" 2>&1 || bad "revert latest failed: $(cat "$F/out")"
cmp -s "$LIVE" "$F/live.orig" || bad "profile not restored byte-for-byte"
cmp -s "$F/db" "$F/db.orig" || bad "toolbelt not restored"
[[ "$("$JQ" -S . "$SL")" == "$(cat "$F/sl.orig")" ]] || bad "statusLine object or other keys not restored exactly"
cmp -s "$BDR/board.py" "$F/rt-py.orig" || bad "board.py not restored byte-for-byte"
cmp -s "$BDR/board-tab.sh" "$F/rt-tab.orig" || bad "board-tab.sh not restored byte-for-byte"
ok "existing-state round trip"

# 2b. Revert with settings.local.json deleted in between must still finish.
ts apply >/dev/null 2>&1; rm -f "$SL"
ts revert latest >"$F/out" 2>&1 || bad "revert with missing settings.local.json stopped halfway: $(cat "$F/out")"
"$JQ" -e '.statusLine.refreshInterval == 30' "$SL" >/dev/null 2>&1 || bad "statusLine not recreated when file was missing"
ok "revert with missing settings.local.json"

# 2c. After a merged board.py update, apply must back up the installed runtime so revert latest
# restores that previous runtime rather than the earlier pre-install ABSENT backup.
mkfixture
ts apply >/dev/null 2>&1 || bad "initial apply for runtime update test failed"
BDR="$F/home/.local/share/gnovoa/board"
cp "$BDR/board.py" "$F/runtime-v1.py"; cp "$BDR/board-tab.sh" "$F/runtime-tab-v1.sh"
printf '\n# merged board change\n' >> "$F/repo/scripts/board.py"
git -C "$F/repo" add scripts/board.py
git -C "$F/repo" -c user.name=t -c user.email=t@example.invalid commit -q -m "update board"
git -C "$F/repo" update-ref refs/remotes/origin/main HEAD
ts apply >"$F/out" 2>&1 || bad "second apply after board.py update failed: $(cat "$F/out")"
grep -q '^backup: ' "$F/out" || bad "runtime update apply skipped backup"
cmp -s "$F/repo/scripts/board.py" "$BDR/board.py" || bad "runtime update did not install new board.py"
ts revert latest >"$F/out" 2>&1 || bad "revert latest after runtime update failed: $(cat "$F/out")"
cmp -s "$BDR/board.py" "$F/runtime-v1.py" || bad "revert latest did not restore previous board.py"
cmp -s "$BDR/board-tab.sh" "$F/runtime-tab-v1.sh" || bad "revert latest did not restore previous board-tab.sh"
ts apply >"$F/out" 2>&1 || bad "apply after restoring v1 failed: $(cat "$F/out")"
ts revert ORIGINAL >"$F/out" 2>&1 || bad "revert ORIGINAL after update failed: $(cat "$F/out")"
[[ ! -e "$BDR/board.py" && ! -e "$BDR/board-tab.sh" && ! -e "$LIVE" ]] \
  || bad "revert ORIGINAL did not remove the initial-install runtime and profile"
ok "runtime update backs up and reverts latest"

# 2d. A failed apply after runtime install is recoverable: revert latest restores the previous
# runtime, profile and toolbelt from the backup taken before apply.
mkfixture
mkdir -p "$(dirname "$LIVE")"
printf '{"Profiles":[{"Name":"previous","Guid":"prev"}]}\n' > "$LIVE"
printf '%s\n' Profiles Jobs > "$F/db"
BDR="$F/home/.local/share/gnovoa/board"
mkdir -p "$BDR"
printf 'previous board.py\n' > "$BDR/board.py"
printf 'previous board-tab.sh\n' > "$BDR/board-tab.sh"; chmod 755 "$BDR/board-tab.sh"
cp "$LIVE" "$F/live.prev"; cp "$F/db" "$F/db.prev"
cp "$BDR/board.py" "$F/rt-py.prev"; cp "$BDR/board-tab.sh" "$F/rt-tab.prev"
: > "$F/db.fail"
if ts apply >"$F/out" 2>&1; then bad "apply succeeded despite failing defaults write"; fi
rm -f "$F/db.fail"
ts revert latest >"$F/out" 2>&1 || bad "revert latest after failed apply failed: $(cat "$F/out")"
cmp -s "$LIVE" "$F/live.prev" || bad "failed-apply revert did not restore previous profile"
cmp -s "$F/db" "$F/db.prev" || bad "failed-apply revert did not restore previous toolbelt"
cmp -s "$BDR/board.py" "$F/rt-py.prev" || bad "failed-apply revert did not restore previous board.py"
cmp -s "$BDR/board-tab.sh" "$F/rt-tab.prev" || bad "failed-apply revert did not restore previous board-tab.sh"
ok "failed apply reverts previous runtime and profile"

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

# 5. Backup written by merged #136: statusline-previous.txt holds the command string only (jq -r,
# one trailing newline), the manifest lists the profile as copy-back, and the same ORIGINAL marker
# is used. Hand-written here exactly as #136 wrote it; revert must rebuild {"type":"command",...}.
sha() { shasum -a 256 "$1" | awk '{print $1}'; }
write_legacy_backup() { # <ts> <command-string> [ORIGINAL]
  local d="$BK/$1" ps ts_ ss
  mkdir -p "$d/DynamicProfiles"
  printf '{"Profiles":[{"Name":"legacy","Guid":"y"}]}\n' > "$d/DynamicProfiles/0-gnovoa-workstations.json"
  printf '(\n    "Profiles",\n    "Jobs"\n)\n' > "$d/ToolbeltTools.txt"
  printf '%s\n' "$2" > "$d/statusline-previous.txt"
  ps="$(sha "$d/DynamicProfiles/0-gnovoa-workstations.json")"
  ts_="$(sha "$d/ToolbeltTools.txt")"
  ss="$(sha "$d/statusline-previous.txt")"
  {
    printf 'MANIFEST v1 %s%s\n' "$1" "$([[ "${3:-}" == ORIGINAL ]] && printf ' [ORIGINAL]')"
    printf 'file\tDynamicProfiles/0-gnovoa-workstations.json\t%s\tcopy-back\n' "$ps"
    printf 'defaults\tToolbeltTools\t%s\trestore-toolbelt\n' "$ts_"
    printf 'statusline\tstatusLine\t%s\trestore-statusline\n' "$ss"
    printf 'END 3\n'
  } > "$d/manifest.txt"
  [[ "${3:-}" == ORIGINAL ]] && : > "$d/ORIGINAL"
  return 0
}
LEGACY_CMD='bash "$HOME/sl.sh" --x # q'
check_legacy_restored() {
  "$JQ" -e --arg c "$LEGACY_CMD" '.statusLine == {type:"command", command:$c} and (.statusLine | has("refreshInterval") | not) and .model == "opus"' "$SL" >/dev/null \
    || bad "legacy statusLine not rebuilt exactly (or refreshInterval present, or other key lost): $1"
  grep -q 'legacy' "$LIVE" || bad "legacy profile not restored: $1"
  [[ "$(tr -d '[:space:]"' < "$F/db")" == "(ProfilesJobs)" || "$(tr -d '[:space:]"' < "$F/db")" == "ProfilesJobs" ]] || bad "legacy toolbelt not restored: $1"
  [[ -z "$(find "$(dirname "$SL")" -maxdepth 1 -name '.settings.local.*')" ]] || bad "temp file leaked: $1"
}

mkfixture
mkdir -p "$(dirname "$LIVE")"
printf '{"Profiles":[{"Name":"current"}]}\n' > "$LIVE"
printf '{"model":"opus"}\n' > "$SL"
write_legacy_backup 20200101T000000Z "$LEGACY_CMD" ORIGINAL
ts revert latest >"$F/out" 2>&1 || bad "revert of a #136-format backup failed: $(cat "$F/out")"
check_legacy_restored "latest"
ok "#136-format backup reverts via latest"
printf '{"Profiles":[{"Name":"current"}]}\n' > "$LIVE"; printf '{"model":"opus"}\n' > "$SL"; rm -f "$F/db"
ts revert ORIGINAL >"$F/out" 2>&1 || bad "ORIGINAL revert of a #136-format backup failed: $(cat "$F/out")"
check_legacy_restored "ORIGINAL"
ok "#136-format backup reverts via ORIGINAL"

# 6. Pre-validation: a tampered input makes revert change nothing (no files, no new backup).
mkfixture
mkdir -p "$(dirname "$LIVE")"
printf '{"Profiles":[{"Name":"current"}]}\n' > "$LIVE"; printf '{"model":"opus"}\n' > "$SL"; printf '%s\n' keep > "$F/db"
cp "$LIVE" "$F/live.cur"; cp "$SL" "$F/sl.cur"
write_legacy_backup 20200101T000000Z "$LEGACY_CMD" ORIGINAL
echo tamper >> "$BK/20200101T000000Z/statusline-previous.txt"
if ts revert latest >"$F/out" 2>&1; then bad "revert accepted a tampered statusLine file"; fi
cmp -s "$LIVE" "$F/live.cur" || bad "tampered revert changed the profile"
cmp -s "$SL" "$F/sl.cur" || bad "tampered revert changed settings.local.json"
[[ "$(cat "$F/db")" == "keep" ]] || bad "tampered revert changed the toolbelt"
[[ "$(find "$BK" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')" == "1" ]] || bad "tampered revert created a backup"
write_legacy_backup 20200101T000000Z "$LEGACY_CMD" ORIGINAL
echo tamper >> "$BK/20200101T000000Z/ToolbeltTools.txt"
if ts revert latest >"$F/out" 2>&1; then bad "revert accepted a tampered toolbelt file"; fi
cmp -s "$LIVE" "$F/live.cur" || bad "tampered toolbelt revert changed the profile"
write_legacy_backup 20200101T000000Z "" ORIGINAL
if ts revert latest >"$F/out" 2>&1; then bad "revert accepted an empty legacy command"; fi
cmp -s "$SL" "$F/sl.cur" || bad "empty-command revert changed settings.local.json"
ok "revert pre-validates all inputs and changes nothing on failure"

# 7. Test seams are honoured only in test mode with HOME under TMPDIR and seams outside the repo.
mkfixture
seam() { env -i PATH="/usr/bin:/bin" HOME="$F/home" XDG_STATE_HOME="$F/state" TMPDIR="$F" "$@" "$F/repo/scripts/terminal-setup.sh" backup; }
if seam GNOVOA_DEFAULTS_BIN="$F/bin/defaults" >"$F/out" 2>&1; then bad "seam honoured without test marker"; fi
grep -q 'test seam set outside test mode' "$F/out" || bad "no seam message without marker"
if seam GNOVOA_IT2_BIN="" >"$F/out" 2>&1; then bad "empty it2 seam honoured without test marker"; fi
grep -q 'test seam set outside test mode' "$F/out" || bad "no message for empty it2 seam"
if seam GNOVOA_TERMINAL_SETUP_TEST=1 GNOVOA_DEFAULTS_BIN="$F/bin/defaults" TMPDIR="$F/home/x" >"$F/out" 2>&1; then bad "seam honoured with HOME outside TMPDIR"; fi
grep -q 'test seam set outside test mode' "$F/out" || bad "no message: seam honoured with HOME outside TMPDIR"
cp "$F/bin/defaults" "$F/repo/defaults"
if seam GNOVOA_TERMINAL_SETUP_TEST=1 GNOVOA_DEFAULTS_BIN="$F/repo/defaults" >"$F/out" 2>&1; then bad "seam inside REPO_ROOT honoured"; fi
grep -q 'test seam set outside test mode' "$F/out" || bad "no message: seam inside REPO_ROOT honoured"
if seam GNOVOA_TERMINAL_SETUP_TEST=1 GNOVOA_DEFAULTS_BIN="bin/defaults" >"$F/out" 2>&1; then bad "relative seam honoured"; fi
grep -q 'test seam set outside test mode' "$F/out" || bad "no message: relative seam honoured"
if seam GNOVOA_TERMINAL_SETUP_TEST=1 GNOVOA_DEFAULTS_BIN="$F/bin/../repo/defaults" >"$F/out" 2>&1; then bad "dot-dot seam into REPO_ROOT honoured"; fi
grep -q 'test seam set outside test mode' "$F/out" || bad "no message: dot-dot seam into REPO_ROOT honoured"
[[ -z "$(find "$BK" -mindepth 1 -maxdepth 1 -type d 2>/dev/null)" ]] || bad "rejected seam still ran a backup"
ok "test seams refused outside test mode"

# 8. Reviewed-checkout guard: blob hashes, GIT_* environment, symlinked inputs.
mkfixture
ts_git() {
  env GIT_DIR="$F/repo/.git" GIT_WORK_TREE="$F/repo" PATH="/usr/bin:/bin" HOME="$F/home" XDG_STATE_HOME="$F/state" TMPDIR="$F" \
    GNOVOA_TERMINAL_SETUP_TEST=1 GNOVOA_DEFAULTS_BIN="$F/bin/defaults" GNOVOA_IT2_BIN="" FIXTURE_DEFAULTS_DB="$F/db" \
    "$F/repo/scripts/terminal-setup.sh" apply
}
if ts_git >"$F/out" 2>&1; then bad "apply accepted GIT_DIR/GIT_WORK_TREE"; fi
grep -q 'GIT_DIR, GIT_WORK_TREE or GIT_COMMON_DIR is set' "$F/out" || bad "no GIT_* message: $(cat "$F/out")"
[[ ! -e "$LIVE" ]] || bad "GIT_DIR apply still wrote the profile"
mkfixture
printf '\n' >> "$F/repo/adapters/claude/iterm2/gnovoa-profiles.template.json"
git -C "$F/repo" add -A; git -C "$F/repo" -c user.name=t -c user.email=t@example.invalid commit -q -m edit
git -C "$F/repo" update-ref refs/remotes/origin/main HEAD
git -C "$F/repo" reset -q --hard HEAD
printf '\n' >> "$F/repo/adapters/claude/iterm2/gnovoa-profiles.template.json"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a template differing from the HEAD blob"; fi
grep -q 'differs from the committed blob' "$F/out" || bad "no blob-hash message: $(cat "$F/out")"
mkfixture
printf '\n' >> "$F/repo/scripts/board.py"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a board.py differing from the HEAD blob"; fi
grep -q 'differs from the committed blob' "$F/out" || bad "no board.py blob-hash message: $(cat "$F/out")"
[[ ! -e "$LIVE" ]] || bad "board.py blob mismatch still wrote the profile"
mkfixture
printf '\n' >> "$F/repo/scripts/board-tab.sh"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a board-tab.sh differing from the HEAD blob"; fi
grep -q 'differs from the committed blob' "$F/out" || bad "no board-tab.sh blob-hash message: $(cat "$F/out")"
[[ ! -e "$LIVE" ]] || bad "board-tab.sh blob mismatch still wrote the profile"
ok "reviewed-checkout guard uses blob hashes and refuses GIT_* overrides"

# 8b. A symlinked durable runtime path is refused and writes nothing outside HOME.
mkfixture
mkdir -p "$F/home/.local/share" "$F/elsewhere2"
ln -s "$F/elsewhere2" "$F/home/.local/share/gnovoa"
if ts apply >"$F/out" 2>&1; then bad "apply followed a symlinked board runtime directory"; fi
[[ ! -e "$LIVE" ]] || bad "symlinked board runtime still wrote the profile"
[[ -z "$(ls -A "$F/elsewhere2")" ]] || bad "symlinked board runtime wrote outside its path"
rm -f "$F/home/.local/share/gnovoa"
ok "symlinked board runtime path refused"

# 8c. Runtime path preflight refuses a non-file destination before replacing the first file.
mkfixture
BDR="$F/home/.local/share/gnovoa/board"
ts apply >/dev/null 2>&1 || bad "initial apply for atomic preflight test failed"
printf 'old board.py\n' > "$BDR/board.py"
rm -f "$BDR/board-tab.sh"; mkdir "$BDR/board-tab.sh"
cp "$LIVE" "$F/live.keep"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a directory as the second runtime file"; fi
grep -q 'board runtime file is not a regular file' "$F/out" || bad "no preflight refusal message: $(cat "$F/out")"
[[ "$(cat "$BDR/board.py")" == "old board.py" ]] || bad "failed runtime install partially replaced board.py"
cmp -s "$LIVE" "$F/live.keep" || bad "failed runtime install changed the live profile"
ok "runtime path preflight leaves no partial install"

# 8d. A symlinked ~/.local is refused clearly and nothing is written outside HOME.
mkfixture
mkdir -p "$F/elsewhere3"
ln -s "$F/elsewhere3" "$F/home/.local"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a symlinked ~/.local"; fi
grep -q 'refusing board runtime path' "$F/out" || bad "no symlinked ~/.local message: $(cat "$F/out")"
[[ -z "$(ls -A "$F/elsewhere3")" ]] || bad "symlinked ~/.local wrote outside its path"
[[ ! -e "$LIVE" ]] || bad "symlinked ~/.local still wrote the profile"
ok "symlinked ~/.local runtime path refused"

# 8e. A symlinked ~/.local/share parent is refused clearly and nothing is written outside HOME.
mkfixture
mkdir -p "$F/home/.local" "$F/elsewhere4"
ln -s "$F/elsewhere4" "$F/home/.local/share"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a symlinked ~/.local/share"; fi
grep -q 'refusing board runtime path' "$F/out" || bad "no symlinked ~/.local/share message: $(cat "$F/out")"
[[ -z "$(ls -A "$F/elsewhere4")" ]] || bad "symlinked ~/.local/share wrote outside its path"
[[ ! -e "$LIVE" ]] || bad "symlinked ~/.local/share still wrote the profile"
ok "symlinked ~/.local/share runtime path refused"

# 8f. Symlinked runtime target files (board.py, then board-tab.sh) are refused; the link target
# stays unchanged and nothing is written to the live profile.
mkfixture
BDR="$F/home/.local/share/gnovoa/board"
mkdir -p "$BDR" "$F/elsewhere5"
printf 'target board.py\n' > "$F/elsewhere5/board.py"
ln -s "$F/elsewhere5/board.py" "$BDR/board.py"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a symlinked board.py target file"; fi
grep -q 'board runtime file is not a regular file' "$F/out" || bad "no symlinked board.py message: $(cat "$F/out")"
[[ "$(cat "$F/elsewhere5/board.py")" == "target board.py" ]] || bad "symlinked board.py target was modified"
[[ ! -e "$LIVE" ]] || bad "symlinked board.py still wrote the profile"
rm -f "$BDR/board.py"
printf 'target board-tab.sh\n' > "$F/elsewhere5/board-tab.sh"
ln -s "$F/elsewhere5/board-tab.sh" "$BDR/board-tab.sh"
if ts apply >"$F/out" 2>&1; then bad "apply accepted a symlinked board-tab.sh target file"; fi
grep -q 'board runtime file is not a regular file' "$F/out" || bad "no symlinked board-tab.sh message: $(cat "$F/out")"
[[ "$(cat "$F/elsewhere5/board-tab.sh")" == "target board-tab.sh" ]] || bad "symlinked board-tab.sh target was modified"
[[ ! -e "$LIVE" ]] || bad "symlinked board-tab.sh still wrote the profile"
ok "symlinked runtime target files refused"

# 9. Apply warns (names only) when another DynamicProfiles file reuses a template GUID.
mkfixture
mkdir -p "$(dirname "$LIVE")"
printf '{"Profiles":[{"Name":"secret-name-xyz","Guid":"7c1f0a10-claude-tooling-0001"}]}\n' > "$(dirname "$LIVE")/9-other.json"
ts apply >"$F/out" 2>&1 || bad "apply with a GUID conflict failed: $(cat "$F/out")"
grep -q "warning: DynamicProfiles file '9-other.json'" "$F/out" || bad "no GUID conflict warning"
if grep -q 'secret-name-xyz\|7c1f0a10' "$F/out"; then bad "warning printed file content"; fi
ok "GUID conflict warning"

# 10. ABSENT revert deletes the file and checks the result.
mkfixture
ts backup >/dev/null 2>&1; ts apply >/dev/null 2>&1
ts revert ORIGINAL >"$F/out" 2>&1 || bad "ABSENT revert failed: $(cat "$F/out")"
[[ ! -e "$LIVE" ]] || bad "ABSENT revert left the profile"
ok "ABSENT revert verified"

if [[ $FAILS -ne 0 ]]; then echo "test-terminal-setup: $FAILS failure(s)" >&2; exit 1; fi
echo "test-terminal-setup: all tests passed"
