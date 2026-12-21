# Operational incident, dual-runtime restoration and resource-efficiency record — 2026-12-20

**Status:** Operational assessment and recovery record for stakeholder review. Evidence labels: Verified / Proxy / Unavailable per [metrics](../metrics.md). No additional expenditure, paid fallback, security exception, automatic provider switch or production activation is authorised or performed. **Related records:** [multi-provider execution proposal](../software-factory-multi-provider-execution-proposal.md), [SF-REQ-26/27](../software-factory-requirements-baseline.md), [cross-runtime efficiency extension](cross-runtime-resource-efficiency-2026-12-20.md), [permission-approval defect D-01](permission-approval-defect-2026-12-20.md), [GO-SETUP #224](https://github.com/gnovoab/ai-task-board/issues/224), [funding/quota/capacity policy #220](https://github.com/gnovoab/ai-task-board/issues/220), [Eventual incident management #219](https://github.com/gnovoab/ai-task-board/issues/219) (context only).

## 1. Operational incident summary

| Field | Record |
| --- | --- |
| Incident | FRAMEWORK Claude Pro five-hour allowance exhausted; FRAMEWORK unable to continue until provider quota resets |
| Reported time / source | Before 2026-12-20T10:42Z; stakeholder report in GO-SETUP session (owner-reported) |
| Reset time | **14:30 UK time = 14:30 UTC on 2026-12-20** (December UK is GMT); owner-reported, provider-meter confirmation Unavailable |
| Affected runtime | FRAMEWORK Claude Code session using Claude Pro; Claude Code and OpenCode runtimes otherwise remain within existing authority and activation boundaries |
| Not directly affected | GO-SETUP independent work using existing OpenCode Go/free evaluation capacity; shared authoritative git/board/PR records; existing security, review, merge and human authority controls |
| Evidence limitation | Current FRAMEWORK transcript, provider meter reading, precise consumed turn count and actual billing are **Unavailable** from this session; capacity-ledger snapshots and owner report are the available evidence. No polling/retry loop or paid fallback was attempted. |
| Immediate integrity rule | Preserve existing work and checkpoint; do not resume FRAMEWORK before reset; do not let another runtime take FRAMEWORK-owned work without explicit recorded reassignment; no security or expenditure exception |

## 2. Business impact assessment

| Area | Impact | Evidence / limitation | Safe treatment |
| --- | --- | --- | --- |
| FRAMEWORK coordination, requirements analysis and delivery activities | Delivery interrupted until quota resets at 14:30 UTC or an authorised alternate runtime takes explicitly unowned/new work | Owner report; prior capacity ledger recorded 37%→56% in ~41 minutes with concurrent reviewer sessions; current impact per task requires board reconciliation (Unavailable here) | Keep FRAMEWORK paused; record incident/checkpoint via Task Coordinator; resume from authoritative records after reset |
| Stakeholder requests already in progress | May be delayed; no evidence of lost artefacts/decisions | Git/board/PR records intact; exact task list and ownership Unavailable without board/claim reconciliation | Task Coordinator/Project Coordinator inventory of open items and claims; no duplicate execution |
| Independent assessments (multi-provider integration, continuity, efficiency, incident) | Continue in GO-SETUP on existing approved Go/free capacity without Claude Pro consumption | **Verified observations:** GO-SETUP offline tests and live free-OpenRouter smoke completed on existing Go/free capacity; this record and proposal staged. Claude Pro consumption during GO-SETUP is **Unavailable** (not measured). Recorded boundary statement (not an evidence measurement): independent work continues without Claude Pro consumption | Continue independent work; no owner re-assignment required |
| OpenCode execution runtime | Currently suspended by prior owner notice; owner now approves controlled restoration as available runtime alongside Claude Code | CLI present at `~/.opencode/bin/opencode`; config/credentials/auth files not inspected; runtime readiness and active claims not verified | Platform Operator executes controlled restoration checklist; blockers in section 4 |
| Shared quota pools | Restoring OpenCode uses the same OpenCode Go allowance as the Claude Go evaluation profile and shares OpenRouter free daily quota if Level 0 used; capacity is **not additive** | Documentation/plan evidence (PR #93 Doc/Inferred; owner-confirmed Go Plus plan PR #86): Go allowance shared across Go harnesses, not independently provider-meter-tested for sharing here; OpenRouter free quota response `used 1/limit 1000/remaining 999` was Verified at validation | Account by quota pool; schedule/limit concurrency; no cross-provider percentage comparison |
| Security/governance/expenditure | No change; existing gates preserved | **Recorded boundary statement** (no change made by this proposal/record; not an evidence measurement): existing gates preserved; `.claude/activation` remains `coordinator=disabled`; no spend authorisation. Live expenditure figures are **Unavailable** from this session | Preserve; genuine authority/security/merge/activation gates still escalate |

## 3. Safe recovery options assessed

| Option | Safety / integrity | Capacity / timing | Assessment |
| --- | --- | --- | --- |
| 1. Wait for Claude Pro reset at 14:30 UK; resume FRAMEWORK once from durable checkpoint/board/PR evidence | High: no provider switch, no spend, preserves FRAMEWORK ownership and context | No Claude Pro capacity until ~14:30 UTC; existing work resumes after reset | **Recommended for FRAMEWORK-owned work.** No retries/polling before reset; operator/owner triggers manual resume after checking quota |
| 2. Controlled restoration of OpenCode as second approved execution runtime for unowned/new or explicitly reassigned work | High if exclusive claims and independence preserved (SF-REQ-22.04 no cross-runtime messaging/orchestration); no shared-file/security changes required for runtime use | Provides alternate approved capacity using existing Go/free modes; subject to shared quota pools and Platform Operator readiness | **Approved by owner; recommended after blockers in section 4 are cleared** |
| 3. Move FRAMEWORK-owned work to GO-SETUP Claude Code Go/free profile | Medium risk if done without recorded reassignment; could duplicate or conflict; Claude Go profile is evaluation-only in temp workspace and not permanent; coordinator activation remains disabled | Existing Go/free capacity available but not a substitute for FRAMEWORK coordinator authority | **Not permitted by default.** Only unowned/new work may continue independently; explicit owner/coordinator reassignment and checkpoint release required for any FRAMEWORK-owned task |
| 4. Retry/restart FRAMEWORK repeatedly, poll quota, or use paid balance/credits | Violates no polling/retry loops, no paid fallback, no additional expenditure | Does not restore quota before reset; risks loops/spend | **Rejected** |
| 5. OpenCode automation/bridge to take over FRAMEWORK session directly | Violates independent runtime boundary/no cross-runtime orchestration; conflicts with exclusive ownership | Not authorised | **Rejected** |

**Recommended recovery sequence**

1. Record incident, requirement/decision links, impact limitation and recovery dependencies on the board through `task-coordinator`; preserve/verify FRAMEWORK's durable checkpoint and open work state using existing issue/PR/board evidence. No active-session interruption or claim stealing.
2. Keep FRAMEWORK suspended until after 14:30 UK; after reset verify available quota through existing native usage/status-line means and resume manually from the checkpoint (no automatic wake/scheduler is added).
3. In parallel, Platform Operator performs the controlled OpenCode restoration readiness checklist in section 4 for work that is unowned/new or explicitly reassigned; Task Coordinator exclusive claims prevent duplicate execution/conflicting ownership.
4. GO-SETUP continues independent multi-provider integration, continuity and efficiency work on existing Go/free capacity; no additional spend; no production coordinator activation.
5. At post-reset/restored-runtime milestones, capture provider-reported quota snapshots and productive-outcome evidence with labels; review efficiency recommendations in section 5.

## 4. Dual-runtime decision, allocation and restoration blockers

**Owner decision recorded 2026-12-20:** controlled restoration of OpenCode as an available Software Factory execution runtime alongside Claude Code to maximise use of existing subscription capacity, maintain delivery continuity and continue evaluating both runtimes without unnecessarily suspending either. Framework determines work allocation, ownership, recovery and coordination; preserve security, governance, review and acceptance boundaries; prevent duplicate execution and conflicting ownership; no additional expenditure.

### Allocation, ownership, recovery and coordination model

- **Independent runtimes, shared authoritative records only:** Claude Code and OpenCode remain separate competing runtimes per SF-REQ-22; no cross-runtime messaging, delegation, orchestration, bridge or polling service. Each task has one exclusive owner/runtime and one claim recorded by Task Coordinator; no duplicate execution.
- **Work allocation:** new/unowned eligible work may be routed to OpenCode after readiness; FRAMEWORK-owned or claimed work stays paused and resumes on Claude after reset unless the owner/coordinator explicitly records reassignment and checkpoint release. OpenCode/runtime coordinators keep their own authority scope; no runtime takes over another's coordinator session.
- **Recovery:** checkpoint first, suspend cleanly at quota exhaustion, resume manually after reset or explicit reassignment; verify board/PR state before resume; no auto provider switch or paid fallback.
- **Coordination:** Task Coordinator remains sole board mutation authority; Delivery Manager owns capacity-aware sequencing; Platform Operator owns runtime readiness/parity and credential-source operational setup; existing SHA-bound review, CI/security gates, human merge/release authority unchanged.
- **Activation boundaries:** OpenCode runtime restoration does not activate Claude `.claude/activation` coordinator; production/coordinator activation remains disabled; no security exception.

### Genuine blockers to safe OpenCode restoration and next actions

| # | Blocker / prerequisite | Current state | Owner / next action |
| --- | --- | --- | --- |
| B1 | Exclusive ownership/claim reconciliation: identify FRAMEWORK in-flight/claimed work and ensure OpenCode does not duplicate or conflict | **Unavailable** from this session; board/claim inventory not completed | Task Coordinator (and Project Coordinator) reconcile open board items/claims; record incident/restoration scope; route only unowned/new or explicitly reassigned tasks to OpenCode |
| B2 | Durable checkpoint/impact visibility for FRAMEWORK work | Incident recorded; per-task checkpoint existence to be verified from authoritative evidence | Project Coordinator/task-coordinator verify/preserve checkpoint links; no assumption of lost or completed work |
| B3 | OpenCode runtime readiness and environment parity: CLI, active configuration/modes/agents/permissions, no conflicting sessions, existing credential readiness | CLI binary present (`~/.opencode/bin/opencode`) — Verified; config/mode/auth readiness not inspected (auth files/Keychain intentionally not queried) — **Unavailable** | Platform Operator verifies/restores controlled runtime configuration using existing approved Level 1/0 modes, backup/rollback and no credential disclosure/change; owner executes any one-time action if required |
| B4 | Shared quota accounting: OpenCode Go profile shares OpenCode Go allowance with Claude Go evaluation profile; OpenRouter free daily quota shared with free Claude profile | **Doc/Inferred shared-allowance/free-quota sharing** (PR #93; owner-confirmed Go Plus plan PR #86), not independently provider-meter-tested for sharing here; OpenRouter free quota response `used 1/limit 1000/remaining 999` was **Verified** at validation; current live Go usage not re-measured this session | Delivery Manager/Platform Operator schedule within existing quota pools/reserves (#220); status line/provider quota snapshots; no cross-provider percentage equivalence |
| B5 | No unattended wake/polling for reset or restoration | Manual resume only; automation not authorised | Human/operator triggers resume after 14:30 UK; preserve no-polling rule |
| B6 | Shared framework file changes while FRAMEWORK active/workstream owns provider config | Staged branch only; shared working tree untouched by this work | Integrate through normal reviewed PRs after coordination; no concurrent shared-file edits/conflicts |
| B7 | Security/credential boundary for restored runtime | Existing controls preserved; no credential/Keychain/auth inspection or new credential in this work | Platform Operator/Security Reviewer follow existing credential governance (#215); no secrets in files/argv/output; no new expenditure |

No blocker requires additional expenditure or a security exception. Actual OpenCode session startup/restoration is **not performed by GO-SETUP**; it is an operational action for Platform Operator/coordinator after B1–B3 and B6–B7 are cleared. The owner decision itself is recorded; GO-SETUP continues independent assessments.

## 5. Engineering resource consumption and delivery efficiency investigation

### Evidence available

| Evidence | Value | Label / limitation |
| --- | --- | --- |
| Claude provider-reported snapshots (sanitised capacity ledger, milestones 2026-12-19) | 23:14 37% 5h/5% weekly; 23:42 51% 5h (22 min into window)/10% weekly with three concurrent reviewer sessions + main session; 23:55 56% 5h (35 min)/11% weekly | **Provider-reported** snapshots; not compute units; not comparable across providers; actual billing/monthly Unavailable |
| Attributable consumption (recorded one-session observation, ~1 hour) | Main session 206 turns, ~262k output, ~47M cache-read tokens; independent reviewer sessions 14–32 turns each, 7k–14k output each, 0.2M–0.9M cache-read each | **Measured from transcript** for that recorded session; per-model attribution by role default, not billing; current FRAMEWORK transcript not inspected |
| Review-round observation | Three review rounds needed for one change because each push voided prior SHA-bound approvals | Recorded observation; avoidable overhead lever |
| Current incident | FRAMEWORK Claude Pro five-hour allowance exhausted before 14:30 UK reset while performing requirements analysis, coordination and delivery | **Owner-reported**; current meter/turns/cost **Unavailable**; demonstrates capacity-continuity gap |
| Multi-provider smoke evidence (2026-12-20) | Go one-turn smoke 1,763 ms total/1,761 ms TTFT; free OpenRouter 19,813 ms total/19,807 ms TTFT, free zero pricing, daily free quota 1/1000 used; Claude Code local `costUSD` 0.0668 is API-equivalent local estimate, not actual charge | **Verified connectivity only**; different prompts/times, not a fair latency/quality comparison or capacity benchmark |

### Findings

1. **Cache-read/context volume and concurrent sessions are dominant observable cost drivers.** In the recorded observation cache-read tokens were orders of magnitude larger than output tokens; concurrency spread across main plus reviewer sessions coincided with ~56% of a five-hour window consumed in 35 minutes. Current FRAMEWORK exhaustion is consistent with high premium-quota consumption on analysis/coordination plus delivery, but precise current attribution is **Unavailable** and must not be invented.
2. **Premium Claude Pro quota is being used for work that may not require the strongest paid runtime.** Requirements analysis, coordination, drafting and routine reviews consumed capacity that could be scheduled on existing approved free/Go capacity when ownership and quality/security gates permit. Quality-critical independent assurance must retain appropriate model/runtime capacity; no gate or reviewer reduction is justified to save quota.
3. **Avoidable process churn exists.** Multiple review rounds after pushes, repeated full-context loading across handoffs, and manual setup/reconciliation consume capacity without adding independently accepted outcomes. Efficiency should be measured per accepted outcome, not turns or activity.
4. **Quota exhaustion lacks an approved automatic continuity path, but recovery is currently manual after a five-hour pause.** The safe immediate levers are scheduled capacity use, reserve thresholds, checkpoint/suspend and resume, plus controlled dual-runtime allocation; unattended automation remains gated and no paid fallback is allowed.
5. **Visibility is milestone-based and fragmented.** Existing snapshots are provider-reported; local API-equivalent estimates can be mistaken for actual charges; Go/free/Pro quota pools differ; status line/quota prototypes are not yet canonical. Accurate labels and one canonical console reduce wasted capacity and misinterpretation.
6. **Shared quotas make dual runtime a scheduling problem, not additive capacity.** OpenCode Go and Claude Go evaluation share one Go allowance; OpenRouter free requests share a daily limit (shared-allowance/free-quota sharing is Doc/Inferred/owner-confirmed plan evidence per PR #93 and PR #86, not independently provider-meter-tested here; the OpenRouter free-quota response was Verified at validation); restoring OpenCode can improve continuity but must be capacity-aware to avoid cross-runtime contention.

### Recommendations and justified follow-up

| # | Recommendation | Expected benefit | Boundary / follow-up |
| --- | --- | --- | --- |
| R1 | Apply reserve/quota-aware admission from #220/SF-REQ-23: one active coordinator session per scope, reserve for independent assurance/continuity, pause before exhaustion, capture milestone snapshots | Prevents avoidable five-hour blackouts; protects review capacity; proportionates use | Owner funding/policy decisions under #220; no artificial workloads/polling; include in SF-REQ-27 child 27.03/27.04 |
| R2 | Route eligible analysis/coordination/documentation to existing approved lower-cost/free/Go profiles or restored OpenCode through Task Coordinator exclusive ownership | Frees premium Pro capacity for Claude-specific critical work; supports funding levels | Only where quality/security and independence permit; no duplicate execution; explicit ownership; evaluate on representative workloads (proposal W1–W4) |
| R3 | Reduce review/context churn: batch fixes and verify locally before pushing to invalidate approvals; minimal effective handoffs; lean context (active role/skill/scoped files, link evidence instead of restating); avoid re-reading whole artifacts | Directly lowers cache-read/token consumption and elapsed time | Preserve mandatory independent reviews/gates; no quality shortcut; measure review rounds/cache-read per accepted outcome |
| R4 | Canonical provider-specific status line/quota visibility with labels and bounded refresh; no polling; snapshot at milestones only | Prevents quota surprises and misreading API-equivalent cost as billing | Implement in proposal S2; fix activity timeout/caching; share quota helper; label provider-reported/free/API-equivalent |
| R5 | Preserve checkpoint at exhaustion; suspend cleanly; resume manually after reset or explicit reassignment; no retry loop/auto switch/paid fallback | Shorter recovery via durable state; execution integrity; zero unintended spend | Existing SF-REQ-09.05/SF-REQ-27; no automatic scheduler; human/operator triggers resume |
| R6 | Evaluate resource consumption per productive outcome (accepted slice/outcome, gate pass, review rounds, tokens/cache/quota delta, elapsed, recovery overhead) with Verified/Proxy/Unavailable labels | Evidence-based efficiency improvement and provider suitability decisions | Proposed E2/E3 evaluation metrics; no activity-volume target, no cross-provider percentage comparison |

Justified follow-up requirements are captured by **SF-REQ-27** (autonomous capacity continuity, quota-aware allocation, controlled dual-runtime operation, incident recovery and efficiency evidence) reconciled with existing SF-REQ-09.05, SF-REQ-13, SF-REQ-22, SF-REQ-23 and SF-REQ-26; no separate new tracker or duplicate parent is proposed beyond SF-REQ-26/27 in this proposal. No additional expenditure or security exception is required for these recommendations; any future implementation uses normal reviewed slices and owner gates.
