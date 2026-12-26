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
  cp "$HERE/doctor.sh" "$HERE/validate-claude-machine-settings.py" "$T/$1/root/scripts/"
  echo '{}' > "$T/$1/root/.claude/settings.json"
  [[ "$2" == "-" ]] || printf '%s' "$2" > "$T/$1/root/.claude/settings.local.json"
  [[ "$3" == "-" ]] || printf '%s' "$3" > "$T/$1/home/.claude/settings.json"
}
write_valid_overlay() {
  python3 - "$(cd "$T/$1/root" && pwd)" "$T/$1/home/.claude/settings.json" "$HERE/../adapters/claude/machine-settings.json" <<'PY'
import json, sys
root, out, template = sys.argv[1:4]
doc = json.loads(json.dumps(json.load(open(template))).replace("__FRAMEWORK_ROOT__", root))
with open(out, "w", encoding="utf-8") as handle:
    json.dump(doc, handle)
PY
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
check absent - - 1 'FAIL.*overlay.installed.*missing' "$SECRET"
check malformed '{"permissions": SECRETVALUE' - 1 'FAIL.*local-override.local.*parsable=no' "$SECRET"
check benign '{"sandbox":{"enabled":true,"failIfUnavailable":false},"permissions":{"allow":["SECRETVALUE"]}}' - 1 'PASS.*local-override.local.*failIfUnavailable_false=yes' "$SECRET"
mk overlay-valid - -
write_valid_overlay overlay-valid
out="$(run overlay-valid)"; rc=$?
[[ $rc -eq 0 ]] && grep -q 'PASS.*overlay.installed' <<<"$out" && ! grep -q "$SECRET" <<<"$out" && ok overlay-valid || { bad "overlay-valid (rc=$rc)"; echo "$out" | grep overlay.installed; }
mk overlay-invalid - -
write_valid_overlay overlay-invalid
python3 - "$T/overlay-invalid/home/.claude/settings.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p)); d["permissions"]["deny"].remove("Read(~/.ssh/**)"); json.dump(d, open(p, "w"))
PY
out="$(run overlay-invalid)"; rc=$?
[[ $rc -eq 1 ]] && grep -q 'FAIL.*overlay.installed' <<<"$out" && ok overlay-invalid || { bad "overlay-invalid (rc=$rc)"; echo "$out" | grep overlay.installed; }

# --json parses; bad arguments exit 2
mk json - -
HOME="$T/json/home" bash "$T/json/root/scripts/doctor.sh" --no-exec --json | python3 -B -I -c 'import json,sys; json.load(sys.stdin)' && ok json-parses || bad json-parses
bash "$HERE/doctor.sh" --help extra >/dev/null 2>&1; [[ $? -eq 2 ]] && ok help-extra-exit2 || bad help-extra-exit2
bash "$HERE/doctor.sh" --bogus >/dev/null 2>&1; [[ $? -eq 2 ]] && ok unknown-exit2 || bad unknown-exit2
bash "$HERE/doctor.sh" --no-exec --run-repo-checks >/dev/null 2>&1; [[ $? -eq 2 ]] && ok conflict-exit2 || bad conflict-exit2
exit $fail
