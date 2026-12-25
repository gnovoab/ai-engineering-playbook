# Metrics and Observability Guidance

This document records what existing evidence can answer today, how reliable each source is, and what cannot be measured without future instrumentation. It is documentation and read-only query recipes only.

## Scope

- **Documentation-only.** No telemetry, dashboards, instrumentation, collectors, or new runtime infrastructure are introduced by Phase 4.
- **Read-only and manual.** All recipes read existing GitHub, board, provider, and local state under authorized access. Nothing is automated or scheduled.
- **No attribution claims.** Per-agent, per-task, and per-PR token or dollar attribution is not available today and is not inferred from aggregate data.
- **No productivity score.** Agent or human productivity scores are rejected as a metric; use outcome evidence (rework, gate failures, escaped defects) instead.
- **Cost and model tables are not duplicated here.** See [`docs/opencode-tutorial.md`](opencode-tutorial.md) for modes, `/credit`, `/usage`, and budget details, and [`.opencode/budget.json`](../.opencode/budget.json) for the local budget configuration values.

## Decision-use map

| Engineering decision | Existing source | Reliability / availability | Limitations / notes |
| --- | --- | --- | --- |
| Are approvals current and SHA-bound? | PR conversation comments via `gh pr view` | High only when comment format and current-SHA matching are enforced | Comments are not GitHub review approvals. Match the current `headRefOid` against the exact `Code Reviewer` / `Principal Developer` verdict formats. Handle pagination and carry-over, override, and `Request Changes` cases manually. |
| What is the current PR state and head SHA? | `gh pr view`, `gh pr list` | High, read-only | Reflects current state only; re-check after every push. |
| Where is work blocked, owned, or prioritized? | Current board snapshot in `gnovoab/ai-task-board` via `task-coordinator` | High for the current snapshot | Historical transitions are unreliable from a snapshot. |
| Are review loops or rework excessive? | PR comments, commits, timestamps | Partial | Squash/rebase rewrites history; verdict comments follow a manual format; API and timeline limits apply. |
| How long to first review or approval? | PR comments, commits, timestamps | Partial proxy | Same caveats as rework counts; draft/ready transitions may require timeline API calls. |
| What is remaining OpenRouter credit or free-request usage? | `scripts/check-credit.sh` / protected `.claude/hooks/provider-quota.sh` (`/api/v1/key`, `/api/v1/credits`) | Schema-checked offline; live unverified | Account/key-level only; helper parses fixed fields (`data.free_model_daily_requests`, safe numeric credit fields) and returns `unavailable` with a fixed reason otherwise. No per-agent, per-task, or per-PR attribution. |
| What is OpenCode Go subscription usage? | OpenCode TUI `/usage` 5-hour, weekly, and monthly meters | Manual only | Not collected by `scripts/check-credit.sh`, which only checks Go model availability. |
| How much OpenCode usage did a project consume in a window? | `opencode stats --json --project . --days <N>` (manual) | Measured project/day aggregate | Cannot attribute to an individual task, agent, or PR; overlapping sessions or windows cannot be subtracted. Raw output stays local and untracked. |
| What budgets are configured locally? | Static `.opencode/budget.json` values | High for configured values | Configuration, not consumption tracking; local config cannot hard-block provider billing. |
| How large is always-loaded context? | Deterministic `wc -l -w -c` measurements | High | Measures context size, not token cost. |
| How did board items move over time or how long were they blocked? | Current board snapshot | Not reliably available | History would require board/API event access or future instrumentation. |
| What did each agent/task/PR cost? | None | Not available today | Requires future telemetry and correlation IDs; deferred. |
| What is end-to-end execution latency, retries, or wait time? | None | Not available today | Requires event telemetry; deferred. |
| What is an agent productivity score? | None | Rejected | Not a metric; use outcome evidence instead. |

## `scripts/check-credit.sh` measured status

Status as of 2026-12-25, based on code inspection plus offline stub tests (no live provider call). No balances, account or key IDs, API keys, raw API responses, or live values are recorded in this repository.

- **Endpoints used:** `/api/v1/key` and `/api/v1/credits` on OpenRouter through the protected `.claude/hooks/provider-quota.sh` helper (`scripts/provider-quota.sh` is a compatibility delegate) with the fixed macOS Keychain item `openrouter-claude-code` via fixed `/usr/bin/security` and fixed `/usr/bin/curl` (credential on stdin config; never argv, `.env`, output or files). The status line calls the helper with `--no-credits` (key endpoint only); `scripts/check-credit.sh` queries both endpoints.
- **Parsing is schema-checked:** the helper reads `data.free_model_daily_requests` (`used`/`limit`/`remaining`) and safe numeric credit fields, and otherwise returns a fixed `unavailable` status/reason; raw provider responses and tokens are never printed.
- **Runtime verification is not claimed:** field-level runtime behavior was exercised offline with stubs only and not against a live account for this document; treat displayed values as account/key-level provider data until verified locally by the owner.
- **`api_budget_consumed` is not tracked locally:** the output is a placeholder (`Not tracked locally`). Provider-side spending caps remain the only hard enforcement layer.
- **OpenCode Go status is not usage:** the script checks whether `opencode-go/` models are listed; it does not report subscription usage. Use `/usage` in the OpenCode TUI for live meters.
- **S2 update:** `scripts/check-credit.sh` was updated for the `data.free_model_daily_requests` fields and Keychain-only credential access; labels distinguish free daily limit, provider-reported credit, actual billing and local API-equivalent estimates. Status-line quota results are cached only when the helper status is `ok` (5-minute fresh cache), failed refreshes never overwrite the last-good cache, a 60-second failure backoff applies, and a stale last-good value may display prefixed `~` for up to 15 minutes.

## Read-only query recipes

All examples use placeholders only. Substitute placeholders locally; do not commit filled-in commands or their private output.

### PR state and current head SHA

```sh
gh pr view <PR_NUMBER> --repo <OWNER>/<REPO> --json number,state,headRefName,headRefOid,baseRefName,mergeable,statusCheckRollup
```

### SHA-bound approval comments for the current head

Read-only check of the current head SHA, then inspect PR conversation comments and match full SHAs manually (it does not fetch a last-changed timestamp):

```sh
gh pr view <PR_NUMBER> --repo <OWNER>/<REPO> --json headRefOid --jq .headRefOid
gh pr view <PR_NUMBER> --repo <OWNER>/<REPO> --json comments --jq '.comments[].body'
```

- Verdicts live in PR conversation comments, not GitHub review approvals. The expected formats are `Code Reviewer: APPROVED @ <full head SHA>`, `Principal Developer: APPROVED @ <full head SHA>` (Tier 2 only), and `Request Changes`.
- Match the full `headRefOid` exactly; any new push voids older approvals unless the carry-over rule in [`workflows/pr-review-loop.md`](../workflows/pr-review-loop.md) applies.
- `gh pr view --json comments` may return a single page. For long threads, paginate conversation comments through the GitHub API and scan all pages.
- Applied overrides of `Request Changes` and carry-over decisions are manual judgment calls; evaluate them against the workflow, not by comment counting alone.

### Review-loop and rework proxies

```sh
gh pr view <PR_NUMBER> --repo <OWNER>/<REPO> --json commits --jq '.commits | length'
gh pr view <PR_NUMBER> --repo <OWNER>/<REPO> --json comments --jq '.comments | length'
gh pr view <PR_NUMBER> --repo <OWNER>/<REPO> --json commits,comments
```

Use commit and comment timestamps as rough proxies for review cycles, rework, and time to approval. Squash merges, rebases, and manual comment formatting limit accuracy.

### Current board snapshot

```sh
gh project item-list <PROJECT_NUMBER> --owner <OWNER> --limit <LIMIT> --format json
```

- Read-only and current-state only; it does not return historical transitions or blocked durations.
- The board is private. Do not commit board snapshots, issue numbers, titles, comments, or owner names. Keep any local snapshot untracked, restrict access, and delete it after use.

### OpenRouter balance and key-level data

Use the protected shared helper (fixed Keychain item `openrouter-claude-code` via fixed `/usr/bin/security`, credential passed to fixed `/usr/bin/curl` through stdin config, schema-checked output, no token or raw response printed):

```sh
./.claude/hooks/provider-quota.sh openrouter-free
./scripts/check-credit.sh
```

- Do not place the key in a shell variable, `Authorization: Bearer ...` argv, environment, or file. The helper reads the Keychain item directly and returns only fixed/safe fields (`status`, `reason`, `free_daily`, `credit_usd`); unavailable results use fixed labels instead of guesses.
- Raw provider responses are never printed by the helper; if you inspect provider data locally by other means, treat output as sensitive, never copy, share, log, or commit raw responses, and redact before any export or retention.
- Field shapes are validated against `data.free_model_daily_requests` (`used`/`limit`/`remaining`) and safe numeric credit fields; live runtime values remain unverified until observed by the owner.
- These endpoints are account/key-level only and cannot attribute spend to an agent, task, or PR.

### OpenCode Go subscription usage

In the OpenCode TUI, run `/usage` and read the 5-hour rolling, weekly, and monthly meters. This is manual and separate from OpenRouter API balances; do not capture or commit secret-bearing output.

### Manual window-bounded OpenCode usage measurement

Use existing native OpenCode commands manually, for a fixed window, rather than adding collection or automation:

```sh
opencode stats --json --project . --days <N>
opencode stats --project . --days <N> --models --tools --cost --full --limit <ROWS>
opencode session export --sanitize [<SESSION_ID>]
```

- `opencode stats` reports aggregate project usage for the selected day window. `--days <N>` is a trailing window anchored at execution time (`0` means today), not an arbitrary historical date-range selector; `--year <YEAR>` selects a calendar year and `--all` covers lifetime statistics, while arbitrary date ranges are not supported by this recipe. Optional flags include `--models`, `--tools`, `--cost`, `--full`, `--all`, and `--limit`; `--project .` selects the current project.
- `opencode session export --sanitize [<SESSION_ID>]` is a manual sanitized session export for local inspection when a single-session view is needed. Even sanitized exports can contain sensitive content; keep them local and untracked.
- `/usage` in the OpenCode TUI remains the manual meter for OpenCode Go subscription limits. `scripts/check-credit.sh` is schema-checked offline and account/key-level only (live unverified). The existing `gh pr view --json` recipes above remain the read-only source for PR state, SHA-bound verdict comments, and commit/comment timestamp proxies. None of these sources attributes usage to an individual agent, task, or PR.

Classify every reported number:
- **Measured aggregate:** direct output from a read-only source for its stated scope and window (for example a project/day `opencode stats` window or account-level `/usage` meter).
- **Window-bounded estimate:** a manual comparison of non-overlapping measured windows, labelled with project and exact window dates, confidence limits, and caveats.
- **Proxy:** indirect indicators such as commit/comment counts or elapsed time; directional only.
- **Unavailable:** per-agent, per-task, and per-PR attribution and other gaps listed below.

`opencode stats` is a project/day aggregate. Overlapping or parallel sessions cannot reliably be attributed to individual tasks, agents, or PRs, and subtracting one overlapping session's or window's output from another is invalid. When comparing periods, record the policy/configuration version and timing for each window (dates, framework/model version, active agents or budget settings) and state any material change instead of comparing across it.

Privacy: raw `opencode stats` output, raw session exports, prompts, tool output, and any sensitive evidence stay local and untracked; sanitize or redact before inspection or retention. Never commit raw outputs, prompts, secrets, PII, customer data, or sensitive logs.

## Outcome measures and investment guardrails

Measure outcomes, not activity. Label every reported result with one of these evidence labels:

- **Verified:** direct authoritative evidence for its stated scope and window (for example green checks on a specific SHA, merged PR evidence, a trusted current board snapshot, a Product QA evidence entry bound to an artifact/version/environment, or a provider meter for its stated account and window).
- **Proxy:** indirect or partial indicator (for example commit/comment counts, elapsed time, available aggregate usage, or untested estimates); directional only, never presented as proof.
- **Unavailable:** not measurable with current evidence; record the gap instead of guessing.

Where the usage/cost labels above apply, a direct read-only source is a measured aggregate (Verified), a manual comparison of non-overlapping windows is a window-bounded estimate (Proxy), and missing attribution is Unavailable. Never upgrade a Proxy to Verified without authoritative evidence.

| Outcome area | Candidate outcome measures | Evidence labels and existing sources |
| --- | --- | --- |
| **Engineering** | Change failure and rework, escaped defects, gate failures, late-caught review findings, cycle time to approved SHA, quality-gate health | Verified from PR/SHA/CI and review evidence; review-loop timestamps Proxy; per-agent attribution Unavailable |
| **Product** | Customer journey acceptance, evidence freshness and gaps, validated customer outcomes, feedback themes, capability completeness | Verified from Product QA journey evidence bound to artifact/environment and from approved specs; feedback trends and external analytics Proxy or Unavailable without an existing authorized source |
| **Operations** | Service health, SLO/error/latency indicators, incident and rollback events, operational readiness and recovery verification | Verified from existing observability, incident, and runbook evidence within authorized access; availability or business-impact attribution limited or Unavailable |
| **Delivery** | Evidence-milestone completeness, dependency and blocker age, parallel-lane progress, handover readiness, outcome verification | Verified from existing issue/PR/evidence references; elapsed times and lane counts Proxy; historical board transitions Unavailable |
| **AI platform** | Provider quota and subscription meters, metered model usage, context size, specialist/recovery/outcome evidence | Verified only for each ledger's own scope and window; project/day `opencode stats` Verified at that scope; per-agent, per-task, and per-PR attribution Unavailable |

### Separate cost, quota, and infrastructure ledgers

Keep these ledgers separate; never sum or net them, infer one from another, or claim precise attribution across overlapping sessions:

- **AI subscription ledger:** OpenCode Go `/usage` 5-hour, weekly, and monthly meters (manual).
- **Provider quota/credit ledger:** provider-reported quota and OpenRouter key/credit API results via protected `.claude/hooks/provider-quota.sh` (`scripts/provider-quota.sh` compatibility delegate) / `scripts/check-credit.sh` (schema-checked, Keychain-only, account/key-level; free daily limit vs provider-reported credit vs actual billing vs API-equivalent labels kept separate).
- **Metered model usage ledger:** manual `opencode stats` project/day aggregate and provider-reported usage; label cache, output, reasoning, and specialist/recovery usage separately where the source reports them.
- **Infrastructure ledger:** only from actual authorized provider or infrastructure billing evidence; otherwise Unavailable. Do not estimate.

**Preserve the multi-day quota measurement exercise:** use manual fixed-window measurements across multiple days, recording dates, policy/model/configuration version, timing, and any material change. No continuous polling, new collectors, or artificial workloads; do not subtract or attribute across overlapping windows or sessions.

### Resource-aware concurrency and investment guardrails

- Do not optimize for agent activity, session count, token burn, message volume, or ticket count. Use outcome evidence and existing quality, security, review, release, and human approval gates as constraints; concurrency and spend never weaken them.
- Match parallel dispatch and investment to verified value, dependency and critical-path analysis, context/quota/resource limits, and review capacity. Do not maximize concurrency for activity; sequence or stop work on quota, context, quality, security, or capacity constraints.
- **Minimum effective handoffs:** Evaluate handoff effectiveness with existing proxies already described here (review rounds and rework proxies) rather than speculative telemetry, and report role coverage separately from per-task team size so smaller teams are not rewarded for skipped roles or weakened independence.
- No speculative telemetry, new dashboards, continuous profiling, cache warming, artificial workloads, or synthetic activity to improve a number. Any new telemetry still requires the separate named-gap proposal and approval process under Privacy, access, and retention.
- Record whether a measure reflects the target operating model or current verified constraints. Do not compare across changed policy, model, or configuration versions without stating the change and its timing.

## Privacy, access, and retention

- Use authorized read-only access with least privilege. Do not create new tokens, CI secrets, or stored credentials for metrics.
- Never commit private board or PR content, real issue/PR numbers, titles, comments, owner names, emails, account or key IDs, balances, API keys, or raw provider responses.
- Share only placeholders or aggregate, redacted descriptions.
- Local snapshots and query outputs remain untracked, have limited access, and are deleted after use.
- Future telemetry is deferred to a separate proposal and explicit approval. Any such proposal must include a named decision gap, benefit case, correlation-ID design, privacy and secret review, access and retention rules, and Security Reviewer sign-off.

## Cannot measure today and explicit deferral

The following are unavailable and out of scope for Phase 4:

- Per-agent, per-task, or per-PR token and dollar attribution.
- Automatic reconciliation with provider billing.
- Historical board transitions and blocked-duration metrics.
- End-to-end execution latency, retries, and wait-time metrics.
- Local API budget consumption tracking.
- Any agent productivity score.

Phase 4 does not add custom telemetry, dashboards, or instrumentation. Custom telemetry requires the separate proposal and approval process described above.
