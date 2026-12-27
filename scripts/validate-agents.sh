#!/usr/bin/env bash
# Validates agent definitions, adapter shims, permissions, and roster parity across:
#   - agents/*/*.md (canonical tool-agnostic roles)
#   - .cursor/agents/*.md (Cursor shims)
#   - .opencode/agents/*.md (OpenCode shims)
#   - .claude/agents/*.md, .claude/settings.json, .claude/hooks/bash-guard.py (Claude Code shims)
#   - AGENTS.md (canonical roster)
#
# Zero external dependencies beyond bash (3.2+) and standard POSIX utilities so it
# runs identically on macOS and ubuntu-latest; the Claude adapter checks (section 8) also
# need python3 to parse .claude/settings.json and exercise the staged guard.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

READONLY_REVIEWERS="code-reviewer security-reviewer principal-developer engineering-assurance-lead"
READONLY_PLANNING_ROLES="product-manager"
# Temporary implementation safeguards: these roles are read-only in every runtime.
READONLY_SAFEGUARD_ROLES="delivery-lead devops-manager requirements-analyst requirements-reviewer"
# Global operational roles: canonical definition plus a shim only for runtimes that discover it from the repository.
# Their OpenCode/Cursor native definitions are global files outside this repository (ADR-0007 D4), so no repo shim exists for them.
GLOBAL_ROLES="platform-operator"

# Model-tier allowlists for Cursor subagent shims (kept in sync with adapters/cursor/README.md).
FRONTIER_ROLES="principal-developer engineering-assurance-lead security-reviewer architect"
FRONTIER_MODELS="claude-opus-5-5-high"
STANDARD_MODELS="claude-sonnet-5-5-medium"
ECONOMY_MODELS="grok-4.7-low"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/validate-agents.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

ERRORS=0

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  ERRORS=$((ERRORS + 1))
}

# Run a nested test script: quiet on success, full output on stderr on failure.
run_nested_test() {
  local log="$TMP_DIR/nested-test.log"
  "$@" >"$log" 2>&1 && return 0
  cat "$log" >&2
  return 1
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

is_readonly_planning_role() {
  in_word_list "$1" "$READONLY_PLANNING_ROLES"
}

is_cursor_readonly_role() {
  is_readonly_reviewer "$1" || is_readonly_planning_role "$1" || in_word_list "$1" "$READONLY_SAFEGUARD_ROLES"
}

validate_cursor_no_shell_constraint() {
  local file="$1" label="${2:-$1}"
  if [[ ! -f "$file" ]] || ! extract_body "$file" | grep -Eiq 'must not run shell|never run shell|no shell'; then
    fail "$label must state the no-shell constraint"
  fi
}

validate_cursor_no_subagent_constraint() {
  local file="$1" label="${2:-$1}"
  if [[ ! -f "$file" ]] || ! extract_body "$file" | grep -Eiq 'must not dispatch subagents|never dispatch subagents|must not launch subagents|no subagent'; then
    fail "$label must state the no-subagent constraint"
  fi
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

# Effective OpenCode V2 permission effect (last matching rule wins) for one
# action/resource pair against frontmatter permissions; base-allow if unmatched.
opencode_effective_effect() {
  local file="$1" target_action="$2" target_resource="$3"
  extract_frontmatter "$file" | awk -v ta="$target_action" -v tr="$target_resource" '
    function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
    function unquote(s,   f, l) {
      s = trim(s); f = substr(s, 1, 1); l = substr(s, length(s), 1)
      if (length(s) >= 2 && ((f == "\"" && l == "\"") || (f == SQ && l == SQ))) s = substr(s, 2, length(s) - 2)
      return s
    }
    function glob(pattern,   r, i, c, sp) {
      r = "^"; sp = ".^$+(){}[]|\\"
      for (i = 1; i <= length(pattern); i++) {
        c = substr(pattern, i, 1)
        r = r ((c == "*") ? ".*" : (c == "?") ? "." : (index(sp, c) > 0) ? "\\" c : c)
      }
      return r "$"
    }
    function pmatch(value, pattern,   base) {
      if (value ~ glob(pattern)) return 1
      if (length(pattern) > 2 && substr(pattern, length(pattern) - 1) == " *") {
        base = substr(pattern, 1, length(pattern) - 2)
        if (value == base) return 1
      }
      return 0
    }
    function reset() { a = ""; r = ""; e = "" }
    function finish() { if (a != "") { n++; A[n] = a; R[n] = r; E[n] = e } reset() }
    function setf(text, value) {
      text = trim(text)
      if (text ~ /^action:[[:space:]]*/) { value = text; sub(/^action:[[:space:]]*/, "", value); a = unquote(value) }
      else if (text ~ /^resource:[[:space:]]*/) { value = text; sub(/^resource:[[:space:]]*/, "", value); r = unquote(value) }
      else if (text ~ /^effect:[[:space:]]*/) { value = text; sub(/^effect:[[:space:]]*/, "", value); e = unquote(value) }
    }
    BEGIN { SQ = sprintf("%c", 39); n = 0 }
    /^permissions:[[:space:]]*$/ { if (in_perm) finish(); in_perm = 1; reset(); next }
    in_perm && /^[^[:space:]]/ { finish(); in_perm = 0; next }
    in_perm && /^[[:space:]]*-[[:space:]]+/ { finish(); line = $0; sub(/^[[:space:]]*-[[:space:]]+/, "", line); setf(line); next }
    in_perm && /^[[:space:]]*-[[:space:]]*$/ { finish(); next }
    in_perm && /^[[:space:]]+(action|resource|effect):[[:space:]]*/ { line = $0; sub(/^[[:space:]]+/, "", line); setf(line); next }
    END {
      if (in_perm) finish()
      result = "base-allow"
      for (i = 1; i <= n; i++) if (pmatch(ta, A[i]) && pmatch(tr, R[i])) result = E[i]
      print result
    }
  '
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
: > "$TMP_DIR/native_roles.txt"
while IFS= read -r role; do
  in_word_list "$role" "$GLOBAL_ROLES" || printf '%s\n' "$role" >> "$TMP_DIR/native_roles.txt"
done < "$TMP_DIR/canonical_roles.txt"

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
  local base_file="${3:-$TMP_DIR/native_roles.txt}"
  local missing extra

  missing="$(comm -23 "$base_file" "$list_file")"
  extra="$(comm -13 "$base_file" "$list_file")"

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
# 4. Role permission profiles (reviewers, planning roles, Product QA)
# ------------------------------------------------------------------------------
validate_cursor_role_profile() {
  local role="$1" shim="$2" label="${3:-$2}"
  [[ -f "$shim" ]] || return 0
  if is_cursor_readonly_role "$role"; then
    if ! frontmatter_has_kv "$shim" "readonly" "true"; then
      fail "$label must set 'readonly: true' in frontmatter"
    fi
  elif frontmatter_has_kv "$shim" "readonly" "true"; then
    fail "$label is not a read-only reviewer, planning, or safeguarded role but sets 'readonly: true'"
  fi
}

validate_opencode_devops_manager_profile() {
  local file="$1" label="${2:-$1}" action actual
  for action in edit shell subagent; do
    opencode_denies_action "$file" "$action" || fail "$label must deny '$action' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
  done
  for action in read glob grep; do
    if opencode_has_any_deny_action "$file" "$action"; then
      fail "$label must preserve read-only inspection action '$action' (deny rule found)"
    fi
  done
  actual="$(opencode_effective_effect "$file" "read" "README.md")"
  [[ "$actual" == "allow" || "$actual" == "base-allow" ]] || fail "$label must allow read-only inspection (effective: $actual)"
}

expect_opencode_effect() {
  local shim="$1" label="$2" action="$3" resource="$4" want="$5" effect
  effect="$(opencode_effective_effect "$shim" "$action" "$resource")"
  [[ "$effect" == "$want" ]] || fail "$label: effective '$action' on '$resource' must be '$want' (got '$effect')"
}

validate_opencode_role_profile() {
  local role="$1" shim="$2" label="${3:-$2}" action cmd effect
  [[ -f "$shim" ]] || return 0
  if [[ "$role" == "delivery-lead" ]]; then
    # Baseline read-only coordinator: wildcard deny, read/glob/grep only, can start only requirements,
    # and only jira-coordinator tools.
    expect_opencode_effect "$shim" "$label" unlisted_action "*" deny
    expect_opencode_effect "$shim" "$label" edit "README.md" deny
    expect_opencode_effect "$shim" "$label" shell "touch /tmp/x" deny
    expect_opencode_effect "$shim" "$label" webfetch "https://example.test" deny
    expect_opencode_effect "$shim" "$label" websearch "query" deny
    expect_opencode_effect "$shim" "$label" read "README.md" allow
    expect_opencode_effect "$shim" "$label" read "sample.env" deny
    expect_opencode_effect "$shim" "$label" read "sample.env.local" deny
    expect_opencode_effect "$shim" "$label" glob "*" allow
    expect_opencode_effect "$shim" "$label" grep "value" allow
    expect_opencode_effect "$shim" "$label" subagent "requirements-analyst" allow
    expect_opencode_effect "$shim" "$label" subagent "requirements-reviewer" deny
    expect_opencode_effect "$shim" "$label" subagent "code-reviewer" deny
    expect_opencode_effect "$shim" "$label" jira-coordinator_status "SF" allow
    expect_opencode_effect "$shim" "$label" jira-requirements_status "SF" deny
  elif is_readonly_reviewer "$role"; then
    opencode_denies_action "$shim" "edit" || fail "$label must deny 'edit' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    opencode_denies_action "$shim" "shell" || fail "$label must deny 'shell' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    opencode_denies_action "$shim" "subagent" || fail "$label must deny 'subagent' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    if [[ "$role" == "engineering-assurance-lead" ]]; then
      for action in read glob grep; do
        if opencode_has_any_deny_action "$shim" "$action"; then
          fail "$label must preserve read-only inspection action '$action' (deny rule found)"
        fi
      done
    fi
  elif [[ "$role" == "product-qa" ]]; then
    opencode_denies_action "$shim" "edit" || fail "$label must deny 'edit' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    opencode_denies_action "$shim" "subagent" || fail "$label must deny 'subagent' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    effect="$(opencode_effective_effect "$shim" "shell" "echo not-a-justified-verification-command")"
    if [[ "$effect" != "deny" && "$effect" != "ask" ]]; then
      fail "$label must set an explicit shell deny or ask default for non-justified commands (effective for unknown command: $effect)"
    fi
    for cmd in "curl https://staging.example.test/api/health" "docker compose logs --tail 50" "git rev-parse HEAD" "git status --short" "npm run e2e:smoke" "npm run test:acceptance" "npm test" "npx playwright test"; do
      effect="$(opencode_effective_effect "$shim" "shell" "$cmd")"
      [[ "$effect" == "allow" ]] || fail "$label must allow justified verification command '$cmd' (effective: $effect)"
    done
    for cmd in "gh issue edit 1" "gh pr comment 1 --body x" "git push origin main" "git commit -m x" "npm publish" "docker compose up -d" "kubectl apply -f x" "terraform apply" "sudo id" "curl https://api.github.com/repos/gnovoab/ai-task-board/issues"; do
      effect="$(opencode_effective_effect "$shim" "shell" "$cmd")"
      [[ "$effect" == "deny" ]] || fail "$label must deny prohibited command '$cmd' (effective: $effect)"
    done
  elif [[ "$role" == "devops-manager" ]]; then
    validate_opencode_devops_manager_profile "$shim" "$label"
  elif [[ "$role" == "requirements-analyst" || "$role" == "requirements-reviewer" ]]; then
    validate_opencode_requirements_profile "$role" "$shim" "$label"
  elif is_readonly_planning_role "$role"; then
    for action in edit shell subagent; do
      opencode_denies_action "$shim" "$action" || fail "$label must deny '$action' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    done
    for action in read glob grep webfetch websearch; do
      if opencode_has_any_deny_action "$shim" "$action"; then
        fail "$label must preserve read-only discovery action '$action' (deny rule found)"
      fi
    done
  else
    if opencode_has_any_deny_action "$shim" "edit"; then
      fail "$label is not a read-only reviewer or hardened role but denies 'edit'"
    fi
    if opencode_has_any_deny_action "$shim" "shell"; then
      fail "$label is not a read-only reviewer or hardened role but denies 'shell'"
    fi
    if opencode_has_any_deny_action "$shim" "subagent"; then
      fail "$label is not a hardened non-dispatching role but denies 'subagent'"
    fi
  fi
}

validate_opencode_requirements_profile() {
  local role="$1" shim="${2:-.opencode/agents/${1}.md}" action
  local label="${3:-$shim}"
  [[ -f "$shim" ]] || { fail "$label is missing"; return 0; }
  frontmatter_has_kv "$shim" "mode" "subagent" || fail "$label must set mode: subagent"
  expect_opencode_effect "$shim" "$label" unlisted_action "*" deny
  for action in shell webfetch websearch glob grep; do
    expect_opencode_effect "$shim" "$label" "$action" "*" deny
  done
  expect_opencode_effect "$shim" "$label" read "stations/requirements/snapshot/index.tsv" allow
  expect_opencode_effect "$shim" "$label" read "stations/requirements/DECISIONS.md" allow
  expect_opencode_effect "$shim" "$label" read "stations/requirements/output/requirements.md" allow
  expect_opencode_effect "$shim" "$label" read "README.md" deny
  expect_opencode_effect "$shim" "$label" edit "stations/requirements/snapshot/index.tsv" deny
  expect_opencode_effect "$shim" "$label" edit "stations/requirements/DECISIONS.md" deny
  if [[ "$role" == "requirements-analyst" ]]; then
    expect_opencode_effect "$shim" "$label" edit "stations/requirements/output/story.md" allow
    expect_opencode_effect "$shim" "$label" edit "stations/requirements/output/reviews/verdict.md" deny
    expect_opencode_effect "$shim" "$label" subagent "requirements-reviewer" allow
    expect_opencode_effect "$shim" "$label" subagent "requirements-analyst" deny
    expect_opencode_effect "$shim" "$label" subagent "code-reviewer" deny
    expect_opencode_effect "$shim" "$label" opencode_worktree_remove "*" deny
    expect_opencode_effect "$shim" "$label" jira-requirements_status "SF" allow
    expect_opencode_effect "$shim" "$label" jira-coordinator_status "SF" deny
  else
    expect_opencode_effect "$shim" "$label" edit "stations/requirements/output/reviews/verdict.md" allow
    expect_opencode_effect "$shim" "$label" edit "stations/requirements/output/story.md" deny
    expect_opencode_effect "$shim" "$label" subagent "requirements-analyst" deny
    expect_opencode_effect "$shim" "$label" jira-requirements_status "SF" deny
    expect_opencode_effect "$shim" "$label" jira-coordinator_status "SF" deny
  fi
}

ERRORS_BEFORE=$ERRORS
while IFS= read -r role; do
  validate_cursor_role_profile "$role" ".cursor/agents/${role}.md"
  validate_opencode_role_profile "$role" ".opencode/agents/${role}.md"
done < "$TMP_DIR/canonical_roles.txt"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Role permission profiles verified (reviewers, safeguarded roles, product-manager, product-qa; other roles unchanged)"
fi

# ------------------------------------------------------------------------------
# 5. Reviewer and safeguarded-role shell/subagent restrictions
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
if [[ -f ".opencode/agents/engineering-assurance-lead.md" ]]; then
  for action in edit shell subagent; do
    opencode_denies_action ".opencode/agents/engineering-assurance-lead.md" "$action" || fail ".opencode/agents/engineering-assurance-lead.md must deny '$action' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
  done
fi
for safeguarded_role in engineering-assurance-lead delivery-lead devops-manager requirements-analyst requirements-reviewer; do
  cursor_shim=".cursor/agents/${safeguarded_role}.md"
  [[ -f "$cursor_shim" ]] || continue
  validate_cursor_no_shell_constraint "$cursor_shim"
  validate_cursor_no_subagent_constraint "$cursor_shim"
done
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Reviewer and safeguarded-role shell/subagent restrictions enforced in Cursor and OpenCode shims"
fi

# ------------------------------------------------------------------------------
# 6. Parent-only coordinator mode and guidance
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
while IFS= read -r role; do
  opencode_shim=".opencode/agents/${role}.md"
  [[ -f "$opencode_shim" ]] || continue
  if [[ "$role" == "delivery-lead" ]]; then
    if ! frontmatter_has_kv "$opencode_shim" "mode" "primary"; then
      fail "$opencode_shim must set 'mode: primary'"
    fi
  else
    if ! frontmatter_has_kv "$opencode_shim" "mode" "subagent"; then
      fail "$opencode_shim must set 'mode: subagent'"
    fi
  fi
done < "$TMP_DIR/opencode_roles.txt"

if [[ -f ".cursor/agents/delivery-lead.md" ]]; then
  if ! grep -iq 'parent-only' ".cursor/agents/delivery-lead.md"; then
    fail ".cursor/agents/delivery-lead.md must preserve parent-only guidance"
  fi
  if ! extract_body ".cursor/agents/delivery-lead.md" | grep -Eiq 'do not invoke as a nested subagent|parent-only'; then
    fail ".cursor/agents/delivery-lead.md body must preserve parent-only / no-nesting guidance"
  fi
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Parent-only coordinator mode (primary vs subagent) and Cursor guidance verified"
fi

# ------------------------------------------------------------------------------
# 6b. OpenCode baseline: strict frontmatter, exact permission lists, JSON allowlists
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
if [[ ! -f opencode.json ]]; then
  fail "Missing required OpenCode project config: opencode.json"
elif [[ ! -f scripts/validate-opencode-baseline.py ]]; then
  fail "Missing strict OpenCode baseline validator: scripts/validate-opencode-baseline.py"
elif ! command -v python3 >/dev/null 2>&1; then
  fail "python3 is required to validate the OpenCode baseline"
else
  python3 -B -I scripts/validate-opencode-baseline.py "$ROOT_DIR" || fail "OpenCode baseline violates the strict profile/policy allowlists"
  python3 -B -I scripts/validate-opencode-baseline.py --self-test || fail "OpenCode baseline negative self-tests failed"
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "OpenCode baseline strictly verified (exact ordered permissions for coordinator/requirements/reviewer; exact JSON keys, agents and rules; no connector or machine paths; negative self-tests)"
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
# 8. Claude Code adapter: .claude/agents shims, settings, Bash guard, no CLAUDE.md
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
CLAUDE_HAIKU_ROLES="idea-validator playbook-curator process-analyst"
CLAUDE_WEB_ROLES="idea-validator playbook-curator"
CLAUDE_BASE_TOOLS="Read, Grep, Glob"
: > "$TMP_DIR/claude_roles.txt"
for path in .claude/agents/*.md; do
  [[ -f "$path" ]] && basename "$path" .md >> "$TMP_DIR/claude_roles.txt"
done
sort -u "$TMP_DIR/claude_roles.txt" -o "$TMP_DIR/claude_roles.txt"
check_parity ".claude/agents" "$TMP_DIR/claude_roles.txt" "$TMP_DIR/canonical_roles.txt"

# Removed guards/activation must not remain.
for removed in .claude/activation .claude/hooks/ro-guard.py; do
  [[ ! -e "$removed" ]] || fail "$removed must be removed"
done
if grep -Eq 'DISPATCH_|_dispatch_gate|WOULD_DENY|would_deny|PROPOSED_' .claude/hooks/bash-guard.py; then
  fail ".claude/hooks/bash-guard.py must not retain dispatch-gate or would-deny log code"
fi

# A root CLAUDE.md or CLAUDE.local.md would suppress native AGENTS.md loading.
for forbidden in CLAUDE.md CLAUDE.local.md .claude/CLAUDE.md; do
  [[ ! -e "$forbidden" ]] || fail "$forbidden must not exist (it suppresses native AGENTS.md loading in Claude Code)"
done

# Every specialist except delivery-lead itself and platform-operator (a global role the owner starts).
CLAUDE_LEAD_TOOLS="Agent(requirements-analyst, requirements-reviewer, idea-validator, product-manager, architect, product-designer, backend-developer, frontend-developer, devops-manager, devops-cicd, qa-engineer, product-qa, code-reviewer, principal-developer, security-reviewer, engineering-assurance-lead, process-analyst, ai-cost-optimizer, playbook-curator), $CLAUDE_BASE_TOOLS"
claude_tools_match() { [[ "$(frontmatter_get_value "$1" tools)" == "$2" ]]; }

while IFS= read -r role; do
  shim=".claude/agents/${role}.md"
  [[ -f "$shim" ]] || continue
  canonical_path="$(lookup_canonical_path "$role")"
  frontmatter_has_kv "$shim" "name" "$role" || fail "$shim frontmatter missing exact 'name: $role'"
  grep -Fq "$canonical_path" "$shim" || fail "$shim does not reference canonical path $canonical_path"
  if ! in_word_list "$role" "$GLOBAL_ROLES"; then
    [[ "$(frontmatter_get_value "$shim" description)" == "$(frontmatter_get_value ".opencode/agents/${role}.md" description)" ]] \
      || fail "$shim description must match .opencode/agents/${role}.md"
  fi
  for forbidden_key in hooks mcpServers permissionMode isolation disallowedTools; do
    ! frontmatter_has_key "$shim" "$forbidden_key" || fail "$shim must not set '$forbidden_key' (policy lives in .claude/settings.json)"
  done
  model="$(frontmatter_get_value "$shim" model)"
  if in_word_list "$role" "$FRONTIER_ROLES"; then expected_model="opus"
  elif in_word_list "$role" "$CLAUDE_HAIKU_ROLES"; then expected_model="haiku"
  else expected_model="sonnet"; fi
  [[ "$model" == "$expected_model" ]] || fail "$shim must set 'model: $expected_model' (found '${model:-none}')"
  # Every role's tools string is pinned exactly; reviewers and product-qa stay Read, Grep, Glob (no shell).
  # Delivery Lead has no shell; Platform Operator has Edit/Write plus the existing bounded Bash tool.
  if [[ "$role" == "delivery-lead" ]]; then
    expected_tools="$CLAUDE_LEAD_TOOLS"
  elif [[ "$role" == "requirements-analyst" || "$role" == "requirements-reviewer" || "$role" == "devops-manager" ]]; then
    expected_tools="$CLAUDE_BASE_TOOLS"
  elif [[ "$role" == "platform-operator" ]]; then
    expected_tools="$CLAUDE_BASE_TOOLS, Edit, Write, Bash"
  elif in_word_list "$role" "$READONLY_REVIEWERS product-qa"; then expected_tools="$CLAUDE_BASE_TOOLS"
  elif in_word_list "$role" "$READONLY_PLANNING_ROLES"; then expected_tools="$CLAUDE_BASE_TOOLS, WebFetch, WebSearch"
  elif in_word_list "$role" "$CLAUDE_WEB_ROLES"; then expected_tools="$CLAUDE_BASE_TOOLS, WebFetch, WebSearch"  # advisory, non-mutating
  elif in_word_list "$role" "$CLAUDE_HAIKU_ROLES"; then expected_tools="$CLAUDE_BASE_TOOLS"
  else expected_tools="$CLAUDE_BASE_TOOLS, Edit, Write, Bash"; fi
  claude_tools_match "$shim" "$expected_tools" || fail "$shim tools must be exactly '$expected_tools'"
done < "$TMP_DIR/claude_roles.txt"

# Mutation self-test: the Delivery Lead delegation list check accepts the shim and rejects changed lists.
claude_tools_match .claude/agents/delivery-lead.md "$CLAUDE_LEAD_TOOLS" || fail "self-test claude delegation list: shim rejected"
for mutation in 's/Agent(/Agent(platform-operator, /' 's/Agent(/Agent(delivery-lead, /' 's/qa-engineer, //' 's/^tools: Agent([^)]*)/tools: Agent/' 's/^\(tools: .*\)$/\1, Bash/'; do
  sed "$mutation" .claude/agents/delivery-lead.md > "$TMP_DIR/lead-mutant.md"
  if cmp -s .claude/agents/delivery-lead.md "$TMP_DIR/lead-mutant.md"; then
    fail "self-test claude delegation list: mutation '$mutation' changed nothing"
  elif claude_tools_match "$TMP_DIR/lead-mutant.md" "$CLAUDE_LEAD_TOOLS"; then
    fail "self-test claude delegation list: mutation '$mutation' was accepted"
  else
    pass "self-test claude delegation list rejects '$mutation'"
  fi
done

[[ -x .claude/hooks/bash-guard.py && -x scripts/test-bash-guard.py ]] || fail ".claude/hooks/bash-guard.py and scripts/test-bash-guard.py must be executable"
for need in scripts/claude-settings.sh scripts/claude-provider.sh scripts/test-claude-provider.sh; do [[ -x "$need" ]] || fail "$need must be executable"; done
run_nested_test ./scripts/test-claude-provider.sh || fail "scripts/test-claude-provider.sh failed (provider launcher, canonical settings/permissions, Bash-guard hook preservation, credential scrub or fail-closed tests)"
[[ -x scripts/test-terminal-setup.sh ]] || fail "scripts/test-terminal-setup.sh must be executable"
run_nested_test ./scripts/test-terminal-setup.sh || fail "scripts/test-terminal-setup.sh failed (terminal setup backup, apply, revert fixtures)"

# claude-settings.sh must refuse roots that could corrupt the generated JSON.
if [[ -x scripts/claude-settings.sh ]]; then
  for bad_root in 'relative/path' '/tmp/a&b' '/tmp/a"b' '/tmp/a\b' "$(printf '/tmp/a\nb')" '/tmp/a/'; do
    ! ./scripts/claude-settings.sh "$bad_root" >/dev/null 2>&1 || fail "scripts/claude-settings.sh accepted unsafe root: $bad_root"
  done
  ./scripts/claude-settings.sh "$ROOT_DIR" > "$TMP_DIR/claude-settings.generated.json" 2>/dev/null || fail "scripts/claude-settings.sh failed for $ROOT_DIR"
fi

# Operator launcher overlay must deep-merge hooks: operator-merged settings must keep the wired
# PreToolUse Bash guard, UserPromptSubmit/Stop state hooks and the Notification hook plus the status line.
if ! command -v jq >/dev/null 2>&1; then
  fail "jq is required to validate the operator-merged Claude settings"
else
  if ./scripts/claude-operator.sh --dry-run TOOLING > "$TMP_DIR/operator-dry-run.txt" 2>/dev/null; then
    OP_SUMMARY="$(sed -n '1p' "$TMP_DIR/operator-dry-run.txt")"
    if [[ -z "$OP_SUMMARY" ]]; then
      fail "scripts/claude-operator.sh --dry-run TOOLING produced no settings summary"
    else
      OP_CHECK=0
      OP_SUMMARY="$OP_SUMMARY" ROOT_DIR="$ROOT_DIR" python3 -B -I - <<'PY' || OP_CHECK=1
import json, os, sys
summary = json.loads(os.environ["OP_SUMMARY"]); root = os.environ["ROOT_DIR"]
def check(s):
    errs = []
    hooks = s.get("hooks", [])
    for ev in ("PreToolUse", "Notification", "UserPromptSubmit", "Stop"):
        if ev not in hooks: errs.append("operator-merged settings dropped hook event " + ev)
    pre = s.get("pre_tool_use") or {}; nt = s.get("notification") or {}
    if pre.get("matcher") != "Bash": errs.append("operator-merged PreToolUse must match Bash")
    ph = (pre.get("hooks") or [{}])[0]
    if ph.get("onFailure") != "block": errs.append("operator-merged PreToolUse lost onFailure block")
    if (root + "/.claude/hooks/bash-guard.py") not in ph.get("command", ""): errs.append("operator-merged PreToolUse lost the absolute bash-guard.py hook path")
    if not (nt.get("hooks") or [{}])[0].get("command", "").endswith("/scripts/claude-notify.sh"): errs.append("operator-merged Notification lost claude-notify.sh")
    ncmds = s.get("notification_commands") or []
    if not any("terminal-state.py" in c and " waiting " in c and c.rstrip().endswith("exit 0") for c in ncmds): errs.append("operator-merged Notification lost the waiting state writer")
    sl = s.get("statusLine") or {}
    if sl.get("type") != "command" or sl.get("refreshInterval") != 60 or ".claude/hooks/claude-statusline.sh" not in sl.get("command", ""): errs.append("operator-merged settings lost the protected status line command")
    if s.get("pre_tool_use_len") != 2: errs.append("operator-merged PreToolUse must keep exactly two entries")
    if not s.get("user_prompt_submit") or not s.get("stop"): errs.append("operator-merged settings dropped state hooks")
    return errs
errs = check(summary)
# Negative self-test: the check must reject a dropped PreToolUse, Notification or state event,
# and a Notification hook list without the waiting state writer.
mut = json.loads(json.dumps(summary)); mut["notification_commands"] = [c for c in mut.get("notification_commands", []) if "terminal-state.py" not in c]
if not check(mut): errs.append("operator-merge check did not reject a Notification without the waiting writer")
for ev in ("PreToolUse", "Notification", "UserPromptSubmit", "Stop"):
    mut = json.loads(json.dumps(summary)); mut["hooks"] = [h for h in mut.get("hooks", []) if h != ev]
    if ev == "PreToolUse": mut["pre_tool_use"] = None
    if ev == "Notification": mut["notification"] = None; mut["notification_commands"] = []
    if ev == "UserPromptSubmit": mut["user_prompt_submit"] = False
    if ev == "Stop": mut["stop"] = False
    if not check(mut): errs.append("operator-merge check did not reject a dropped " + ev + " event")
for e in errs: print("  - " + e, file=sys.stderr)
sys.exit(1 if errs else 0)
PY
      if [[ $OP_CHECK -ne 0 ]]; then
        fail "operator-merged Claude settings dropped a hook event or changed the Bash guard"
      fi
    fi
  else
    fail "scripts/claude-operator.sh --dry-run TOOLING failed"
  fi
fi

if ! command -v python3 >/dev/null 2>&1; then
  fail "python3 is required to validate .claude/settings.json and the Bash guard"
else
  python3 -B -I scripts/validate-claude-settings.py ".claude/settings.json" "$TMP_DIR/claude-settings.generated.json" "$ROOT_DIR" || fail ".claude/settings.json violates the Claude runtime policy"
  python3 -B -I - "$TMP_DIR" "$ROOT_DIR" <<'PY' || fail "Claude settings negative self-tests failed"
import copy, json, subprocess, sys
tmp, root = sys.argv[1], sys.argv[2]
path = ".claude/settings.json"
base = json.load(open(path))
P, DW, DR = ("permissions", "deny"), ("sandbox", "filesystem", "denyWrite"), ("sandbox", "filesystem", "denyRead")

def drop_deny(entry):
    def f(s):
        s["permissions"]["deny"].remove(entry)
    return f

def drop_from(keys, entry):
    def f(s):
        node = s
        for k in keys: node = node[k]
        node.remove(entry)
    return f

mutations = {
  "drop general-purpose deny": drop_deny("Agent(general-purpose)"),
  "drop gh pr merge deny": drop_deny("Bash(gh pr merge:*)"),
  "drop force push deny": drop_deny("Bash(git push --force:*)"),
  "drop push main deny": drop_deny("Bash(git push origin main:*)"),
  "drop gh api PUT deny": drop_deny("Bash(gh api --method PUT:*)"),
  "drop credential read deny": drop_deny("Read(~/.ssh/**)"),
  "drop netrc deny": drop_deny("Read(~/.netrc)"),
  "drop opencode data deny": drop_deny("Read(~/.local/share/opencode/**)"),
  "drop casino dispatch read deny": drop_deny("Read(~/.config/casino-dispatch/**)"),
  "drop casino dispatch edit deny": drop_deny("Edit(~/.config/casino-dispatch/**)"),
  "drop root git hooks deny": drop_deny("Edit(/__FRAMEWORK_ROOT__/.git/hooks/**)"),
  "drop relative git hooks deny": drop_deny("Edit(/.git/hooks/**)"),
  "drop relative git config deny": drop_deny("Edit(/.git/config)"),
  "drop relative claude deny": drop_deny("Edit(/.claude/**)"),
  "drop relative AGENTS deny": drop_deny("Edit(/AGENTS.md)"),
  "drop relative agents deny": drop_deny("Edit(/agents/**)"),
  "drop relative opencode deny": drop_deny("Edit(/opencode.json)"),
  "drop relative script deny": drop_deny("Edit(/scripts/validate-agents.sh)"),
  "drop root claude deny": drop_deny("Edit(/__FRAMEWORK_ROOT__/.claude/**)"),
  "drop root AGENTS deny": drop_deny("Edit(/__FRAMEWORK_ROOT__/AGENTS.md)"),
  "drop root agents deny": drop_deny("Edit(/__FRAMEWORK_ROOT__/agents/**)"),
  "drop root opencode deny": drop_deny("Edit(/__FRAMEWORK_ROOT__/opencode.json)"),
  "drop root script deny": drop_deny("Edit(/__FRAMEWORK_ROOT__/scripts/validate-agents.sh)"),
  "drop placeholder git config deny": drop_deny("Edit(/__FRAMEWORK_ROOT__/.git/config)"),
  "drop root settings deny": drop_deny("Edit(~/.claude/settings.json)"),
  "drop key read deny": drop_deny("Read(**/*.pem)"),
  "drop env read deny": drop_deny("Read(**/.env)"),
  "drop colima edit deny": drop_deny("Edit(~/.colima/**)"),
  "drop colima read deny": drop_deny("Read(~/.colima/_lima/_config/**)"),
  "drop runtime board deny": drop_deny("Edit(~/.local/share/gnovoa/board/**)"),
  "add Write rule": lambda s: s["permissions"]["deny"].append("Write(/.claude/**)"),
  "unknown relative control deny": lambda s: s["permissions"]["deny"].append("Edit(/not-a-control/**)"),
  "duplicate relative control deny": lambda s: s["permissions"]["deny"].append("Edit(/agents/**)"),
  "drop Explore agent deny": drop_deny("Agent(Explore)"),
  "drop Plan agent deny": drop_deny("Agent(Plan)"),
  "reintroduce config/gh read deny": lambda s: s["permissions"]["deny"].append("Read(~/.config/gh/**)"),
  "add broad allow": lambda s: s["permissions"]["allow"].append("Bash(*)"),
  "add web allow": lambda s: s["permissions"]["allow"].append("WebFetch(domain:example.org)"),
  "defaultMode changed": lambda s: s["permissions"].__setitem__("defaultMode", "default"),
  "bypass enabled": lambda s: s["permissions"].__setitem__("disableBypassPermissionsMode", "enable"),
  "permissions extra key": lambda s: s["permissions"].__setitem__("ask", ["Bash(*)"]),
  "unexpected top-level key": lambda s: s.__setitem__("apiKeyHelper", "/bin/true"),
  "sandbox off": lambda s: s["sandbox"].__setitem__("enabled", False),
  "sandbox fails open": lambda s: s["sandbox"].__setitem__("failIfUnavailable", False),
  "unsandboxed retry allowed": lambda s: s["sandbox"].__setitem__("allowUnsandboxedCommands", True),
  "weak network isolation off": lambda s: s["sandbox"].__setitem__("enableWeakerNetworkIsolation", False),
  "autoAllowBashIfSandboxed off": lambda s: s["sandbox"].__setitem__("autoAllowBashIfSandboxed", False),
  "sandbox extra key": lambda s: s["sandbox"].__setitem__("extra", True),
  "network extra host": lambda s: s["sandbox"]["network"]["allowedDomains"].append("example.org"),
  "network wildcard host": lambda s: s["sandbox"]["network"]["allowedDomains"].append("*.gradle.org"),
  "network dropped host": lambda s: s["sandbox"]["network"]["allowedDomains"].remove("services.gradle.org"),
  "network host order changed": lambda s: s["sandbox"]["network"].__setitem__("allowedDomains", ["github.com", "api.github.com", "services.gradle.org", "registry.npmjs.org"]),
  "network host case changed": lambda s: s["sandbox"]["network"]["allowedDomains"].__setitem__(0, "GitHub.com"),
  "network host trailing dot": lambda s: s["sandbox"]["network"]["allowedDomains"].__setitem__(0, "github.com."),
  "allowLocalBinding false": lambda s: s["sandbox"]["network"].__setitem__("allowLocalBinding", False),
  "allowLocalBinding missing": lambda s: s["sandbox"]["network"].pop("allowLocalBinding"),
  "allowLocalBinding string": lambda s: s["sandbox"]["network"].__setitem__("allowLocalBinding", "true"),
  "allowLocalBinding number": lambda s: s["sandbox"]["network"].__setitem__("allowLocalBinding", 1),
  "network gains allowUnixSockets": lambda s: s["sandbox"]["network"].__setitem__("allowUnixSockets", "/tmp/x"),
  "network gains allowAllUnixSockets": lambda s: s["sandbox"]["network"].__setitem__("allowAllUnixSockets", True),
  "network gains another key": lambda s: s["sandbox"]["network"].__setitem__("httpProxyPort", 8080),
  "network not an object": lambda s: s["sandbox"].__setitem__("network", []),
  "drop denyRead casino dispatch": drop_from(DR, "~/.config/casino-dispatch"),
  "drop denyRead ssh": drop_from(DR, "~/.ssh"),
  "drop denyRead pem": drop_from(DR, "**/*.pem"),
  "drop denyRead netrc": drop_from(DR, "~/.netrc"),
  "drop denyRead colima": drop_from(DR, "~/.colima/_lima/_config"),
  "drop denyWrite casino dispatch": drop_from(DW, "~/.config/casino-dispatch"),
  "drop denyWrite colima": drop_from(DW, "~/.colima"),
  "drop denyWrite docker-agent": drop_from(DW, "~/.docker-agent"),
  "drop denyWrite board runtime": drop_from(DW, "~/.local/share/gnovoa/board"),
  "drop denyWrite state runtime": drop_from(DW, "~/.local/state/gnovoa/terminal-backup"),
  "drop denyWrite iTerm profiles": drop_from(DW, "~/Library/Application Support/iTerm2/DynamicProfiles"),
  "drop denyWrite root git hooks": drop_from(DW, "__FRAMEWORK_ROOT__/.git/hooks"),
  "drop denyWrite relative git hooks": drop_from(DW, ".git/hooks"),
  "drop denyWrite relative git config": drop_from(DW, ".git/config"),
  "drop denyWrite relative claude": drop_from(DW, ".claude"),
  "drop denyWrite relative AGENTS": drop_from(DW, "AGENTS.md"),
  "drop denyWrite relative agents": drop_from(DW, "agents"),
  "drop denyWrite root git config": drop_from(DW, "__FRAMEWORK_ROOT__/.git/config"),
  "drop denyWrite root claude": drop_from(DW, "__FRAMEWORK_ROOT__/.claude"),
  "drop denyWrite root AGENTS": drop_from(DW, "__FRAMEWORK_ROOT__/AGENTS.md"),
  "drop denyWrite root settings": drop_from(DW, "~/.claude/settings.json"),
  "drop denyWrite relative script": drop_from(DW, "scripts/validate-agents.sh"),
  "drop denyWrite root script": drop_from(DW, "__FRAMEWORK_ROOT__/scripts/validate-agents.sh"),
  "add filesystem allowWrite": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", ["/"]),
  "add filesystem allowRead": lambda s: s["sandbox"]["filesystem"].__setitem__("allowRead", ["/tmp"]),
  "filesystem extra key": lambda s: s["sandbox"]["filesystem"].__setitem__("extra", []),
  "reintroduce unknown relative denyWrite": lambda s: s["sandbox"]["filesystem"]["denyWrite"].append("not-a-control"),
  "reintroduce placeholder denyWrite": lambda s: s["sandbox"]["filesystem"]["denyWrite"].append("__FRAMEWORK_ROOT__/agents"),
  "duplicate relative denyWrite": lambda s: s["sandbox"]["filesystem"]["denyWrite"].append(".claude"),
  "colima denyWrite wildcard": lambda s: s["sandbox"]["filesystem"]["denyWrite"].__setitem__(
      s["sandbox"]["filesystem"]["denyWrite"].index("~/.colima"), "~/.colima/agents"),
  "duplicate colima denyEdit": lambda s: s["permissions"]["deny"].append("Edit(~/.colima/**)"),
  "colima deny case variant": lambda s: s["permissions"]["deny"].__setitem__(
      s["permissions"]["deny"].index("Edit(~/.colima/**)"), "Edit(~/.Colima/**)"),
  "extra colima deny": lambda s: s["permissions"]["deny"].append("Edit(~/.colima-extra/**)"),
  "hooks empty": lambda s: s.__setitem__("hooks", {}),
  "guard hook removed": lambda s: s["hooks"].__setitem__("PreToolUse", []),
  "guard hook fails open": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].pop("onFailure"),
  "guard hook wrong matcher": lambda s: s["hooks"]["PreToolUse"][0].__setitem__("matcher", "Read"),
  "guard hook command replaced": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("command", "true"),
  "guard hook relative placeholder": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("command", "exec python3 -B -I '__FRAMEWORK_ROOT__/.claude/hooks/bash-guard.py'"),
  "guard hook timeout zero": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("timeout", 0),
  "guard hook timeout unbounded": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("timeout", 3600),
  "guard hook extra key": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("extra", "x"),
  "guard hook moved off index 0": lambda s: s["hooks"]["PreToolUse"].reverse(),
  "state hook fails open": lambda s: s["hooks"]["PreToolUse"][1]["hooks"][0].__setitem__("onFailure", "block"),
  "state hook command changed": lambda s: s["hooks"]["UserPromptSubmit"][0]["hooks"][0].__setitem__("command", "true"),
  "state hook matcher changed": lambda s: s["hooks"]["PreToolUse"][1].__setitem__("matcher", "Write"),
  "extra hook event": lambda s: s["hooks"].__setitem__("PostToolUse", []),
  "Notification added to base": lambda s: s["hooks"].__setitem__("Notification", []),
  "PreToolUse length 3": lambda s: s["hooks"]["PreToolUse"].append(copy.deepcopy(s["hooks"]["PreToolUse"][1])),
  "state hook second element": lambda s: s["hooks"]["Stop"][0]["hooks"].append(copy.deepcopy(s["hooks"]["Stop"][0]["hooks"][0])),
  "statusLine command changed": lambda s: s["statusLine"].__setitem__("command", "true"),
  "statusLine type changed": lambda s: s["statusLine"].__setitem__("type", "text"),
  "statusLine refreshInterval changed": lambda s: s["statusLine"].__setitem__("refreshInterval", 30),
  "spawn depth disabled": lambda s: s["env"].__setitem__("CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH", "0"),
  "spawn depth missing": lambda s: s["env"].pop("CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH"),
  "spawn depth extra env": lambda s: s["env"].__setitem__("EXTRA", "x"),
  "default agent removed": lambda s: s.pop("agent"),
  "default agent changed": lambda s: s.__setitem__("agent", "claude"),
}
bad = []
for name, mutate in mutations.items():
    s = copy.deepcopy(base); mutate(s); out = tmp + "/mut.json"; json.dump(s, open(out, "w"))
    r = subprocess.run([sys.executable, "-B", "-I", "scripts/validate-claude-settings.py", out, out, root], capture_output=True)
    if r.returncode == 0 or b"Traceback" in r.stderr:
        bad.append("mutation accepted or crashed: " + name)
# model pin is intentionally dropped: changing model alone must be accepted
s = copy.deepcopy(base); s["model"] = "haiku"; out = tmp + "/model.json"; json.dump(s, open(out, "w"))
r = subprocess.run([sys.executable, "-B", "-I", "scripts/validate-claude-settings.py", out, out, root], capture_output=True)
if r.returncode != 0:
    bad.append("model pin should not be required but validator rejected model change")
# duplicate JSON keys must still be rejected cleanly
text = open(path, encoding="utf-8").read()
dup_cases = {
  "model": ('"model": "sonnet",', '"model": "sonnet",\n  "model": "sonnet",'),
  "network": ('"network": {', '"network": {},\n    "network": {'),
  "allowLocalBinding": ('"allowLocalBinding": true', '"allowLocalBinding": true,\n      "allowLocalBinding": true'),
  "deny": ('"deny": [', '"deny": [],\n    "deny": ['),
}
for label, (old, new) in dup_cases.items():
    mutated = text.replace(old, new, 1)
    if mutated == text:
        bad.append("duplicate-key edit did not change text: " + label); continue
    try: json.loads(mutated)
    except ValueError as exc:
        bad.append("duplicate-key plain json.loads failed: %s: %s" % (label, exc)); continue
    pth = tmp + "/dup-" + label + ".json"; open(pth, "w", encoding="utf-8").write(mutated)
    r = subprocess.run([sys.executable, "-B", "-I", "scripts/validate-claude-settings.py", pth, pth, root], capture_output=True)
    if r.returncode == 0 or b"Traceback" in r.stderr or b"duplicate JSON key" not in r.stderr:
        bad.append("duplicate-key case not rejected cleanly: " + label)
old, new = dup_cases["model"]
mutated = text.replace(old, new, 1)
if mutated == text:
    bad.append("duplicate-key template/generated split edit did not change text")
else:
    pth = tmp + "/dup-generated.json"; open(pth, "w", encoding="utf-8").write(mutated)
    r = subprocess.run([sys.executable, "-B", "-I", "scripts/validate-claude-settings.py", path, pth, root], capture_output=True)
    if r.returncode == 0 or b"Traceback" in r.stderr or b"duplicate JSON key" not in r.stderr:
        bad.append("duplicate-key template/generated split not rejected cleanly")
if subprocess.run([sys.executable, "-B", "-I", "scripts/validate-claude-settings.py", path, path, root], capture_output=True).returncode != 0:
    bad.append("unmodified .claude/settings.json rejected")
for b in bad: print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
PY
  python3 -B -I scripts/test-bash-guard.py ".claude/hooks/bash-guard.py" "scripts/fixtures/claude-guard/bash-cases.txt" || fail "Claude Bash guard behavioural tests failed"
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Claude Code adapter verified ($CANONICAL_COUNT-role parity, exact tool profiles, model routing, settings policy, settings generator, operator hook merge, wired Bash guard, no CLAUDE.md)"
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

  if [[ "$role" == "delivery-lead" ]]; then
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
  # Frontier roles (principal-developer, engineering-assurance-lead, security-reviewer, architect) must stay on FRONTIER_MODELS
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

# ------------------------------------------------------------------------------
# 11. Positive and negative role-profile self-tests (mutation fixtures in TMP_DIR)
# ------------------------------------------------------------------------------
write_perm_fixture() {
  local path="$1" spec action resource effect
  shift
  {
    printf '%s\n' '---' 'permissions:'
    for spec in "$@"; do
      IFS='|' read -r action resource effect <<< "$spec"
      printf '  - action: %s\n    resource: "%s"\n    effect: %s\n' "$action" "$resource" "$effect"
    done
    printf '%s\n' '---'
  } > "$path"
}

write_cursor_fixture() {
  printf '%s\n' '---' "name: $2" "readonly: $3" '---' > "$1"
}

run_profile_case() {
  local name="$1" expectation="$2" kind="$3" role="$4" file="$5" expected_reason="${6:-}"
  local output status
  if output="$( (
    ERRORS=0
    if [[ "$kind" == "cursor" ]]; then
      validate_cursor_role_profile "$role" "$file" "self-test"
    elif [[ "$kind" == "cursor-no-shell" ]]; then
      validate_cursor_no_shell_constraint "$file" "self-test"
    elif [[ "$kind" == "cursor-no-subagent" ]]; then
      validate_cursor_no_subagent_constraint "$file" "self-test"
    else
      validate_opencode_role_profile "$role" "$file" "self-test"
    fi
    exit "$ERRORS"
  ) 2>&1 )"; then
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

ERRORS_BEFORE=$ERRORS
run_profile_case "positive-product-manager-opencode" pass opencode product-manager ".opencode/agents/product-manager.md"
run_profile_case "positive-product-manager-cursor" pass cursor product-manager ".cursor/agents/product-manager.md"
run_profile_case "positive-requirements-analyst-opencode" pass opencode requirements-analyst ".opencode/agents/requirements-analyst.md"
run_profile_case "positive-requirements-analyst-cursor" pass cursor requirements-analyst ".cursor/agents/requirements-analyst.md"
run_profile_case "positive-requirements-reviewer-opencode" pass opencode requirements-reviewer ".opencode/agents/requirements-reviewer.md"
run_profile_case "positive-requirements-reviewer-cursor" pass cursor requirements-reviewer ".cursor/agents/requirements-reviewer.md"
run_profile_case "positive-delivery-lead-opencode" pass opencode delivery-lead ".opencode/agents/delivery-lead.md"
run_profile_case "positive-delivery-lead-cursor" pass cursor delivery-lead ".cursor/agents/delivery-lead.md"
run_profile_case "positive-devops-manager-opencode" pass opencode devops-manager ".opencode/agents/devops-manager.md"
run_profile_case "positive-devops-manager-cursor" pass cursor devops-manager ".cursor/agents/devops-manager.md"
run_profile_case "positive-product-qa-opencode" pass opencode product-qa ".opencode/agents/product-qa.md"
run_profile_case "positive-product-qa-cursor" pass cursor product-qa ".cursor/agents/product-qa.md"

for reviewer_role in $READONLY_REVIEWERS; do
  run_profile_case "positive-${reviewer_role}-opencode" pass opencode "$reviewer_role" ".opencode/agents/${reviewer_role}.md"
  run_profile_case "positive-${reviewer_role}-cursor" pass cursor "$reviewer_role" ".cursor/agents/${reviewer_role}.md"
done
for reviewer_role in code-reviewer security-reviewer principal-developer; do
  write_perm_fixture "$TMP_DIR/${reviewer_role}-missing-subagent.md" "edit|*|deny" "shell|*|deny"
  run_profile_case "${reviewer_role}-missing-subagent" fail opencode "$reviewer_role" "$TMP_DIR/${reviewer_role}-missing-subagent.md" "deny 'subagent'"
done
write_perm_fixture "$TMP_DIR/har-missing-subagent.md" "edit|*|deny" "shell|*|deny"
run_profile_case "engineering-assurance-lead-missing-subagent" fail opencode engineering-assurance-lead "$TMP_DIR/har-missing-subagent.md" "deny 'subagent'"
write_perm_fixture "$TMP_DIR/har-missing-shell.md" "edit|*|deny" "subagent|*|deny"
run_profile_case "engineering-assurance-lead-missing-shell" fail opencode engineering-assurance-lead "$TMP_DIR/har-missing-shell.md" "deny 'shell'"
write_perm_fixture "$TMP_DIR/har-edit-override.md" "edit|*|deny" "edit|*|allow" "shell|*|deny" "subagent|*|deny"
run_profile_case "engineering-assurance-lead-edit-override" fail opencode engineering-assurance-lead "$TMP_DIR/har-edit-override.md" "deny 'edit'"
write_perm_fixture "$TMP_DIR/har-read-denied.md" "edit|*|deny" "shell|*|deny" "subagent|*|deny" "read|*|deny"
run_profile_case "engineering-assurance-lead-read-denied" fail opencode engineering-assurance-lead "$TMP_DIR/har-read-denied.md" "preserve read-only inspection action 'read'"
write_cursor_fixture "$TMP_DIR/har-cursor-missing-readonly.md" "engineering-assurance-lead" "false"
run_profile_case "engineering-assurance-lead-cursor-missing-readonly" fail cursor engineering-assurance-lead "$TMP_DIR/har-cursor-missing-readonly.md" "must set 'readonly: true'"
run_profile_case "positive-engineering-assurance-lead-cursor-shell-prompt" pass cursor-no-shell engineering-assurance-lead ".cursor/agents/engineering-assurance-lead.md"
run_profile_case "positive-engineering-assurance-lead-cursor-subagent-prompt" pass cursor-no-subagent engineering-assurance-lead ".cursor/agents/engineering-assurance-lead.md"
sed 's/must not run shell commands/read only/' ".cursor/agents/engineering-assurance-lead.md" > "$TMP_DIR/har-cursor-missing-shell-phrase.md"
run_profile_case "engineering-assurance-lead-cursor-missing-shell-phrase" fail cursor-no-shell engineering-assurance-lead "$TMP_DIR/har-cursor-missing-shell-phrase.md" "must state the no-shell constraint"
sed 's/must not dispatch subagents/read only/' ".cursor/agents/engineering-assurance-lead.md" > "$TMP_DIR/har-cursor-missing-subagent-phrase.md"
run_profile_case "engineering-assurance-lead-cursor-missing-subagent-phrase" fail cursor-no-subagent engineering-assurance-lead "$TMP_DIR/har-cursor-missing-subagent-phrase.md" "must state the no-subagent constraint"
write_perm_fixture "$TMP_DIR/er-missing-shell.md" "edit|*|deny"
run_profile_case "engineering-assurance-lead-missing-shell" fail opencode engineering-assurance-lead "$TMP_DIR/er-missing-shell.md" "deny 'shell'"
write_cursor_fixture "$TMP_DIR/cr-cursor-missing-readonly.md" "code-reviewer" "false"
run_profile_case "code-reviewer-cursor-missing-readonly" fail cursor code-reviewer "$TMP_DIR/cr-cursor-missing-readonly.md" "must set 'readonly: true'"

write_perm_fixture "$TMP_DIR/pm-missing-subagent.md" "edit|*|deny" "shell|*|deny"
run_profile_case "product-manager-missing-subagent" fail opencode product-manager "$TMP_DIR/pm-missing-subagent.md" "deny 'subagent'"
write_perm_fixture "$TMP_DIR/pm-edit-override.md" "edit|*|deny" "edit|*|allow" "shell|*|deny" "subagent|*|deny"
run_profile_case "product-manager-edit-override" fail opencode product-manager "$TMP_DIR/pm-edit-override.md" "deny 'edit'"
# Safeguard refusal tests: delivery-lead, devops-manager, requirements-analyst, requirements-reviewer.
write_perm_fixture "$TMP_DIR/dl-edit-allowed.md" "*|*|deny" "read|*|allow" "glob|*|allow" "grep|*|allow" "subagent|requirements-analyst|allow" "jira-coordinator_*|*|allow" "edit|*|allow"
run_profile_case "delivery-lead-edit-allowed" fail opencode delivery-lead "$TMP_DIR/dl-edit-allowed.md" "effective 'edit' on 'README.md' must be 'deny'"
write_perm_fixture "$TMP_DIR/dl-subagent-broad.md" "*|*|deny" "read|*|allow" "glob|*|allow" "grep|*|allow" "subagent|requirements-analyst|allow" "subagent|*|allow" "jira-coordinator_*|*|allow"
run_profile_case "delivery-lead-subagent-broad" fail opencode delivery-lead "$TMP_DIR/dl-subagent-broad.md" "effective 'subagent' on 'requirements-reviewer' must be 'deny'"
write_perm_fixture "$TMP_DIR/devops-edit-allowed.md" "shell|*|deny" "subagent|*|deny"
run_profile_case "devops-manager-edit-allowed" fail opencode devops-manager "$TMP_DIR/devops-edit-allowed.md" "must deny 'edit'"
awk 'BEGIN{edit=0} /action: "edit"/{edit=1; print; next} edit && /resource: "stations\/requirements\/output\/\*"/{sub(/stations\/requirements\/output\/\*/, "*"); edit=0} {print}' ".opencode/agents/requirements-analyst.md" > "$TMP_DIR/ra-broad-edit.md"
run_profile_case "requirements-analyst-write-boundary" fail opencode requirements-analyst "$TMP_DIR/ra-broad-edit.md" "effective 'edit' on 'stations/requirements/snapshot/index.tsv' must be 'deny'"
sed 's#resource: "stations/requirements/output/reviews/\*"#resource: "*"#g' ".opencode/agents/requirements-reviewer.md" > "$TMP_DIR/rr-broad-edit.md"
run_profile_case "requirements-reviewer-write-boundary" fail opencode requirements-reviewer "$TMP_DIR/rr-broad-edit.md" "effective 'edit' on 'stations/requirements/output/story.md' must be 'deny'"
write_cursor_fixture "$TMP_DIR/dl-cursor-missing-readonly.md" "delivery-lead" "false"
run_profile_case "delivery-lead-cursor-missing-readonly" fail cursor delivery-lead "$TMP_DIR/dl-cursor-missing-readonly.md" "must set 'readonly: true'"
write_cursor_fixture "$TMP_DIR/ra-cursor-missing-readonly.md" "requirements-analyst" "false"
run_profile_case "requirements-analyst-cursor-missing-readonly" fail cursor requirements-analyst "$TMP_DIR/ra-cursor-missing-readonly.md" "must set 'readonly: true'"
write_cursor_fixture "$TMP_DIR/dm-cursor-missing-readonly.md" "devops-manager" "false"
run_profile_case "devops-manager-cursor-missing-readonly" fail cursor devops-manager "$TMP_DIR/dm-cursor-missing-readonly.md" "must set 'readonly: true'"
write_perm_fixture "$TMP_DIR/pqa-missing-edit.md" "subagent|*|deny"
run_profile_case "product-qa-missing-edit" fail opencode product-qa "$TMP_DIR/pqa-missing-edit.md" "deny 'edit'"
write_perm_fixture "$TMP_DIR/pqa-subagent-override.md" "edit|*|deny" "subagent|*|deny" "subagent|*|allow"
run_profile_case "product-qa-subagent-override" fail opencode product-qa "$TMP_DIR/pqa-subagent-override.md" "deny 'subagent'"
write_perm_fixture "$TMP_DIR/pqa-blanket-shell.md" "edit|*|deny" "subagent|*|deny" "shell|*|deny"
run_profile_case "product-qa-blanket-shell-deny" fail opencode product-qa "$TMP_DIR/pqa-blanket-shell.md" "must allow justified verification command"
write_perm_fixture "$TMP_DIR/pqa-no-default.md" "edit|*|deny" "subagent|*|deny" "shell|curl *|allow"
run_profile_case "product-qa-missing-shell-default" fail opencode product-qa "$TMP_DIR/pqa-no-default.md" "explicit shell deny or ask default"
write_perm_fixture "$TMP_DIR/pqa-gh-allowed.md" "edit|*|deny" "subagent|*|deny" "shell|*|deny" "shell|gh *|allow"
run_profile_case "product-qa-gh-allowed" fail opencode product-qa "$TMP_DIR/pqa-gh-allowed.md" "must deny prohibited command 'gh issue edit 1'"
write_cursor_fixture "$TMP_DIR/pm-cursor-missing-readonly.md" "product-manager" "false"
run_profile_case "product-manager-cursor-missing-readonly" fail cursor product-manager "$TMP_DIR/pm-cursor-missing-readonly.md" "must set 'readonly: true'"
write_cursor_fixture "$TMP_DIR/pqa-cursor-readonly.md" "product-qa" "true"
run_profile_case "product-qa-cursor-readonly" fail cursor product-qa "$TMP_DIR/pqa-cursor-readonly.md" "sets 'readonly: true'"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Role-profile positive/negative self-tests passed"
fi

# ------------------------------------------------------------------------------
# 12. OpenCode shim parity self-test (unknown shims must fail)
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
printf '%s\n' "code-reviewer" "requirements-analyst" "requirements-reviewer" > "$TMP_DIR/parity-expected.txt"
printf '%s\n' "code-reviewer" "requirements-analyst" "requirements-reviewer" "unauthorised-extra" > "$TMP_DIR/parity-unknown.txt"
if ( ERRORS=0; check_parity ".opencode/agents" "$TMP_DIR/parity-unknown.txt" "$TMP_DIR/parity-expected.txt"; exit "$ERRORS" ) >/dev/null 2>&1; then
  fail "self-test opencode-unauthorised-extra: expected FAIL but parity passed"
else
  pass "self-test opencode-unauthorised-extra (rejected: orphan shim with no canonical role)"
fi
if ( ERRORS=0; check_parity ".opencode/agents" "$TMP_DIR/parity-expected.txt" "$TMP_DIR/parity-expected.txt"; exit "$ERRORS" ) >/dev/null 2>&1; then
  pass "self-test opencode-expected-role-set (accepted)"
else
  fail "self-test opencode-expected-role-set: expected PASS but parity failed"
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "OpenCode shim parity self-tests passed"
fi

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nAgent validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi

printf '\nAll agent validation checks PASSED (%d roles).\n' "$CANONICAL_COUNT"
