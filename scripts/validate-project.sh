#!/usr/bin/env bash
# Validates project-level AGENTS.md inheritance and relative file references.
#
# Usage:
#   scripts/validate-project.sh [project-dir ...]
#
# When called with no arguments, checks every existing projects/*/ directory.
# If no project directories exist, exits 0 with a clear message so CI does not fail.
#
# Zero external dependencies beyond bash (3.2+) and standard POSIX utilities so it
# runs identically on macOS and ubuntu-latest.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_AGENTS="$ROOT_DIR/AGENTS.md"

ERRORS=0
CHECKED=0

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  ERRORS=$((ERRORS + 1))
}

# Resolve a file path to its canonical physical path if it exists.
resolve_path() {
  local target="$1"
  if [[ -d "$target" ]]; then
    (cd "$target" 2>/dev/null && pwd -P)
  elif [[ -e "$target" ]]; then
    local dir base
    dir="$(dirname "$target")"
    base="$(basename "$target")"
    printf '%s/%s\n' "$(cd "$dir" 2>/dev/null && pwd -P)" "$base"
  else
    return 1
  fi
}

ROOT_AGENTS_REAL="$(resolve_path "$ROOT_AGENTS" || printf '%s' "$ROOT_AGENTS")"

# Extract relative markdown link targets: [text](target)
extract_markdown_links() {
  local file="$1"
  awk '
    {
      line = $0
      while (match(line, /\]\([^)]+\)/)) {
        raw = substr(line, RSTART + 2, RLENGTH - 3)
        line = substr(line, RSTART + RLENGTH)
        # Strip leading/trailing whitespace
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", raw)
        # Strip optional angle brackets
        if (substr(raw, 1, 1) == "<" && substr(raw, length(raw), 1) == ">") {
          raw = substr(raw, 2, length(raw) - 2)
        }
        # Strip optional title after whitespace
        sub(/[[:space:]].*$/, "", raw)
        # Strip fragment and query string
        sub(/#.*$/, "", raw)
        sub(/\?.*$/, "", raw)
        if (raw == "") continue
        if (raw ~ /^(https?:|mailto:|ftp:|tel:|#)/) continue
        if (substr(raw, 1, 1) == "/") continue
        print raw
      }
    }
  ' "$file" | sort -u
}

# Extract backtick-quoted spans that look like repo-relative file paths.
extract_backtick_paths() {
  local file="$1"
  awk '
    {
      line = $0
      while (match(line, /`[^`]+`/)) {
        raw = substr(line, RSTART + 1, RLENGTH - 2)
        line = substr(line, RSTART + RLENGTH)
        if (raw == "") continue
        # Ignore commands, globs, placeholders, URLs, absolute paths, and directories
        if (raw ~ /[[:space:]]/) continue
        if (raw ~ /[*<>|]/) continue
        if (raw ~ /^(https?:|mailto:|ftp:|\/|-|\$|@)/) continue
        if (substr(raw, length(raw), 1) == "/") continue
        # Strip fragment if present
        sub(/#.*$/, "", raw)
        if (raw == "") continue
        # Must contain a slash and a file extension (e.g. dir/file.md, ../../AGENTS.md)
        if (raw ~ /\// && raw ~ /\.[A-Za-z0-9]{1,10}$/) {
          print raw
        }
      }
    }
  ' "$file" | sort -u
}

validate_project() {
  local project_dir="$1"
  local project_real project_label agents_file

  if [[ ! -d "$project_dir" ]]; then
    fail "Project directory does not exist: $project_dir"
    return
  fi

  project_real="$(resolve_path "$project_dir")"
  case "$project_real" in
    "$ROOT_DIR"/*) project_label="${project_real#"$ROOT_DIR"/}" ;;
    *) project_label="$project_dir" ;;
  esac

  CHECKED=$((CHECKED + 1))
  agents_file="$project_real/AGENTS.md"

  if [[ ! -f "$agents_file" ]]; then
    pass "$project_label: no AGENTS.md present (skipping inheritance preflight)"
    return
  fi

  # 1. Verify AGENTS.md links to the workspace root AGENTS.md by relative path.
  local errors_before=$ERRORS
  local found_root_link=0
  local ref resolved

  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    if resolved="$(resolve_path "$project_real/$ref" 2>/dev/null)"; then
      if [[ "$resolved" == "$ROOT_AGENTS_REAL" ]]; then
        found_root_link=1
        break
      fi
    fi
  done < <(
    {
      extract_markdown_links "$agents_file"
      extract_backtick_paths "$agents_file"
    } | sort -u
  )

  if [[ "$found_root_link" -eq 1 ]]; then
    pass "$project_label/AGENTS.md links to workspace root AGENTS.md"
  else
    fail "$project_label/AGENTS.md must reference workspace root AGENTS.md by relative path (e.g. ../../AGENTS.md)"
  fi

  # 2. Verify every relative file path in markdown links exists on disk.
  errors_before=$ERRORS
  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    if [[ ! -e "$project_real/$ref" ]]; then
      fail "$project_label/AGENTS.md markdown link target does not exist: $ref"
    fi
  done < <(extract_markdown_links "$agents_file")

  # 3. Verify every backtick repo-relative file path exists on disk (project-relative or root-relative).
  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    if [[ ! -e "$project_real/$ref" && ! -e "$ROOT_DIR/$ref" ]]; then
      fail "$project_label/AGENTS.md references non-existent file path: $ref"
    fi
  done < <(extract_backtick_paths "$agents_file")

  if [[ "$ERRORS" -eq "$errors_before" ]]; then
    pass "$project_label/AGENTS.md relative file references exist on disk"
  fi
}

TARGETS=()
if [[ $# -gt 0 ]]; then
  for arg in "$@"; do
    TARGETS+=("$arg")
  done
else
  shopt -s nullglob
  for dir in "$ROOT_DIR"/projects/*/; do
    TARGETS+=("${dir%/}")
  done
  shopt -u nullglob
fi

if [[ ${#TARGETS[@]} -eq 0 ]]; then
  pass "No project directories found under projects/ — skipping project preflight"
  exit 0
fi

for target in "${TARGETS[@]}"; do
  validate_project "$target"
done

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nProject validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi

printf '\nAll project validation checks PASSED (%d project(s)).\n' "$CHECKED"
