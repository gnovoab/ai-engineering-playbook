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

# Load OPENROUTER_API_KEY from .env if not in environment
if [[ -z "${OPENROUTER_API_KEY:-}" && -f "$ROOT_DIR/.env" ]]; then
  export OPENROUTER_API_KEY=$(grep -E '^OPENROUTER_API_KEY=' "$ROOT_DIR/.env" | cut -d'=' -f2- | tr -d '"'"'")
fi

# Read mode state
active_mode=1
adaptive_enabled=false
if [[ -f "$ROOT_DIR/.opencode/mode-state.json" ]]; then
  active_mode=$(python3 -c "import json; print(json.load(open('$ROOT_DIR/.opencode/mode-state.json')).get('active_mode', 1))" 2>/dev/null || echo 1)
  adaptive_enabled=$(python3 -c "import json; print(json.load(open('$ROOT_DIR/.opencode/mode-state.json')).get('adaptive_mode', {}).get('enabled', False))" 2>/dev/null || echo false)
fi

mode_names=("Free" "OpenCode Go" "Freelance" "Professional" "Enterprise")
adaptive_str=$([[ "$adaptive_enabled" == "True" ]] && echo "ON" || echo "OFF")

# Query OpenRouter API
openrouter_free_used="Unavailable via API"
openrouter_credit="Unavailable via API"

if [[ -n "${OPENROUTER_API_KEY:-}" ]]; then
  # Get key info (includes usage)
  key_response=$(curl -sS -H "Authorization: Bearer $OPENROUTER_API_KEY" \
    "https://openrouter.ai/api/v1/key" 2>/dev/null || echo '{}')

  # Get credits
  credit_response=$(curl -sS -H "Authorization: Bearer $OPENROUTER_API_KEY" \
    "https://openrouter.ai/api/v1/credits" 2>/dev/null || echo '{}')

  # Parse free usage (data.usage or similar)
  free_used=$(echo "$key_response" | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    # Try various possible fields
    for field in ['usage', 'daily_usage', 'requests_used', 'free_requests_used']:
        if field in data:
            print(data[field])
            break
    else:
        print('Unavailable via API')
except:
    print('Unavailable via API')
" 2>/dev/null || echo "Unavailable via API")
  openrouter_free_used="$free_used"

  # Parse credit balance
  credit=$(echo "$credit_response" | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    # Try various possible fields
    for field in ['credits', 'balance', 'total_credits', 'remaining_credits', 'data']:
        if field in data:
            val = data[field]
            if isinstance(val, dict) and 'credits' in val:
                print(f\"\${val['credits']:.2f}\")
            elif isinstance(val, (int, float)):
                print(f\"\${val:.2f}\")
            else:
                print(val)
            break
    else:
        print('Unavailable via API')
except:
    print('Unavailable via API')
" 2>/dev/null || echo "Unavailable via API")
  openrouter_credit="$credit"
else
  log_warn "OPENROUTER_API_KEY not set — OpenRouter queries skipped"
fi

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
  monthly_budget=$(python3 -c "import json; print(json.load(open('$ROOT_DIR/.opencode/budget.json')).get('monthly_api_budget_usd', 40))" 2>/dev/null || echo 40)
  warning_threshold=$(python3 -c "import json; print(json.load(open('$ROOT_DIR/.opencode/budget.json')).get('warning_threshold_usd', 30))" 2>/dev/null || echo 30)
  hard_limit=$(python3 -c "import json; print(json.load(open('$ROOT_DIR/.opencode/budget.json')).get('hard_api_budget_usd', 50))" 2>/dev/null || echo 50)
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
| **OpenRouter Free Requests** | $openrouter_free_used / 1,000 |
| **OpenRouter Remaining Credit** | $openrouter_credit |
| **Daily Reset (00:00 UTC)** | $daily_reset |
| **OpenCode Go Status** | $opencode_go_status |
| **Go Usage (live)** | Run \`/usage\` in OpenCode TUI for 5-hour, weekly, monthly meters |
| **Monthly API Budget** | \$$monthly_budget (warning at \$$warning_threshold, hard limit \$$hard_limit) |
| **API Budget Consumed** | $api_budget_consumed |

---

**Notes:**
- Free tier: 1,000 requests/day reset at 00:00 UTC
- OpenCode Go subscription: tracked separately from pay-as-you-go API spend; amount held in private tracking
- Local config cannot hard-block upstream billing — set provider-side caps in OpenRouter/Anthropic/OpenAI dashboards
- If "Unavailable via API" appears, the exact metric is not exposed by the OpenRouter API endpoints
EOF