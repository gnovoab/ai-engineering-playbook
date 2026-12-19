#!/usr/bin/env bash
# Validates agent definitions, adapter shims, permissions, and roster parity across:
#   - agents/*/*.md (canonical tool-agnostic roles)
#   - .cursor/agents/*.md (Cursor shims)
#   - .opencode/agents/*.md (OpenCode shims)
#   - adapters/claude/CLAUDE.md (Claude adapter)
#   - AGENTS.md (canonical roster)
#
# Zero external dependencies beyond bash (3.2+) and standard POSIX utilities so it
# runs identically on macOS and ubuntu-latest.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

READONLY_REVIEWERS="code-reviewer security-reviewer principal-developer enterprise-reviewer"

# Model-tier allowlists for Cursor subagent shims (kept in sync with adapters/cursor/README.md).
FRONTIER_ROLES="principal-developer enterprise-reviewer security-reviewer architect"
FRONTIER_MODELS="claude-opus-5-5-high"
STANDARD_MODELS="claude-sonnet-5-5-medium"
ECONOMY_MODELS="grok-4.7-low"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

ERRORS=0

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  ERRORS=$((ERRORS + 1))
}

is_readonly_reviewer() {
  local role="$1"
  local r
  for r in $READONLY_REVIEWERS; do
    if [[ "$role" == "$r" ]]; then
      return 0
    fi
  done
  return 1
}

in_word_list() {
  local needle="$1"
  local haystack="$2"
  [[ -z "$needle" ]] && return 1
  local item
  for item in $haystack; do
    if [[ "$needle" == "$item" ]]; then
      return 0
    fi
  done
  return 1
}

is_frontier_role() {
  in_word_list "$1" "$FRONTIER_ROLES"
}

frontmatter_has_key() {
  local file="$1"
  local key="$2"
  extract_frontmatter "$file" | awk -v k="$key" '
    index($0, k ":") == 1 { found = 1; exit }
    END { exit (found ? 0 : 1) }
  '
}

frontmatter_get_value() {
  local file="$1"
  local key="$2"
  extract_frontmatter "$file" | awk -v k="$key" '
    index($0, k ":") == 1 {
      val = substr($0, length(k) + 2)
      sub(/^[[:space:]]+/, "", val)
      sub(/[[:space:]]+$/, "", val)
      print val
      exit
    }
  '
}

extract_frontmatter() {
  awk '
    NR == 1 && $0 == "---" { in_fm = 1; next }
    in_fm && $0 == "---" { exit }
    in_fm { print }
  ' "$1"
}

extract_body() {
  awk '
    NR == 1 && $0 == "---" { in_fm = 1; next }
    in_fm && $0 == "---" { in_fm = 0; next }
    !in_fm { print }
  ' "$1"
}

frontmatter_has_kv() {
  local file="$1"
  local key="$2"
  local val="$3"
  extract_frontmatter "$file" | awk -v k="$key" -v v="$val" '
    {
      line = $0
      sub(/[[:space:]]*$/, "", line)
      if (line == k ": " v) { found = 1; exit }
    }
    END { exit (found ? 0 : 1) }
  '
}

# Strict mode (default): target action must have a wildcard resource "*" deny
# with no later allow/ask rule for that action (last-match-wins). Mode "any"
# retains the non-reviewer check that rejects any deny rule for that action.
opencode_denies_action() {
  local file="$1"
  local target="$2"
  local mode="${3:-strict}"
  extract_frontmatter "$file" | awk -v target="$target" -v mode="$mode" '
    function trim(s) {
      sub(/^[[:space:]]+/, "", s)
      sub(/[[:space:]]+$/, "", s)
      return s
    }
    function strip_quotes(s, first, last) {
      s = trim(s)
      first = substr(s, 1, 1)
      last = substr(s, length(s), 1)
      if (length(s) >= 2 && ((first == "\"" && last == "\"") || (first == SQ && last == SQ))) {
        s = substr(s, 2, length(s) - 2)
      }
      return s
    }
    function reset_item() {
      action = ""; resource = ""; effect = ""
    }
    function finish_item() {
      if (action == "") return
      if (action == target && effect == "deny") {
        any_deny = 1
        if (resource == "*") {
          wildcard_deny = 1
          overridden = 0
        }
      } else if (action == target && (effect == "allow" || effect == "ask") && wildcard_deny) {
        overridden = 1
      }
      reset_item()
    }
    function set_field(text, value) {
      text = trim(text)
      if (text ~ /^action:[[:space:]]*/) {
        value = text
        sub(/^action:[[:space:]]*/, "", value)
        action = strip_quotes(value)
      } else if (text ~ /^resource:[[:space:]]*/) {
        value = text
        sub(/^resource:[[:space:]]*/, "", value)
        resource = strip_quotes(value)
      } else if (text ~ /^effect:[[:space:]]*/) {
        value = text
        sub(/^effect:[[:space:]]*/, "", value)
        effect = strip_quotes(value)
      }
    }
    BEGIN { SQ = sprintf("%c", 39); in_perm = 0 }
    /^permissions:[[:space:]]*$/ {
      if (in_perm) finish_item()
      in_perm = 1
      reset_item()
      next
    }
    in_perm && /^[^[:space:]]/ {
      finish_item()
      in_perm = 0
      next
    }
    in_perm && /^[[:space:]]*-[[:space:]]+/ {
      finish_item()
      line = $0
      sub(/^[[:space:]]*-[[:space:]]+/, "", line)
      set_field(line)
      next
    }
    in_perm && /^[[:space:]]*-[[:space:]]*$/ {
      finish_item()
      next
    }
    in_perm && /^[[:space:]]+(action|resource|effect):[[:space:]]*/ {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      set_field(line)
      next
    }
    END {
      if (in_perm) finish_item()
      if (mode == "any") {
        exit (any_deny ? 0 : 1)
      }
      exit ((wildcard_deny && !overridden) ? 0 : 1)
    }
  '
}

opencode_has_any_deny_action() {
  opencode_denies_action "$1" "$2" "any"
}

# Collect canonical, Cursor, and OpenCode role inventories.
: > "$TMP_DIR/canonical_pairs.txt"
: > "$TMP_DIR/canonical_roles_raw.txt"
: > "$TMP_DIR/cursor_roles.txt"
: > "$TMP_DIR/opencode_roles.txt"

shopt -s nullglob
for path in agents/*/*.md; do
  role="$(basename "$path" .md)"
  printf '%s\t%s\n' "$role" "$path" >> "$TMP_DIR/canonical_pairs.txt"
  printf '%s\n' "$role" >> "$TMP_DIR/canonical_roles_raw.txt"
done

for path in .cursor/agents/*.md; do
  basename "$path" .md >> "$TMP_DIR/cursor_roles.txt"
done

for path in .opencode/agents/*.md; do
  basename "$path" .md >> "$TMP_DIR/opencode_roles.txt"
done
shopt -u nullglob

sort "$TMP_DIR/canonical_roles_raw.txt" > "$TMP_DIR/canonical_roles_sorted.txt"
sort -u "$TMP_DIR/canonical_roles_sorted.txt" > "$TMP_DIR/canonical_roles.txt"
sort -u "$TMP_DIR/cursor_roles.txt" -o "$TMP_DIR/cursor_roles.txt"
sort -u "$TMP_DIR/opencode_roles.txt" -o "$TMP_DIR/opencode_roles.txt"

CANONICAL_COUNT="$(wc -l < "$TMP_DIR/canonical_roles.txt" | tr -d ' ')"
if [[ "$CANONICAL_COUNT" -eq 0 ]]; then
  fail "No canonical agent definitions found under agents/*/*.md"
  exit 1
fi

lookup_canonical_path() {
  local role="$1"
  awk -F'\t' -v r="$role" '$1 == r { print $2; exit }' "$TMP_DIR/canonical_pairs.txt"
}

# ------------------------------------------------------------------------------
# 1. 1:1 parity & no orphans across agents/*/*.md, .cursor/agents/, .opencode/agents/
# ------------------------------------------------------------------------------
DUP_ROLES="$(uniq -d "$TMP_DIR/canonical_roles_sorted.txt" || true)"
if [[ -n "$DUP_ROLES" ]]; then
  while IFS= read -r role; do
    [[ -z "$role" ]] && continue
    fail "Duplicate canonical role ID across stages in agents/: $role"
  done <<< "$DUP_ROLES"
fi

check_parity() {
  local label="$1"
  local list_file="$2"
  local missing extra

  missing="$(comm -23 "$TMP_DIR/canonical_roles.txt" "$list_file")"
  extra="$(comm -13 "$TMP_DIR/canonical_roles.txt" "$list_file")"

  if [[ -n "$missing" ]]; then
    while IFS= read -r role; do
      [[ -z "$role" ]] && continue
      fail "$label missing shim for canonical role: $role"
    done <<< "$missing"
  fi
  if [[ -n "$extra" ]]; then
    while IFS= read -r role; do
      [[ -z "$role" ]] && continue
      fail "$label has orphan shim with no canonical role: $role"
    done <<< "$extra"
  fi
}

ERRORS_BEFORE=$ERRORS
check_parity ".cursor/agents" "$TMP_DIR/cursor_roles.txt"
check_parity ".opencode/agents" "$TMP_DIR/opencode_roles.txt"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "1:1 parity across agents/*/*.md, .cursor/agents/*.md, and .opencode/agents/*.md ($CANONICAL_COUNT roles)"
fi

# ------------------------------------------------------------------------------
# 2. Valid canonical references in every Cursor and OpenCode shim
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
while IFS= read -r role; do
  canonical_path="$(lookup_canonical_path "$role")"
  for shim in ".cursor/agents/${role}.md" ".opencode/agents/${role}.md"; do
    [[ -f "$shim" ]] || continue
    if ! grep -Fq "$canonical_path" "$shim"; then
      fail "$shim does not reference canonical path $canonical_path"
    fi
    # Also ensure every agents/<stage>/<file>.md path mentioned in the shim exists.
    while IFS= read -r ref; do
      [[ -z "$ref" ]] && continue
      if [[ ! -f "$ref" ]]; then
        fail "$shim references non-existent canonical path: $ref"
      fi
    done < <(grep -Eo 'agents/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+\.md' "$shim" | sort -u || true)
  done
done < "$TMP_DIR/canonical_roles.txt"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Valid canonical references in all Cursor and OpenCode shims"
fi

# ------------------------------------------------------------------------------
# 3. Consistent IDs: .cursor/agents/<role>.md has `name: <role>` in frontmatter
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
while IFS= read -r role; do
  shim=".cursor/agents/${role}.md"
  [[ -f "$shim" ]] || continue
  if ! frontmatter_has_kv "$shim" "name" "$role"; then
    fail "$shim frontmatter missing exact 'name: $role'"
  fi
done < "$TMP_DIR/cursor_roles.txt"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Consistent 'name: <role>' frontmatter across all .cursor/agents/*.md shims"
fi

# ------------------------------------------------------------------------------
# 4. Read-only reviewer permissions (and no accidental readonly on non-reviewers)
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
while IFS= read -r role; do
  cursor_shim=".cursor/agents/${role}.md"
  opencode_shim=".opencode/agents/${role}.md"

  if is_readonly_reviewer "$role"; then
    if [[ -f "$cursor_shim" ]] && ! frontmatter_has_kv "$cursor_shim" "readonly" "true"; then
      fail "$cursor_shim must set 'readonly: true' in frontmatter"
    fi
    if [[ -f "$opencode_shim" ]] && ! opencode_denies_action "$opencode_shim" "edit"; then
      fail "$opencode_shim must deny 'edit' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    fi
    if [[ -f "$opencode_shim" ]] && ! opencode_denies_action "$opencode_shim" "shell"; then
      fail "$opencode_shim must deny 'shell' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    fi
  else
    if [[ -f "$cursor_shim" ]] && frontmatter_has_kv "$cursor_shim" "readonly" "true"; then
      fail "$cursor_shim is not a read-only reviewer but sets 'readonly: true'"
    fi
    if [[ -f "$opencode_shim" ]] && opencode_has_any_deny_action "$opencode_shim" "edit"; then
      fail "$opencode_shim is not a read-only reviewer but denies 'edit'"
    fi
    if [[ -f "$opencode_shim" ]] && opencode_has_any_deny_action "$opencode_shim" "shell"; then
      fail "$opencode_shim is not a read-only reviewer but denies 'shell'"
    fi
  fi
done < "$TMP_DIR/canonical_roles.txt"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Read-only reviewer edit and shell denies enforced on the 4 reviewers only (non-reviewers deny neither)"
fi

# ------------------------------------------------------------------------------
# 5. Enterprise Reviewer shell restriction
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
if [[ -f ".opencode/agents/enterprise-reviewer.md" ]]; then
  if ! opencode_denies_action ".opencode/agents/enterprise-reviewer.md" "shell"; then
    fail ".opencode/agents/enterprise-reviewer.md must deny 'shell' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
  fi
fi
if [[ -f ".cursor/agents/enterprise-reviewer.md" ]]; then
  if ! extract_body ".cursor/agents/enterprise-reviewer.md" | grep -Eiq 'must not run shell|do not run shell|no shell'; then
    fail ".cursor/agents/enterprise-reviewer.md must state the no-shell constraint"
  fi
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Enterprise Reviewer shell restriction enforced in Cursor and OpenCode shims"
fi

# ------------------------------------------------------------------------------
# 6. Parent-only coordinator mode and guidance
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
while IFS= read -r role; do
  opencode_shim=".opencode/agents/${role}.md"
  [[ -f "$opencode_shim" ]] || continue
  if [[ "$role" == "project-coordinator" ]]; then
    if ! frontmatter_has_kv "$opencode_shim" "mode" "primary"; then
      fail "$opencode_shim must set 'mode: primary'"
    fi
  else
    if ! frontmatter_has_kv "$opencode_shim" "mode" "subagent"; then
      fail "$opencode_shim must set 'mode: subagent'"
    fi
  fi
done < "$TMP_DIR/opencode_roles.txt"

if [[ -f ".cursor/agents/project-coordinator.md" ]]; then
  if ! grep -iq 'parent-only' ".cursor/agents/project-coordinator.md"; then
    fail ".cursor/agents/project-coordinator.md must preserve parent-only guidance"
  fi
  if ! extract_body ".cursor/agents/project-coordinator.md" | grep -Eiq 'do not invoke as a nested subagent|parent-only'; then
    fail ".cursor/agents/project-coordinator.md body must preserve parent-only / no-nesting guidance"
  fi
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Parent-only coordinator mode (primary vs subagent) and Cursor guidance verified"
fi

# ------------------------------------------------------------------------------
# 7. Roster parity in AGENTS.md
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
roster_file="AGENTS.md"
if [[ ! -f "$roster_file" ]]; then
  fail "Missing required roster file: $roster_file"
else
  while IFS=$'\t' read -r _role canonical_path; do
    if ! grep -Fq "$canonical_path" "$roster_file"; then
      fail "$roster_file is missing canonical agent path: $canonical_path"
    fi
  done < "$TMP_DIR/canonical_pairs.txt"

  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    if [[ ! -f "$ref" ]]; then
      fail "$roster_file references non-existent agent path: $ref"
    fi
  done < <(grep -Eo 'agents/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+\.md' "$roster_file" | sort -u || true)
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Roster parity verified in AGENTS.md"
fi

# ------------------------------------------------------------------------------
# 8. Claude adapter (adapters/claude/CLAUDE.md) exists and references AGENTS.md
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
claude_adapter="adapters/claude/CLAUDE.md"
if [[ ! -f "$claude_adapter" ]]; then
  fail "Missing required Claude adapter file: $claude_adapter"
elif ! grep -Fq "AGENTS.md" "$claude_adapter"; then
  fail "$claude_adapter must reference AGENTS.md"
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Claude adapter verified ($claude_adapter references AGENTS.md)"
fi

# ------------------------------------------------------------------------------
# 9. Model-Tier Parity across .cursor/agents/*.md shims
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
NON_FRONTIER_MODELS="${STANDARD_MODELS}${ECONOMY_MODELS:+ $ECONOMY_MODELS}"
NON_FRONTIER_MODELS="${NON_FRONTIER_MODELS# }"
while IFS= read -r role; do
  cursor_shim=".cursor/agents/${role}.md"
  [[ -f "$cursor_shim" ]] || continue

  if [[ "$role" == "project-coordinator" ]]; then
    if frontmatter_has_key "$cursor_shim" "model"; then
      fail "$cursor_shim is parent-only and must not set 'model:' in frontmatter"
    fi
  elif is_frontier_role "$role"; then
    if ! frontmatter_has_key "$cursor_shim" "model"; then
      fail "$cursor_shim is a Frontier role and must set 'model:' in frontmatter"
    else
      model_val="$(frontmatter_get_value "$cursor_shim" "model")"
      if ! in_word_list "$model_val" "$FRONTIER_MODELS"; then
        fail "$cursor_shim is a Frontier role but sets non-Frontier model '$model_val' (allowed: $FRONTIER_MODELS)"
      fi
    fi
  else
    if ! frontmatter_has_key "$cursor_shim" "model"; then
      fail "$cursor_shim must set 'model:' in frontmatter"
    else
      model_val="$(frontmatter_get_value "$cursor_shim" "model")"
      if ! in_word_list "$model_val" "$NON_FRONTIER_MODELS"; then
        fail "$cursor_shim sets disallowed model '$model_val' for non-Frontier role (allowed: $NON_FRONTIER_MODELS)"
      fi
    fi
  fi
done < "$TMP_DIR/cursor_roles.txt"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Model-tier parity verified across all .cursor/agents/*.md shims"
fi

# ------------------------------------------------------------------------------
# 10. Verified model slugs & protected reviewer floor (Cursor shims)
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
VERIFIED_MODELS_FILE="adapters/cursor/verified-models.txt"
if [[ ! -f "$VERIFIED_MODELS_FILE" ]]; then
  fail "Missing required verified models file: $VERIFIED_MODELS_FILE (must list every allowlisted slug with smoke-test evidence)"
else
  # Build set of all allowlisted slugs from the tier variables
  ALLOWLISTED_SLUGS="${FRONTIER_MODELS} ${STANDARD_MODELS} ${ECONOMY_MODELS}"
  while IFS= read -r slug; do
    [[ -z "$slug" ]] && continue
    # Match slug at start of line (before any comment or whitespace)
    if ! grep -Eq "^${slug}([[:space:]]|#|$)" "$VERIFIED_MODELS_FILE"; then
      fail "Allowlisted model slug '$slug' missing from $VERIFIED_MODELS_FILE (must have smoke-test evidence)"
    fi
  done <<< "$(printf '%s\n' $ALLOWLISTED_SLUGS)"

  # Protected reviewer floor: code-reviewer, devops-cicd, qa-engineer must stay on STANDARD_MODELS (never -fast)
  # Frontier roles (principal-developer, enterprise-reviewer, security-reviewer, architect) must stay on FRONTIER_MODELS
  while IFS= read -r role; do
    cursor_shim=".cursor/agents/${role}.md"
    [[ -f "$cursor_shim" ]] || continue

    model_val="$(frontmatter_get_value "$cursor_shim" "model")"
    [[ -z "$model_val" ]] && continue

    if [[ "$role" == "code-reviewer" || "$role" == "devops-cicd" || "$role" == "qa-engineer" ]]; then
      if ! in_word_list "$model_val" "$STANDARD_MODELS"; then
        fail "Protected reviewer '$role' must use a STANDARD model ($STANDARD_MODELS), not '$model_val' (no -fast or economy tier)"
      fi
    elif is_frontier_role "$role"; then
      if ! in_word_list "$model_val" "$FRONTIER_MODELS"; then
        fail "Frontier role '$role' must use a FRONTIER model ($FRONTIER_MODELS), not '$model_val'"
      fi
    fi
  done < "$TMP_DIR/cursor_roles.txt"
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Verified model slugs & protected reviewer floor enforced"
fi

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nAgent validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi

printf '\nAll agent validation checks PASSED (%d roles).\n' "$CANONICAL_COUNT"
