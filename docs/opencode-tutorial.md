# OpenCode Tutorial (`opencode`)

This tutorial shows how to run the AI engineering framework in OpenCode, where every specialist role in `agents/` is a callable subagent instead of a file you paste into a prompt.

OpenCode reads `AGENTS.md` as project instructions and discovers `.opencode/agents/` natively, so there is nothing to install beyond OpenCode itself.

## Step 1: Install and Connect

```bash
curl -fsSL https://opencode.ai/v2/install | bash   # or: brew install anomalyco/tap/opencode-v2
opencode
```

Connect a model provider in the TUI with `/connect`. Pick a model with `/models`, or set `model` in `opencode.json`.

## Step 2: Start at the Repository Root

```bash
cd ~/Development/ai-engineering-playbook
opencode
```

Launch at the repository root. OpenCode finds `AGENTS.md` and `.opencode/agents/` by walking up from wherever you start, but paths you name in a prompt resolve from your working directory — and every prompt below uses `agents/…` and `skills/…` paths.

Application code lives under `projects/<project>/`. Point the agent there when it needs to build or edit project files; keep the framework root free of development work.

## Step 3: Launch a Role as a Subagent

Each role is a subagent named after its file. Ask the primary agent for one by name:

```text
Use the business-analyst subagent to turn my endpoint idea into an SDD plan with Given-When-Then criteria. Do not write code yet.
```

```text
Use the api-designer subagent to write the OpenAPI 3.1 contract for that plan.
```

```text
Use the backend-developer subagent to implement the first acceptance criterion with unit and integration tests.
```

The 24 agents (23 subagents plus 1 parent-only primary `project-coordinator`), by stage:

| Stage | Agents |
| --- | --- |
| 01 Discovery | `idea-validator`, `business-analyst`, `product-manager` |
| 02 Design | `architect`, `api-designer`, `product-designer` |
| 03 Build | `project-scaffolder`, `backend-developer`, `frontend-developer`, `devops-cicd` |
| 04 Verify | `qa-engineer`, `product-qa`, `security-reviewer`, `code-reviewer`, `principal-developer`, `enterprise-reviewer`, `human-assurance-reviewer` |
| Meta | `project-coordinator` (`mode: primary`), `delivery-manager`, `process-analyst`, `ai-cost-optimizer`, `upgrade-advisor`, `playbook-curator`, `task-coordinator` |

Subagents run in their own child session with fresh context, so give each one the files and constraints it needs. Specialist shims (`mode: subagent`) cannot be selected as your primary agent, whereas `project-coordinator` uses `mode: primary` as the top-level coordinator; `agent.list` (`<leader>a`) shows what is configured.

## Step 4: Follow a Workflow

For end-to-end work, name the workflow file you want followed:

```text
Follow `workflows/pr-review-loop.md`.
Act as the code-reviewer subagent against my current branch diff. If the PR touches a high-risk path listed in workflows/pr-review-loop.md, then follow up with the principal-developer subagent for the harmony review and deep audit. Routine backend slices, routine frontend UI, docs, and formatting-only changes stop after the Code Reviewer.
```

Agents record findings and SHA-bound approval comments. They never merge; only the code owner merges (the former delegated merge pilot is retired, and changing the boundary requires a new explicit owner decision).

## Step 5: Run the Gates

Gates run in the project folder, from a separate terminal:

```bash
cd projects/<project>
./gradlew spotlessApply check
```

`check` is the required gate. Run `./gradlew pitest` before merge. The framework itself has no Gradle build: every `./gradlew` command stays in `projects/<project>`, and adding a root build would break the separation rule.

## Step 6: Headless Use (Optional)

`opencode run` executes a single prompt without opening the TUI:

```bash
opencode run "Act as the code-reviewer subagent and review the diff supplied below.

$(git -C projects/<project> diff)"
```

This works well in scripts and pre-commit hooks. Non-interactive runs still honor permissions, so add `--auto` only in trusted contexts where a permission prompt would otherwise block the run.

## Permissions

All five read-only reviewer shims (`code-reviewer`, `security-reviewer`, `principal-developer`, `enterprise-reviewer`, and `human-assurance-reviewer`) deny both the `edit` and `shell` tools; `human-assurance-reviewer` also denies `subagent` and preserves `read`/`grep`/`glob` discovery. `product-manager` and `delivery-manager` additionally deny `subagent` while retaining read-only file/web discovery; `product-qa` denies `edit` and `subagent` and keeps shell only through an ordered default-deny allowlist with explicit high-risk denies for controlled non-production verification. These read-only and scoped behaviours are permission-enforced where the host supports them, and "agents never merge" is likewise a workflow policy, not a permission guarantee. Static shell patterns are defense-in-depth, not a secure sandbox: alternative tools/commands, URLs, or credentials can bypass text matching, so true non-production isolation requires environment, least-privilege credential, and access-control boundaries. Repository edits do not change shared-runtime configuration; effective-config/runtime verification and rollback remain a separate post-merge gate. Read-only inspection uses the supplied context and evidence; if shell or diff access is unavailable, state that limitation instead of trying to work around it.

`human-assurance-reviewer` is Frontier-tier in Cursor adapter metadata and uses only existing configured OpenCode capacity; when risk and quota justify premium or different-model-family routing, use the server's existing per-task model selection and disclose the actual model/provider/session in its evidence record. No new subscription, provider, or config activation is implied.

The full matrix is documented in [`adapters/opencode/README.md`](../adapters/opencode/README.md). Change a permission in `.opencode/agents/<role>.md`, never in the core role file.

## Verify the Setup

```bash
opencode debug agents | grep -c 'You are the \*\*'   # 24 on a clean setup; global agents add to the total
opencode debug agents | grep -q '"id": "code-reviewer"'
```

If a newly added shim does not appear, run `/reload` in the TUI — no restart needed.

## Notes

- The shims in `.opencode/agents/` are pointers. Edit missions, checklists, and standards in `agents/<stage>/<role>.md`; edit routing and permissions in the shim.
- Adding a role: create the core file, mirror it with a shim in `.opencode/agents/` and `.cursor/agents/`, then update the roster in `AGENTS.md`, the role table in `README.md`, and any shim counts. See [`adapters/opencode/README.md`](../adapters/opencode/README.md) and [`adapters/cursor/README.md`](../adapters/cursor/README.md).
- Project work is gitignored here; commit it in the project's own repository (`git init` inside `projects/<project>`).

---

## Cost/Quality Mode Profiles, Adaptive Mode & Usage Commands

This framework ships with a switchable AI cost/quality configuration system. Five permanent levels (0–4) plus an optional Adaptive Mode let you optimize for model quality, sustained usage, and cost. **Level 1 (OpenCode Go) is the default and should remain active unless explicitly changed.**

### Level 0–4 Mode Allocation Table

| Role | Level 0: Free ($0/mo) | Level 1: OpenCode Go (~$10–12/mo) | Level 2: Freelance (~$20–35/mo) | Level 3: Professional (~$60–120/mo) | Level 4: Enterprise (~$350–850/mo) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Default** | `openrouter/nvidia/nemotron-3-ultra-550b-a55b:free` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/deepseek-v4.1-flash` | `openrouter/anthropic/claude-sonnet-5.5` |
| **architect** | `openrouter/z-ai/glm-5.3:free` | `opencode-go/deepseek-v4.1-flash` | `openrouter/anthropic/claude-sonnet-5.5` | `openrouter/openai/gpt-6.2-sol` | `openrouter/anthropic/claude-fable-5.2` |
| **principal-developer** | `openrouter/nvidia/nemotron-3-ultra-550b-a55b:free` | `opencode-go/deepseek-v4.1-flash` | `openrouter/anthropic/claude-sonnet-5.5` | `openrouter/anthropic/claude-opus-5.5` | `openrouter/anthropic/claude-opus-5.5` |
| **backend-developer** | `openrouter/nvidia/nemotron-3-ultra-550b-a55b:free` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/deepseek-v4.1-flash` | `openrouter/anthropic/claude-sonnet-5.5` |
| **frontend-developer** | `openrouter/nvidia/nemotron-3-ultra-550b-a55b:free` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/glm-5.3` | `openrouter/anthropic/claude-sonnet-5.5` |
| **qa-engineer** | `openrouter/nvidia/nemotron-3.5-lightning:free` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/glm-5.3` | `openrouter/anthropic/claude-sonnet-5.5` |
| **security-reviewer** | `openrouter/z-ai/glm-5.3:free` | `opencode-go/deepseek-v4.1-flash` | `openrouter/anthropic/claude-sonnet-5.5` | `openrouter/anthropic/claude-opus-5.5` | `openrouter/openai/gpt-6.3-astra` |
| **code-reviewer** | `openrouter/nvidia/nemotron-3.5-lightning:free` | `opencode-go/deepseek-v4.1-flash` | `opencode-go/deepseek-v4.1-flash` | `openrouter/openai/gpt-6.2-sol` | `openrouter/openai/gpt-6.2-sol` |
| **enterprise-reviewer** | `openrouter/z-ai/glm-5.3:free` | `opencode-go/deepseek-v4.1-flash` | `openrouter/anthropic/claude-sonnet-5.5` | `openrouter/openai/gpt-6.2-sol` | `openrouter/anthropic/claude-fable-5.2` |
| **title / summary / compaction** (background) | `openrouter/nvidia/nemotron-3.5-lightning:free` | `openrouter/nvidia/nemotron-3.5-lightning:free` | `openrouter/nvidia/nemotron-3.5-lightning:free` | `openrouter/nvidia/nemotron-3.5-lightning:free` | `openrouter/anthropic/claude-haiku-5.5` |

> **Verification status**: Level 1 model IDs (`opencode-go/deepseek-v4.1-flash`, `opencode-go/glm-5.3`) are verified present in `opencode models`. OpenRouter free models (`nemotron-3-ultra:free`, `nemotron-3.5-lightning:free`, `glm-5.3:free`) are verified present in `opencode models` and in `.opencode/budget.json` catalog. Levels 2–4 OpenRouter/Anthropic/OpenAI model IDs are **configured but not locally verified** — they appear in `opencode models` output but have not been smoke-tested. Substitute with verified equivalents if unavailable.
>
> **Level 0** is *zero-cost cloud inference* (subject to free-tier availability and rate limits), **not** an offline/local mode.

### Intended Use Cases

| Level | Name | Intended Use Case | Target Monthly Cost |
| :--- | :--- | :--- | :--- |
| 0 | Free | Learning, experimentation, zero-budget projects | $0 |
| 1 | OpenCode Go | Everyday development, portfolio, job hunting | ~$10–12 (subscription) |
| 2 | Freelance | Personal commercial products, freelance, small contracts | ~$20–35 |
| 3 | Professional | Serious commercial contracts, production systems | ~$60–120 |
| 4 | Enterprise | High-value contracts, critical systems, security-sensitive work | ~$350–850 |

---

### Switching Modes (`/mode` & `./scripts/set-mode.sh`)

The `/mode` slash command (or the underlying script) safely switches the active profile in **both** `./opencode.json` (project config) and `~/.config/opencode/opencode.json` (user config).

#### Slash Command (inside OpenCode TUI)

```
/mode status          # Show current mode, key model assignments, budget
/mode 0               # Switch to Level 0 — Free
/mode 1               # Switch to Level 1 — OpenCode Go (DEFAULT)
/mode 2               # Switch to Level 2 — Freelance
/mode 3               # Switch to Level 3 — Professional
/mode 4               # Switch to Level 4 — Enterprise
/mode adaptive        # Enable Adaptive Mode (base: Level 1)
/mode adaptive status # Show Adaptive Mode state
/mode adaptive off    # Disable Adaptive Mode
```

#### Terminal Usage (outside TUI)

```bash
./scripts/set-mode.sh status
./scripts/set-mode.sh 1
./scripts/set-mode.sh adaptive
./scripts/set-mode.sh adaptive status
./scripts/set-mode.sh adaptive off
```

#### What `./scripts/set-mode.sh` Does

1. **Validates** the argument (`status`, `0`–`4`, `adaptive`, `adaptive status`, `adaptive off`)
2. **Backs up** both `./opencode.json` and `~/.config/opencode/opencode.json` to `.opencode/.backups/`
3. **Deep-merges** the selected profile's `model`, `agents`, and `_meta` keys while preserving:
   - Permissions and execution modes
   - Plugin configuration
   - Provider catalogs (including `provider.openrouter.models`)
   - Any unrelated top-level keys
   - Normalizes legacy plural `"providers"` to singular `"provider"` (OpenCode V2 schema)
4. **Validates** the merged configs:
   - JSON syntax (`python3 -m json.tool`)
   - `opencode debug config` (project config)
   - `./scripts/validate-agents.sh` (agent roster parity, permissions, Cursor shim consistency)
5. **Auto-restores** backups on any validation failure
6. **Reports** active mode, Adaptive Mode state, budget limits, and key model assignments
7. **Reminds** you to run `/new` (or restart OpenCode) to reload configuration

> **Important**: After switching modes, run `/new` or restart OpenCode so the new model routing takes effect.

---

### Adaptive Mode (Operating Strategy, Not Level 5)

Adaptive Mode keeps **Level 1 (OpenCode Go)** as the base configuration while allowing selective per-task escalation with transparent justification.

#### Commands

```
/mode adaptive          # Enable (sets base to Level 1)
/mode adaptive status   # Show enabled/disabled, base mode, escalation count
/mode adaptive off      # Disable, clear tracked escalations
```

#### Escalation Triggers (7)

When any of these conditions arise, consider escalating the specific agent/model for that task:

1. **Repeated verification failures** — tests or gates failing after multiple fixes
2. **Implementation problem resisting multiple attempts** — stuck on a technical approach
3. **Complex architectural trade-offs** — decisions with long-term impact
4. **Security-sensitive functionality introduced/modified** — auth, crypto, secrets handling
5. **Auth, authorisation, payment, encryption, or data-protection logic** — compliance-critical paths
6. **Significant unresolved concerns from independent review** — code-reviewer/principal-developer/enterprise-reviewer findings
7. **High business or operational impact** — revenue-critical or user-facing risk

#### How Escalation Works (Manual, Not Automatic)

OpenCode V2 does **not** support automatic mid-session per-agent model overrides without permanent config edits. The safest supported workflow:

```bash
# Explicit per-task escalation via CLI flags
opencode run "your task" --agent architect --model openrouter/anthropic/claude-sonnet-5.5
opencode run "your task" --agent security-reviewer --model openrouter/anthropic/claude-opus-5.5
```

- Escalations are **tracked manually** in `.opencode/mode-state.json` (add entries with justification, target agent, target model, estimated cost impact)
- Human approval is required before exceeding budget limits
- The base config (Level 1) remains unchanged; only the specific invocation uses the stronger model

---

### Usage & Balance Checking (`/credit` & `/usage`)

#### `/credit` — OpenRouter + OpenCode Go Snapshot

Runs `./scripts/check-credit.sh` and displays a Markdown table:

| Field | Example Value |
| :--- | :--- |
| Active Mode | Level 1 — OpenCode Go |
| Adaptive Mode | OFF |
| OpenRouter Free Requests (free daily limit) | 247 / 1,000 used (753 remaining; or "Unavailable") |
| OpenRouter Credit Balance (provider-reported) | $12.34 provider-reported credit (not spend) |
| Daily Reset (00:00 UTC) | 14h 32m |
| OpenCode Go Status | Active (models available) |
| Go Usage (live) | Run `/usage` in OpenCode TUI |
| Monthly API Budget | $40 (warning at $30, hard limit $50) |
| API Budget Consumed | Not tracked locally (set provider-side caps) |

**Measured vs. Unavailable**: The helper reads `data.free_model_daily_requests` (`used`/`limit`/`remaining`) from `/api/v1/key`; if the credential is absent, the request fails, or the fields are missing/schema-invalid, it shows a fixed Unavailable label and exits 0 rather than guessing. The credential comes only from the fixed macOS Keychain item `openrouter-claude-code` (through the protected `.claude/hooks/provider-quota.sh` helper and fixed `/usr/bin/security`), never `.env`, argv, output or files; the token is **never printed or logged**. Labels separate free daily limit, provider-reported credit, actual billing and local API-equivalent estimates.

#### `/usage` — OpenCode Go Live Meters

Inside the OpenCode TUI, run `/usage` for live, real-time meters:

- **5-hour rolling window** (current session burst)
- **Weekly aggregate**
- **Monthly aggregate**

These are the authoritative Go usage meters — `/credit` only checks Go model availability, not token counts.

---

### Budget Guardrails (`.opencode/budget.json`)

```json
{
  "monthly_api_budget_usd": 40,
  "warning_threshold_pct": 75,
  "warning_threshold_usd": 30,
  "hard_api_budget_usd": 50,
  "opencode_go_subscription_usd": 12,
  "currency": "USD",
  "notes": "Local config cannot hard-block upstream provider billing. Set provider-side spending caps in OpenRouter/Anthropic/OpenAI dashboards as the hard enforcement layer. OpenCode Go subscription (~$10-12/mo) tracked separately from pay-as-you-go API spend."
}
```

- **Monthly API budget**: $40 (pay-as-you-go across OpenRouter/Anthropic/OpenAI)
- **Warning threshold**: 75% ($30) — visible in `/mode status` and `/credit`
- **Hard API budget**: $50 — requires explicit human approval before exceeding
- **OpenCode Go subscription**: ~$10–12/mo, tracked separately (not part of the $40 API budget)

> **Critical**: Local configuration **cannot** hard-block upstream provider billing. The only hard enforcement layer is **provider-side spending caps** set in the OpenRouter, Anthropic, and OpenAI dashboards. Configure those caps to match your budget.
