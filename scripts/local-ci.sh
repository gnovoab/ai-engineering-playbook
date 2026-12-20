#!/usr/bin/env bash
# Deterministic local CI entry point for the framework repository.
# Mirrors the lint job in .github/workflows/root.yml (the framework root has no Gradle/npm
# build), then runs self-tested, reproducible, and verified tracked-files artifact manifests.
#
# Usage:
#   scripts/local-ci.sh                  Run all lint checks plus artifact controls
#   scripts/local-ci.sh --artifacts-only Run only artifact self-test, build twice, compare, verify
#   scripts/local-ci.sh --help           Show this help
#
# Uses existing repository tooling only: bash, git, Node/npx (markdown lint and
# context-lifecycle tests), and standard POSIX utilities.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ARTIFACTS="$SCRIPT_DIR/framework-artifacts.sh"
MODE="full"

usage() {
  cat <<'EOF'
Usage: scripts/local-ci.sh [--artifacts-only] [--help]

Default:
  Run the framework lint checks (markdown lint, shell syntax, agent/workflow/
  framework/evaluation validators, context-lifecycle syntax and tests) and the
  deterministic artifact controls.
  --artifacts-only  Run only artifact self-test, two consecutive manifest
                    builds, equality check, and verification.
  --help            Show this help message.
EOF
}

run_step() {
  local label="$1"
  printf '==> %s\n' "$label"
  shift
  ( cd "$ROOT_DIR" && "$@" )
  printf 'PASS: %s\n' "$label"
}

hash_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    printf 'FAIL: sha256sum or shasum is required\n' >&2
    return 1
  fi
}

context_lifecycle_step() {
  find scripts/context-lifecycle -type f -name '*.mjs' -print0 | xargs -0 -r -n1 node --check
  if [ -f scripts/context-lifecycle/plugin/index.js ]; then
    node --check scripts/context-lifecycle/plugin/index.js
  fi
  node --test scripts/context-lifecycle/tests/*.test.mjs
}

run_artifact_controls() {
  local commit out run1 run2 m1 m2 digest1 digest2
  run_step "artifact manifest self-test" "$ARTIFACTS" --self-test
  commit="$(git -C "$ROOT_DIR" rev-parse --verify 'HEAD^{commit}')"
  out="$ROOT_DIR/build/framework-artifacts"
  run1="$out/run-1"
  run2="$out/run-2"
  mkdir -p "$run1" "$run2"
  rm -f "$run1/framework-$commit.manifest" "$run2/framework-$commit.manifest"
  run_step "artifact manifest build (run 1)" "$ARTIFACTS" build --root "$ROOT_DIR" --out-dir "$run1"
  run_step "artifact manifest build (run 2)" "$ARTIFACTS" build --root "$ROOT_DIR" --out-dir "$run2"
  m1="$run1/framework-$commit.manifest"
  m2="$run2/framework-$commit.manifest"
  if [[ ! -f "$m1" || ! -f "$m2" ]] || ! cmp -s "$m1" "$m2"; then
    printf 'FAIL: artifact manifests differ between consecutive builds\n' >&2
    exit 1
  fi
  digest1="$(hash_file "$m1")"
  digest2="$(hash_file "$m2")"
  if [[ "$digest1" != "$digest2" ]]; then
    printf 'FAIL: artifact manifest SHA-256 differs between consecutive builds\n' >&2
    exit 1
  fi
  printf 'PASS: reproducible artifact manifest across two runs (sha256 %s)\n' "$digest1"
  run_step "artifact manifest verify (run 1)" "$ARTIFACTS" verify "$m1" --root "$ROOT_DIR"
  run_step "artifact manifest verify (run 2)" "$ARTIFACTS" verify "$m2" --root "$ROOT_DIR"
  printf 'artifact: %s (sha256 %s)\n' "${m1#$ROOT_DIR/}" "$digest1"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --artifacts-only) MODE="artifacts"; shift ;;
    --help|-h) usage; exit 0 ;;
    *) printf 'Unknown argument: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

if [[ "$MODE" == "full" ]]; then
  for tool in node npx; do
    if ! command -v "$tool" >/dev/null 2>&1; then
      printf 'FAIL: %s is required for full local CI (use --artifacts-only without Node)\n' "$tool" >&2
      exit 1
    fi
  done
  run_step "markdown lint" npx --yes markdownlint-cli2@0.24.2 "**/*.md" "#node_modules"
  run_step "shell script syntax check" bash -c 'bash -n scripts/*.sh'
  run_step "validate agent definitions and shims" ./scripts/validate-agents.sh
  run_step "validate workflow routing document" ./scripts/validate-workflows.sh
  run_step "validate framework manifest and references" ./scripts/validate-framework.sh
  run_step "validate deterministic evaluation fixtures" ./scripts/validate-evaluation-fixtures.sh
  run_step "validate context lifecycle tests and syntax" context_lifecycle_step
fi

run_artifact_controls

if [[ "$MODE" == "full" ]]; then
  printf '\nLocal CI PASSED.\n'
else
  printf '\nLocal CI artifact controls PASSED.\n'
fi
