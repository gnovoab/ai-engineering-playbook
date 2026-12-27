#!/usr/bin/env bash
# set-mode.sh — Switch AI cost/quality mode profiles for OpenCode
# Usage: ./scripts/set-mode.sh [status|0|1|2|3|4|adaptive|adaptive status|adaptive off]
#
# This script deep-merges the selected mode profile into both:
#   - ./opencode.json (project config)
#   - ~/.config/opencode/opencode.json (user config)
# while preserving permissions, plugins, provider catalogs, and unrelated settings.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

PROJECT_CONFIG="$ROOT_DIR/opencode.json"
USER_CONFIG="$HOME/.config/opencode/opencode.json"
MODES_DIR="$ROOT_DIR/.opencode/modes"
STATE_FILE="$ROOT_DIR/.opencode/mode-state.json"
BACKUP_DIR="$ROOT_DIR/.opencode/.backups"

# Ensure backup directory exists
mkdir -p "$BACKUP_DIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }
log_success() { echo -e "${GREEN}[OK]${NC} $*"; }

usage() {
  cat <<'EOF'
Usage: ./scripts/set-mode.sh [command]

Commands:
  status              Show current active mode and configuration
  0                   Switch to Level 0 — Free (zero-cost cloud inference)
  1                   Switch to Level 1 — OpenCode Go (everyday development) [DEFAULT]
  2                   Switch to Level 2 — Freelance (personal commercial, ~$20-35/mo)
  3                   Switch to Level 3 — Professional (production systems, ~$60-120/mo)
  4                   Switch to Level 4 — Enterprise (critical systems, ~$350-850/mo)
  adaptive            Enable Adaptive Mode (selective per-task escalation from base Level 1)
  adaptive status     Show Adaptive Mode state
  adaptive off        Disable Adaptive Mode

Notes:
  - Level 1 (OpenCode Go) must remain active when finished unless explicitly changed.
  - Adaptive Mode keeps Level 1 as base; escalations are tracked but require manual --agent/--model override.
  - Run 'opencode run --help' to see --agent and --model flags for manual escalation.
  - After switching, run '/new' or restart OpenCode to reload config.
EOF
}

# Validate JSON syntax
validate_json() {
  local file="$1"
  python3 -m json.tool "$file" > /dev/null 2>&1
}

# Deep merge using Python (preserves unrelated keys)
deep_merge() {
  local target_file="$1"
  local source_file="$2"
  local output_file="$3"

  python3 <<PYEOF
import json
import sys

with open("$target_file", "r") as f:
    target = json.load(f)

with open("$source_file", "r") as f:
    source = json.load(f)

def deep_merge_dict(target, source):
    """Recursively merge source into target, preserving target keys not in source."""
    for key, value in source.items():
        if key in target and isinstance(target[key], dict) and isinstance(value, dict):
            deep_merge_dict(target[key], value)
        else:
            target[key] = value
    return target

# Normalize "providers" to "provider" if present (OpenCode V2 uses singular)
if "providers" in target and "provider" not in target:
    target["provider"] = target.pop("providers")
if "providers" in source:
    source = {k: v for k, v in source.items() if k != "providers"}

# Merge only the model assignments and _meta, preserve everything else
# We merge: model, agents, and _meta (if present)
keys_to_merge = ["model", "agents", "_meta"]
for key in keys_to_merge:
    if key in source:
        if key in target and isinstance(target[key], dict) and isinstance(source[key], dict):
            deep_merge_dict(target[key], source[key])
        else:
            target[key] = source[key]

with open("$output_file", "w") as f:
    json.dump(target, f, indent=2)
PYEOF
}

# Backup a config file
backup_config() {
  local config_file="$1"
  local timestamp=$(date +"%Y%m%d-%H%M%S")
  local basename=$(basename "$config_file")
  cp "$config_file" "$BACKUP_DIR/${basename}.${timestamp}.bak"
  echo "$BACKUP_DIR/${basename}.${timestamp}.bak"
}

# Restore from backup
restore_backup() {
  local backup_file="$1"
  local target_file="$2"
  cp "$backup_file" "$target_file"
}

# Run all validation checks
run_validations() {
  local config_file="$1"
  local label="$2"

  log_info "Validating $label..."
  if ! validate_json "$config_file"; then
    log_error "$label: JSON syntax invalid"
    return 1
  fi
  log_success "$label: JSON syntax OK"

  # opencode debug config runs against the project config
  if [[ "$label" == "project config" ]]; then
    log_info "Running opencode debug config..."
    if ! opencode debug config > /dev/null 2>&1; then
      log_error "opencode debug config failed"
      return 1
    fi
    log_success "opencode debug config OK"
  fi

  # validate-agents.sh
  log_info "Running validate-agents.sh..."
  if ! ./scripts/validate-agents.sh > /dev/null 2>&1; then
    log_error "validate-agents.sh failed"
    return 1
  fi
  log_success "validate-agents.sh OK"

  return 0
}

# Show current status
show_status() {
  echo "=== AI Cost/Quality Mode Status ==="
  echo

  # Read state
  local active_mode=1
  local adaptive_enabled=false
  local adaptive_base=1
  if [[ -f "$STATE_FILE" ]]; then
    active_mode=$(python3 -c "import json; print(json.load(open('$STATE_FILE')).get('active_mode', 1))" 2>/dev/null || echo 1)
    adaptive_enabled=$(python3 -c "import json; print(json.load(open('$STATE_FILE')).get('adaptive_mode', {}).get('enabled', False))" 2>/dev/null || echo false)
    adaptive_base=$(python3 -c "import json; print(json.load(open('$STATE_FILE')).get('adaptive_mode', {}).get('base_mode', 1))" 2>/dev/null || echo 1)
  fi

  local mode_names=("Free" "OpenCode Go" "Freelance" "Professional" "Enterprise")
  echo "Active Mode: Level $active_mode — ${mode_names[$active_mode]}"
  echo "Adaptive Mode: $([[ "$adaptive_enabled" == "True" ]] && echo "ENABLED (base: Level $adaptive_base)" || echo "DISABLED")"
  echo

  # Show key model assignments from project config
  if [[ -f "$PROJECT_CONFIG" ]]; then
    echo "Key Model Assignments (project config):"
    python3 <<PYEOF
import json
with open("$PROJECT_CONFIG") as f:
    cfg = json.load(f)
print(f"  Default: {cfg.get('model', 'N/A')}")
for agent in ['architect', 'security-reviewer', 'principal-developer', 'engineering-assurance-lead', 'backend-developer', 'frontend-developer', 'qa-engineer', 'code-reviewer', 'title', 'summary', 'compaction']:
    if 'agents' in cfg and agent in cfg['agents']:
        print(f"  {agent}: {cfg['agents'][agent].get('model', 'N/A')}")
PYEOF
  fi
  echo

  # Budget info
  if [[ -f "$ROOT_DIR/.opencode/budget.json" ]]; then
    echo "Budget Guardrails:"
    python3 <<PYEOF
import json
with open("$ROOT_DIR/.opencode/budget.json") as f:
    b = json.load(f)
print(f"  Monthly API Budget: \${b.get('monthly_api_budget_usd', 'N/A')}")
print(f"  Warning Threshold: {b.get('warning_threshold_pct', 'N/A')}% (\${b.get('warning_threshold_usd', 'N/A')})")
print(f"  Hard Budget (requires approval): \${b.get('hard_api_budget_usd', 'N/A')}")
print(f"  OpenCode Go Subscription: ~\${b.get('opencode_go_subscription_usd', 'N/A')}/mo (separate)")
PYEOF
  fi
  echo

  # Reminder
  echo "Note: Run '/new' or restart OpenCode after changing modes to reload configuration."
}

# Apply a mode profile
apply_mode() {
  local level="$1"
  local level_name
  case "$level" in
    0) level_name="free" ;;
    1) level_name="go" ;;
    2) level_name="freelance" ;;
    3) level_name="professional" ;;
    4) level_name="enterprise" ;;
    *) log_error "Invalid level: $level"; return 1 ;;
  esac
  local mode_file="$MODES_DIR/level-${level}-${level_name}.json"

  if [[ ! -f "$mode_file" ]]; then
    log_error "Mode profile not found: $mode_file"
    return 1
  fi

  log_info "Applying Level $level profile from $mode_file"

  # Backup both configs
  local project_backup=$(backup_config "$PROJECT_CONFIG")
  local user_backup=$(backup_config "$USER_CONFIG")
  log_info "Backed up project config to $project_backup"
  log_info "Backed up user config to $user_backup"

  # Deep merge into both configs
  local temp_project=$(mktemp)
  local temp_user=$(mktemp)

  if ! deep_merge "$PROJECT_CONFIG" "$mode_file" "$temp_project"; then
    log_error "Failed to merge project config"
    restore_backup "$project_backup" "$PROJECT_CONFIG"
    restore_backup "$user_backup" "$USER_CONFIG"
    rm -f "$temp_project" "$temp_user"
    return 1
  fi

  if ! deep_merge "$USER_CONFIG" "$mode_file" "$temp_user"; then
    log_error "Failed to merge user config"
    restore_backup "$project_backup" "$PROJECT_CONFIG"
    restore_backup "$user_backup" "$USER_CONFIG"
    rm -f "$temp_project" "$temp_user"
    return 1
  fi

  # Validate merged configs
  if ! run_validations "$temp_project" "project config"; then
    log_error "Validation failed, restoring backups..."
    restore_backup "$project_backup" "$PROJECT_CONFIG"
    restore_backup "$user_backup" "$USER_CONFIG"
    rm -f "$temp_project" "$temp_user"
    return 1
  fi

  if ! validate_json "$temp_user"; then
    log_error "User config validation failed, restoring backups..."
    restore_backup "$project_backup" "$PROJECT_CONFIG"
    restore_backup "$user_backup" "$USER_CONFIG"
    rm -f "$temp_project" "$temp_user"
    return 1
  fi

  # Apply the merged configs
  mv "$temp_project" "$PROJECT_CONFIG"
  mv "$temp_user" "$USER_CONFIG"

  # Update state
  python3 <<PYEOF
import json
with open("$STATE_FILE", "r") as f:
    state = json.load(f)
state["active_mode"] = $level
if "adaptive_mode" in state:
    state["adaptive_mode"]["enabled"] = False
with open("$STATE_FILE", "w") as f:
    json.dump(state, f, indent=2)
PYEOF

  log_success "Successfully switched to Level $level"
  show_status
}

# Enable adaptive mode
enable_adaptive() {
  log_info "Enabling Adaptive Mode (base: Level 1)"

  # Ensure we're on Level 1 as base
  if ! apply_mode 1; then
    return 1
  fi

  # Update state
  python3 <<PYEOF
import json
with open("$STATE_FILE", "r") as f:
    state = json.load(f)
state["adaptive_mode"]["enabled"] = True
state["adaptive_mode"]["base_mode"] = 1
state["adaptive_mode"]["escalations"] = []
with open("$STATE_FILE", "w") as f:
    json.dump(state, f, indent=2)
PYEOF

  log_success "Adaptive Mode ENABLED (base: Level 1)"
  cat <<'EOF'

Adaptive Mode is now active. Base configuration remains Level 1 (OpenCode Go).

Escalation Triggers (manual — no automatic model switching):
  1. Repeated verification failures
  2. Implementation problem resisting multiple attempts
  3. Complex architectural trade-offs
  4. Security-sensitive functionality introduced/modified
  5. Auth, authorisation, payment, encryption, or data-protection logic
  6. Significant unresolved concerns from independent review
  7. High business or operational impact

To escalate a specific task, use explicit flags:
  opencode run "your task" --agent architect --model openrouter/anthropic/claude-sonnet-5.5
  opencode run "your task" --agent security-reviewer --model openrouter/anthropic/claude-opus-5.5

Track escalations in .opencode/mode-state.json (manual entry recommended).
Run './scripts/set-mode.sh adaptive status' to view state.
Run './scripts/set-mode.sh adaptive off' to disable.
EOF
}

# Show adaptive status
adaptive_status() {
  local adaptive_enabled=$(python3 -c "import json; print(json.load(open('$STATE_FILE')).get('adaptive_mode', {}).get('enabled', False))" 2>/dev/null || echo false)
  local adaptive_base=$(python3 -c "import json; print(json.load(open('$STATE_FILE')).get('adaptive_mode', {}).get('base_mode', 1))" 2>/dev/null || echo 1)
  local escalations=$(python3 -c "import json; esc=json.load(open('$STATE_FILE')).get('adaptive_mode', {}).get('escalations', []); print(len(esc))" 2>/dev/null || echo 0)

  echo "=== Adaptive Mode Status ==="
  echo "Enabled: $adaptive_enabled"
  echo "Base Mode: Level $adaptive_base"
  echo "Tracked Escalations: $escalations"
  if [[ "$adaptive_enabled" == "True" ]]; then
    echo
    echo "Escalation Triggers (manual — no automatic model switching):"
    echo "  1. Repeated verification failures"
    echo "  2. Implementation problem resisting multiple attempts"
    echo "  3. Complex architectural trade-offs"
    echo "  4. Security-sensitive functionality introduced/modified"
    echo "  5. Auth, authorisation, payment, encryption, or data-protection logic"
    echo "  6. Significant unresolved concerns from independent review"
    echo "  7. High business or operational impact"
    echo
    echo "To escalate: opencode run \"task\" --agent <agent> --model <model>"
    echo "Disable: ./scripts/set-mode.sh adaptive off"
  fi
}

# Disable adaptive mode
disable_adaptive() {
  log_info "Disabling Adaptive Mode"
  python3 <<PYEOF
import json
with open("$STATE_FILE", "r") as f:
    state = json.load(f)
state["adaptive_mode"]["enabled"] = False
state["adaptive_mode"]["escalations"] = []
with open("$STATE_FILE", "w") as f:
    json.dump(state, f, indent=2)
PYEOF
  log_success "Adaptive Mode DISABLED"
  show_status
}

# Main command dispatch
main() {
  local cmd="${1:-status}"

  case "$cmd" in
    status)
      show_status
      ;;
    0|1|2|3|4)
      apply_mode "$cmd"
      ;;
    adaptive)
      if [[ "${2:-}" == "status" ]]; then
        adaptive_status
      elif [[ "${2:-}" == "off" ]]; then
        disable_adaptive
      else
        enable_adaptive
      fi
      ;;
    adaptive\ status)
      adaptive_status
      ;;
    adaptive\ off)
      disable_adaptive
      ;;
    -h|--help|help)
      usage
      ;;
    *)
      log_error "Unknown command: $cmd"
      usage
      exit 1
      ;;
  esac
}

main "$@"