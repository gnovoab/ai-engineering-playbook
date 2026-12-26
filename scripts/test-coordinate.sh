#!/usr/bin/env bash
# Offline behavioural tests for scripts/coordinate.sh installed machine-wide overlay refusal.
# Uses only a temporary repo copy, temporary HOME and stub gh/claude binaries.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/coordinate-test.XXXXXX")" || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1" >&2; fail=1; }

R="$(cd "$T" && pwd)/repo"
mkdir -p "$R/scripts" "$R/agents/meta" "$R/.claude" "$T/bin" "$T/home/.claude"
: > "$R/AGENTS.md"
: > "$R/agents/meta/project-coordinator.md"
cp "$HERE/coordinate.sh" "$HERE/validate-claude-machine-settings.py" "$R/scripts/"
cp "$HERE/../.claude/settings.json" "$R/.claude/settings.json"
cat > "$R/scripts/sync-main.sh" <<'EOF'
#!/usr/bin/env bash
printf 'synced' > "${SYNC_MARKER:?}"
EOF
cat > "$R/scripts/claude-settings.sh" <<'EOF'
#!/usr/bin/env bash
printf '{}\n'
EOF
cat > "$R/scripts/validate-project.sh" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "auth" && "${2:-}" == "status" ]]; then exit 0; fi
if [[ "${1:-}" == "pr" && "${2:-}" == "list" ]]; then exit 0; fi
exit 1
EOF
cat > "$T/bin/claude" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" > "${CLAUDE_MARKER:?}"
exit 0
EOF
chmod +x "$R/scripts/"*.sh "$T/bin/gh" "$T/bin/claude"

render_overlay() {
  python3 - "$R" "$HERE/../adapters/claude/machine-settings.json" "$T/home/.claude/settings.json" <<'PY'
import json, sys
root, template, out = sys.argv[1:4]
doc = json.loads(json.dumps(json.load(open(template))).replace("__FRAMEWORK_ROOT__", root))
with open(out, "w", encoding="utf-8") as handle:
    json.dump(doc, handle)
PY
}
run_coord() {
  rm -f "$T/claude-called"
  env HOME="$T/home" PATH="$T/bin:$PATH" SYNC_MARKER="$T/synced" CLAUDE_MARKER="$T/claude-called" \
    "$R/scripts/coordinate.sh" workspace --cli claude >"$T/out" 2>"$T/err"
}
check_refusal() {
  local label="$1" pattern="$2" before="$fail"
  if run_coord; then bad "$label: coordinate.sh did not refuse"; fi
  [[ -f "$T/synced" ]] || bad "$label: sync-main.sh was not run"
  [[ ! -f "$T/claude-called" ]] || bad "$label: claude launched despite refusal"
  grep -q "$pattern" "$T/err" || bad "$label: missing refusal message ($(cat "$T/err"))"
  [[ "$fail" -eq "$before" ]] && ok "$label"
}

rm -f "$T/home/.claude/settings.json" "$T/synced"
check_refusal missing 'installed Claude machine-wide overlay is missing'

render_overlay
python3 - "$T/home/.claude/settings.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
d["permissions"]["deny"].remove("Read(~/.ssh/**)")
json.dump(d, open(p, "w"))
PY
rm -f "$T/synced"
check_refusal invalid 'installed Claude machine-wide overlay failed validation'

render_overlay
rm -f "$T/synced" "$T/claude-called"
if run_coord; then
  [[ -f "$T/synced" ]] || bad "valid: sync-main.sh was not run"
  [[ -f "$T/claude-called" ]] || bad "valid: claude was not launched"
  grep -q -- '--agent project-coordinator' "$T/claude-called" || bad "valid: coordinator agent not selected"
  ok valid
else
  bad "valid: coordinate.sh failed ($(cat "$T/err"))"
fi
exit $fail
