#!/usr/bin/env bash
# check-credit.sh — Check OpenRouter free usage, balance and OpenCode Go status
# Called by /credit command

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# Protected shared provider quota helper: Keychain credential only, fixed binaries, no
# plaintext credential loading, no token in argv/output. See adapters/claude/OPERATIONS.md.
quota_fields=""
QUOTA_HELPER="$ROOT_DIR/.claude/hooks/provider-quota.sh"
if [[ -x "$QUOTA_HELPER" ]]; then
  quota_raw="$("$QUOTA_HELPER" openrouter-free 2>/dev/null || true)"
  quota_fields="$(printf '%s' "$quota_raw" | python3 -B -I -c '
import json, sys
SAFE_REASONS = {"credential_absent", "request_failed", "schema_mismatch", "invalid_credential",
                "missing_binary", "missing_user", "invalid_response", "parse_failed"}
try:
    d = json.load(sys.stdin)
    if not isinstance(d, dict): d = {}
except Exception:
    d = {}
status = d.get("status") if d.get("status") in ("ok", "unavailable") else "unavailable"
reason = d.get("reason") if isinstance(d.get("reason"), str) and d.get("reason") in SAFE_REASONS else ""
free = d.get("free_daily") if isinstance(d.get("free_daily"), dict) else {}
def num(v):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else None
used, limit, remaining = num(free.get("used")), num(free.get("limit")), num(free.get("remaining"))
if status == "ok" and used is not None and limit is not None and remaining is not None:
    free_display = "{} / {:,.0f} used ({:,.0f} remaining; free daily limit, resets 00:00 UTC)".format(
        int(used), limit, remaining)
else:
    free_display = "Unavailable"
    if reason == "credential_absent":
        free_display = "Unavailable (Keychain credential openrouter-claude-code not found)"
    elif reason:
        free_display = "Unavailable (" + reason + ")"
credit = num(d.get("credit_usd"))
credit_display = "${:,.2f} (provider-reported credit; not spend)".format(credit) if credit is not None else "Unavailable"
no_cred = "1" if status == "unavailable" and reason == "credential_absent" else "0"
print(status)
print(free_display)
print(credit_display)
print(no_cred)
' 2>/dev/null || printf 'unavailable\nUnavailable\nUnavailable\n0\n')"
else
  quota_fields="$(printf 'unavailable\nUnavailable\nUnavailable\n0\n')"
fi
quota_status="unavailable"; openrouter_free_used="Unavailable"; openrouter_credit="Unavailable"; quota_no_credential="0"
{
  IFS= read -r quota_status || true
  IFS= read -r openrouter_free_used || true
  IFS= read -r openrouter_credit || true
  IFS= read -r quota_no_credential || true
} <<< "$quota_fields"
if [[ "$quota_no_credential" == "1" ]]; then
  log_warn "OpenRouter Keychain credential 'openrouter-claude-code' not found — OpenRouter queries skipped (see adapters/claude/OPERATIONS.md)."
fi

# Read mode state
active_mode=1
adaptive_enabled=false
if [[ -f "$ROOT_DIR/.opencode/mode-state.json" ]]; then
  active_mode=$(python3 -B -I -c "import json; print(json.load(open('$ROOT_DIR/.opencode/mode-state.json')).get('active_mode', 1))" 2>/dev/null || echo 1)
  adaptive_enabled=$(python3 -B -I -c "import json; print(json.load(open('$ROOT_DIR/.opencode/mode-state.json')).get('adaptive_mode', {}).get('enabled', False))" 2>/dev/null || echo false)
fi

mode_names=("Free" "OpenCode Go" "Freelance" "Professional" "Enterprise")
adaptive_str=$([[ "$adaptive_enabled" == "True" ]] && echo "ON" || echo "OFF")

# Daily reset time (00:00 UTC)
now_utc=$(date -u +"%s")
midnight_utc=$(( (now_utc / 86400 + 1) * 86400 ))
seconds_until_reset=$((midnight_utc - now_utc))
hours=$((seconds_until_reset / 3600))
minutes=$(( (seconds_until_reset % 3600) / 60 ))
daily_reset="${hours}h ${minutes}m"

# OpenCode Go status
opencode_go_status="Unknown"
if command -v opencode >/dev/null 2>&1; then
  # Check if opencode-go models are available
  if opencode models 2>/dev/null | grep -q "^opencode-go/"; then
    opencode_go_status="Active (models available)"
  else
    opencode_go_status="Inactive (no opencode-go models)"
  fi
else
  opencode_go_status="CLI not found"
fi

# Budget info
monthly_budget=40
warning_threshold=30
hard_limit=50
if [[ -f "$ROOT_DIR/.opencode/budget.json" ]]; then
  monthly_budget=$(python3 -B -I -c "import json; print(json.load(open('$ROOT_DIR/.opencode/budget.json')).get('monthly_api_budget_usd', 40))" 2>/dev/null || echo 40)
  warning_threshold=$(python3 -B -I -c "import json; print(json.load(open('$ROOT_DIR/.opencode/budget.json')).get('warning_threshold_usd', 30))" 2>/dev/null || echo 30)
  hard_limit=$(python3 -B -I -c "import json; print(json.load(open('$ROOT_DIR/.opencode/budget.json')).get('hard_api_budget_usd', 50))" 2>/dev/null || echo 50)
fi

# API budget consumed (placeholder - would need provider-side tracking)
api_budget_consumed="Not tracked locally (set provider-side caps)"

# Output table
cat <<EOF
## AI Cost/Quality Status

| Field | Value |
|-------|-------|
| **Active Mode** | Level $active_mode — ${mode_names[$active_mode]} |
| **Adaptive Mode** | $adaptive_str |
| **OpenRouter Free Requests (free daily limit)** | $openrouter_free_used |
| **OpenRouter Credit Balance (provider-reported)** | $openrouter_credit |
| **Daily Reset (00:00 UTC)** | $daily_reset |
| **OpenCode Go Status** | $opencode_go_status |
| **Go Usage (live)** | Run \`/usage\` in OpenCode TUI for 5-hour, weekly, monthly meters |
| **Monthly API Budget** | \$$monthly_budget (warning at \$$warning_threshold, hard limit \$$hard_limit) |
| **API Budget Consumed** | $api_budget_consumed |

---

**Notes:**
- Free tier: 1,000 requests/day free limit (not billing) reset at 00:00 UTC
- Labels: free daily limit / provider-reported credit vs actual billing vs local API-equivalent estimates are distinct; this command prints only the first two
- OpenCode Go subscription tracked separately from pay-as-you-go API spend
- Local config cannot hard-block upstream billing — set provider-side caps in OpenRouter/Anthropic/OpenAI dashboards
- OpenRouter credentials come only from the fixed Keychain item \`openrouter-claude-code\` (never .env, argv or files); "Unavailable" means the credential is absent, the request failed, or the provider did not return the expected free-request fields
EOF
