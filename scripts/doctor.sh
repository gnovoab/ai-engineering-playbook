#!/usr/bin/env bash
# Read-only environment diagnostic for agents (the owner never has to run it).
#
# Reports, per check, an id, a status (PASS, FAIL, INFO, UNAVAILABLE) and an evidence label
# (Verified = observed by this run; Unavailable = could not be observed here, with the reason).
# Covers: sandbox facts readable from .claude/settings.json, required tool versions, Bash guard
# tests, framework validators, git state, and Docker reachability by socket-path existence.
#
# Usage:
#   scripts/doctor.sh                       Text report (one line per check)
#   scripts/doctor.sh --json                Same checks as one JSON object on stdout
#   scripts/doctor.sh --no-exec             Skip checks that execute repo code (guard tests, validators)
#   scripts/doctor.sh --run-repo-checks     Run repo-code checks even when HEAD is not on origin/main
#   scripts/doctor.sh --help                Show this help (no other argument allowed)
#
# Run it only on main or on a reviewed head: the guard tests and validators execute code from the
# checkout. By default they run only when HEAD is an ancestor of origin/main (local refs only, no
# fetch); otherwise they report UNAVAILABLE. --no-exec always skips them; --run-repo-checks forces
# them (use only on a reviewed head). The two flags together are a usage error.
#
# Exit codes: 0 = no check FAILED (UNAVAILABLE and INFO do not fail), 1 = at least one FAIL,
#             2 = usage error or no temporary directory. Exit 0 with guard.tests UNAVAILABLE
#             (shown in the SUMMARY line) does not mean the guard was verified.
#
# Guarantees: no network calls; no secrets read or printed (versions, names, booleans and path
# existence only; credential stores are never opened; permission rules and env blocks are never
# printed); writes go to temporary directories only (guard tests use /tmp); nothing on the machine
# configuration is changed.

set -u
export PYTHONDONTWRITEBYTECODE=1 LC_ALL=C

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
FORMAT=text
NO_EXEC=no
FORCE_EXEC=no
for a in "$@"; do
  case "$a" in
    --json) FORMAT=json ;;
    --no-exec) NO_EXEC=yes ;;
    --run-repo-checks) FORCE_EXEC=yes ;;
    --help|-h)
      [[ $# -eq 1 ]] || { echo "doctor.sh: --help takes no other argument" >&2; exit 2; }
      awk 'NR==1{next} /^$/{exit} {sub(/^# ?/,""); print}' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "doctor.sh: unknown argument (use --json, --no-exec, --run-repo-checks or --help)" >&2; exit 2 ;;
  esac
done
[[ "$NO_EXEC" == no || "$FORCE_EXEC" == no ]] || { echo "doctor.sh: --no-exec and --run-repo-checks conflict" >&2; exit 2; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/doctor.XXXXXX")" || { echo "doctor.sh: cannot create a temporary directory" >&2; exit 2; }
trap 'rm -rf "$WORK"' EXIT
RESULTS="$WORK/results.tsv"
: > "$RESULTS"
FAILS=0

# record <id> <status> <label> <detail>; detail is one line, tabs/newlines flattened.
record() {
  local detail="${4//$'\t'/ }"
  detail="${detail//$'\n'/ }"
  detail="$(printf '%s' "$detail" | LC_ALL=C tr -d '\000-\037\177')"
  printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$detail" >> "$RESULTS"
  [[ "$2" == FAIL ]] && FAILS=$((FAILS + 1))
  return 0
}

# Read-only git, no optional locks, no fsmonitor, no repo hooks.
G() { GIT_OPTIONAL_LOCKS=0 git -c core.fsmonitor=false -c core.hooksPath=/dev/null "$@"; }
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
def e(x): return str(x).encode("unicode_escape").decode("ascii")
def j(v): return e(",".join(str(i) for i in v)) if v else "(none)"
print("enabled=%s failIfUnavailable=%s allowUnsandboxedCommands=%s weakerNetworkIsolation=%s" % (
    e(sb.get("enabled")), e(sb.get("failIfUnavailable")), e(sb.get("allowUnsandboxedCommands")), e(sb.get("enableWeakerNetworkIsolation"))))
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

# ---- Sandbox override check: local and user-level settings (booleans only, never values) -----
override_check() { # override_check <label> <path>
  local label="$1" path="$2" out rc
  if ! have python3; then
    record "sandbox.local-override.$label" UNAVAILABLE Unavailable "python3 missing"; return 0
  fi
  out="$(python3 -B -I - "$path" <<'PY' 2>/dev/null
import json, os, sys
p = sys.argv[1]
def yn(b): return "yes" if b else "no"
if not os.path.exists(p):
    print("present=no"); sys.exit(5)
try:
    with open(p, encoding="utf-8") as f:
        s = json.load(f)
except PermissionError:
    sys.exit(6)
except Exception:
    print("present=yes parsable=no"); sys.exit(4)
sb = s.get("sandbox") if isinstance(s, dict) else None
has = isinstance(sb, dict)
sb = sb if has else {}
en = sb.get("enabled") is False
au = sb.get("allowUnsandboxedCommands") is True
fi = sb.get("failIfUnavailable") is False
print("present=yes has_sandbox_key=%s enabled_false=%s allowUnsandboxedCommands_true=%s failIfUnavailable_false=%s" % (yn(has), yn(en), yn(au), yn(fi)))
sys.exit(3 if (en or au) else 0)
PY
)"; rc=$?
  case $rc in
    0) record "sandbox.local-override.$label" PASS Verified "$out" ;;
    3) record "sandbox.local-override.$label" FAIL Verified "$out (sandbox disabled or unsandboxed commands allowed)" ;;
    4) record "sandbox.local-override.$label" FAIL Verified "$out (settings file is not valid JSON; content not shown)" ;;
    5) record "sandbox.local-override.$label" INFO Verified "$out" ;;
    *) record "sandbox.local-override.$label" UNAVAILABLE Unavailable "settings file exists but is not readable here" ;;
  esac
}
override_check local "$ROOT_DIR/.claude/settings.local.json"
override_check user "${HOME:-/nonexistent}/.claude/settings.json"
record "sandbox.live-state" UNAVAILABLE Unavailable "effective runtime sandbox state is not observable from files; only the configured block above is reported"

# ---- Installed machine-wide Claude overlay ---------------------------------------------------
OVERLAY_VALIDATOR="$ROOT_DIR/scripts/validate-claude-machine-settings.py"
if have python3 && [[ -f "$OVERLAY_VALIDATOR" ]]; then
  OVERLAY_SETTINGS="${HOME:-}/.claude/settings.json"
  if [[ -z "${HOME:-}" || ! -f "$OVERLAY_SETTINGS" ]]; then
    record "overlay.installed" FAIL Verified "installed machine-wide Claude overlay is missing at ~/.claude/settings.json"
  elif python3 -B -I "$OVERLAY_VALIDATOR" --installed "$OVERLAY_SETTINGS" "$ROOT_DIR" >/dev/null 2>&1; then
    record "overlay.installed" PASS Verified "installed machine-wide Claude overlay verified for framework root"
  else
    record "overlay.installed" FAIL Verified "installed machine-wide Claude overlay failed validation for framework root"
  fi
else
  record "overlay.installed" FAIL Verified "Claude machine-settings validator or python3 is missing"
fi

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
  if jv="$(java -version 2>&1)"; then
    record "tool.java" PASS Verified "$(printf '%s\n' "$jv" | grep -v '^Picked up' | head -n 1)"
  else
    record "tool.java" FAIL Verified "java -version exited non-zero (stub or broken install)"
  fi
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
  elif [[ "$IN_SANDBOX" == yes ]] && first_err="$(printf '%s\n' "$out" | grep -m1 -E '^([A-Za-z_.]*Error|mktemp:)')" && [[ "$first_err" == PermissionError* || "$first_err" == mktemp:* ]]; then
    record "$id" UNAVAILABLE Unavailable "$desc: blocked by the sandbox (PermissionError or mktemp failure, likely a write outside the sandbox temp area); run it outside the sandbox to verify"
  else
    record "$id" FAIL Verified "$desc: exit $rc; last line: $(printf '%s' "$out" | tail -n 1 | cut -c1-160)"
  fi
}
EXEC_OK=yes; EXEC_WHY=""
if [[ "$NO_EXEC" == yes ]]; then
  EXEC_OK=no; EXEC_WHY="skipped by --no-exec"
elif [[ "$FORCE_EXEC" == no ]]; then
  if ! have git || ! G -C "$ROOT_DIR" merge-base --is-ancestor HEAD refs/remotes/origin/main >/dev/null 2>&1; then
    EXEC_OK=no; EXEC_WHY="HEAD is not an ancestor of local origin/main (or git/origin/main unavailable); repo code is not run on an unreviewed head, use --run-repo-checks on a reviewed head"
  fi
fi
if [[ "$EXEC_OK" == no ]]; then
  for id in guard.tests validator.claude-settings validator.validate-framework validator.validate-workflows; do
    record "$id" UNAVAILABLE Unavailable "$EXEC_WHY"
  done
elif have python3; then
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
  if [[ "$EXEC_OK" == no ]]; then
    :
  elif [[ -f "$ROOT_DIR/scripts/$v.sh" ]]; then
    run_check "validator.$v" "scripts/$v.sh" bash "scripts/$v.sh"
  else
    record "validator.$v" UNAVAILABLE Unavailable "script absent"
  fi
done

# ---- Git state: names and counts only -------------------------------------------------------
if have git && G -C "$ROOT_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  branch="$(G -C "$ROOT_DIR" symbolic-ref --short -q HEAD || echo "(detached)")"
  record git.head INFO Verified "branch=$branch sha=$(G -C "$ROOT_DIR" rev-parse --short=12 HEAD 2>/dev/null)"
  if up="$(G -C "$ROOT_DIR" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
    counts="$(G -C "$ROOT_DIR" rev-list --left-right --count "HEAD...$up" 2>/dev/null | tr '\t' ' ')"
    record git.upstream INFO Verified "upstream=$up ahead/behind=$counts (local refs; no fetch performed)"
  else
    record git.upstream INFO Verified "no upstream configured"
  fi
  dirty="$(G -C "$ROOT_DIR" status --porcelain 2>/dev/null | cut -c4- | head -n 20 | tr '\n' ',' | sed 's/,$//')"
  total="$(G -C "$ROOT_DIR" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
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
  found=""; tilde='~'
  for p in /var/run/docker.sock "$HOME/.colima/default/docker.sock" "$HOME/.docker/run/docker.sock" "$HOME/.orbstack/run/docker.sock"; do
    [[ -S "$p" ]] && found="$found ${p/#"$HOME"/$tilde}"
  done
  if [[ -n "$found" ]]; then
    record docker.socket INFO Verified "socket path(s) exist:$found (existence only; daemon not contacted)"
  else
    record docker.socket INFO Verified "no known Docker socket path exists (/var/run, Colima, Docker Desktop, OrbStack)"
  fi
fi

# ---- Output ---------------------------------------------------------------------------------
GUARD="$(awk -F'\t' '$1=="guard.tests"{print $2}' "$RESULTS")"; GUARD="${GUARD:-ABSENT}"
jesc() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }
if [[ "$FORMAT" == json ]]; then
  printf '{"tool":"doctor.sh","readOnly":true,"inSandbox":%s,"failCount":%d,"guardTests":"%s","checks":[' "$([[ $IN_SANDBOX == yes ]] && echo true || echo false)" "$FAILS" "$GUARD"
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
  printf 'SUMMARY fail=%d (exit %d) guard.tests=%s\n' "$FAILS" "$([[ $FAILS -eq 0 ]] && echo 0 || echo 1)" "$GUARD"
fi
[[ $FAILS -eq 0 ]] || exit 1
exit 0
