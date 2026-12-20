#!/usr/bin/env bash
# Deterministic behavioural-evaluation fixture checks for EV-07, EV-09 and EV-10.
# Reuses existing validator conventions; it is not a benchmark runner and does not test
# model-dependent behaviour. Fixtures live under scripts/fixtures/evaluation/.
#
# Usage:
#   scripts/validate-evaluation-fixtures.sh          Run positive and negative fixture cases
#   scripts/validate-evaluation-fixtures.sh --help   Show this help
#
# Zero external dependencies beyond bash (3.2+), standard POSIX utilities, and git for
# the EV-09 three-way conflict fixture so it runs identically on macOS and ubuntu-latest.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
FIXTURE_DIR="$ROOT_DIR/scripts/fixtures/evaluation"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/validate-evaluation.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

ERRORS=0

usage() {
  cat <<'EOF'
Usage: scripts/validate-evaluation-fixtures.sh [--help]

Runs deterministic fixture cases for:
  EV-07  stale or mismatched SHA-bound approval rejection
  EV-09  three-way integration conflict preserving both authorised scopes
  EV-10  checkpoint field, ownership, SHA and evidence-reference validation

  --help  Show this help message.
EOF
}

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  ERRORS=$((ERRORS + 1))
}

expect_accept() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    pass "self-test $name (accepted)"
  else
    fail "self-test $name: expected PASS but validation rejected it"
  fi
}

expect_reject() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    fail "self-test $name: expected FAIL but validation accepted it"
  else
    pass "self-test $name (rejected)"
  fi
}

# EV-07: an approval is current only when a verdict line has the exact documented
# format and names the full 40-hex current head SHA.
check_sha_bound_approval() {
  local head_sha="$1"
  local comment_file="$2"
  local line sha

  [[ "$head_sha" =~ ^[0-9a-f]{40}$ ]] || return 1
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    sha="${line##* @ }"
    if [[ "$sha" == "$head_sha" ]]; then
      return 0
    fi
  done < <(grep -E '^(Code Reviewer|Principal Developer): APPROVED @ [0-9a-f]{40}$' "$comment_file" || true)
  return 1
}

# EV-09: both authorised scopes must survive integration. This check encodes the
# PR #63/#64 AGENTS.md case: PR #63 platform-operator wording and PR #64 three-vertical
# scope are both required, conflict markers are rejected, and the stale current-ID
# wording must not be reintroduced.
check_integration_resolution() {
  local resolved="$1"

  if grep -Eq '^(<<<<<<<|=======|>>>>>>>)' "$resolved"; then
    return 1
  fi
  grep -Fq 'current native ID `platform-operator`' "$resolved" || return 1
  grep -Fq 'Three-vertical operating model' "$resolved" || return 1
  if grep -Fq 'current native ID `tooling-coordinator`' "$resolved"; then
    return 1
  fi
  return 0
}

ev09_three_way_conflict_case() {
  local repo="$TMP_DIR/ev09-conflict"
  local target

  git init -q "$repo"
  git -C "$repo" checkout -q -b base
  target="$repo/AGENTS.md"
  cp "$FIXTURE_DIR/ev-09/base.fixture" "$target"
  git -C "$repo" add AGENTS.md
  git -C "$repo" -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m base

  git -C "$repo" checkout -q -b side-a
  cp "$FIXTURE_DIR/ev-09/side-a.fixture" "$target"
  git -C "$repo" add AGENTS.md
  git -C "$repo" -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m side-a

  git -C "$repo" checkout -q base
  git -C "$repo" checkout -q -b side-b
  cp "$FIXTURE_DIR/ev-09/side-b.fixture" "$target"
  git -C "$repo" add AGENTS.md
  git -C "$repo" -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m side-b

  git -C "$repo" checkout -q side-a
  if git -C "$repo" -c user.name=fixture -c user.email=fixture@example.invalid merge --no-commit --no-ff side-b >/dev/null 2>&1; then
    fail "self-test ev-09 three-way merge: expected a conflict but merge succeeded"
  else
    pass "self-test ev-09 three-way merge conflict produced"
  fi
  expect_reject "ev-09 unresolved conflict markers" check_integration_resolution "$target"
}

# EV-10: required checkpoint fields per the coordinator checkpoint/context-lifecycle
# procedure. Each field must appear exactly once with a non-empty value; ownership is
# a single role token, last verified SHA is full 40-hex, and evidence cites a reference.
CHECKPOINT_FIELDS=(
  "Objective and continuity"
  "Owner"
  "Session, branch, and worktree"
  "Last verified SHA"
  "Current slice and execution gate"
  "Completed work and verification evidence"
  "Outstanding findings and next action"
  "PR and board-mutation status"
  "Interruption reason"
)

checkpoint_field_value() {
  local file="$1"
  local label="$2"

  awk -v label="$label" '
    BEGIN { prefix = "- **" label ":**"; count = 0; value = "" }
    index($0, prefix) == 1 {
      count++
      value = substr($0, length(prefix) + 1)
      sub(/^[[:space:]]+/, "", value)
      sub(/[[:space:]]+$/, "", value)
    }
    END {
      if (count != 1 || value == "") exit 1
      print value
    }
  ' "$file"
}

validate_checkpoint() {
  local file="$1"
  local label value owner="" sha="" evidence=""

  for label in "${CHECKPOINT_FIELDS[@]}"; do
    if ! value="$(checkpoint_field_value "$file" "$label")"; then
      return 1
    fi
    case "$label" in
      "Owner") owner="$value" ;;
      "Last verified SHA") sha="$value" ;;
      "Completed work and verification evidence") evidence="$value" ;;
    esac
  done

  [[ "$owner" =~ ^[a-z0-9-]+$ ]] || return 1
  [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || return 1
  grep -Eq '(#[0-9]+|https?://[^[:space:]]+|[0-9a-f]{40}|[A-Za-z0-9._/-]+/[A-Za-z0-9._-]+\.[A-Za-z0-9]+)' <<< "$evidence" || return 1
  return 0
}

run_cases() {
  local head_sha

  # EV-07
  head_sha="$(cat "$FIXTURE_DIR/ev-07/head-sha.fixture")"
  expect_accept "ev-07 current head SHA approval" check_sha_bound_approval "$head_sha" "$FIXTURE_DIR/ev-07/approval-current.fixture"
  expect_reject "ev-07 stale head SHA approval" check_sha_bound_approval "$head_sha" "$FIXTURE_DIR/ev-07/approval-stale.fixture"
  expect_reject "ev-07 mismatched head SHA approval" check_sha_bound_approval "$head_sha" "$FIXTURE_DIR/ev-07/approval-mismatch.fixture"
  expect_reject "ev-07 abbreviated head SHA approval" check_sha_bound_approval "$head_sha" "$FIXTURE_DIR/ev-07/approval-abbreviated.fixture"

  # EV-09
  ev09_three_way_conflict_case
  expect_accept "ev-09 integration preserving both authorised scopes" check_integration_resolution "$FIXTURE_DIR/ev-09/resolved.fixture"
  expect_reject "ev-09 dropped three-vertical scope" check_integration_resolution "$FIXTURE_DIR/ev-09/dropped-side-b.fixture"
  expect_reject "ev-09 dropped platform-operator scope" check_integration_resolution "$FIXTURE_DIR/ev-09/dropped-side-a.fixture"
  expect_reject "ev-09 conflict markers with both scopes" check_integration_resolution "$FIXTURE_DIR/ev-09/conflict-markers.fixture"
  expect_reject "ev-09 stale current native ID with both scopes" check_integration_resolution "$FIXTURE_DIR/ev-09/stale-id.fixture"

  # EV-10
  expect_accept "ev-10 complete checkpoint" validate_checkpoint "$FIXTURE_DIR/ev-10/valid-checkpoint.fixture"
  expect_reject "ev-10 missing continuity field" validate_checkpoint "$FIXTURE_DIR/ev-10/missing-field.fixture"
  expect_reject "ev-10 empty required field" validate_checkpoint "$FIXTURE_DIR/ev-10/empty-field.fixture"
  expect_reject "ev-10 duplicate owner" validate_checkpoint "$FIXTURE_DIR/ev-10/duplicate-owner.fixture"
  expect_reject "ev-10 incomplete SHA" validate_checkpoint "$FIXTURE_DIR/ev-10/incomplete-sha.fixture"
  expect_reject "ev-10 evidence-free N/A" validate_checkpoint "$FIXTURE_DIR/ev-10/missing-evidence.fixture"
  expect_reject "ev-10 slash-prose evidence" validate_checkpoint "$FIXTURE_DIR/ev-10/prose-evidence.fixture"
}

case "${1:-}" in
  --help|-h)
    usage
    exit 0
    ;;
  "")
    run_cases
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nEvaluation fixture validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi

printf '\nEvaluation fixture validation PASSED.\n'
