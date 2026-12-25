#!/usr/bin/env bash
# Validates agent definitions, adapter shims, permissions, and roster parity across:
#   - agents/*/*.md (canonical tool-agnostic roles)
#   - .cursor/agents/*.md (Cursor shims)
#   - .opencode/agents/*.md (OpenCode shims)
#   - .claude/agents/*.md, .claude/settings.json, .claude/hooks/ro-guard.py (Claude Code shims)
#   - AGENTS.md (canonical roster)
#
# Zero external dependencies beyond bash (3.2+) and standard POSIX utilities for
# sections 1-3 and 5-7; the OpenCode JSON config checks (section 4) and the Claude
# adapter checks (section 8) also need python3, with a fail-closed preflight before
# their first use.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

READONLY_REVIEWERS="code-reviewer security-reviewer principal-developer enterprise-reviewer human-assurance-reviewer"
READONLY_PLANNING_ROLES="product-manager delivery-manager"
HARDENED_ROLES="$READONLY_REVIEWERS $READONLY_PLANNING_ROLES product-qa"
# Global operational roles: canonical definition plus a shim only for runtimes that discover it from the repository.
# Their OpenCode/Cursor native definitions are global files outside this repository (ADR-0007 D4), so no repo shim exists for them.
GLOBAL_ROLES="platform-operator"

# Model-tier allowlists for Cursor subagent shims (kept in sync with adapters/cursor/README.md).
FRONTIER_ROLES="principal-developer enterprise-reviewer security-reviewer architect human-assurance-reviewer"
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
  is_readonly_reviewer "$1" || is_readonly_planning_role "$1"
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

# Strict, fail-closed parser for frontmatter permission rules. Emits one rule
# per line as action<TAB>resource<TAB>effect and returns non-zero when the
# permissions key or any rule uses syntax it cannot parse/recognise (inline
# maps, trailing comments, unknown fields/effects, malformed indentation), so
# callers never silently ignore a rule that OpenCode might honour.
opencode_parse_permissions() {
  local file="$1"
  extract_frontmatter "$file" | awk '
    function trim(s) {
      sub(/^[[:space:]]+/, "", s)
      sub(/[[:space:]]+$/, "", s)
      return s
    }
    function indent_of(s,   i, n) {
      n = length(s); i = 0
      while (i < n && substr(s, i + 1, 1) ~ /[[:space:]]/) i++
      return i
    }
    function parse_error(msg) {
      printf "opencode permissions parse error: %s (frontmatter line %d: %s)\n", msg, NR, $0 > "/dev/stderr"
      bad = 1
    }
    function unquote(s,   f, l, inner) {
      unquote_bad = ""
      s = trim(s)
      if (s == "") return ""
      f = substr(s, 1, 1); l = substr(s, length(s), 1)
      if (f == "\"" || f == SQ) {
        if (length(s) < 2 || l != f) { unquote_bad = "unclosed or mispaired quote"; return "" }
        inner = substr(s, 2, length(s) - 2)
        if (index(inner, f) > 0) { unquote_bad = "mispaired quote"; return "" }
        if (inner ~ /[[:cntrl:]]/) { unquote_bad = "unsupported control character"; return "" }
        if (index(inner, "\\") > 0) { unquote_bad = "unsupported backslash escape"; return "" }
        return inner
      }
      if (s ~ /[[:cntrl:]]/) { unquote_bad = "unsupported control character"; return "" }
      if (s ~ /^[*&!]/) { unquote_bad = "unsupported YAML alias, anchor or tag"; return "" }
      if (s ~ /[[:space:]]/ || index(s, "#") || index(s, "{") || index(s, "}") || index(s, "[") || index(s, "]") || index(s, ",")) return ""
      return s
    }
    # Validate a complete single-line scalar (description/mode) so an unclosed
    # or multi-line quote cannot swallow following permission lines in YAML
    # while this parser treats them as rules.
    function validate_scalar(s, label,   v, f, l, inner) {
      scalar_ok = 1
      v = trim(s)
      if (v == "") {
        scalar_ok = 0; parse_error(label " must be a non-empty single-line scalar"); return ""
      }
      f = substr(v, 1, 1); l = substr(v, length(v), 1)
      if (f == "\"" || f == SQ) {
        if (length(v) < 2 || l != f) {
          scalar_ok = 0; parse_error(label " has an unclosed or mispaired quote"); return ""
        }
        inner = substr(v, 2, length(v) - 2)
        if (index(inner, f) > 0) {
          scalar_ok = 0; parse_error(label " has a mispaired or extra quote"); return ""
        }
        if (inner ~ /[[:cntrl:]]/) {
          scalar_ok = 0; parse_error(label " has an unsupported control character"); return ""
        }
        if (index(inner, "\\") > 0) {
          scalar_ok = 0; parse_error(label " has an unsupported backslash escape"); return ""
        }
        return inner
      }
      if (v ~ /[[:cntrl:]]/) {
        scalar_ok = 0; parse_error(label " has an unsupported control character"); return ""
      }
      if (index(v, "\\") > 0) {
        scalar_ok = 0; parse_error(label " has an unsupported backslash escape"); return ""
      }
      if (index(v, "\"") > 0 || index(v, SQ) > 0) {
        scalar_ok = 0; parse_error(label " has a mispaired quote"); return ""
      }
      if (v ~ /^[|>]/) {
        scalar_ok = 0; parse_error(label " must be a single-line scalar, not a block scalar"); return ""
      }
      if (index(v, "#") > 0) {
        scalar_ok = 0; parse_error(label " must be a single-line scalar without inline comments"); return ""
      }
      return v
    }
    function reset_item() { a = ""; r = ""; e = ""; ha = 0; hr = 0; he = 0 }
    function finish_item() {
      if (!have_item) return
      if (!ha || !hr || !he) { parse_error("permission rule missing action/resource/effect"); reset_item(); have_item = 0; return }
      printf "%s\t%s\t%s\n", a, r, e
      reset_item(); have_item = 0
    }
    function set_field(text, v) {
      if (text ~ /^action:([[:space:]]|$)/) {
        sub(/^action:/, "", text)
        v = unquote(text)
        if (unquote_bad != "") { parse_error(unquote_bad " in action"); return }
        if (v == "" || v !~ /^[A-Za-z0-9_.*-]+$/) { parse_error("unrecognised action value"); return }
        if (ha) { parse_error("duplicate action in permission rule"); return }
        a = v; ha = 1
      } else if (text ~ /^resource:([[:space:]]|$)/) {
        sub(/^resource:/, "", text)
        v = unquote(text)
        if (unquote_bad != "") { parse_error(unquote_bad " in resource"); return }
        if (v == "") { parse_error("unrecognised resource value"); return }
        if (v ~ /[[:cntrl:]]/ || index(v, "\\")) { parse_error("unsupported control character or escape in resource"); return }
        if (hr) { parse_error("duplicate resource in permission rule"); return }
        r = v; hr = 1
      } else if (text ~ /^effect:([[:space:]]|$)/) {
        sub(/^effect:/, "", text)
        v = unquote(text)
        if (unquote_bad != "") { parse_error(unquote_bad " in effect"); return }
        if (v != "allow" && v != "deny" && v != "ask") { parse_error("unrecognised effect value"); return }
        if (he) { parse_error("duplicate effect in permission rule"); return }
        e = v; he = 1
      } else {
        parse_error("unrecognised permission field (colon must be followed by whitespace and a value)")
      }
    }
    BEGIN { SQ = sprintf("%c", 39); in_perm = 0; seen_permissions = 0; have_item = 0; bad = 0; reset_item() }
    {
      line = $0
      if (line ~ /[[:cntrl:]]/) { parse_error("unsupported control character in frontmatter"); next }
      if (line ~ /^[[:space:]]*#/) next
      if (line ~ /^permissions:([[:space:]]|$)/) {
        if (in_perm) { finish_item(); in_perm = 0 }
        if (seen_permissions) parse_error("duplicate permissions key")
        seen_permissions = 1
        rest = line
        sub(/^permissions:/, "", rest)
        if (trim(rest) != "") { parse_error("unsupported inline permissions value"); next }
        in_perm = 1; reset_item(); have_item = 0
        next
      }
      if (line ~ /^permissions:/) {
        parse_error("permissions key requires whitespace after colon"); next
      }
      if (line ~ /^"permissions"[[:space:]]*:/ || line ~ ("^" SQ "permissions" SQ "[[:space:]]*:")) {
        parse_error("unsupported permissions key syntax"); next
      }
      if (line ~ /^(description|mode):([[:space:]]|$)/) {
        if (in_perm) { finish_item(); in_perm = 0 }
        key = line; sub(/:.*/, "", key)
        val = line; sub(/^[^:]*:/, "", val)
        v = validate_scalar(val, key)
        if (key == "mode" && scalar_ok && v != "primary" && v != "subagent") {
          parse_error("mode must be primary or subagent")
        }
        next
      }
      if (line ~ /^(description|mode):/) {
        parse_error("description/mode key requires whitespace after colon"); next
      }
      if (line ~ /^[^[:space:]]/) {
        if (line ~ /^(permission|tools)[[:space:]]*:/) parse_error("unsupported legacy permission/tools key")
        else parse_error("unrecognised top-level frontmatter key")
        if (in_perm) { finish_item(); in_perm = 0 }
        next
      }
      if (!in_perm) {
        if (line ~ /^[[:space:]]*$/) next
        parse_error("unexpected frontmatter line")
        next
      }
      if (line ~ /^[[:space:]]*$/) next
      if (line ~ /^[[:space:]]*-[[:space:]]*$/) {
        finish_item(); have_item = 1; item_indent = indent_of(line)
        next
      }
      if (line ~ /^[[:space:]]*-[[:space:]]+/) {
        finish_item()
        item_indent = indent_of(line)
        item = line
        sub(/^[[:space:]]*-[[:space:]]+/, "", item)
        item = trim(item)
        have_item = 1
        if (item ~ /^[{\[]/) {
          parse_error("unsupported inline-map/inline-list permission rule")
          reset_item(); have_item = 0
          next
        }
        set_field(item)
        next
      }
      if (line ~ /^[[:space:]]+(action|resource|effect):([[:space:]]|$)/) {
        if (!have_item) { parse_error("permission field outside a list item"); next }
        if (indent_of(line) <= item_indent) { parse_error("misindented permission field"); reset_item(); have_item = 0; next }
        body = line
        sub(/^[[:space:]]+/, "", body)
        set_field(body)
        next
      }
      if (line ~ /^[[:space:]]/) {
        parse_error("unrecognised permission line")
        reset_item(); have_item = 0
        next
      }
      finish_item()
      in_perm = 0
    }
    END {
      if (in_perm) finish_item()
      exit (bad ? 1 : 0)
    }
  '
}

# Strict mode (default): target action must have a wildcard resource "*" deny
# that remains effective (last matching rule wins, matching
# opencode_effective_effect semantics) with no later allow/ask override.
# Mode "any" retains the non-reviewer check that rejects any deny rule for that
# action. Malformed or unrecognised permission syntax returns status 2 (distinct
# from "no matching deny" status 1) and fails closed for every caller.
opencode_denies_action() {
  local file="$1"
  local target="$2"
  local mode="${3:-strict}"
  local rules
  if ! rules="$(opencode_parse_permissions "$file")"; then
    printf 'opencode permissions parse failure: %s\n' "$file" >&2
    return 2
  fi
  printf '%s\n' "$rules" | awk -v target="$target" -v mode="$mode" '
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
    BEGIN { FS = "\t"; n = 0; have_wildcard_deny = 0; overridden = 0; effective = "base-allow" }
    NF == 3 {
      n++; A[n] = $1; R[n] = $2; E[n] = $3
      if (pmatch(target, A[n]) && pmatch("*", R[n])) effective = E[n]
      if (pmatch(target, A[n]) && R[n] == "*" && E[n] == "deny") {
        have_wildcard_deny = 1
      } else if (pmatch(target, A[n]) && (E[n] == "allow" || E[n] == "ask") && have_wildcard_deny) {
        overridden = 1
      }
    }
    END {
      if (mode == "any") {
        for (i = 1; i <= n; i++) if (pmatch(target, A[i]) && E[i] == "deny") exit 0
        exit 1
      }
      exit ((have_wildcard_deny && !overridden && effective == "deny") ? 0 : 1)
    }
  '
}

# Any-mode helper for the "must preserve action" checks. A parse failure returns
# 2 here too (not 0), so it cannot satisfy a deny-present assertion; callers must
# run opencode_parse_permissions first (validate_opencode_role_profile does).
opencode_has_any_deny_action() {
  opencode_denies_action "$1" "$2" "any"
}

# Effective OpenCode V2 permission effect (last matching rule wins) for one
# action/resource pair against frontmatter permissions; base-allow if unmatched.
# Fails closed (non-zero) when permission syntax cannot be parsed/recognised.
opencode_effective_effect() {
  local file="$1" target_action="$2" target_resource="$3"
  local rules
  if ! rules="$(opencode_parse_permissions "$file")"; then
    printf 'opencode permissions parse failure: %s\n' "$file" >&2
    return 2
  fi
  printf '%s\n' "$rules" | awk -v ta="$target_action" -v tr="$target_resource" '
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
    BEGIN { FS = "\t"; n = 0; result = "base-allow" }
    NF == 3 {
      n++; A[n] = $1; R[n] = $2; E[n] = $3
      if (pmatch(ta, A[n]) && pmatch(tr, R[n])) result = E[n]
    }
    END { print result }
  '
}

# Reject permissions/permission/tools/agent/mode blocks for hardened roles in
# OpenCode JSON configs (opencode.json, .opencode/modes/*.json), allowlist the
# keys a hardened role entry may set (model only), reject duplicate JSON keys,
# and fail closed on unparseable or wrongly typed config.
validate_opencode_json_config() {
  local file="$1"
  python3 -B -I - "$file" "$HARDENED_ROLES" <<'PY'
import json, sys

class DuplicateKeyError(ValueError):
    pass


def reject_dups(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise DuplicateKeyError(key)
        obj[key] = value
    return obj


path = sys.argv[1]
hardened = set(sys.argv[2].split())
try:
    with open(path, encoding="utf-8") as fh:
        cfg = json.load(fh, object_pairs_hook=reject_dups)
except DuplicateKeyError as exc:
    print("%s: duplicate JSON key: %s" % (path, exc), file=sys.stderr)
    sys.exit(1)
except Exception as exc:
    print("%s: cannot parse JSON: %s" % (path, exc), file=sys.stderr)
    sys.exit(1)
errors = []
if not isinstance(cfg, dict):
    errors.append("%s: config root must be a JSON object" % path)
else:
    for key in ("permissions", "permission", "tools", "agent", "mode"):
        if key in cfg:
            errors.append("%s: top-level %r block is not allowed (affects hardened roles)" % (path, key))
    agents = cfg.get("agents")
    if agents is not None:
        if not isinstance(agents, dict):
            errors.append("%s: 'agents' must be a JSON object" % path)
        else:
            for role, entry in agents.items():
                if role not in hardened:
                    continue
                if not isinstance(entry, dict):
                    errors.append("%s: hardened agent %r must be a JSON object" % (path, role))
                    continue
                extra = sorted(k for k in entry if k != "model")
                for key in extra:
                    if key in ("permissions", "permission", "tools"):
                        errors.append("%s: hardened agent %r must not define %r" % (path, role, key))
                    else:
                        errors.append("%s: hardened agent %r defines disallowed key %r (only 'model' is allowed)" % (path, role, key))
for error in errors:
    print(error, file=sys.stderr)
sys.exit(1 if errors else 0)
PY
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
    fail "$label is not a read-only reviewer or planning role but sets 'readonly: true'"
  fi
}

validate_opencode_role_profile() {
  local role="$1" shim="$2" label="${3:-$2}" action cmd effect
  [[ -f "$shim" ]] || return 0
  if ! opencode_parse_permissions "$shim" >/dev/null; then
    fail "$label has malformed or unrecognised frontmatter permissions"
    return
  fi
  if is_readonly_reviewer "$role"; then
    opencode_denies_action "$shim" "edit" || fail "$label must deny 'edit' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    opencode_denies_action "$shim" "shell" || fail "$label must deny 'shell' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    opencode_denies_action "$shim" "subagent" || fail "$label must deny 'subagent' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    if [[ "$role" == "human-assurance-reviewer" ]]; then
      for action in read glob grep; do
        if opencode_has_any_deny_action "$shim" "$action"; then
          fail "$label must preserve read-only inspection action '$action' (deny rule found)"
        fi
      done
    fi
  elif [[ "$role" == "product-qa" ]]; then
    opencode_denies_action "$shim" "edit" || fail "$label must deny 'edit' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    opencode_denies_action "$shim" "subagent" || fail "$label must deny 'subagent' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
    effect="$(opencode_effective_effect "$shim" "shell" "echo not-a-justified-verification-command")" || effect="unparsed-permissions"
    if [[ "$effect" != "deny" && "$effect" != "ask" ]]; then
      fail "$label must set an explicit shell deny or ask default for non-justified commands (effective for unknown command: $effect)"
    fi
    for cmd in "curl https://staging.example.test/api/health" "docker compose logs --tail 50" "git rev-parse HEAD" "git status --short" "npm run e2e:smoke" "npm run test:acceptance" "npm test" "npx playwright test"; do
      effect="$(opencode_effective_effect "$shim" "shell" "$cmd")" || effect="unparsed-permissions"
      [[ "$effect" == "allow" ]] || fail "$label must allow justified verification command '$cmd' (effective: $effect)"
    done
    for cmd in "gh issue edit 1" "gh pr comment 1 --body x" "git push origin main" "git commit -m x" "npm publish" "docker compose up -d" "kubectl apply -f x" "terraform apply" "sudo id" "curl https://api.github.com/repos/gnovoab/ai-task-board/issues"; do
      effect="$(opencode_effective_effect "$shim" "shell" "$cmd")" || effect="unparsed-permissions"
      [[ "$effect" == "deny" ]] || fail "$label must deny prohibited command '$cmd' (effective: $effect)"
    done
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

ERRORS_BEFORE=$ERRORS
while IFS= read -r role; do
  validate_cursor_role_profile "$role" ".cursor/agents/${role}.md"
  validate_opencode_role_profile "$role" ".opencode/agents/${role}.md"
done < "$TMP_DIR/canonical_roles.txt"
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Role permission profiles verified (5 reviewers, product-manager/delivery-manager, product-qa; other roles unchanged)"
fi

ERRORS_BEFORE=$ERRORS
if ! command -v python3 >/dev/null 2>&1; then
  fail "python3 is required to validate OpenCode JSON configs and hardened-role policy (section 4)"
else
  for cfg in opencode.json .opencode/modes/*.json; do
    [[ -f "$cfg" ]] || continue
    validate_opencode_json_config "$cfg" || fail "$cfg defines permissions/permission/tools/agent/mode for hardened roles, unsafe keys, duplicate keys or cannot be parsed"
  done
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "OpenCode JSON configs define no permissions/permission/tools blocks or aliases for hardened roles"
fi

# ------------------------------------------------------------------------------
# 5. Reviewer shell/subagent restrictions in Cursor and OpenCode shims
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
if [[ -f ".opencode/agents/enterprise-reviewer.md" ]]; then
  if ! opencode_denies_action ".opencode/agents/enterprise-reviewer.md" "shell"; then
    fail ".opencode/agents/enterprise-reviewer.md must deny 'shell' with resource: \"*\" and no later allow/ask override in frontmatter permissions"
  fi
fi
if [[ -f ".cursor/agents/enterprise-reviewer.md" ]]; then
  validate_cursor_no_shell_constraint ".cursor/agents/enterprise-reviewer.md"
fi
if [[ -f ".cursor/agents/human-assurance-reviewer.md" ]]; then
  validate_cursor_no_shell_constraint ".cursor/agents/human-assurance-reviewer.md"
  validate_cursor_no_subagent_constraint ".cursor/agents/human-assurance-reviewer.md"
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Reviewer shell/subagent restrictions enforced in Cursor and OpenCode shims"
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
# 8. Claude Code adapter: .claude/agents shims, settings, staged guard, no CLAUDE.md
# ------------------------------------------------------------------------------
ERRORS_BEFORE=$ERRORS
CLAUDE_HAIKU_ROLES="idea-validator playbook-curator upgrade-advisor process-analyst"
CLAUDE_WEB_ROLES="idea-validator playbook-curator upgrade-advisor"
CLAUDE_BASE_TOOLS="Read, Grep, Glob"
: > "$TMP_DIR/claude_roles.txt"
for path in .claude/agents/*.md; do
  [[ -f "$path" ]] && basename "$path" .md >> "$TMP_DIR/claude_roles.txt"
done
sort -u "$TMP_DIR/claude_roles.txt" -o "$TMP_DIR/claude_roles.txt"
check_parity ".claude/agents" "$TMP_DIR/claude_roles.txt" "$TMP_DIR/canonical_roles.txt"

# A root CLAUDE.md or CLAUDE.local.md would suppress native AGENTS.md loading.
for forbidden in CLAUDE.md CLAUDE.local.md .claude/CLAUDE.md; do
  [[ ! -e "$forbidden" ]] || fail "$forbidden must not exist (it suppresses native AGENTS.md loading in Claude Code)"
done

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
  # Every role's tools string is pinned exactly; reviewers and product-qa stay Read, Grep, Glob (no shell) until the guard is approved.
  if [[ "$role" == "project-coordinator" ]]; then
    others="$(grep -vx 'project-coordinator' "$TMP_DIR/native_roles.txt" | paste -sd, - | sed 's/,/, /g')"
    expected_tools="Agent($others), $CLAUDE_BASE_TOOLS, Bash"
  elif in_word_list "$role" "$READONLY_REVIEWERS product-qa"; then expected_tools="$CLAUDE_BASE_TOOLS"
  elif in_word_list "$role" "$READONLY_PLANNING_ROLES"; then expected_tools="$CLAUDE_BASE_TOOLS, WebFetch, WebSearch"
  elif [[ "$role" == "task-coordinator" ]] || in_word_list "$role" "$GLOBAL_ROLES"; then expected_tools="$CLAUDE_BASE_TOOLS, Bash"
  elif in_word_list "$role" "$CLAUDE_WEB_ROLES"; then expected_tools="$CLAUDE_BASE_TOOLS, WebFetch, WebSearch"  # advisory, non-mutating
  elif in_word_list "$role" "$CLAUDE_HAIKU_ROLES"; then expected_tools="$CLAUDE_BASE_TOOLS"
  else expected_tools="$CLAUDE_BASE_TOOLS, Edit, Write, Bash"; fi
  [[ "$(frontmatter_get_value "$shim" tools)" == "$expected_tools" ]] || fail "$shim tools must be exactly '$expected_tools'"
done < "$TMP_DIR/claude_roles.txt"

# Activation interlock: the Claude coordinator launch is bound to .claude/activation.
# coordinator=enabled is accepted only when the recorded owner Option A risk acceptance exists;
# coordinator=disabled must make the launcher refuse with the activation message.
activation_state="$(cat .claude/activation 2>/dev/null)"
grep -Fq '.claude/activation' scripts/coordinate.sh || fail "scripts/coordinate.sh must gate --cli claude on .claude/activation"
case "$activation_state" in
  coordinator=disabled)
    if claude_gate_out="$(./scripts/coordinate.sh workspace --cli claude 2>&1)"; then
      fail "scripts/coordinate.sh --cli claude must refuse while coordinator=disabled"
    elif ! grep -Fq 'activation' <<< "$claude_gate_out"; then
      fail "scripts/coordinate.sh --cli claude must explain the activation gate"; fi
    ;;
  coordinator=enabled)
    grep -Fq 'Decision (owner, 2026-12-20): Option A' docs/runtime-evaluation/claude-activation-path.md \
      || fail ".claude/activation is coordinator=enabled but docs/runtime-evaluation/claude-activation-path.md has no recorded Option A owner decision (enabling needs L4 evidence or a recorded owner risk acceptance)"
    ;;
  *)
    fail ".claude/activation must read exactly 'coordinator=disabled' or 'coordinator=enabled' (enabling needs a reviewed change with L4 evidence or a recorded owner risk acceptance)"
    ;;
esac
[[ -x .claude/hooks/ro-guard.py ]] || fail ".claude/hooks/ro-guard.py must be executable"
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
  fail "python3 is required to validate .claude/settings.json and the staged guard"
else
  python3 -B -I scripts/validate-claude-settings.py ".claude/settings.json" "$TMP_DIR/claude-settings.generated.json" "$ROOT_DIR" || fail ".claude/settings.json violates the Claude runtime policy"
  # Committed negative self-tests: each mutated copy of the settings must be rejected.
  python3 -B -I - "$TMP_DIR" "$ROOT_DIR" <<'PY' || fail "Claude settings negative self-tests failed"
import ast, json, re, subprocess, sys
tmp, root = sys.argv[1], sys.argv[2]
base = json.load(open(".claude/settings.json"))
def drop(d): return lambda s: s["permissions"].__setitem__("deny", [x for x in s["permissions"]["deny"] if x != d])
def sub(path, old, new):
    def f(s):
        a = s
        for k in path: a = a[k]
        a[a.index(old)] = new
    return f
def drop_from(path, old):
    def f(s):
        a = s
        for k in path: a = a[k]
        a.remove(old)
    return f
P = ("permissions", "deny"); DW = ("sandbox", "filesystem", "denyWrite"); DR = ("sandbox", "filesystem", "denyRead")
mutations = {
  "drop agents/** deny": drop("Edit(/agents/**)"), "drop absolute .claude anchor": drop("Edit(/__FRAMEWORK_ROOT__/.claude/**)"),
  "drop gh pr merge deny": drop("Bash(gh pr merge:*)"), "add Write rule": lambda s: s["permissions"]["deny"].append("Write(/.claude/**)"),
  "add allow rule": lambda s: s["permissions"].__setitem__("allow", ["Bash(*)"]), "empty hooks": lambda s: s.__setitem__("hooks", {}),
  "hook fails open": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].pop("onFailure"), "hook matches no tool": lambda s: s["hooks"]["PreToolUse"][0].__setitem__("matcher", "Read"),
  "second hook event": lambda s: s["hooks"].__setitem__("Stop", []), "hook runs another script": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("command", "true"),
  "hook timeout zero": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("timeout", 0),
  "hook timeout unbounded": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("timeout", 3600),
  "hook relative placeholder execution": lambda s: s["hooks"]["PreToolUse"][0]["hooks"][0].__setitem__("command", "exec python3 -B -I '__FRAMEWORK_ROOT__/.claude/hooks/bash-guard.py'"),
  "unsandboxed retry allowed": lambda s: s["sandbox"].__setitem__("allowUnsandboxedCommands", True),
  "sandbox may start unavailable": lambda s: s["sandbox"].__setitem__("failIfUnavailable", False),
  "sandbox off": lambda s: s["sandbox"].__setitem__("enabled", False), "empty denyRead": lambda s: s["sandbox"]["filesystem"].__setitem__("denyRead", []),
  "drop workspace secret denyRead": lambda s: s["sandbox"]["filesystem"]["denyRead"].remove("**/*.pem"),
  "drop denyWrite": lambda s: s["sandbox"]["filesystem"]["denyWrite"].remove("AGENTS.md"),
  "guard moved off index 0": lambda s: s["hooks"]["PreToolUse"].reverse(),
  "state hook fails open": lambda s: s["hooks"]["PreToolUse"][1]["hooks"][0].__setitem__("onFailure", "block"),
  "state hook different command": lambda s: s["hooks"]["UserPromptSubmit"][0]["hooks"][0].__setitem__("command", "true"),
  "extra hook event": lambda s: s["hooks"].__setitem__("PostToolUse", []),
  "Notification added to base": lambda s: s["hooks"].__setitem__("Notification", []),
  "PreToolUse length 3": lambda s: s["hooks"]["PreToolUse"].append(json.loads(json.dumps(s["hooks"]["PreToolUse"][1]))),
  "PreToolUse[1] matcher changed": lambda s: s["hooks"]["PreToolUse"][1].__setitem__("matcher", "Write"),
  "second element in state hooks array": lambda s: s["hooks"]["Stop"][0]["hooks"].append(json.loads(json.dumps(s["hooks"]["Stop"][0]["hooks"][0]))),
  "statusLine command changed": lambda s: s["statusLine"].__setitem__("command", "true"),
  "statusLine type changed": lambda s: s["statusLine"].__setitem__("type", "text"),
  "statusLine refreshInterval changed": lambda s: s["statusLine"].__setitem__("refreshInterval", 30),
  "network extra host example.org": lambda s: s["sandbox"]["network"]["allowedDomains"].append("example.org"),
  "network wildcard host": lambda s: s["sandbox"]["network"]["allowedDomains"].append("*.gradle.org"),
  "network deferred host downloads.gradle.org": lambda s: s["sandbox"]["network"]["allowedDomains"].append("downloads.gradle.org"),
  "network deferred host plugins.gradle.org": lambda s: s["sandbox"]["network"]["allowedDomains"].append("plugins.gradle.org"),
  "network host order changed": lambda s: s["sandbox"]["network"].__setitem__("allowedDomains", ["github.com", "api.github.com", "services.gradle.org", "registry.npmjs.org"]),
  "network services.gradle.org dropped": lambda s: s["sandbox"]["network"]["allowedDomains"].remove("services.gradle.org"),
  "network allowLocalBinding false": lambda s: s["sandbox"]["network"].__setitem__("allowLocalBinding", False),
  "network allowLocalBinding missing": lambda s: s["sandbox"]["network"].pop("allowLocalBinding"),
  "network allowLocalBinding string true": lambda s: s["sandbox"]["network"].__setitem__("allowLocalBinding", "true"),
  "network allowLocalBinding number 1": lambda s: s["sandbox"]["network"].__setitem__("allowLocalBinding", 1),
  "network gains allowUnixSockets": lambda s: s["sandbox"]["network"].__setitem__("allowUnixSockets", "/tmp/x"),
  "network gains allowAllUnixSockets": lambda s: s["sandbox"]["network"].__setitem__("allowAllUnixSockets", True),
  "network gains another key": lambda s: s["sandbox"]["network"].__setitem__("httpProxyPort", 8080),
  "filesystem gains allowWrite ~": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", ["~"]),
  "filesystem gains allowWrite /": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", ["/"]),
  "filesystem gains allowWrite ~/.ssh": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", ["~/.ssh"]),
  "filesystem gains allowWrite ~/.gradle": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", ["~/.gradle"]),
  "filesystem gains allowWrite .claude": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", [".claude"]),
  "filesystem gains allowWrite __FRAMEWORK_ROOT__": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", ["__FRAMEWORK_ROOT__"]),
  "filesystem gains allowWrite ~/.gradle-agent": lambda s: s["sandbox"]["filesystem"].__setitem__("allowWrite", ["~/.gradle-agent"]),
  "filesystem gains allowRead": lambda s: s["sandbox"]["filesystem"].__setitem__("allowRead", ["/tmp"]),
  "network not an object": lambda s: s["sandbox"].__setitem__("network", []),
  "network host GitHub.com": lambda s: s["sandbox"]["network"]["allowedDomains"].__setitem__(0, "GitHub.com"),
  "network host trailing dot github.com.": lambda s: s["sandbox"]["network"]["allowedDomains"].__setitem__(0, "github.com."),
  "drop deny Edit(~/.colima/**)": drop_from(P, "Edit(~/.colima/**)"),
  "drop deny Edit(~/.docker-agent/**)": drop_from(P, "Edit(~/.docker-agent/**)"),
  "drop deny Read(~/.colima/_lima/_config/**)": drop_from(P, "Read(~/.colima/_lima/_config/**)"),
  "drop deny Edit(~/.colima-agents-setup/**)": drop_from(P, "Edit(~/.colima-agents-setup/**)"),
  "drop deny Edit(~/.colima-agents-empty/**)": drop_from(P, "Edit(~/.colima-agents-empty/**)"),
  "drop deny Edit(~/agents-setup/**)": drop_from(P, "Edit(~/agents-setup/**)"),
  "drop denyWrite ~/.colima": drop_from(DW, "~/.colima"),
  "drop denyWrite ~/.docker-agent": drop_from(DW, "~/.docker-agent"),
  "drop denyWrite ~/.colima-agents-setup": drop_from(DW, "~/.colima-agents-setup"),
  "drop denyWrite ~/.colima-agents-empty": drop_from(DW, "~/.colima-agents-empty"),
  "drop denyWrite ~/agents-setup": drop_from(DW, "~/agents-setup"),
  "drop denyRead ~/.colima/_lima/_config": drop_from(DR, "~/.colima/_lima/_config"),
  "alter deny Edit(~/.colima/*)": sub(P, "Edit(~/.colima/**)", "Edit(~/.colima/*)"),
  "alter deny Edit(~/.docker-agent/*)": sub(P, "Edit(~/.docker-agent/**)", "Edit(~/.docker-agent/*)"),
  "alter deny Read(~/.colima/_lima/*)": sub(P, "Read(~/.colima/_lima/_config/**)", "Read(~/.colima/_lima/*)"),
  "alter denyWrite ~/.colima/agents": sub(DW, "~/.colima", "~/.colima/agents"),
  "alter denyWrite ~/.docker-agent/x": sub(DW, "~/.docker-agent", "~/.docker-agent/x"),
  "alter denyRead ~/.colima/_lima": sub(DR, "~/.colima/_lima/_config", "~/.colima/_lima"),
  "swap deny action Edit(~/.colima/_lima/_config/**)": sub(P, "Read(~/.colima/_lima/_config/**)", "Edit(~/.colima/_lima/_config/**)"),
  "extra deny Edit(~/.colima-extra/**)": lambda s: s["permissions"]["deny"].append("Edit(~/.colima-extra/**)"),
  "duplicate deny Edit(~/.colima/**)": lambda s: s["permissions"]["deny"].append("Edit(~/.colima/**)"),
  "case variant deny Edit(~/.Colima/**)": sub(P, "Edit(~/.colima/**)", "Edit(~/.Colima/**)"),
  "extra deny Read(~/.docker-agent/**)": lambda s: s["permissions"]["deny"].append("Read(~/.docker-agent/**)"),
}
# Keep these four tuples equal to the copies in scripts/validate-claude-settings.py;
# the self-test below asserts equality so the generated mutation tests cannot drift.
PROTECTED_FILES = ("opencode.json", ".git/config", "scripts/set-mode.sh", "scripts/doctor.sh",
                   "scripts/claude-operator.sh", "scripts/claude-settings.sh", "scripts/coordinate.sh",
                   "scripts/validate-claude-settings.py", "scripts/terminal-setup.sh",
                   "scripts/claude-notify.sh", "scripts/sync-main.sh", "scripts/validate-project.sh",
                   "scripts/claude-provider.sh", "scripts/validate-agents.sh",
                   "scripts/claude-statusline.sh", "scripts/claude-profile.sh",
                   "scripts/validate-framework.sh", "scripts/validate-workflows.sh")
PROTECTED_DIRS = (".opencode", "adapters/claude/iterm2", ".git/hooks")
RUNTIME_DENIES = ("Edit(~/.local/share/gnovoa/board/**)", "Edit(~/.local/state/gnovoa/terminal-backup/**)",
                  "Edit(~/Library/Application Support/iTerm2/DynamicProfiles/**)")
RUNTIME_DENYWRITE = ("~/.local/share/gnovoa/board", "~/.local/state/gnovoa/terminal-backup",
                     "~/Library/Application Support/iTerm2/DynamicProfiles")
for target in PROTECTED_FILES:
    mutations["drop deny Edit(/%s)" % target] = drop("Edit(/%s)" % target)
    mutations["drop deny Edit(/__FRAMEWORK_ROOT__/%s)" % target] = drop("Edit(/__FRAMEWORK_ROOT__/%s)" % target)
    mutations["drop denyWrite %s" % target] = drop_from(DW, target)
    mutations["drop denyWrite __FRAMEWORK_ROOT__/%s" % target] = drop_from(DW, "__FRAMEWORK_ROOT__/" + target)
for target in PROTECTED_DIRS:
    mutations["drop deny Edit(/%s/**)" % target] = drop("Edit(/%s/**)" % target)
    mutations["drop deny Edit(/__FRAMEWORK_ROOT__/%s/**)" % target] = drop("Edit(/__FRAMEWORK_ROOT__/%s/**)" % target)
    mutations["drop denyWrite %s" % target] = drop_from(DW, target)
    mutations["drop denyWrite __FRAMEWORK_ROOT__/%s" % target] = drop_from(DW, "__FRAMEWORK_ROOT__/" + target)
for entry in RUNTIME_DENIES:
    mutations["drop deny " + entry] = drop(entry)
for entry in RUNTIME_DENYWRITE:
    mutations["drop denyWrite " + entry] = drop_from(DW, entry)
bad = []
# The protected-path lists live in this script (to generate mutations) and in
# validate-claude-settings.py (to require entries). Fail on any drift.
const_names = ("PROTECTED_FILES", "PROTECTED_DIRS", "RUNTIME_DENIES", "RUNTIME_DENYWRITE")
def py_constants(path):
    found = {}
    for node in ast.parse(open(path, encoding="utf-8").read()).body:
        if (isinstance(node, ast.Assign) and len(node.targets) == 1
                and isinstance(node.targets[0], ast.Name) and node.targets[0].id in const_names):
            found[node.targets[0].id] = ast.literal_eval(node.value)
    return found
py_constants_map = py_constants("scripts/validate-claude-settings.py")
bash_source = open("scripts/validate-agents.sh", encoding="utf-8").read()
for const_name in const_names:
    match = re.search(r"(?ms)^%s = (\(.*?\))[ \t]*$" % const_name, bash_source)
    bash_value = ast.literal_eval(match.group(1)) if match else None
    if match is None or py_constants_map.get(const_name) != bash_value:
        bad.append("protected-path constants drift between validate-claude-settings.py and validate-agents.sh: " + const_name)
for name, mutate in mutations.items():
    s = json.loads(json.dumps(base)); mutate(s); path = tmp + "/mut.json"; json.dump(s, open(path, "w"))
    r = subprocess.run([sys.executable, "-B", "-I", "scripts/validate-claude-settings.py", path, path, root], capture_output=True)
    if r.returncode == 0 or b'Traceback' in r.stderr: bad.append('mutation accepted or crashed: ' + name)
def run_settings(a1, a2):
    return subprocess.run([sys.executable, "-B", "-I", "scripts/validate-claude-settings.py", a1, a2, root], capture_output=True)
text = open(".claude/settings.json", encoding="utf-8").read()
dup_cases = {
  "model": ('"model": "sonnet",', '"model": "sonnet",\n  "model": "sonnet",'),
  "network": ('"network": {', '"network": {},\n    "network": {'),
  "allowLocalBinding": ('"allowLocalBinding": true', '"allowLocalBinding": true,\n      "allowLocalBinding": true'),
  "deny": ('"deny": [', '"deny": [],\n    "deny": ['),
}
for label, (old, new) in dup_cases.items():
    mutated = text.replace(old, new, 1)
    if mutated == text: bad.append("duplicate-key text edit did not change text: " + label); continue
    try: json.loads(mutated)
    except ValueError as exc: bad.append("duplicate-key plain json.loads failed: %s: %s" % (label, exc)); continue
    path = tmp + "/dup-" + label + ".json"
    open(path, "w", encoding="utf-8").write(mutated)
    r = run_settings(path, path)
    if r.returncode == 0 or b"Traceback" in r.stderr or b"duplicate JSON key" not in r.stderr:
        bad.append("duplicate-key case not rejected cleanly: " + label)
old, new = dup_cases["model"]
mutated = text.replace(old, new, 1)
if mutated == text: bad.append("duplicate-key template/generated split edit did not change text")
else:
    try: json.loads(mutated)
    except ValueError as exc: bad.append("duplicate-key split plain json.loads failed: %s" % exc)
    else:
        path = tmp + "/dup-generated.json"
        open(path, "w", encoding="utf-8").write(mutated)
        r = run_settings(".claude/settings.json", path)
        if r.returncode == 0 or b"Traceback" in r.stderr or b"duplicate JSON key" not in r.stderr:
            bad.append("duplicate-key template/generated split not rejected cleanly")
if run_settings(".claude/settings.json", ".claude/settings.json").returncode != 0:
    bad.append("unmodified .claude/settings.json rejected")
for b in bad: print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
PY
  python3 -B -I scripts/test-bash-guard.py ".claude/hooks/bash-guard.py" "scripts/fixtures/claude-guard/bash-cases.txt" || fail "Claude Bash guard behavioural tests failed"
  READONLY_REVIEWERS="$READONLY_REVIEWERS" python3 -B -I - ".claude/hooks/ro-guard.py" "scripts/fixtures/claude-guard/cases.txt" <<'PY' || fail "Claude guard self-test failed"
import importlib.util, json, os, subprocess, sys
guard, cases = sys.argv[1], sys.argv[2]
spec = importlib.util.spec_from_file_location("g", guard); g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
bad = []; seen = {"allow": 0, "deny": 0, "passthru": 0}
def run_main(payload):
    r = subprocess.run([sys.executable, "-B", guard], input=payload, capture_output=True, text=True, timeout=20)
    return r.returncode, r.stdout
if set(os.environ["READONLY_REVIEWERS"].split()) != set(g.GUARDED): bad.append("GUARDED must equal the read-only reviewers")
for line in open(cases):
    if line.startswith("#") or not line.strip(): continue
    want, agent, cmd = line.rstrip("\n").split("|", 2)
    cmd = cmd.replace("\\n", "\n").replace("\\r", "\r").replace("\\0", "\0"); seen[want] += 1
    payload = {"tool_name": "Bash", "agent_type": agent, "tool_input": {"command": cmd}}
    v = g.decide(payload); got = "passthru" if v is None else v[0]
    if got != want: bad.append("%r %r: want %s got %s" % (agent, cmd, want, got)); continue
    rc, out = run_main(json.dumps(payload))  # exercise main(): JSON contract and exit status
    if rc != 0: bad.append("main() exited %d for %r" % (rc, cmd)); continue
    res = json.loads(out)["hookSpecificOutput"] if out.strip() else None
    if want == "passthru" and res is not None: bad.append("passthru printed output for %r" % cmd)
    if want == "deny" and (res is None or res["permissionDecision"] != "deny"): bad.append("main() did not deny %r" % cmd)
    if want == "allow":
        new = res.get("updatedInput", {}).get("command", cmd)
        if any(ord(c) < 32 for c in new): bad.append("rewritten command has control characters: %r" % new)
        if new.startswith("git "):
            if not new.startswith("git -c core.fsmonitor=false -c core.hooksPath=/dev/null -c core.pager=cat "): bad.append("git not hardened: " + new)
            if g.shlex.split(cmd)[1] in ("diff", "show", "log") and ("--no-textconv" not in new or "--no-ext-diff" not in new): bad.append("textconv/ext-diff not disabled: " + new)
if min(seen.values()) == 0 or sum(seen.values()) < 40: bad.append("guard fixture is too small or lacks a category: %r" % seen)
for raw in ("not json", "{}", json.dumps({"tool_name": "Bash", "agent_type": "code-reviewer", "tool_input": None}),
            json.dumps({"tool_name": "Bash", "agent_type": "code-reviewer", "tool_input": {"command": 7}})):
    rc, out = run_main(raw)
    if '"deny"' not in out and raw != "{}": bad.append("main() must fail closed on malformed input: %r" % raw)
    if raw == "{}" and out.strip(): bad.append("main() must pass through a payload with no tool")
for b in bad: print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
PY
fi
if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Claude Code adapter verified ($CANONICAL_COUNT-role parity, exact tool profiles, model routing, settings policy, settings generator, operator hook merge, wired Bash guard, staged guard, no CLAUDE.md)"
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
  # Frontier roles (principal-developer, enterprise-reviewer, human-assurance-reviewer, security-reviewer, architect) must stay on FRONTIER_MODELS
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

run_json_config_case() {
  local name="$1" expectation="$2" file="$3" expected_reason="${4:-}"
  local output status
  if output="$(validate_opencode_json_config "$file" 2>&1)"; then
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
run_profile_case "positive-delivery-manager-opencode" pass opencode delivery-manager ".opencode/agents/delivery-manager.md"
run_profile_case "positive-delivery-manager-cursor" pass cursor delivery-manager ".cursor/agents/delivery-manager.md"
run_profile_case "positive-product-qa-opencode" pass opencode product-qa ".opencode/agents/product-qa.md"
run_profile_case "positive-product-qa-cursor" pass cursor product-qa ".cursor/agents/product-qa.md"

for reviewer_role in $READONLY_REVIEWERS; do
  run_profile_case "positive-${reviewer_role}-opencode" pass opencode "$reviewer_role" ".opencode/agents/${reviewer_role}.md"
  run_profile_case "positive-${reviewer_role}-cursor" pass cursor "$reviewer_role" ".cursor/agents/${reviewer_role}.md"
done
write_perm_fixture "$TMP_DIR/har-missing-subagent.md" "edit|*|deny" "shell|*|deny"
run_profile_case "human-assurance-reviewer-missing-subagent" fail opencode human-assurance-reviewer "$TMP_DIR/har-missing-subagent.md" "deny 'subagent'"
for reviewer_role in code-reviewer security-reviewer principal-developer enterprise-reviewer; do
  write_perm_fixture "$TMP_DIR/${reviewer_role}-missing-subagent.md" "edit|*|deny" "shell|*|deny"
  run_profile_case "${reviewer_role}-missing-subagent" fail opencode "$reviewer_role" "$TMP_DIR/${reviewer_role}-missing-subagent.md" "deny 'subagent'"
done
write_perm_fixture "$TMP_DIR/code-reviewer-subagent-override.md" "edit|*|deny" "shell|*|deny" "subagent|*|deny" "subagent|*|allow"
run_profile_case "code-reviewer-subagent-override" fail opencode code-reviewer "$TMP_DIR/code-reviewer-subagent-override.md" "deny 'subagent'"
write_perm_fixture "$TMP_DIR/code-reviewer-subagent-wildcard-override.md" "edit|*|deny" "shell|*|deny" "subagent|*|deny" '"*"|*|allow'
run_profile_case "code-reviewer-subagent-wildcard-override" fail opencode code-reviewer "$TMP_DIR/code-reviewer-subagent-wildcard-override.md" "deny 'subagent'"
cat > "$TMP_DIR/code-reviewer-subagent-comment-override.md" <<'EOF'
---
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: allow # later override with trailing comment
---
EOF
run_profile_case "code-reviewer-subagent-comment-override" fail opencode code-reviewer "$TMP_DIR/code-reviewer-subagent-comment-override.md" "unrecognised effect value"
cat > "$TMP_DIR/code-reviewer-subagent-inline-map.md" <<'EOF'
---
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
  - { action: subagent, resource: "*", effect: allow }
---
EOF
run_profile_case "code-reviewer-subagent-inline-map" fail opencode code-reviewer "$TMP_DIR/code-reviewer-subagent-inline-map.md" "unsupported inline-map"
cat > "$TMP_DIR/architect-inline-map.md" <<'EOF'
---
permissions:
  - { action: edit, resource: "*", effect: allow }
---
EOF
run_profile_case "architect-inline-map" fail opencode architect "$TMP_DIR/architect-inline-map.md" "unsupported inline-map"
write_perm_fixture "$TMP_DIR/har-missing-shell.md" "edit|*|deny" "subagent|*|deny"
run_profile_case "human-assurance-reviewer-missing-shell" fail opencode human-assurance-reviewer "$TMP_DIR/har-missing-shell.md" "deny 'shell'"
write_perm_fixture "$TMP_DIR/har-edit-override.md" "edit|*|deny" "edit|*|allow" "shell|*|deny" "subagent|*|deny"
run_profile_case "human-assurance-reviewer-edit-override" fail opencode human-assurance-reviewer "$TMP_DIR/har-edit-override.md" "deny 'edit'"
write_perm_fixture "$TMP_DIR/har-read-denied.md" "edit|*|deny" "shell|*|deny" "subagent|*|deny" "read|*|deny"
run_profile_case "human-assurance-reviewer-read-denied" fail opencode human-assurance-reviewer "$TMP_DIR/har-read-denied.md" "preserve read-only inspection action 'read'"
write_cursor_fixture "$TMP_DIR/har-cursor-missing-readonly.md" "human-assurance-reviewer" "false"
run_profile_case "human-assurance-reviewer-cursor-missing-readonly" fail cursor human-assurance-reviewer "$TMP_DIR/har-cursor-missing-readonly.md" "must set 'readonly: true'"
run_profile_case "positive-human-assurance-reviewer-cursor-shell-prompt" pass cursor-no-shell human-assurance-reviewer ".cursor/agents/human-assurance-reviewer.md"
run_profile_case "positive-human-assurance-reviewer-cursor-subagent-prompt" pass cursor-no-subagent human-assurance-reviewer ".cursor/agents/human-assurance-reviewer.md"
sed 's/must not run shell commands/read only/' ".cursor/agents/human-assurance-reviewer.md" > "$TMP_DIR/har-cursor-missing-shell-phrase.md"
run_profile_case "human-assurance-reviewer-cursor-missing-shell-phrase" fail cursor-no-shell human-assurance-reviewer "$TMP_DIR/har-cursor-missing-shell-phrase.md" "must state the no-shell constraint"
sed 's/must not dispatch subagents/read only/' ".cursor/agents/human-assurance-reviewer.md" > "$TMP_DIR/har-cursor-missing-subagent-phrase.md"
run_profile_case "human-assurance-reviewer-cursor-missing-subagent-phrase" fail cursor-no-subagent human-assurance-reviewer "$TMP_DIR/har-cursor-missing-subagent-phrase.md" "must state the no-subagent constraint"
write_perm_fixture "$TMP_DIR/er-missing-shell.md" "edit|*|deny"
run_profile_case "enterprise-reviewer-missing-shell" fail opencode enterprise-reviewer "$TMP_DIR/er-missing-shell.md" "deny 'shell'"
write_cursor_fixture "$TMP_DIR/cr-cursor-missing-readonly.md" "code-reviewer" "false"
run_profile_case "code-reviewer-cursor-missing-readonly" fail cursor code-reviewer "$TMP_DIR/cr-cursor-missing-readonly.md" "must set 'readonly: true'"

write_perm_fixture "$TMP_DIR/pm-missing-subagent.md" "edit|*|deny" "shell|*|deny"
run_profile_case "product-manager-missing-subagent" fail opencode product-manager "$TMP_DIR/pm-missing-subagent.md" "deny 'subagent'"
write_perm_fixture "$TMP_DIR/pm-edit-override.md" "edit|*|deny" "edit|*|allow" "shell|*|deny" "subagent|*|deny"
run_profile_case "product-manager-edit-override" fail opencode product-manager "$TMP_DIR/pm-edit-override.md" "deny 'edit'"
write_perm_fixture "$TMP_DIR/dm-missing-shell.md" "edit|*|deny" "subagent|*|deny"
run_profile_case "delivery-manager-missing-shell" fail opencode delivery-manager "$TMP_DIR/dm-missing-shell.md" "deny 'shell'"
write_perm_fixture "$TMP_DIR/dm-read-denied.md" "edit|*|deny" "shell|*|deny" "subagent|*|deny" "read|*|deny"
run_profile_case "delivery-manager-read-denied" fail opencode delivery-manager "$TMP_DIR/dm-read-denied.md" "preserve read-only discovery action 'read'"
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

{
  printf '%s\n' '---' 'description: "Reviewer literal-tab resource injection fixture."' 'mode: subagent' 'permissions:'
  printf '%s\n' '  - action: edit' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: shell' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: subagent' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: shell'
  printf '    resource: "git\t*"\n'
  printf '%s\n' '    effect: allow' '---'
} > "$TMP_DIR/code-reviewer-tab-resource.md"
run_profile_case "code-reviewer-tab-resource" fail opencode code-reviewer "$TMP_DIR/code-reviewer-tab-resource.md" "unsupported control character"

{
  printf '%s\n' '---' 'description: "Product QA YAML escape resource fixture."' 'mode: subagent' 'permissions:'
  printf '%s\n' '  - action: edit' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: subagent' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: shell' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: shell'
  printf '%s\n' '    resource: "\x2a"'
  printf '%s\n' '    effect: allow' '---'
} > "$TMP_DIR/product-qa-yaml-escape-resource.md"
run_profile_case "product-qa-yaml-escape-resource" fail opencode product-qa "$TMP_DIR/product-qa-yaml-escape-resource.md" "unsupported backslash escape"

{
  printf '%s\n' '---' 'description: "Reviewer YAML alias resource fixture."' 'mode: subagent' 'permissions:'
  printf '%s\n' '  - action: edit' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: shell' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: subagent' '    resource: "*"' '    effect: deny'
  printf '%s\n' '  - action: shell' '    resource: *alias' '    effect: allow' '---'
} > "$TMP_DIR/code-reviewer-yaml-alias-resource.md"
run_profile_case "code-reviewer-yaml-alias-resource" fail opencode code-reviewer "$TMP_DIR/code-reviewer-yaml-alias-resource.md" "unsupported YAML alias"

cat > "$TMP_DIR/code-reviewer-unknown-top-level.md" <<'EOF'
---
description: "Unknown top-level key fixture."
mode: subagent
model: example
---
EOF
run_profile_case "code-reviewer-unknown-top-level-key" fail opencode code-reviewer "$TMP_DIR/code-reviewer-unknown-top-level.md" "unrecognised top-level frontmatter key"

cat > "$TMP_DIR/code-reviewer-escaped-permissions-key.md" <<'EOF'
---
description: "Escaped permissions key fixture."
mode: subagent
"permission\x73":
  - action: edit
    resource: "*"
    effect: allow
---
EOF
run_profile_case "code-reviewer-escaped-permissions-key" fail opencode code-reviewer "$TMP_DIR/code-reviewer-escaped-permissions-key.md" "unrecognised top-level frontmatter key"

cat > "$TMP_DIR/code-reviewer-legacy-tools.md" <<'EOF'
---
description: "Legacy tools key fixture."
mode: subagent
tools:
  edit: false
---
EOF
run_profile_case "code-reviewer-legacy-tools-key" fail opencode code-reviewer "$TMP_DIR/code-reviewer-legacy-tools.md" "unsupported legacy permission/tools key"

cat > "$TMP_DIR/code-reviewer-no-space-action-colon.md" <<'EOF'
---
description: "Missing whitespace after action colon fixture."
mode: subagent
permissions:
  - action:edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-no-space-action-colon" fail opencode code-reviewer "$TMP_DIR/code-reviewer-no-space-action-colon.md" "unrecognised permission field"

cat > "$TMP_DIR/code-reviewer-no-space-resource-colon.md" <<'EOF'
---
description: "Missing whitespace after resource colon fixture."
mode: subagent
permissions:
  - action: edit
    resource:'*'
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-no-space-resource-colon" fail opencode code-reviewer "$TMP_DIR/code-reviewer-no-space-resource-colon.md" "unrecognised permission line"

cat > "$TMP_DIR/code-reviewer-no-space-effect-colon.md" <<'EOF'
---
description: "Missing whitespace after effect colon fixture."
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect:deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-no-space-effect-colon" fail opencode code-reviewer "$TMP_DIR/code-reviewer-no-space-effect-colon.md" "unrecognised permission line"

cat > "$TMP_DIR/code-reviewer-unclosed-description.md" <<'EOF'
---
description: "Unclosed description quote fixture
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-unclosed-description" fail opencode code-reviewer "$TMP_DIR/code-reviewer-unclosed-description.md" "description has an unclosed or mispaired quote"

cat > "$TMP_DIR/code-reviewer-mispaired-description.md" <<'EOF'
---
description: "Mispaired description" quote" fixture."
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-mispaired-description" fail opencode code-reviewer "$TMP_DIR/code-reviewer-mispaired-description.md" "description has a mispaired or extra quote"

cat > "$TMP_DIR/code-reviewer-description-backslash.md" <<'EOF'
---
description: "Description with \x backslash escape fixture."
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-description-backslash" fail opencode code-reviewer "$TMP_DIR/code-reviewer-description-backslash.md" "description has an unsupported backslash escape"

cat > "$TMP_DIR/code-reviewer-invalid-mode.md" <<'EOF'
---
description: "Invalid mode value fixture."
mode: all
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-invalid-mode" fail opencode code-reviewer "$TMP_DIR/code-reviewer-invalid-mode.md" "mode must be primary or subagent"

cat > "$TMP_DIR/code-reviewer-no-space-mode.md" <<'EOF'
---
description: "Missing whitespace after mode colon fixture."
mode:subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
---
EOF
run_profile_case "code-reviewer-no-space-mode-colon" fail opencode code-reviewer "$TMP_DIR/code-reviewer-no-space-mode.md" "description/mode key requires whitespace after colon"

printf '%s\n' '{"agents":{"code-reviewer":{"model":"example"}}}' > "$TMP_DIR/opencode-config-safe.json"
run_json_config_case "opencode-config-safe" pass "$TMP_DIR/opencode-config-safe.json"
printf '%s\n' '{"agents":{"code-reviewer":{"permissions":[]}}}' > "$TMP_DIR/opencode-config-hardened-permissions.json"
run_json_config_case "opencode-config-hardened-permissions" fail "$TMP_DIR/opencode-config-hardened-permissions.json" "must not define 'permissions'"
printf '%s\n' '{"agents":{"product-qa":{"permission":{"edit":"allow"}}}}' > "$TMP_DIR/opencode-config-hardened-permission.json"
run_json_config_case "opencode-config-hardened-permission" fail "$TMP_DIR/opencode-config-hardened-permission.json" "must not define 'permission'"
printf '%s\n' '{"agents":{"product-manager":{"tools":{"shell":false}}}}' > "$TMP_DIR/opencode-config-hardened-tools.json"
run_json_config_case "opencode-config-hardened-tools" fail "$TMP_DIR/opencode-config-hardened-tools.json" "must not define 'tools'"
printf '%s\n' '{"permission":{"edit":"allow"}}' > "$TMP_DIR/opencode-config-top-level-permission.json"
run_json_config_case "opencode-config-top-level-permission" fail "$TMP_DIR/opencode-config-top-level-permission.json" "top-level 'permission' block"
printf '%s\n' '{bad' > "$TMP_DIR/opencode-config-invalid-json.json"
run_json_config_case "opencode-config-invalid-json" fail "$TMP_DIR/opencode-config-invalid-json.json" "cannot parse JSON"
printf '%s\n' '[]' > "$TMP_DIR/opencode-config-array-root.json"
run_json_config_case "opencode-config-array-root" fail "$TMP_DIR/opencode-config-array-root.json" "config root must be a JSON object"
printf '%s\n' '{"agents":[]}' > "$TMP_DIR/opencode-config-agents-array.json"
run_json_config_case "opencode-config-agents-array" fail "$TMP_DIR/opencode-config-agents-array.json" "'agents' must be a JSON object"
printf '%s\n' '{"agents":{"code-reviewer":"model"}}' > "$TMP_DIR/opencode-config-non-dict-entry.json"
run_json_config_case "opencode-config-non-dict-entry" fail "$TMP_DIR/opencode-config-non-dict-entry.json" "must be a JSON object"
printf '%s\n' '{"agent":{"code-reviewer":{"permissions":[]}}}' > "$TMP_DIR/opencode-config-top-level-agent.json"
run_json_config_case "opencode-config-top-level-agent" fail "$TMP_DIR/opencode-config-top-level-agent.json" "top-level 'agent' block"
printf '%s\n' '{"mode":"primary"}' > "$TMP_DIR/opencode-config-top-level-mode.json"
run_json_config_case "opencode-config-top-level-mode" fail "$TMP_DIR/opencode-config-top-level-mode.json" "top-level 'mode' block"
printf '%s\n' '{"agents":{"product-qa":{"model":"a","model":"b"}}}' > "$TMP_DIR/opencode-config-duplicate-key.json"
run_json_config_case "opencode-config-duplicate-key" fail "$TMP_DIR/opencode-config-duplicate-key.json" "duplicate JSON key"
printf '%s\n' '{"agents":{"product-qa":{"model":"a","temperature":1}}}' > "$TMP_DIR/opencode-config-product-qa-extra-key.json"
run_json_config_case "opencode-config-product-qa-extra-key" fail "$TMP_DIR/opencode-config-product-qa-extra-key.json" "defines disallowed key 'temperature'"
printf '%s\n' '{"agents":{"code-reviewer":{"description":"not allowed"}}}' > "$TMP_DIR/opencode-config-disallowed-description.json"
run_json_config_case "opencode-config-disallowed-description" fail "$TMP_DIR/opencode-config-disallowed-description.json" "defines disallowed key 'description'"

if [[ "$ERRORS" -eq "$ERRORS_BEFORE" ]]; then
  pass "Role-profile positive/negative self-tests passed"
fi

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nAgent validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi

printf '\nAll agent validation checks PASSED (%d roles).\n' "$CANONICAL_COUNT"
