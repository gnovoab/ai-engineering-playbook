#!/usr/bin/env bash
# Validates framework-root integrity without duplicating validate-agents.sh or
# validate-project.sh:
#   1. Canonical agents/*/*.md have no YAML frontmatter and no platform keys.
#   2. Every Git-tracked path matches scripts/framework-root-manifest.txt using
#      `git ls-files -z` (exact/prefix semantics, exact-only native config,
#      projects/.keep and stations/.keep as the sole workspace exceptions).
#   3. Defined relative path references in the fixed framework document set
#      resolve safely (extract -> reject malformed/unsafe -> normalize/contain ->
#      existence -> symlink escape -> report).
#
# Usage:
#   scripts/validate-framework.sh                 Validate the repository
#   scripts/validate-framework.sh --self-test     Run fixtures and temp symlink checks
#   scripts/validate-framework.sh --help          Show this help
#
# Zero external dependencies beyond bash (3.2+), standard POSIX utilities, and
# git for the default tracked-file inventory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
FIXTURE_REL_DIR="scripts/fixtures/validate-framework"

APPROVED_PREFIXES="agents/ skills/ workflows/ adapters/ scripts/ docs/ .github/"
FIXED_REF_FILES="AGENTS.md README.md SOFTWARE-FACTORY-GUIDE.md adapters/README.md docs/decisions/README.md workflows/software-factory.md"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/validate-framework.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

ERRORS=0

usage() {
  cat <<'EOF'
Usage: scripts/validate-framework.sh [--self-test] [--help]

Default:
  Validate the repository root:
  - canonical agents/*/*.md have no YAML frontmatter or platform-specific keys
  - every Git-tracked path matches scripts/framework-root-manifest.txt
    (exact/prefix rules; exact native config; projects/.keep and
    stations/.keep only)
  - path references in AGENTS.md, README.md, SOFTWARE-FACTORY-GUIDE.md,
    adapters/README.md, docs/decisions/README.md, workflows/software-factory.md,
    and docs/metrics.md (when present) resolve

  --self-test   Run manifest, canonical-agent, reference, and temporary
                symlink-escape fixtures under
                scripts/fixtures/validate-framework/.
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

# ------------------------------------------------------------------------------
# Manifest parsing and tracked-path validation
# ------------------------------------------------------------------------------

collect_tracked_paths() {
  local root_dir="$1"
  local out_file="$2"
  local nul_file="$TMP_DIR/tracked.nul"
  local path

  if ! git -C "$root_dir" ls-files -z > "$nul_file" 2>"$TMP_DIR/git-ls-files.err"; then
    fail "cannot read tracked files with git ls-files -z in $root_dir: $(cat "$TMP_DIR/git-ls-files.err" 2>/dev/null || true)"
    return 1
  fi

  : > "$out_file"
  while IFS= read -r -d '' path; do
    # Fail closed on paths that cannot be represented safely in the normalized
    # one-path-per-line list (a newline would otherwise split one tracked path
    # into multiple candidate manifest lines).
    case "$path" in
      *$'\n'*|*$'\r'*)
        fail "tracked path contains a newline or carriage return and cannot be validated safely: $(printf '%q' "$path")"
        return 1
        ;;
    esac
    printf '%s\n' "$path" >> "$out_file"
  done < "$nul_file"
  LC_ALL=C sort "$out_file" -o "$out_file"
  return 0
}

parse_manifest() {
  local manifest_file="$1"
  local label="$2"
  local exact_file="$TMP_DIR/manifest_exacts.txt"
  local prefix_file="$TMP_DIR/manifest_prefixes.txt"
  local line lineno=0 kind path reason ep pp approved matched

  : > "$exact_file"
  : > "$prefix_file"

  while IFS= read -r line || [[ -n "$line" ]]; do
    lineno=$((lineno + 1))
    case "$line" in
      '#'*) continue ;;
    esac
    case "$line" in
      *[![:space:]]*) ;;
      *) continue ;;
    esac

    if [[ "$line" == "exact" || "$line" == exact\ * ]]; then
      kind=exact
      if [[ "$line" == "exact" ]]; then
        path=""
      else
        path="${line#exact }"
      fi
    elif [[ "$line" == "prefix" || "$line" == prefix\ * ]]; then
      kind=prefix
      if [[ "$line" == "prefix" ]]; then
        path=""
      else
        path="${line#prefix }"
      fi
    else
      fail "$label:$lineno: malformed manifest entry (expected 'exact <path>' or 'prefix <directory/>'): $line"
      continue
    fi

    reason=""
    if [[ -z "$path" ]]; then
      reason="empty path"
    elif [[ "$path" == *[[:space:]]* ]]; then
      reason="whitespace is not allowed in path"
    elif [[ "$path" == /* ]]; then
      reason="absolute path is not allowed"
    fi
    if [[ -z "$reason" ]]; then
      case "$path" in
        *\\*) reason="backslash is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$path" in
        *'//'*) reason="empty path segment is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$path" in
        *'*'*|*'?'*|*'['*|*']'*|*'{'*|*'}'*) reason="wildcard or glob pattern is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$path" in
        *'<'*|*'>'*) reason="placeholder angle brackets are not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$path" in
        *'|'*) reason="pipe is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      if ! printf '%s\n' "$path" | LC_ALL=C grep -Eq '^[A-Za-z0-9._/-]+$'; then
        reason="path contains invalid characters"
      fi
    fi
    if [[ -z "$reason" ]]; then
      case "/$path/" in
        */./*) reason="dot segment is not allowed" ;;
        */../*) reason="path traversal (.. segment) is not allowed" ;;
      esac
    fi
    if [[ "$kind" == "exact" && -z "$reason" ]]; then
      case "$path" in
        */) reason="exact entry must not end with a trailing slash" ;;
      esac
    fi
    if [[ "$kind" == "prefix" && -z "$reason" ]]; then
      case "$path" in
        */) ;;
        *) reason="prefix entry must end with a trailing slash" ;;
      esac
    fi
    if [[ -n "$reason" ]]; then
      fail "$label:$lineno: malformed $kind entry '$path': $reason"
      continue
    fi

    if [[ "$kind" == "exact" ]]; then
      case "$path" in
        projects/.keep|stations/.keep) ;;
        projects|projects/*)
          fail "$label:$lineno: unauthorized exact entry under projects/ (only projects/.keep is permitted): $path"
          continue
          ;;
        stations|stations/*)
          fail "$label:$lineno: unauthorized exact entry under stations/ (only stations/.keep is permitted): $path"
          continue
          ;;
      esac
      if grep -Fxq -- "$path" "$exact_file"; then
        fail "$label:$lineno: duplicate exact entry: $path"
        continue
      fi
      printf '%s\n' "$path" >> "$exact_file"
    else
      case "$path" in
        .opencode/|.opencode/*|.cursor/|.cursor/*)
          fail "$label:$lineno: prefix for native configuration path is not allowed (enumerate exact entries): $path"
          continue
          ;;
        projects/|projects/*)
          fail "$label:$lineno: prefix for projects/ is not allowed (only exact projects/.keep is permitted): $path"
          continue
          ;;
        stations/|stations/*)
          fail "$label:$lineno: prefix for stations/ is not allowed (only exact stations/.keep is permitted): $path"
          continue
          ;;
      esac
      matched=0
      for approved in $APPROVED_PREFIXES; do
        if [[ "$path" == "$approved" ]]; then
          matched=1
          break
        fi
      done
      if [[ "$matched" -eq 0 ]]; then
        fail "$label:$lineno: prefix is outside approved framework directories ($APPROVED_PREFIXES): $path"
        continue
      fi
      if grep -Fxq -- "$path" "$prefix_file"; then
        fail "$label:$lineno: duplicate prefix entry: $path"
        continue
      fi
      printf '%s\n' "$path" >> "$prefix_file"
    fi
  done < "$manifest_file"

  # Overlap detection runs after parsing so entry order does not matter.
  if [[ -s "$exact_file" && -s "$prefix_file" ]]; then
    while IFS= read -r ep; do
      while IFS= read -r pp; do
        case "$ep" in
          "$pp"*) fail "$label: exact entry '$ep' overlaps prefix entry '$pp'" ;;
        esac
      done < "$prefix_file"
    done < "$exact_file"
  fi
}

validate_manifest_with_tracked_file() {
  local manifest_file="$1"
  local tracked_file="$2"
  local label="$3"
  local exact_file="$TMP_DIR/manifest_exacts.txt"
  local prefix_file="$TMP_DIR/manifest_prefixes.txt"
  local path pp ep matched

  if [[ ! -f "$manifest_file" ]]; then
    fail "$label: manifest file does not exist"
    return 1
  fi
  if [[ ! -f "$tracked_file" ]]; then
    fail "$label: tracked path list does not exist"
    return 1
  fi

  parse_manifest "$manifest_file" "$label"

  # Dedicated workspace exclusion checks run BEFORE general manifest matching:
  # only projects/.keep and stations/.keep are permitted under their trees.
  while IFS= read -r path || [[ -n "$path" ]]; do
    [[ -z "$path" ]] && continue
    if [[ "$path" == projects/* && "$path" != "projects/.keep" ]]; then
      fail "$label: tracked path under projects/ is not allowed (only projects/.keep is permitted): $path"
    fi
    if [[ "$path" == stations/* && "$path" != "stations/.keep" ]]; then
      fail "$label: tracked path under stations/ is not allowed (only stations/.keep is permitted): $path"
    fi
  done < "$tracked_file"

  # Every tracked path must match an exact entry or an approved prefix entry.
  while IFS= read -r path || [[ -n "$path" ]]; do
    [[ -z "$path" ]] && continue
    if [[ "$path" == projects/* && "$path" != "projects/.keep" ]]; then
      continue
    fi
    if [[ "$path" == stations/* && "$path" != "stations/.keep" ]]; then
      continue
    fi
    matched=0
    if grep -Fxq -- "$path" "$exact_file"; then
      matched=1
    else
      while IFS= read -r pp; do
        [[ -z "$pp" ]] && continue
        case "$path" in
          "$pp"*) matched=1; break ;;
        esac
      done < "$prefix_file"
    fi
    if [[ "$matched" -eq 0 ]]; then
      case "$path" in
        .opencode/*|.cursor/*)
          fail "$label: unexpected tracked native configuration path not enumerated as exact: $path"
          ;;
        */*)
          fail "$label: tracked path is not matched by any approved manifest rule: $path"
          ;;
        *)
          fail "$label: unapproved tracked root file: $path"
          ;;
      esac
    fi
  done < "$tracked_file"

  # Every exact entry must exist in the tracked set.
  while IFS= read -r ep || [[ -n "$ep" ]]; do
    [[ -z "$ep" ]] && continue
    if ! grep -Fxq -- "$ep" "$tracked_file"; then
      fail "$label: manifest exact entry is not tracked: $ep"
    fi
  done < "$exact_file"

  if [[ "$ERRORS" -gt 0 ]]; then
    return 1
  fi
  return 0
}

validate_manifest_repository() {
  local root_dir="$1"
  local manifest_file="$root_dir/scripts/framework-root-manifest.txt"
  local tracked_file="$TMP_DIR/tracked.txt"

  if [[ ! -f "$manifest_file" ]]; then
    fail "scripts/framework-root-manifest.txt: manifest file does not exist"
    return 1
  fi
  if ! collect_tracked_paths "$root_dir" "$tracked_file"; then
    return 1
  fi
  validate_manifest_with_tracked_file "$manifest_file" "$tracked_file" "scripts/framework-root-manifest.txt"
}

# ------------------------------------------------------------------------------
# Canonical agent checks (frontmatter boundary and platform-key boundary only)
# ------------------------------------------------------------------------------

validate_canonical_agent_file() {
  local file="$1"
  local label="$2"
  local first_line=""
  local normalized_line=""
  local bom
  local line lineno=0 key

  if [[ ! -f "$file" ]]; then
    fail "$label: canonical agent file does not exist"
    return 1
  fi

  # Normalize the first physical line before checking frontmatter: strip a
  # leading UTF-8 BOM and trailing CR/whitespace so CRLF or BOM-prefixed YAML
  # frontmatter fails closed. Later horizontal rules remain body content.
  bom="$(printf '\357\273\277')"
  IFS= read -r first_line < "$file" || true
  normalized_line="$first_line"
  if [[ "${normalized_line#"$bom"}" != "$normalized_line" ]]; then
    normalized_line="${normalized_line#"$bom"}"
  fi
  normalized_line="${normalized_line%$'\r'}"
  while [[ "$normalized_line" == *[[:space:]] ]]; do
    normalized_line="${normalized_line%?}"
  done
  if [[ "$normalized_line" == "---" ]]; then
    fail "$label: canonical agent must not start with YAML frontmatter (--- on first line)"
  fi

  # Only platform-specific keys at line start fail; horizontal rules later in
  # the body are ordinary Markdown and are not frontmatter.
  while IFS= read -r line || [[ -n "$line" ]]; do
    lineno=$((lineno + 1))
    case "$line" in
      mode:*|permissions:*|model:*|readonly:*|tools:*)
        key="${line%%:*}"
        fail "$label:$lineno: canonical agent contains platform-specific key '$key:' at line start"
        ;;
    esac
  done < "$file"

  if [[ "$ERRORS" -gt 0 ]]; then
    return 1
  fi
  return 0
}

validate_canonical_agents() {
  local root_dir="$1"
  local file rel found=0

  shopt -s nullglob
  for file in "$root_dir"/agents/*/*.md; do
    found=$((found + 1))
    rel="${file#"$root_dir"/}"
    validate_canonical_agent_file "$file" "$rel" || true
  done
  shopt -u nullglob

  if [[ "$found" -eq 0 ]]; then
    fail "no canonical agent files found under agents/*/*.md"
  fi

  if [[ "$ERRORS" -gt 0 ]]; then
    return 1
  fi
  return 0
}

# ------------------------------------------------------------------------------
# Fixed cross-document reference validation
# ------------------------------------------------------------------------------

# Extract candidate references from Markdown link targets and backtick-quoted
# path candidates. Ordinary prose and fenced code blocks are ignored. Candidate
# extraction is intentionally narrow: concrete path candidates under the four
# permitted framework directories with an allowed extension (optionally followed
# by a fragment/query that validation then checks). Wildcard patterns are not
# concrete path candidates, so documentation examples such as install globs do
# not produce false positives.
# Output: <line-number><TAB><raw-reference>
extract_references() {
  local file="$1"
  awk '
    function is_candidate(token) {
      if (token == "") return 0
      if (token ~ /\*/) return 0
      # Concrete path candidates under permitted directories, including
      # optional leading slash (rejected as absolute) and optional trailing
      # slash (rejected as malformed).
      if (token ~ /^\/?(skills|docs|scripts|adapters)\/.*\.(md|sh|json|txt)\/?([?#].*)?$/) return 1
      # Unsafe command/option prefixes are extracted so validation rejects
      # them instead of silently skipping them.
      if (token ~ /^[-$>!@~]\/?(skills|docs|scripts|adapters)\/.*\.(md|sh|json|txt)\/?([?#].*)?$/) return 1
      return 0
    }
    BEGIN { in_fence = 0 }
    {
      line = $0
      if (line ~ /^[[:space:]]*(```|~~~)/) { in_fence = !in_fence; next }
      if (in_fence) next

      # Markdown link targets: [text](target).
      rest = line
      while (match(rest, /\]\([^)]*\)/)) {
        target = substr(rest, RSTART + 2, RLENGTH - 3)
        rest = substr(rest, RSTART + RLENGTH)
        sub(/^[[:space:]]+/, "", target)
        sub(/[[:space:]]+$/, "", target)
        if (is_candidate(target)) printf "%d\t%s\n", NR, target
      }

      # Backtick-quoted path candidates.
      rest = line
      while (match(rest, /`[^`]*`/)) {
        token = substr(rest, RSTART + 1, RLENGTH - 2)
        rest = substr(rest, RSTART + RLENGTH)
        if (is_candidate(token)) printf "%d\t%s\n", NR, token
      }
    }
  ' "$file"
}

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

validate_reference_file() {
  local root_dir="$1"
  local rel_file="$2"
  local label="$3"
  local file="$root_dir/$rel_file"
  local root_real top_real top_dir target resolved top
  local lineno rawref ref original_ref reason base frag lower_ref

  if [[ ! -f "$file" ]]; then
    fail "$label: file does not exist"
    return 1
  fi
  if ! root_real="$(cd -P "$root_dir" 2>/dev/null && pwd -P)"; then
    fail "$label: cannot resolve repository root: $root_dir"
    return 1
  fi

  while IFS=$'\t' read -r lineno rawref; do
    [[ -z "$rawref" ]] && continue
    original_ref="$rawref"
    ref="$rawref"
    reason=""

    # Query strings are never valid in framework path references.
    case "$ref" in
      *'?'*) reason="query string is not allowed" ;;
    esac

    # Valid plain Markdown fragments are stripped; malformed fragments fail.
    if [[ -z "$reason" ]]; then
      case "$ref" in
        *'#'*)
          base="${ref%%#*}"
          frag="${ref#*#}"
          if [[ -z "$frag" ]]; then
            reason="empty fragment is not allowed"
          elif ! printf '%s\n' "$frag" | LC_ALL=C grep -Eq '^[A-Za-z0-9][A-Za-z0-9_-]*$'; then
            reason="invalid fragment is not allowed"
          else
            ref="$base"
          fi
          ;;
      esac
    fi

    if [[ -z "$reason" ]]; then
      case "$ref" in
        *://*) reason="unsupported URL scheme is not allowed" ;;
        *:*) reason="unsupported URL scheme or colon prefix is not allowed" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      case "$ref" in
        -*) reason="command or option prefix is not allowed" ;;
        '$'*|'>'*|'!'*|'@'*|'~'*) reason="command prefix is not allowed" ;;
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

    # Normalize/contain: only relative paths under the permitted directories with
    # an approved extension and characters are accepted.
    if [[ -z "$reason" ]]; then
      case "$ref" in
        skills/*|docs/*|scripts/*|adapters/*) ;;
        *) reason="path is outside permitted directories (skills/, docs/, scripts/, adapters/)" ;;
      esac
    fi
    if [[ -z "$reason" ]]; then
      if ! printf '%s\n' "$ref" | LC_ALL=C grep -Eq '^((skills|docs|scripts|adapters)/)[A-Za-z0-9][A-Za-z0-9._/-]*\.(md|sh|json|txt)$'; then
        reason="path contains invalid characters or segments"
      fi
    fi

    if [[ -n "$reason" ]]; then
      fail "$label:$lineno: reference '$original_ref': $reason"
      continue
    fi

    target="$root_dir/$ref"

    # docs/metrics.md is the sole declared optional framework reference; it is
    # checked only when present.
    if [[ "$ref" == "docs/metrics.md" && ! -e "$target" ]]; then
      continue
    fi
    if [[ ! -e "$target" ]]; then
      fail "$label:$lineno: reference '$original_ref': referenced file does not exist"
      continue
    fi
    if [[ ! -f "$target" ]]; then
      fail "$label:$lineno: reference '$original_ref': referenced target is not a regular file"
      continue
    fi

    # Symlink containment: resolved target must stay inside the repository root
    # and inside the same permitted top-level directory. A permitted top-level
    # directory itself must be a real directory, not a symlink.
    top="${ref%%/*}"
    top_dir="$root_dir/$top"
    if [[ -L "$top_dir" ]]; then
      fail "$label:$lineno: reference '$original_ref': permitted directory '$top/' must not be a symlink"
      continue
    fi
    if ! top_real="$(cd -P "$top_dir" 2>/dev/null && pwd -P)"; then
      fail "$label:$lineno: reference '$original_ref': permitted directory '$top/' cannot be resolved"
      continue
    fi
    if [[ "$top_real" != "$root_real/$top" ]]; then
      fail "$label:$lineno: reference '$original_ref': permitted directory '$top/' does not resolve inside repository root"
      continue
    fi
    if ! resolved="$(resolve_physical_path "$target")"; then
      fail "$label:$lineno: reference '$original_ref': symlink target cannot be resolved"
      continue
    fi
    case "$resolved" in
      "$root_real"/*) ;;
      *)
        fail "$label:$lineno: reference '$original_ref': symlink escapes repository root"
        continue
        ;;
    esac
    case "$resolved" in
      "$top_real"/*) ;;
      *)
        fail "$label:$lineno: reference '$original_ref': symlink escapes permitted directory ($top/)"
        continue
        ;;
    esac
  done < <(extract_references "$file")

  if [[ "$ERRORS" -gt 0 ]]; then
    return 1
  fi
  return 0
}

validate_fixed_references() {
  local root_dir="$1"
  local rel

  for rel in $FIXED_REF_FILES; do
    validate_reference_file "$root_dir" "$rel" "$rel" || true
  done
  if [[ -f "$root_dir/docs/metrics.md" ]]; then
    validate_reference_file "$root_dir" "docs/metrics.md" "docs/metrics.md" || true
  fi

  if [[ "$ERRORS" -gt 0 ]]; then
    return 1
  fi
  return 0
}

# ------------------------------------------------------------------------------
# Self-test fixtures
# ------------------------------------------------------------------------------

run_manifest_case() {
  local name="$1"
  local expectation="$2"
  local manifest_file="$3"
  local tracked_file="$4"
  local expected_reason="${5:-}"
  local output status

  if output="$( ( ERRORS=0; validate_manifest_with_tracked_file "$manifest_file" "$tracked_file" "manifest-self-test" ) 2>&1 )"; then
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

run_agent_case() {
  local name="$1"
  local expectation="$2"
  local file="$3"
  local expected_reason="${4:-}"
  local output status

  if output="$( ( ERRORS=0; validate_canonical_agent_file "$file" "agent-self-test" ) 2>&1 )"; then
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

run_reference_case() {
  local name="$1"
  local expectation="$2"
  local root_dir="$3"
  local rel_file="$4"
  local expected_reason="${5:-}"
  local output status

  if output="$( ( ERRORS=0; validate_reference_file "$root_dir" "$rel_file" "$rel_file" ) 2>&1 )"; then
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

run_tracked_collect_case() {
  local name="$1"
  local expectation="$2"
  local root_dir="$3"
  local out_file="$4"
  local expected_reason="${5:-}"
  local output status

  if output="$( ( ERRORS=0; collect_tracked_paths "$root_dir" "$out_file" ) 2>&1 )"; then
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

write_tracked_file() {
  local out="$1"
  shift
  local entry
  : > "$out"
  for entry in "$@"; do
    printf '%s\n' "$entry" >> "$out"
  done
  LC_ALL=C sort "$out" -o "$out"
}

write_valid_tracked_list() {
  local out="$1"
  shift
  write_tracked_file "$out" \
    "AGENTS.md" \
    "README.md" \
    "projects/.keep" \
    "stations/.keep" \
    ".opencode/agents/project-coordinator.md" \
    ".opencode/modes/level-0-free.json" \
    ".cursor/rules/ai-engineering-core.mdc" \
    ".cursor/agents/project-coordinator.md" \
    "scripts/example.sh" \
    "docs/example.md" \
    "skills/backend/example.md" \
    "agents/meta/example.md" \
    "workflows/example.md" \
    "adapters/README.md" \
    ".github/workflows/root.yml" \
    "$@"
}

write_reference_fixture() {
  local path="$1"
  local ref="$2"
  {
    printf '# Symlink fixture\n\n'
    printf 'See [target](%s).\n' "$ref"
  } > "$path"
}

run_self_test() {
  local fixture_dir="$ROOT_DIR/$FIXTURE_REL_DIR"
  local tracked="$TMP_DIR/selftest-tracked.txt"
  local case_root posix_target newline_repo bad_path

  if [[ ! -d "$fixture_dir" ]]; then
    fail "fixture directory does not exist: $FIXTURE_REL_DIR"
    return
  fi

  # --- Manifest fixtures -----------------------------------------------------
  write_valid_tracked_list "$tracked"
  run_manifest_case "manifest-valid" "pass" "$fixture_dir/manifest-valid.fixture" "$tracked"

  write_tracked_file "$tracked" "AGENTS.md"
  run_manifest_case "manifest-missing-exact" "fail" "$fixture_dir/manifest-missing-exact.fixture" "$tracked" "manifest exact entry is not tracked"

  write_valid_tracked_list "$tracked" "UNEXPECTED_ROOT.md"
  run_manifest_case "manifest-unexpected-root-file" "fail" "$fixture_dir/manifest-valid.fixture" "$tracked" "unapproved tracked root file"

  write_valid_tracked_list "$tracked" "standards/notes.md"
  run_manifest_case "manifest-unexpected-root-directory" "fail" "$fixture_dir/manifest-valid.fixture" "$tracked" "not matched by any approved manifest rule"

  write_valid_tracked_list "$tracked" ".opencode/agents/new-role.md"
  run_manifest_case "manifest-unexpected-native-path" "fail" "$fixture_dir/manifest-valid.fixture" "$tracked" "unexpected tracked native configuration path"

  write_valid_tracked_list "$tracked" ".cursor/agents/new-role.md"
  run_manifest_case "manifest-unexpected-cursor-native-path" "fail" "$fixture_dir/manifest-valid.fixture" "$tracked" "unexpected tracked native configuration path"

  write_tracked_file "$tracked" "AGENTS.md"
  run_manifest_case "manifest-duplicate-exact" "fail" "$fixture_dir/manifest-duplicate-exact.fixture" "$tracked" "duplicate exact entry"

  write_tracked_file "$tracked" "docs/example.md"
  run_manifest_case "manifest-duplicate-prefix" "fail" "$fixture_dir/manifest-duplicate-prefix.fixture" "$tracked" "duplicate prefix entry"

  write_tracked_file "$tracked" "docs/README.md"
  run_manifest_case "manifest-overlap" "fail" "$fixture_dir/manifest-overlap.fixture" "$tracked" "overlaps prefix entry"

  write_tracked_file "$tracked"
  run_manifest_case "manifest-malformed-type" "fail" "$fixture_dir/manifest-malformed-type.fixture" "$tracked" "malformed manifest entry"
  run_manifest_case "manifest-malformed-empty" "fail" "$fixture_dir/manifest-malformed-empty.fixture" "$tracked" "empty path"
  run_manifest_case "manifest-malformed-prefix-no-slash" "fail" "$fixture_dir/manifest-malformed-prefix-no-slash.fixture" "$tracked" "prefix entry must end with a trailing slash"
  run_manifest_case "manifest-malformed-absolute" "fail" "$fixture_dir/manifest-malformed-absolute.fixture" "$tracked" "absolute path"
  run_manifest_case "manifest-malformed-trailing-slash" "fail" "$fixture_dir/manifest-malformed-trailing-slash.fixture" "$tracked" "trailing slash"
  run_manifest_case "manifest-malformed-dot-segment" "fail" "$fixture_dir/manifest-malformed-dot-segment.fixture" "$tracked" "dot segment"
  run_manifest_case "manifest-malformed-empty-segment" "fail" "$fixture_dir/manifest-malformed-empty-segment.fixture" "$tracked" "empty path segment"
  run_manifest_case "manifest-malformed-backslash" "fail" "$fixture_dir/manifest-malformed-backslash.fixture" "$tracked" "backslash"
  run_manifest_case "manifest-malformed-placeholder" "fail" "$fixture_dir/manifest-malformed-placeholder.fixture" "$tracked" "placeholder"
  run_manifest_case "manifest-malformed-pipe" "fail" "$fixture_dir/manifest-malformed-pipe.fixture" "$tracked" "pipe"
  run_manifest_case "manifest-malformed-invalid-chars" "fail" "$fixture_dir/manifest-malformed-invalid-chars.fixture" "$tracked" "invalid characters"
  run_manifest_case "manifest-malformed-glob" "fail" "$fixture_dir/manifest-malformed-glob.fixture" "$tracked" "glob pattern"
  run_manifest_case "manifest-malformed-whitespace" "fail" "$fixture_dir/manifest-malformed-whitespace.fixture" "$tracked" "whitespace"
  run_manifest_case "manifest-malformed-traversal" "fail" "$fixture_dir/manifest-malformed-traversal.fixture" "$tracked" "path traversal"
  run_manifest_case "manifest-prefix-unapproved" "fail" "$fixture_dir/manifest-prefix-unapproved.fixture" "$tracked" "outside approved framework directories"
  run_manifest_case "manifest-prefix-native" "fail" "$fixture_dir/manifest-prefix-native.fixture" "$tracked" "native configuration path is not allowed"
  run_manifest_case "manifest-prefix-cursor" "fail" "$fixture_dir/manifest-prefix-cursor.fixture" "$tracked" "native configuration path is not allowed"
  run_manifest_case "manifest-prefix-projects" "fail" "$fixture_dir/manifest-prefix-projects.fixture" "$tracked" "prefix for projects/ is not allowed"
  run_manifest_case "manifest-prefix-stations" "fail" "$fixture_dir/manifest-prefix-stations.fixture" "$tracked" "prefix for stations/ is not allowed"

  write_tracked_file "$tracked" "projects/.keep"
  run_manifest_case "manifest-projects-keep-exception" "pass" "$fixture_dir/manifest-projects-exact.fixture" "$tracked"

  write_tracked_file "$tracked" "projects/.keep" "projects/other/file.txt"
  run_manifest_case "manifest-projects-unauthorized-tracked" "fail" "$fixture_dir/manifest-projects-exact.fixture" "$tracked" "tracked path under projects/ is not allowed"

  write_tracked_file "$tracked" "projects/other/file.md"
  run_manifest_case "manifest-projects-unauthorized-exact" "fail" "$fixture_dir/manifest-projects-exact-unauthorized.fixture" "$tracked" "unauthorized exact entry under projects/"

  write_tracked_file "$tracked" "stations/.keep"
  run_manifest_case "manifest-stations-keep-exception" "pass" "$fixture_dir/manifest-stations-exact.fixture" "$tracked"

  write_tracked_file "$tracked" "stations/.keep" "stations/other/file.txt"
  run_manifest_case "manifest-stations-unauthorized-tracked" "fail" "$fixture_dir/manifest-stations-exact.fixture" "$tracked" "tracked path under stations/ is not allowed"

  write_tracked_file "$tracked" "stations/other/file.md"
  run_manifest_case "manifest-stations-unauthorized-exact" "fail" "$fixture_dir/manifest-stations-exact-unauthorized.fixture" "$tracked" "unauthorized exact entry under stations/"

  # --- Canonical agent fixtures ---------------------------------------------
  run_agent_case "canonical-agent-valid" "pass" "$fixture_dir/canonical-agent-valid.fixture"
  run_agent_case "canonical-agent-frontmatter" "fail" "$fixture_dir/canonical-agent-frontmatter.fixture" "YAML frontmatter"
  run_agent_case "canonical-agent-crlf-frontmatter" "fail" "$fixture_dir/canonical-agent-crlf-frontmatter.fixture" "YAML frontmatter"
  run_agent_case "canonical-agent-bom-frontmatter" "fail" "$fixture_dir/canonical-agent-bom-frontmatter.fixture" "YAML frontmatter"
  run_agent_case "canonical-agent-platform-key" "fail" "$fixture_dir/canonical-agent-platform-key.fixture" "platform-specific key"

  # --- Reference fixtures ----------------------------------------------------
  run_reference_case "reference-valid" "pass" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-valid.fixture"
  run_reference_case "reference-prose-fences" "pass" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-prose-fences.fixture"
  run_reference_case "reference-out-of-scope" "pass" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-out-of-scope.fixture"
  run_reference_case "reference-missing" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-missing.fixture" "does not exist"
  run_reference_case "reference-malformed" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-malformed.fixture" "whitespace"
  run_reference_case "reference-pipe" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-pipe.fixture" "pipe"
  run_reference_case "reference-absolute" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-absolute.fixture" "absolute path"
  run_reference_case "reference-command-option-prefix" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-command-option-prefix.fixture" "command or option prefix"
  run_reference_case "reference-command-prefix" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-command-prefix.fixture" "command prefix"
  run_reference_case "reference-scheme" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-scheme.fixture" "unsupported URL scheme"
  run_reference_case "reference-colon" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-colon.fixture" "colon prefix"
  run_reference_case "reference-backslash" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-backslash.fixture" "backslash"
  run_reference_case "reference-placeholder" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-placeholder.fixture" "placeholder"
  run_reference_case "reference-glob-bracket" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-glob-bracket.fixture" "glob or bracket"
  run_reference_case "reference-invalid-characters" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-invalid-characters.fixture" "invalid characters or segments"
  run_reference_case "reference-dot-segment" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-dot-segment.fixture" "dot segment"
  run_reference_case "reference-empty-segment" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-empty-segment.fixture" "empty path segment"
  run_reference_case "reference-trailing-slash" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-trailing-slash.fixture" "trailing slash"
  run_reference_case "reference-traversal" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-traversal.fixture" "path traversal"
  run_reference_case "reference-encoded-traversal" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-encoded-traversal.fixture" "percent-encoded traversal"
  run_reference_case "reference-query" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-query.fixture" "query string"
  run_reference_case "reference-empty-fragment" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-empty-fragment.fixture" "empty fragment"
  run_reference_case "reference-invalid-fragment" "fail" "$ROOT_DIR" "$FIXTURE_REL_DIR/reference-invalid-fragment.fixture" "invalid fragment"

  # --- Temporary non-regular target (directory) case ------------------------
  case_root="$TMP_DIR/reference-directory-root"
  mkdir -p "$case_root/docs/not-regular.md"
  cp "$fixture_dir/reference-directory-target.fixture" "$case_root/docs/fixture.fixture"
  run_reference_case "reference-directory-target" "fail" "$case_root" "docs/fixture.fixture" "not a regular file"

  # --- Temporary tracked-path newline framing case --------------------------
  newline_repo="$TMP_DIR/newline-tracked-repo"
  mkdir -p "$newline_repo/docs"
  if git init -q "$newline_repo" >/dev/null 2>&1; then
    printf 'ok\n' > "$newline_repo/docs/ok.md"
    bad_path="$newline_repo/docs/evil"$'\n'"AGENTS.md"
    printf 'evil\n' > "$bad_path"
    if git -C "$newline_repo" add -A >/dev/null 2>&1; then
      run_tracked_collect_case "tracked-path-newline-rejected" "fail" "$newline_repo" "$TMP_DIR/newline-tracked-out.txt" "newline or carriage return"
    else
      fail "self-test setup: could not add newline-containing tracked path in temporary git repository"
    fi
  else
    fail "self-test setup: could not initialize temporary git repository for newline path check"
  fi

  # --- Temporary symlink escape cases ---------------------------------------
  case_root="$TMP_DIR/symlink-root-outside"
  mkdir -p "$case_root/docs" "$TMP_DIR/symlink-outside"
  printf '# Outside target\n' > "$TMP_DIR/symlink-outside/target.md"
  ln -s "$TMP_DIR/symlink-outside/target.md" "$case_root/docs/escape.md"
  write_reference_fixture "$case_root/docs/fixture.fixture" "docs/escape.md"
  run_reference_case "symlink-escape-root" "fail" "$case_root" "docs/fixture.fixture" "escapes repository root"

  case_root="$TMP_DIR/symlink-root-permitted"
  mkdir -p "$case_root/docs" "$case_root/agents"
  printf '# Agent target\n' > "$case_root/agents/target.md"
  posix_target="$case_root/agents/target.md"
  ln -s "$posix_target" "$case_root/docs/escape.md"
  write_reference_fixture "$case_root/docs/fixture.fixture" "docs/escape.md"
  run_reference_case "symlink-escape-permitted" "fail" "$case_root" "docs/fixture.fixture" "escapes permitted directory"

  case_root="$TMP_DIR/symlink-root-top"
  mkdir -p "$case_root/real-docs"
  printf '# Target\n' > "$case_root/real-docs/target.md"
  ln -s "$case_root/real-docs" "$case_root/docs"
  write_reference_fixture "$case_root/fixture.fixture" "docs/target.md"
  run_reference_case "symlinked-permitted-directory" "fail" "$case_root" "fixture.fixture" "must not be a symlink"

  if [[ "$ERRORS" -eq 0 ]]; then
    printf '\nFramework validator self-test PASSED.\n'
  fi
}

run_default_validation() {
  local before

  before=$ERRORS
  validate_canonical_agents "$ROOT_DIR" || true
  if [[ "$ERRORS" -eq "$before" ]]; then
    pass "canonical agent definitions have no frontmatter or platform keys"
  fi

  before=$ERRORS
  validate_manifest_repository "$ROOT_DIR" || true
  if [[ "$ERRORS" -eq "$before" ]]; then
    pass "tracked paths match scripts/framework-root-manifest.txt"
  fi

  before=$ERRORS
  validate_fixed_references "$ROOT_DIR" || true
  if [[ "$ERRORS" -eq "$before" ]]; then
    pass "fixed framework document references resolve"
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
    run_default_validation
    ;;
  *)
    printf 'Unknown argument: %s\n\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nFramework validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi

printf '\nFramework validation PASSED.\n'
