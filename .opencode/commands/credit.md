---
description: Check OpenRouter free usage, balance and OpenCode Go status
---

# /credit Command

Checks OpenRouter free tier usage, remaining credit balance, and OpenCode Go subscription status.

## Usage

```
/credit
```

## Output

Displays a concise Markdown table with:

| Field | Description |
| :--- | :--- |
| Active Mode | Current cost/quality level (0–4) |
| Adaptive Mode | On/Off |
| OpenRouter Free Requests (free daily limit) | Used / limit / remaining from `data.free_model_daily_requests` (or "Unavailable") |
| OpenRouter Credit Balance (provider-reported) | Provider-reported credit balance (not actual spend) |
| Daily Reset | Time remaining until 00:00 UTC |
| OpenCode Go Status | Active/Inactive |
| Go Usage | Refer to `/usage` in OpenCode TUI for live 5-hour, weekly, monthly meters |
| Monthly API Budget | $40 (from `.opencode/budget.json`) |
| API Budget Consumed | Current spend (if trackable) |

## Implementation

This command uses the protected shared helper `.claude/hooks/provider-quota.sh` (`scripts/provider-quota.sh` is a compatibility delegate) and queries:

- `https://openrouter.ai/api/v1/key` — for free daily requests (`data.free_model_daily_requests`: used, limit, remaining)
- `https://openrouter.ai/api/v1/credits` — for the provider-reported credit balance

Credentials come only from the fixed macOS Keychain item `openrouter-claude-code` via fixed `/usr/bin/security`; `.env` and plaintext or environment keys are not read. The helper passes the token to `/usr/bin/curl` through stdin config, never argv, and the token is **never printed or logged**. If the credential is absent or the API does not return the expected fields, displays "Unavailable" (exit 0).

OpenCode Go status is checked via CLI if available; for live usage meters, use `/usage` in the OpenCode TUI.

## Notes

- Free tier: 1,000 requests/day reset at 00:00 UTC
- Monthly API budget: $40 (warning at $30, hard limit $50 requires approval)
- OpenCode Go subscription (~$10–12/mo) tracked separately from pay-as-you-go API spend
- Local config cannot hard-block upstream billing — set provider-side caps in dashboards
