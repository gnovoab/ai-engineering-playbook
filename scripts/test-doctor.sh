#!/usr/bin/env bash
# Fixture tests for scripts/doctor.sh sandbox.local-override and argument handling.
# Builds throwaway roots and HOME directories under mktemp; reads no real settings files.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/doctor-test.XXXXXX")" || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }

# mk <name> <local-json|-> <user-json|->  : create root and home; "-" = file absent
mk() {
  mkdir -p "$T/$1/root/scripts" "$T/$1/root/.claude" "$T/$1/home/.claude"
  cp "$HERE/doctor.sh" "$T/$1/root/scripts/doctor.sh"
  echo '{}' > "$T/$1/root/.claude/settings.json"
  [[ "$2" == "-" ]] || printf '%s' "$2" > "$T/$1/root/.claude/settings.local.json"
  [[ "$3" == "-" ]] || printf '%s' "$3" > "$T/$1/home/.claude/settings.json"
}
run() { HOME="$T/$1/home" SANDBOX_RUNTIME= bash "$T/$1/root/scripts/doctor.sh" --no-exec "${@:2}" 2>&1; }

check() { # check <name> <local> <user> <expected-exit> <grep-pattern> <forbidden-pattern>
  mk "$1" "$2" "$3"
  local out rc
  out="$(run "$1")"; rc=$?
  [[ $rc -eq $4 ]] && grep -q -E "$5" <<<"$out" && ! grep -q -E "$6" <<<"$out" && ok "$1" || { bad "$1 (rc=$rc)"; echo "$out" | grep override; }
}
SECRET='SECRETVALUE'
check enabled-false '{"sandbox":{"enabled":false},"env":{"K":"SECRETVALUE"}}' - 1 'FAIL.*sandbox.local-override.local.*enabled_false=yes' "$SECRET"
check unsandboxed-true '{"sandbox":{"allowUnsandboxedCommands":true}}' - 1 'FAIL.*local-override.local.*allowUnsandboxedCommands_true=yes' "$SECRET"
check user-false - '{"sandbox":{"enabled":false}}' 1 'FAIL.*local-override.user.*enabled_false=yes' "$SECRET"
check absent - - 0 'INFO.*local-override.local.*present=no' "$SECRET"
check malformed '{"permissions": SECRETVALUE' - 1 'FAIL.*local-override.local.*parsable=no' "$SECRET"
check benign '{"sandbox":{"enabled":true,"failIfUnavailable":false},"permissions":{"allow":["SECRETVALUE"]}}' - 0 'PASS.*local-override.local.*failIfUnavailable_false=yes' "$SECRET"

# --json parses; bad arguments exit 2
mk json - -
HOME="$T/json/home" bash "$T/json/root/scripts/doctor.sh" --no-exec --json | python3 -B -I -c 'import json,sys; json.load(sys.stdin)' && ok json-parses || bad json-parses
bash "$HERE/doctor.sh" --help extra >/dev/null 2>&1; [[ $? -eq 2 ]] && ok help-extra-exit2 || bad help-extra-exit2
bash "$HERE/doctor.sh" --bogus >/dev/null 2>&1; [[ $? -eq 2 ]] && ok unknown-exit2 || bad unknown-exit2
bash "$HERE/doctor.sh" --no-exec --run-repo-checks >/dev/null 2>&1; [[ $? -eq 2 ]] && ok conflict-exit2 || bad conflict-exit2
exit $fail
