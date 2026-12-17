---
description: Switch or inspect AI cost/quality modes (0=Free, 1=Go, 2=Freelance, 3=Professional, 4=Enterprise, adaptive=Adaptive)
---

# /mode Command

Switches the active AI cost/quality mode profile. Runs `./scripts/set-mode.sh` with the provided arguments and displays its output.

## Usage

```
/mode [status|0|1|2|3|4|adaptive|adaptive status|adaptive off]
```

## Modes

| Level | Name | Description | Target Cost |
|-------|------|-------------|-------------|
| 0 | Free | Zero-cost cloud inference (rate-limited) | $0/mo |
| 1 | OpenCode Go | Everyday development, portfolio, job hunting | ~$10–12/mo |
| 2 | Freelance | Personal commercial, freelance, small contracts | ~$20–35/mo |
| 3 | Professional | Production systems, serious contracts | ~$60–120/mo |
| 4 | Enterprise | Critical systems, high-value contracts | ~$350–850/mo |

## Adaptive Mode

```
# Enable adaptive mode (base: Level 1)
/mode adaptive

# Check adaptive status
/mode adaptive status

# Disable adaptive mode
/mode adaptive off
```

Adaptive Mode keeps Level 1 as the base configuration while allowing selective per-task escalation via explicit `--agent` and `--model` flags. Escalation triggers are tracked manually with justification.

## Examples

```
/mode status          # Show current mode and key model assignments
/mode 1               # Switch to Level 1 (OpenCode Go) — DEFAULT
/mode 2               # Switch to Level 2 (Freelance)
/mode adaptive        # Enable adaptive escalation from Level 1 base
/mode adaptive off    # Disable adaptive, return to base mode
```

## Notes

- After switching modes, run `/new` or restart OpenCode to reload configuration.
- Level 1 (OpenCode Go) is the default and should remain active unless explicitly changed.
- Budget guardrails are defined in `.opencode/budget.json` (monthly API budget: $40, warning at 75%, hard limit $50).
- Provider-side spending caps in OpenRouter/Anthropic/OpenAI dashboards are the hard enforcement layer.

## Implementation

This command executes `./scripts/set-mode.sh $ARGUMENTS` which:
1. Validates arguments
2. Backs up both `./opencode.json` and `~/.config/opencode/opencode.json`
3. Deep-merges the selected profile's model assignments (preserving permissions, plugins, provider catalogs)
4. Validates JSON syntax, runs `opencode debug config`, and `./scripts/validate-agents.sh`
5. Auto-restores backups on any validation failure
6. Reports active mode, adaptive state, budget limits, and key model assignments