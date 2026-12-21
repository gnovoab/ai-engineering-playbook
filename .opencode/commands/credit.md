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
| OpenRouter Free Requests | Used / 1,000 (or "Unavailable via API") |
| OpenRouter Remaining Credit | USD credit balance |
| Daily Reset | Time remaining until 00:00 UTC |
| OpenCode Go Status | Active/Inactive |
| Go Usage | Refer to `/usage` in OpenCode TUI for live 5-hour, weekly, monthly meters |
| Monthly API Budget | $40 (from `.opencode/budget.json`) |
| API Budget Consumed | Current spend (if trackable) |

## Implementation

This command queries:

- `https://openrouter.ai/api/v1/key` — for free tier usage (requests used today)
- `https://openrouter.ai/api/v1/credits` — for remaining USD credit balance

Using `OPENROUTER_API_KEY` from environment or `.env` file. The API key is **never printed or logged**.

If exact free request consumption (1,000/day) is not returned by `/api/v1/key`, displays "Unavailable via API".

OpenCode Go status is checked via CLI if available; for live usage meters, use `/usage` in the OpenCode TUI.

## Notes

- Free tier: 1,000 requests/day reset at 00:00 UTC
- Monthly API budget: $40 (warning at $30, hard limit $50 requires approval)
- OpenCode Go subscription: tracked separately from pay-as-you-go API spend; amount held in private tracking
- Local config cannot hard-block upstream billing — set provider-side caps in dashboards
