#!/usr/bin/env bash
# Read-only environment diagnostic for agents (the owner never has to run it).
#
# Reports, per check, an id, a status (PASS, FAIL, INFO, UNAVAILABLE) and an evidence label
# (Verified = observed by this run; Unavailable = could not be observed here, with the reason).
# Covers: sandbox facts readable from .claude/settings.json, required tool versions, Bash guard
# tests, framework validators, git state, and Docker reachability by socket-path existence.
#
# Usage:
#   scripts/doctor.sh              Human/agent text report (one line per check)
#   scripts/doctor.sh --json       Same checks as one JSON object on stdout
#   scripts/doctor.sh --help       Show this help
#
# Exit codes: 0 = no check FAILED (UNAVAILABLE and INFO do not fail), 1 = at least one FAIL,
#             2 = usage error.
#
# Guarantees: no network calls; no secrets read or printed (versions, names and path existence
# only; credential stores are never opened); no writes outside $TMPDIR (validators write only
# their own mktemp directories there); nothing on the machine configuration is changed.

set -u
export PYTHONDONTWRITEBYTECODE=1 LC_ALL=C

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
FORMAT=text
case "${1:-}" in
  "") ;;
  --json) FORMAT=json ;;
  --help|-h) sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) echo "doctor.sh: unknown argument (use --json or --help)" >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || { echo "doctor.sh: too many arguments" >&2; exit 2; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/doctor.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
RESULTS="$WORK/results.tsv"
: > "$RESULTS"
FAILS=0

# record <id> <status> <label> <detail>; detail is one line, tabs/newlines flattened.
record() {
  local detail="${4//$'\t'/ }"
  detail="${detail//$'\n'/ }"
  printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$detail" >> "$RESULTS"
  [[ "$2" == FAIL ]] && FAILS=$((FAILS + 1))
  return 0
}

have() { command -v "$1" >/dev/null 2>&1; }

IN_SANDBOX=no
[[ -n "${SANDBOX_RUNTIME:-}" ]] && IN_SANDBOX=yes
record "env.sandbox-runtime" INFO Verified "running inside a sandbox runtime: $IN_SANDBOX (SANDBOX_RUNTIME env var)"

# ---- Sandbox facts from .claude/settings.json (file read only, no execution) ----------------
SETTINGS="$ROOT_DIR/.claude/settings.json"
if [[ -r "$SETTINGS" ]] && have python3; then
  facts="$(python3 -B -I - "$SETTINGS" <<'PY' 2>/dev/null
import json, sys
s = json.load(open(sys.argv[1])); sb = s.get("sandbox", {}); fs = sb.get("filesystem", {}); net = sb.get("network", {})
def j(v): return ",".join(v) if v else "(none)"
print("enabled=%s failIfUnavailable=%s allowUnsandboxedCommands=%s weakerNetworkIsolation=%s" % (
    sb.get("enabled"), sb.get("failIfUnavailable"), sb.get("allowUnsandboxedCommands"), sb.get("enableWeakerNetworkIsolation")))
print("allowedDomains=" + j(net.get("allowedDomains", [])))
print("fs.allowWrite=" + j(fs.get("allowWrite", [])) + " fs.denyWrite.count=%d fs.denyRead.count=%d" % (len(fs.get("denyWrite", [])), len(fs.get("denyRead", []))))
PY
)"
  if [[ -n "$facts" ]]; then
    n=0
    while IFS= read -r line; do
      n=$((n + 1))
      record "sandbox.settings.$n" INFO Verified "$line"
    done <<< "$facts"
  else
    record "sandbox.settings" FAIL Verified ".claude/settings.json is not readable as JSON"
  fi
else
  record "sandbox.settings" UNAVAILABLE Unavailable ".claude/settings.json or python3 missing"
fi
record "sandbox.live-state" UNAVAILABLE Unavailable "effective runtime sandbox state is not observable from files; only the configured block above is reported"

# ---- Required tools: version only -----------------------------------------------------------
tool() { # tool <name> <command> <version-args...>
  local label="$1" cmd="$2"; shift 2
  if have "$cmd"; then
    local v
    v="$("$cmd" "$@" 2>&1 | head -n 1)"
    record "tool.$label" PASS Verified "${v:-present (no version output)}"
  else
    record "tool.$label" FAIL Verified "not found on PATH"
  fi
}
tool git git --version
tool gh gh --version
tool node node --version
tool npx npx --version
tool python3 python3 --version
if have java; then
  record "tool.java" PASS Verified "$(java -version 2>&1 | grep -v '^Picked up' | head -n 1)"
else
  record "tool.java" FAIL Verified "not found on PATH"
fi
if have docker; then
  record "tool.docker-cli" PASS Verified "$(docker --version 2>/dev/null | head -n 1) (CLI only; no daemon contact)"
else
  record "tool.docker-cli" FAIL Verified "not found on PATH"
fi
if have shellcheck; then
  record "tool.shellcheck" INFO Verified "$(shellcheck --version 2>&1 | sed -n 's/^version: /shellcheck /p' | head -n 1)"
else
  record "tool.shellcheck" UNAVAILABLE Unavailable "not installed"
fi

# ---- Guard tests and validators -------------------------------------------------------------
run_check() { # run_check <id> <description> <command...>
  local id="$1" desc="$2"; shift 2
  local out rc
  out="$(cd "$ROOT_DIR" && "$@" 2>&1)"; rc=$?
  if [[ $rc -eq 0 ]]; then
    record "$id" PASS Verified "$desc: exit 0"
  elif [[ "$IN_SANDBOX" == yes && "$out" == *"Operation not permitted"* ]]; then
    record "$id" UNAVAILABLE Unavailable "$desc: blocked by the sandbox (Operation not permitted, likely a write outside \$TMPDIR); run it outside the sandbox to verify"
  else
    record "$id" FAIL Verified "$desc: exit $rc; last line: $(printf '%s' "$out" | tail -n 1 | cut -c1-160)"
  fi
}
if have python3; then
  if [[ -f "$ROOT_DIR/scripts/test-bash-guard.py" && -f "$ROOT_DIR/.claude/hooks/bash-guard.py" ]]; then
    run_check guard.tests "scripts/test-bash-guard.py" python3 -B -I scripts/test-bash-guard.py .claude/hooks/bash-guard.py scripts/fixtures/claude-guard/bash-cases.txt
  else
    record guard.tests UNAVAILABLE Unavailable "guard or its test script is absent in this checkout"
  fi
  if [[ -f "$ROOT_DIR/scripts/validate-claude-settings.py" && -f "$SETTINGS" ]]; then
    # Same-file form is the validator's own in-process mutation self-test entry (generates the root form itself).
    run_check validator.claude-settings "scripts/validate-claude-settings.py" python3 -B -I scripts/validate-claude-settings.py .claude/settings.json .claude/settings.json "$ROOT_DIR"
  else
    record validator.claude-settings UNAVAILABLE Unavailable "validator or settings absent"
  fi
else
  record guard.tests UNAVAILABLE Unavailable "python3 missing"
  record validator.claude-settings UNAVAILABLE Unavailable "python3 missing"
fi
for v in validate-framework validate-workflows; do
  if [[ -f "$ROOT_DIR/scripts/$v.sh" ]]; then
    run_check "validator.$v" "scripts/$v.sh" bash "scripts/$v.sh"
  else
    record "validator.$v" UNAVAILABLE Unavailable "script absent"
  fi
done

# ---- Git state: names and counts only -------------------------------------------------------
if have git && git -C "$ROOT_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  branch="$(git -C "$ROOT_DIR" symbolic-ref --short -q HEAD || echo "(detached)")"
  record git.head INFO Verified "branch=$branch sha=$(git -C "$ROOT_DIR" rev-parse --short=12 HEAD 2>/dev/null)"
  if up="$(git -C "$ROOT_DIR" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
    counts="$(git -C "$ROOT_DIR" rev-list --left-right --count "HEAD...$up" 2>/dev/null | tr '\t' ' ')"
    record git.upstream INFO Verified "upstream=$up ahead/behind=$counts (local refs; no fetch performed)"
  else
    record git.upstream INFO Verified "no upstream configured"
  fi
  dirty="$(git -C "$ROOT_DIR" status --porcelain 2>/dev/null | cut -c4- | head -n 20 | tr '\n' ',' | sed 's/,$//')"
  total="$(git -C "$ROOT_DIR" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  if [[ "$total" == 0 ]]; then
    record git.dirty INFO Verified "clean working tree"
  else
    record git.dirty INFO Verified "$total changed paths (names only, first 20): $dirty"
  fi
else
  record git.head UNAVAILABLE Unavailable "not a git work tree"
fi

# ---- Docker reachability: socket path existence only (never connects) -----------------------
if [[ "$IN_SANDBOX" == yes ]]; then
  record docker.socket UNAVAILABLE Unavailable "inside a sandbox runtime; the Docker/Colima socket is not reachable from here, so existence is not probed"
else
  found=""
  for p in /var/run/docker.sock "$HOME/.colima/default/docker.sock" "$HOME/.docker/run/docker.sock" "$HOME/.orbstack/run/docker.sock"; do
    [[ -S "$p" ]] && found="$found $p"
  done
  if [[ -n "$found" ]]; then
    record docker.socket INFO Verified "socket path(s) exist:$found (existence only; daemon not contacted)"
  else
    record docker.socket INFO Verified "no known Docker socket path exists (/var/run, Colima, Docker Desktop, OrbStack)"
  fi
fi

# ---- Output ---------------------------------------------------------------------------------
jesc() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }
if [[ "$FORMAT" == json ]]; then
  printf '{"tool":"doctor.sh","readOnly":true,"inSandbox":%s,"failCount":%d,"checks":[' "$([[ $IN_SANDBOX == yes ]] && echo true || echo false)" "$FAILS"
  first=1
  while IFS=$'\t' read -r id st lb detail; do
    [[ $first -eq 1 ]] || printf ','
    first=0
    printf '{"id":"%s","status":"%s","evidence":"%s","detail":"%s"}' "$(jesc "$id")" "$st" "$lb" "$(jesc "$detail")"
  done < "$RESULTS"
  printf ']}\n'
else
  while IFS=$'\t' read -r id st lb detail; do
    printf '%-11s %-11s %-28s %s\n' "$st" "$lb" "$id" "$detail"
  done < "$RESULTS"
  printf 'SUMMARY fail=%d (exit %d)\n' "$FAILS" "$([[ $FAILS -eq 0 ]] && echo 0 || echo 1)"
fi
[[ $FAILS -eq 0 ]] || exit 1
exit 0
