#!/usr/bin/env bash
# Validates workflows/engineering-lifecycle.md (required exact headings, required
# task-track tokens, explicit relative references under workflows/ or agents/) and
# E1 workflow contract sidecars via scripts/validate-workflow-contracts.py
# (JSON Schema 2020-12 constraints plus semantic, role, gate, and parity checks).
#
# Usage:
#   scripts/validate-workflows.sh                 Validate workflows/engineering-lifecycle.md
#   scripts/validate-workflows.sh --self-test     Run positive/negative fixtures and symlink checks
#   scripts/validate-workflows.sh --help          Show this help
#
# Path checks follow the deterministic pipeline:
#   extract -> reject malformed/unsafe -> normalize/contain -> existence -> symlink escape -> report.
# Only Markdown link targets and backtick-quoted path candidates are extracted; fenced code
# blocks and ordinary prose are ignored. All references are required regular files.
#
# Zero external dependencies beyond bash (3.2+) and standard POSIX utilities so it
# runs identically on macOS and ubuntu-latest.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
FIXTURE_REL_DIR="scripts/fixtures/validate-workflows"

ERRORS=0

usage() {
  cat <<'EOF'
Usage: scripts/validate-workflows.sh [--self-test] [--help]

Default:
  Validate workflows/engineering-lifecycle.md relative to the repository root
  (required headings, task-track tokens, references) and the E1 workflow
  contract sidecars under workflows/*.contract.json.

  --self-test   Run positive/negative Markdown and contract fixtures under
                scripts/fixtures/validate-workflows/ and symlink checks.
  --help        Show this help message.
EOF
}

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  ERRORS=$((ERRORS + 1))
}

# True when the file contains the exact heading line outside fenced code blocks.
has_exact_heading() {
  local file="$1"
  local heading="$2"
  awk -v h="$heading" '
    /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; next }
    in_fence { next }
    $0 == h { found = 1; exit }
    END { exit (found ? 0 : 1) }
  ' "$file"
}

# True when the file contains the exact task-track token (not part of a larger token)
# outside fenced code blocks.
has_task_token() {
  local file="$1"
  local token="$2"
  awk -v tok="$token" '
    BEGIN { pat = "(^|[^A-Za-z0-9_-])" tok "([^A-Za-z0-9_-]|$)" }
    /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; next }
    in_fence { next }
    $0 ~ pat { found = 1; exit }
    END { exit (found ? 0 : 1) }
  ' "$file"
}

# Extract candidate references from Markdown link targets and backtick-quoted spans.
# Output: <line-number><TAB><raw-reference>
# Fenced code blocks and ordinary prose outside links/backticks are ignored.
extract_references() {
  local file="$1"
  awk '
    BEGIN { in_fence = 0 }
    {
      line = $0
      if (line ~ /^[[:space:]]*(```|~~~)/) { in_fence = !in_fence; next }
      if (in_fence) next

      # Markdown link or image targets: [text](target) or ![alt](target).
      rest = line
      while (match(rest, /\]\([^)]*\)/)) {
        target = substr(rest, RSTART + 2, RLENGTH - 3)
        rest = substr(rest, RSTART + RLENGTH)
        sub(/^[[:space:]]+/, "", target)
        sub(/[[:space:]]+$/, "", target)
        if (target != "") printf "%d\t%s\n", NR, target
      }

      # Backtick-quoted path candidates. Ignore tokens without slash/backslash or
      # without a dot/absolute start so commands, slugs, and prose tokens are not paths.
      rest = line
      while (match(rest, /`[^`]*`/)) {
        token = substr(rest, RSTART + 1, RLENGTH - 2)
        rest = substr(rest, RSTART + RLENGTH)
        if (token == "") continue
        if (index(token, "/") > 0 || index(token, "\\") > 0) {
          if (index(token, ".") > 0 || token ~ /^\//) {
            printf "%d\t%s\n", NR, token
          }
        }
      }
    }
  ' "$file"
}

# Resolve a path to its physical location, following a symlinked final component.
resolve_physical_path() {
  local target="$1"
  local current="$target"
  local link dir base real_dir count=0

  while [[ -L "$current" ]]; do
    link="$(readlink "$current" 2>/dev/null)" || return 1
    case "$link" in
      /*) current="$link" ;;
      *) current="$(dirname "$current")/$link" ;;
    esac
    count=$((count + 1))
    if [[ "$count" -gt 40 ]]; then
      return 1
    fi
  done

  if [[ ! -e "$current" ]]; then
    return 1
  fi

  dir="$(dirname "$current")"
  base="$(basename "$current")"
  if ! real_dir="$(cd -P "$dir" 2>/dev/null && pwd -P)"; then
    return 1
  fi
  printf '%s/%s\n' "$real_dir" "$base"
}

# Validate one Markdown document under <root_dir>. Returns 1 when any check fails.
validate_file() {
  local root_dir="$1"
  local rel_file="$2"
  local label="$3"
  local file="$root_dir/$rel_file"
  local root_real top_real target resolved top
  local heading token lineno ref lower_ref reason
  local top_dir

  if [[ ! -f "$file" ]]; then
    fail "$label: file does not exist"
    return 1
  fi

  # Required exact headings (whole lines).
  for heading in "## Task tracks" "## Stage applicability" "## Mandatory gates and exceptions"; do
    if ! has_exact_heading "$file" "$heading"; then
      fail "$label: missing required heading: $heading"
    fi
  done

  # Required exact task-track tokens.
  for token in docs-only framework-governance config-ci small-bug routine-refactor standard-feature high-risk; do
    if ! has_task_token "$file" "$token"; then
      fail "$label: missing required task-track token: $token"
    fi
  done

  if ! root_real="$(cd -P "$root_dir" 2>/dev/null && pwd -P)"; then
    fail "$label: cannot resolve repository root: $root_dir"
    return 1
  fi

  # Candidate reference pipeline.
  while IFS=$'\t' read -r lineno ref; do
    [[ -z "$ref" ]] && continue
    reason=""

    # Reject malformed or unsafe candidates (fail closed).
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *://*) reason="unsupported URL scheme is not allowed" ;;
        *:*) reason="unsupported URL scheme or colon prefix is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        -*) reason="command or option prefix is not allowed" ;;
        '$'*) reason="command prefix is not allowed" ;;
        '>'*|'!'*|'@'*) reason="command prefix is not allowed" ;;
        '~'*) reason="home-directory prefix is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *\\*) reason="backslash is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *'<'*|*'>'*) reason="placeholder angle brackets are not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *\**|*\[*|*\]*|*\{*|*\}*) reason="glob or bracket pattern is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *'?'*) reason="query string is not allowed" ;;
        *'#'*) reason="fragment is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *[[:space:]]*|*'|'*) reason="whitespace or pipe is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      lower_ref="$(printf '%s' "$ref" | tr '[:upper:]' '[:lower:]')"
      case "$lower_ref" in
        *%2e*|*%2f*|*%5c*) reason="percent-encoded traversal is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        /*) reason="absolute path is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "/$ref/" in
        */./*) reason="dot segment is not allowed" ;;
        */../*) reason="path traversal (.. segment) is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *'//'*) reason="empty path segment is not allowed" ;;
        */) reason="empty path segment or trailing slash is not allowed" ;;
      esac
    fi

    # Normalize/contain: permit only relative Markdown paths under workflows/ or agents/.
    # Inputs are already normalized by rejecting '.', '..', empty segments, and absolute paths.
    if [[ -z "$reason" ]]; then
      case "$ref" in
        workflows/*|agents/*) ;;
        *) reason="path is outside permitted directories (workflows/ or agents/)" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *.md) ;;
        workflows/*.json) ;;
        *) reason="reference is not a Markdown (.md) path" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      if ! printf '%s\n' "$ref" | LC_ALL=C grep -Eq '^((workflows|agents)/[A-Za-z0-9][A-Za-z0-9._/-]*\.md|workflows/[A-Za-z0-9][A-Za-z0-9._/-]*\.json)$'; then
        reason="path contains invalid characters or segments"
      fi
    fi

    if [[ -n "$reason" ]]; then
      fail "$label:$lineno: reference '$ref': $reason"
      continue
    fi

    # Existence: every reference must resolve to an existing regular file.
    target="$root_dir/$ref"
    if [[ ! -e "$target" ]]; then
      fail "$label:$lineno: reference '$ref': referenced file does not exist"
      continue
    fi
    if [[ ! -f "$target" ]]; then
      fail "$label:$lineno: reference '$ref': referenced target is not a regular file"
      continue
    fi

    # Symlink containment: resolved target must stay inside the repository root and
    # inside the same permitted top-level directory (workflows/ or agents/).
    # A permitted top-level directory itself must be a real directory, not a symlink.
    top="${ref%%/*}"
    top_dir="$root_dir/$top"
    if [[ -L "$top_dir" ]]; then
      fail "$label:$lineno: reference '$ref': permitted directory '$top/' must not be a symlink"
      continue
    fi
    if ! top_real="$(cd -P "$top_dir" 2>/dev/null && pwd -P)"; then
      fail "$label:$lineno: reference '$ref': permitted directory '$top/' cannot be resolved"
      continue
    fi
    if [[ "$top_real" != "$root_real/$top" ]]; then
      fail "$label:$lineno: reference '$ref': permitted directory '$top/' does not resolve inside repository root"
      continue
    fi
    if ! resolved="$(resolve_physical_path "$target")"; then
      fail "$label:$lineno: reference '$ref': symlink target cannot be resolved"
      continue
    fi
    case "$resolved" in
      "$root_real"/*) ;;
      *)
        fail "$label:$lineno: reference '$ref': symlink escapes repository root"
        continue
        ;;
    esac
    case "$resolved" in
      "$top_real"/*) ;;
      *)
        fail "$label:$lineno: reference '$ref': symlink escapes permitted directory ($top/)"
        continue
        ;;
    esac
  done < <(extract_references "$file")

  if [[ "$ERRORS" -gt 0 ]]; then
    return 1
  fi
  return 0
}

# Run one fixture case in a subshell so expected failures do not change outer ERRORS.
run_case() {
  local name="$1"
  local expectation="$2"
  local root_dir="$3"
  local rel_file="$4"
  local expected_reason="${5:-}"
  local output status

  if output="$( ( ERRORS=0; validate_file "$root_dir" "$rel_file" "$rel_file" ) 2>&1 )"; then
    status=0
  else
    status=$?
  fi

  if [[ "$expectation" == "pass" ]]; then
    if [[ "$status" -eq 0 ]]; then
      pass "self-test $name (accepted)"
    else
      fail "self-test $name: expected PASS but validation failed: $output"
    fi
    return
  fi

  if [[ "$status" -eq 0 ]]; then
    fail "self-test $name: expected FAIL but validation passed"
    return
  fi
  if [[ -n "$expected_reason" && "$output" != *"$expected_reason"* ]]; then
    fail "self-test $name: failed with unexpected reason; expected '$expected_reason'; output: $output"
    return
  fi
  pass "self-test $name (rejected: $expected_reason)"
}

write_temp_fixture() {
  local path="$1"
  local ref="$2"
  {
    printf '%s\n\n' '# Fixture: symlink check'
    printf '%s\n\n' '## Task tracks'
    printf '%s\n\n' '`docs-only`, `framework-governance`, `config-ci`, `small-bug`, `routine-refactor`, `standard-feature`, `high-risk`'
    printf '%s\n\n' '## Stage applicability'
    printf 'See `%s`.\n\n' "$ref"
    printf '%s\n\n' '## Mandatory gates and exceptions'
    printf '%s\n' 'Fixture only.'
  } > "$path"
}

# Temporary symlink checks; use only temporary directories and clean them up.
run_symlink_escape_case() {
  local case_root case_outside

  case_root="$(mktemp -d "${TMPDIR:-/tmp}/validate-workflows.XXXXXX")"
  case_outside="$(mktemp -d "${TMPDIR:-/tmp}/validate-workflows.XXXXXX")"
  mkdir -p "$case_root/workflows" "$case_root/agents"
  printf '%s\n' '# Outside target' > "$case_outside/target.md"
  ln -s "$case_outside/target.md" "$case_root/workflows/escape.md"
  write_temp_fixture "$case_root/workflows/symlink-fixture.md" "workflows/escape.md"

  run_case "symlink-escape" "fail" "$case_root" "workflows/symlink-fixture.md" "escapes repository root"
  rm -rf "$case_root" "$case_outside"
}

run_in_repo_symlink_escape_case() {
  local case_root

  case_root="$(mktemp -d "${TMPDIR:-/tmp}/validate-workflows.XXXXXX")"
  mkdir -p "$case_root/workflows" "$case_root/agents"
  printf '%s\n' '# In-repo target' > "$case_root/agents/target.md"
  ln -s "$case_root/agents/target.md" "$case_root/workflows/escape.md"
  write_temp_fixture "$case_root/workflows/symlink-fixture.md" "workflows/escape.md"

  run_case "symlink-escape-in-repo" "fail" "$case_root" "workflows/symlink-fixture.md" "escapes permitted directory"
  rm -rf "$case_root"
}

run_symlinked_top_dir_case() {
  local case_root

  case_root="$(mktemp -d "${TMPDIR:-/tmp}/validate-workflows.XXXXXX")"
  mkdir -p "$case_root/real-workflows" "$case_root/agents"
  printf '%s\n' '# Target' > "$case_root/real-workflows/target.md"
  ln -s "$case_root/real-workflows" "$case_root/workflows"
  write_temp_fixture "$case_root/symlink-fixture.md" "workflows/target.md"

  run_case "symlinked-workflows-directory" "fail" "$case_root" "symlink-fixture.md" "must not be a symlink"
  rm -rf "$case_root"
}

run_self_test() {
  local fixture_dir="$ROOT_DIR/$FIXTURE_REL_DIR"

  if [[ ! -d "$fixture_dir" ]]; then
    fail "fixture directory does not exist: $FIXTURE_REL_DIR"
    return
  fi

  run_case "valid" "pass" "$ROOT_DIR" "$FIXTURE_REL_DIR/valid.fixture"
  run_case "valid-prose-fences" "pass" "$ROOT_DIR" "$FIXTURE_REL_DIR/valid-prose-fences.fixture"

  run_case "missing-heading" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/missing-heading.fixture" "missing required heading"
  run_case "missing-token" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/missing-token.fixture" "missing required task-track token"
  run_case "missing-reference" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/missing-reference.fixture" "does not exist"
  run_case "unsafe-absolute" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-absolute.fixture" "absolute path"
  run_case "unsafe-invalid" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-invalid.fixture" "backslash"
  run_case "unsafe-invalid-characters" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-invalid-characters.fixture" "invalid characters"
  run_case "traversal-parent" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/traversal-parent.fixture" "path traversal"
  run_case "traversal-nested" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/traversal-nested.fixture" "path traversal"
  run_case "dot-segment" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/dot-segment.fixture" "dot segment"
  run_case "traversal-encoded" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/traversal-encoded.fixture" "percent-encoded"
  run_case "duplicate-slash" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/duplicate-slash.fixture" "empty path segment"
  run_case "unsafe-query" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-query.fixture" "query string"
  run_case "unsafe-fragment" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-fragment.fixture" "fragment"
  run_case "unsafe-scheme" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-scheme.fixture" "URL scheme"
  run_case "unsafe-command" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-command.fixture" "command prefix"
  run_case "unsafe-placeholder" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-placeholder.fixture" "placeholder"
  run_case "unsafe-glob" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-glob.fixture" "glob"
  run_case "unsafe-whitespace" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-whitespace.fixture" "whitespace"
  run_case "unsafe-pipe" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-pipe.fixture" "pipe"
  run_case "unsafe-not-markdown" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-not-markdown.fixture" "Markdown"
  run_case "unsafe-outside-directory" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/unsafe-outside-directory.fixture" "outside permitted"

  run_symlink_escape_case
  run_in_repo_symlink_escape_case
  run_symlinked_top_dir_case

  if python3 "$SCRIPT_DIR/validate-workflow-contracts.py" --self-test; then
    pass "workflow contract self-test"
  else
    fail "workflow contract self-test"
  fi

  if python3 "$SCRIPT_DIR/validate-component-overlays.py" --self-test; then
    pass "component index and overlay self-test"
  else
    fail "component index and overlay self-test"
  fi

  if [[ "$ERRORS" -eq 0 ]]; then
    printf '\nWorkflow validator self-test PASSED.\n'
  fi
}

if [[ $# -gt 1 ]]; then
  usage >&2
  exit 2
fi

case "${1:-}" in
  --self-test)
    run_self_test
    ;;
  --help|-h)
    usage
    exit 0
    ;;
  "")
    if validate_file "$ROOT_DIR" "workflows/engineering-lifecycle.md" "workflows/engineering-lifecycle.md"; then
      pass "validated workflows/engineering-lifecycle.md"
    fi
    if python3 "$SCRIPT_DIR/validate-workflow-contracts.py"; then
      pass "validated workflow contracts"
    else
      fail "workflow contract validation failed"
    fi
    if python3 "$SCRIPT_DIR/validate-component-overlays.py"; then
      pass "validated component index and overlays"
    else
      fail "component index and overlay validation failed"
    fi
    ;;
  *)
    printf 'Unknown argument: %s\n\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nWorkflow validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi

printf '\nWorkflow validation PASSED.\n'
