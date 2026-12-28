# Software Factory Daily Cost, Capacity and Performance Scorecard — 2026-12-20

**Status:** Draft — first daily scorecard; recorded for owner visibility and later validation  
**Maintainers:** Product Manager and Delivery Manager, with Process Analyst measurement support  
**Measurement period:** 2026-12-19T00:00:00Z through **2026-12-20T01:07:30Z** (current checkpoint)  
**Snapshot timestamps:** session telemetry read-only aggregate at 2026-12-20T01:06:25Z; GitHub PR/check state at 2026-12-20T01:07:28Z–01:09Z  
**Evidence labels (per [metrics.md](../metrics.md)):** **Verified** (direct authoritative evidence for its stated scope and window, including a provider meter for its own account and window), **Proxy** (indirect or partial indicator, directional only; includes owner-reported or approximate values not independently verified), **Unavailable** (not measurable with current evidence; not fabricated). No other labels are used.  
**Related records:** [Claude capacity ledger](claude-capacity-ledger.md) · [Claude lifecycle evidence](claude-lifecycle-evidence.md) · [Metrics and observability guidance](../metrics.md) · [Product requirements register](../software-factory-requirements-baseline.md) · merged PR #85 and PR #90; open PR #86; board records `#179`, `#216`, `#220`.

This scorecard uses existing local OpenCode session telemetry, merged provider/economics records, GitHub evidence and delivery tracking. No background polling, new tooling, additional expenditure or interruption to engineering was introduced. Provider quota percentages are not treated as tokens, compute or monetary expenditure. Session telemetry aggregates by session; period-only attribution for sessions that began before 2026-12-19T00:00:00Z is not available and is labelled separately.

## 1. Subscription economics, metered expenditure and additional costs

Subscription cost held privately; **Unavailable** in this record. No list prices, renewal or paid-through remarks, and no derived, prorated or combined cost figures are recorded here.

| Item | Evidence / method | Label | Value |
| --- | --- | --- | --- |
| OpenCode Go Plus subscription | Held privately | **Unavailable** | Subscription cost held privately; Unavailable in this record |
| Claude Pro subscription | Held privately | **Unavailable** | Subscription cost held privately; Unavailable in this record |
| Metered model expenditure (OpenCode session telemetry) | Local `session_v2.cost` field aggregate for period-created target sessions (221 sessions) is 0.0; TOOLING OpenRouter free-model probe is 0.0 | **Unavailable** as spend | A zero cost field on a flat-fee plan is not a spend measurement; no provider invoice evidence |
| Additional metered or infrastructure expenditure | None found in the existing records reviewed (PR #86 ledger notes, board records); no billing evidence | **Unavailable** | Not asserted either way |
| Cost per accepted outcome | Period-created accepted outcome count = 1 (requirements preservation milestone); no defensible allocation basis | **Unavailable** | Unavailable |

Separate ledgers are preserved: AI subscription, provider quota/utilisation, metered model usage and infrastructure expenditure are never summed or netted, and no cross-provider combined cost is presented. PR #86 (open) reconciles the OpenCode Go Plus ledger designation; the meter does not expose plan tier. Actual invoices remain Unavailable.

## 2. Quota, capacity snapshots, resets and capacity-blocked time

| Runtime / source | Starting snapshot (period start) | Ending snapshot (checkpoint) | Reset times | Capacity-blocked time | Label / limits |
| --- | --- | --- | --- | --- | --- |
| Claude Pro | Unavailable at 2026-12-19T00:00:00Z | Unavailable at 2026-12-20T01:07:30Z | Derived for one window only (below), Proxy | None found in the sources reviewed; duration Unavailable | Merged PR #85 milestone snapshots only (below) |
| OpenCode Go Plus | Unavailable | Unavailable | Unavailable | None found in the session outcomes reviewed; duration Unavailable | PR #86 open ledger reconciliation; no timestamped OpenCode quota snapshots in current evidence |

**Claude provider-reported milestone snapshots (merged PR #85, `claude-capacity-ledger.md`; provider meter for its own account and window, Verified for that scope):**

| Snapshot time (UTC) | Milestone | Five-hour window id | Five-hour used | Weekly used |
| --- | --- | --- | --- | --- |
| 2026-12-19 23:14 | Environment preparation complete | Previous window (start Unavailable; precedes ~23:20) | 37% | 5% |
| 2026-12-19 23:42 | M1-A review round 2 | Window W1 (start ~23:20, inferred: 23:42 minus 22 min; 23:55 minus 35 min agree) | 51% (22 min in) | 10% |
| 2026-12-19 23:55 | After round 3 and acceptance preparation | Window W1 | 56% (35 min in) | 11% |

- **Same-window five-hour delta:** within W1, 51% to 56% = **+5 percentage points over 13 minutes** (23:42 to 23:55). The 23:14 snapshot belongs to the previous window and is not differenced against W1.
- **Derived reset (Proxy):** W1 start ~23:20 plus five hours gives ~04:20 on 2026-12-20; inferred from the ledger's minutes-into-window values, not reported by the provider.
- **Weekly:** +6 percentage points (5% to 11%) from 23:14 to 23:55; same weekly window assumed (Proxy); weekly reset Unavailable.
- Monthly allowance is **Unavailable** (the CLI exposes five-hour and seven-day windows only); API-equivalent cost not computed. Percentages are provider-meter observations, not tokens, compute or money; no cross-provider equivalence is made.

## 3. Token accounting with model attribution

### 3.1 OpenCode — period-created target trees (exact session totals; sessions created 2026-12-19T00:00:00Z onwards)

Each session appears once under its top-level coordinator tree; parent and specialist usage are consolidated without double counting.

| Root tree | Sessions | Input tokens | Output tokens | Reasoning tokens | Cache-read tokens | Cache-write | Model breakdown | Telemetry cost field (not a spend measurement) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FRAMEWORK (new root, created 2026-12-19 10:57:15Z) | 138 (137 specialist/child) | 20,793,039 | 2,396,834 | 2,965,743 | 651,816,512 | 0 | deepseek-v4.1-flash (136 sessions); kimi-k3.1-pro#max (2 sessions) | 0.0 |
| CASINO (new root, created 2026-12-19 14:10:02Z) | 83 (82 specialist/child) | 7,227,810 | 1,042,144 | 1,360,997 | 268,723,584 | 0 | deepseek-v4.1-flash (83 sessions) | 0.0 |
| **Period-created target total** | **221** | **28,020,849** | **3,438,978** | **4,326,740** | **920,540,096** | **0** | **219 deepseek-v4.1-flash + 2 kimi-k3.1-pro#max** | **0.0** |

**Usage label:** **Verified** aggregate from read-only local session telemetry for the stated session scope; not provider-invoice billing. Model attribution uses the configured model recorded per session; role-default model mapping is not billing attribution.

| Model | Sessions | Input | Output | Reasoning | Cache read | Label |
| --- | --- | --- | --- | --- | --- | --- |
| opencode-go/deepseek-v4.1-flash | 219 | 26,982,178 | 3,382,405 | 4,277,793 | 905,612,736 | Verified (telemetry aggregate) |
| opencode-go/kimi-k3.1-pro#max | 2 | 1,038,671 | 56,573 | 48,947 | 14,927,360 | Verified (telemetry aggregate) |

**Calendar-day separation (only where session boundaries permit exact classification):**

| Calendar category | Sessions | Input | Output | Reasoning | Cache read | Note |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-19 sessions contained within day | 205 | 19,444,302 | 2,246,688 | 3,016,623 | 426,848,640 | Verified day-contained session totals |
| 2026-12-20 sessions contained within day | 9 | 421,984 | 88,768 | 68,388 | 5,444,480 | Verified day-contained session totals |
| Cross-midnight sessions (created 19 Dec, active on 20 Dec) | 7 | 8,154,563 | 1,103,522 | 1,241,729 | 488,246,976 | **Period total only**; per-day token split Unavailable (telemetry aggregates per session, not per message) |

**Pre-existing target sessions active in period (created before 2026-12-19T00:00:00Z — lifetime totals include pre-period activity; NOT period-only):**

| Tree | Sessions active in period | Input | Output | Reasoning | Cache read | Classification / limitation |
| --- | --- | --- | --- | --- | --- | --- |
| FRAMEWORK (pre-period root) | 15 | 3,412,989 | 258,227 | 449,337 | 93,744,832 | Lifetime totals; period-only attribution **Unavailable** |
| CASINO (pre-period root) | 21 | 8,720,613 | 716,160 | 679,995 | 241,071,360 | Lifetime totals; period-only attribution **Unavailable** |
| TOOLING (pre-period roots, 4 active sessions across TOOLING roots/Phase A closure) | 4 | 7,836,821 | 673,690 | 1,302,872 | 312,759,104 | Lifetime totals; period-only attribution **Unavailable** |

**TOOLING experimental probe (separate, not established delivery):** 1 root session created 2026-12-19 18:59:52Z, OpenRouter free model (`nvidia/nemotron-3.5-lightning:free`), 18,552 input / 3 output / 38 reasoning / 0 cache-read, cost field 0.0, one assistant turn — Verified telemetry; classified experimental setup/probe, not delivery throughput.

### 3.2 Claude Code runtime evidence (from merged PR #85; not combined with OpenCode totals)

| Item | Recorded value | Classification |
| --- | --- | --- |
| Main session (implementation/remediation/preparation, about one hour) | 206 turns; about 262k output tokens; about 47M cache-read tokens | **Proxy** (rounded transcript measurements recorded in PR #85, not re-measured here); input/reasoning **Unavailable** |
| Independent reviewer sessions, rounds 1–2 (three roles) | 14–32 turns each; 7k–14k output tokens each; 0.2M–0.9M cache-read tokens each | **Proxy** (ranges recorded in PR #85); per-model attribution is role-default, not billing attribution |
| Monthly allowance / API-equivalent cost | Monthly allowance Unavailable; API-equivalent cost not computed | **Unavailable** |

No cross-runtime token comparison or provider quota equivalence is made.

## 4. Timing evidence

Phase-pure active-time attribution and per-role session-minute totals are **Unavailable**: telemetry holds per-session totals with wall-clock message timestamps but no per-message duration or phase tags, and overlapping sessions are not additive. No activity totals are reported.

Directly recorded windows:

- **WP-07 Lane B:** about 20 minutes focused execution (implementation, two local CI runs of 28.18 s and 25.82 s, artifact reproducibility check). **Proxy** (approximate; commands not separately timed beyond the runs).
- **WP-06 Lane A:** local execution window 2026-12-20T00:56:46Z to 01:01:31Z (about 4m45s including validations and commit). **Proxy** (local clock).
- **PR #90:** opened 2026-12-20T00:30:42Z, owner-merged 00:49:06Z; 18m24s open-to-merge elapsed. **Verified** GitHub timestamps; excludes prior preparation.
- **FRAMEWORK compaction incident** at 2026-12-19T23:01:47Z; re-grounding evidence preserved under incident evidence record `framework-compaction-evidence-20261219`. Recovery duration **Unavailable**.
- Remediation phase timing was not instrumented; PR/review/comment timestamps in GitHub are **Proxy**.

## 5. Work packages, delivery outcomes and PR evidence

### 5.1 Work-package status in period

| Work package | Started | Implemented | Integrated | Validated | Accepted | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| WP-01 requirements preservation / PR #90 | Yes (prior preparation; PR refreshed/synced) | Yes | **Yes — PR #90 owner-merged 2026-12-20T00:49:06Z** (`276582ff…`) | Code Reviewer approved exact head; lint/secrets green | **Yes — owner accepted preservation milestone** (24 parents/119 children/143 entries); final completeness/reconciliation/auth separate | PR #90; #179 |
| WP-05 independent assurance / bounded delivery authority | Yes (PR #90 assurance; ongoing) | N/A/ongoing | PR #90 integrated; prior #215 bounded pilot retained | Mandatory exact-head assurance recorded | Bounded authority preserved; no general delegation | PR #90 verdict comment; #215 |
| WP-06 commercial readiness preparation — Lane A synthetic dry run | **Yes — 2026-12-20** | **Yes locally** (2 docs, 392 insertions; local commit `e1476bf238a62158290356874f75972329a01dc9`) | Not yet pushed/integrated | Local walkthrough/validators executed; not independent review | **No** — local synthetic record/owner decision packet only; no client acceptance | Local worktree; claims #221/#179/#80 |
| WP-07 CI/CD/QA/environments/ops — Lane B local CI/artifact controls | **Yes — 2026-12-20** | **Yes locally** (4 files, +403; local commit `106d9916f30b479cfddd3729e8d7862de1fd21da`; deterministic manifest SHA-256 `a98dcf8edcacc33e5c7734366cc60bb27647a1d3755af5d09ff793b2a3046bb1`, two identical local runs) | Not yet pushed/integrated | Local self-tests/validators/two CI runs passed; not independent review | **No** — local implementation only; no acceptance | Local worktree; claims #218/#219/#222/#217 |
| WP-02 Control Centre M1-A (Claude-exclusive) | Existing | PR #3 commits at `c854c9f…` | Open/unmerged | Security APPROVED; Architect boundary CONFIRMED; Code Reviewer/Principal Request Changes open; PM criteria satisfied with limitation | **No** — Product QA preview `NOT VERIFIED`; no acceptance | task-board-web PR #3; #192 |
| WP-03 #211 lifecycle | Existing | Open PRs #83/#84/#86/#87 | Not merged for these open PRs | Review/evidence continuing | **No** — activation gated | #211 |
| WP-04 independent Claude readiness | Existing/owned by Claude | Merged PR #82/#85/#88/#89 (including runtime evaluation/platform-operator/operating environment); open Claude evaluation PRs #91/#92/#93 | Restricted adapter/platform-operator/evidence integrated; activation disabled | Independent runtime readiness review/checklist pending | **No** — no live activation/primary selection | #216; docs/runtime-evaluation |
| WP-08 capacity/economics evidence | Existing | PR #85 merged; PR #86 open | Partial | Provider-reported snapshots recorded; no comparative conclusion | **No** — no accepted-outcome economics | docs/runtime-evaluation; #220 |
| WP-09 backlog visibility slice | Deferred | No | No | No | No | #223/#192 gates |
| WP-10 runtime comparative evaluation | Alongside delivery | Evidence collection | No selection | Not sufficient/fair | No | #179/#216 |

### 5.2 PRs opened, reviewed and merged in the period (GitHub query 2026-12-19T00:00:00Z–2026-12-20T01:07:28Z)

| Repository | PRs opened | PRs merged | Closed unmerged | Selected evidence / status at checkpoint |
| --- | --- | --- | --- | --- |
| `gnovoab/ai-engineering-playbook` | 34 | 26 | 1 (#68) | Merged #60–#67, #69, #70–#81, #82, #85, #88–#90; open #83/#84/#86/#87/#91/#92/#93 at checkpoint. Evidence: GitHub PR list/timestamps; #82 restricted adapter merged 2026-12-20T00:25:00Z; #85 capacity/lifecycle evidence merged 00:26:03Z; #88/#89 merged 00:36:20Z/00:38:36Z; #90 merged 00:49:06Z |
| `gnovoab/task-board-web` | 2 | 1 (#2) | 0 | #2 R0 merged 2026-12-19T23:15:27Z (`acaf5e03…`); #3 M1-A open at `c854c9f…` with review findings/remediation pending |
| `gnovoab/online-casino` | 7 | 7 | 0 | Merged #87–#90, #92–#94; open #91/#95/#96/#97 at checkpoint. Reference-product delivery, separate from Software Factory commercial target |
| **Total** | **43** | **34** | **1** | **All 34 merges performed by human owner (`mergedBy: gnovoab`) — Verified GitHub metadata** |

**Open PRs from the period at checkpoint:** framework 7 (#83/#84/#86/#87/#91/#92/#93), task-board-web 1 (#3), online-casino 4 (#91/#95/#96/#97) = 12. PRs opened before 19 Dec and merged in period are included in merged counts where GitHub query matches merge time (online-casino #87–#90).

**Review evidence:** #90 Code Reviewer approved exact head and preservation merged; #82 received Code Reviewer, Principal Developer and Security Reviewer restricted-integration verdicts before merge; #85/#88/#89 merged under owner records; task-board-web #2 received SHA-bound Code Reviewer/Principal/Security approvals on exact head; #3 has fresh exact-head Security APPROVED plus Code Reviewer and Principal Developer Request Changes (remediation pending); online-casino PR evidence retained in CASINO board/review records (not re-audited here).

## 6. Review findings, defects, rework and governance deviations

- **Framework PR #82:** multiple review rounds (round 1 at `87cda159…` → round 2 head `7d550309…`), Code Reviewer/Principal Developer/Security findings; restricted-integration approvals eventually recorded, formal L1–L3 reviewer-guard approval withheld; live activation/L4 gates remain. **Verified** from PR #82 verdict comments/history.
- **task-board-web PR #3:** head advanced through `82628d3a…` → `fc9de665…` → `c854c9f…`; exact-head review at `c854c9f` returned Security APPROVED, Code Reviewer Request Changes and Principal Developer Request Changes; remediation pending. **Verified** from PR #3 review records.
- **PR #90:** one exact-head Code Reviewer review, approved with non-blocking wording/nit suggestions; no code blocker. **Verified** from PR #90 verdict comment.
- **Governance deviations recorded:** repeated uncoordinated main synchronization during PR #82; M1-A implementation-before-boundary-confirmation timing (conditional later confirmations were not a waiver; deviation recorded on #192 with corrective action); FRAMEWORK automatic-compaction failure at `2026-12-19T23:01:47Z` with manual TOOLING re-grounding evidence; owner runtime-model correction (independent competing runtimes, no cross-runtime orchestration) recorded and architecture/wording updates pending. **Verified** from board/PR records. No production defect escape or customer-impact incident found in the sources reviewed; defect counts across private CASINO review records are **Unavailable**.
- **Rework proxy:** source code pushes after review on #82 and #3; exact aggregate review-comment/rework counts across all PRs **Unavailable** without expensive full comment audit; review/remediation time not instrumented.

## 7. Parallel execution and measured time savings

- **Concurrent lanes observed:** FRAMEWORK root tree 138 sessions (including 3 independent reviewer roles and multiple specialist agents); CASINO root tree 83 sessions; WP-06 Lane A and WP-07 Lane B started in separate worktrees with non-overlapping scopes; open PR #3, #83/#84/#86/#87 and Claude evaluation PRs coexist. **Verified** session/PR evidence; one active review lane corresponds to review/dispatch practice.
- **Measured time savings:** general period parallel-vs-serial savings **Unavailable** (no controlled serial baseline and no reliable active-time field). Prior CASINO parallel-pilot evidence reported ~**1.93x session-time compression** with zero file intersections across three concurrent lanes — **Proxy**, not re-measured here. Session-window summation is overlap-inflated and is not claimed as time saved. Current WP-06/WP-07 lanes have started but no accepted-outcome timing comparison exists yet.
- **Capacity/concurrency guardrail:** provider quota percentages and concurrent sessions are not added as compute units; one active Claude session at a time unless window supports completion/review, reserve capacity for assurance/continuity; no concurrency maximisation.

## 8. Human interventions, approvals, permission requests and operational recovery

| Event class | Observed evidence | Label |
| --- | --- | --- |
| Recorded owner instructions/gates | Owner runtime-evaluation correction, communication requirement, cost/capacity ledger requirement, M1-A ownership decision, PR #90 preservation acceptance, WP-06/WP-07 execution authorisation, Claude credential-proposal suspension (board records #179/#216) | **Verified** presence; count of chat messages is not a reliable intervention metric |
| Bounded merge pilot interventions | Batch 2 #80/#70-#76 prior window: 0 mechanical human interventions after single owner authorisation (recorded #215) | **Verified** historical record; bounded pilot only |
| Permission requests | No request-event log in current telemetry; the local `permission` table stores configuration rows, not request responses | **Unavailable** |
| Operational recovery | FRAMEWORK compaction failure at 2026-12-19T23:01:47Z; manual re-grounding; delivery continued; duration not instrumented | **Verified** event presence; duration **Unavailable** |
| Capacity-blocked time | None found in the sources reviewed | **Unavailable** as duration |

## 9. Context compaction, session continuity and reliability

- **Compaction events in period (exact message timestamps): 9 total** — FRAMEWORK-old 2 (10:19:56, 10:42:42), CASINO-pre 2 (13:49:34, 13:52:01), TOOLING-pre 2 (14:44:44, 18:47:25), FRAMEWORK-new 3 (18:50:02, **23:01:47 incident**, 23:16:48). **Verified** read-only session telemetry.
- **Continuity:** FRAMEWORK new root continued from 2026-12-19 11:05 to checkpoint; CASINO new root active 14:11–23:23; TOOLING roots/Phase A closed earlier; manual re-grounding after the 23:01:47 incident preserved retained owner instructions and continued delivery. **Verified** timestamps/evidence; no automatic session rotation/activation is claimed; automatic lifecycle remains gated (#211).
- **Reliability limitations:** compaction summaries can be stale/contradictory (incident evidence); no automatic checkpoints/rotation activation; one manual re-grounding event occurred; none found in the telemetry and board records reviewed for unhandled crashes or duplicate-owner incidents (complete crash counts across private sessions **Unavailable**).

## 10. Established-runtime delivery vs framework setup and experimental work

| Category | Outcome evidence | Evidence separation |
| --- | --- | --- |
| **Established-runtime delivery** | PR #90 requirements preservation (merged/accepted), framework delivery PRs #70–#80/#88–#90, task-board-web #2 merged/#3 open, online-casino #87–#94/#92/#93 merged and #91/#95/#96/#97 open, WP-06/WP-07 local commits started; #211/#216/#192 continuing | Verified GitHub/commit evidence; token/effort split by category **Unavailable** because session telemetry is not tagged by delivery vs setup phase |
| **Framework setup/experimental** | Framework governance/architecture/role/setup PRs #60–#69, #81, #82/#85 (adapter/evaluation evidence), #88/#89 (platform-operator/operating environment), open Claude evaluation/security proposals #91/#92/#93; TOOLING OpenRouter auth probe session (18,552 input/3 output tokens, free model, cost field 0.0); FRAMEWORK compaction-incident evidence/re-grounding | Verified PR/session evidence; setup/experimental work is not counted as accepted delivery throughput; exact token split by work type **Unavailable** |

## 11. Operational and management visibility limitations

- Subscription cost, provider invoices and private billing details: held privately; **Unavailable** in this record.
- Starting/ending provider quota snapshots and reset times for the period, monthly OpenCode/Claude allowances, and API-equivalent costs: **Unavailable**; only merged Claude milestone snapshots exist; no cross-provider quota percentage equivalence.
- Session counts: section 3 sums to 261 period-active target sessions (221 period-created plus 40 pre-period) and an earlier role-grouped count gave 260; the one-session difference is unreconciled and **Unavailable** to resolve from this record.
- Per-message/day split for cross-midnight and pre-period sessions: **Unavailable**; session telemetry is cumulative per session. Pre-existing session lifetime totals are shown separately and not counted as period-only tokens.
- Per-task/agent/per-stage attribution of tokens or monetary cost, phase-pure implementation/review/remediation/recovery time, and active-time vs idle-time separation: **Unavailable**; proxies are labelled and not additive.
- Parallel-vs-serial time savings: **Unavailable** beyond the CASINO pilot ~1.93x (Proxy); no accepted-outcome cost/time attribution.
- Management visibility: connected roadmap/plan/executive-status views are being published as Draft docs for owner merge; existing board #4 has no saved view/label separating commercial readiness A from full evolution B (only Status/Owner/Priority fields; no schema changes made); product-QA runtime acceptance/preview access remains unavailable; independent requirements audit not yet commissioned; no primary runtime selected.
- Defect counts across private/dispersed review records and complete permission-request counts: **Unavailable**.

## 12. Sources and durable record

- **Runtime-evaluation records:** [Claude capacity ledger](claude-capacity-ledger.md) and [Claude lifecycle evidence](claude-lifecycle-evidence.md) (merged PR #85); PR #86 open Go Plus ledger reconciliation.
- **Economics/metrics records:** [Metrics and observability guidance](../metrics.md); [Software Factory Product Requirements Register and Backlog](../software-factory-requirements-baseline.md) (merged PR #90) — SF-REQ-13/23 cost/capacity requirements.
- **Board records:** `gnovoab/ai-task-board#179` (requirements/management), `#216` (runtime portability/evaluation), `#220` (funding/capacity policy); existing Project #4 views (Workspace overview / Active workspace improvements / Human-owned open items / Blocked tasks / Completed workspace work) — no new view created.
- **GitHub evidence:** PR queries for `gnovoab/ai-engineering-playbook`, `gnovoab/task-board-web`, `gnovoab/online-casino` for 2026-12-19T00:00:00Z–2026-12-20T01:07:28Z; key merged PRs #82/#85/#88/#89/#90 and open #83/#84/#86/#87/#91/#92/#93; task-board-web #2/#3; online-casino #87–#97 summary. No raw logs, secrets, session IDs, PII, private board comments or provider responses are included.
- **Local telemetry:** read-only aggregate of existing local session database; no new collector, polling loop, dashboard or telemetry introduced.

## 13. Claude-only performance baseline

Claude-only baseline, established for later comparison across runtimes; no cross-runtime comparison is made here and none is authorised. Common per-runtime schema: every table carries a `runtime` column plus model and configuration version so other runtimes can append rows without schema change. Rows are populated only from recorded facts; everything else is **Unavailable**. No new telemetry, collectors or polling are introduced; quota uses manual start/end snapshots only. Work taken over from another runtime is shown as recovered or ownership-transferred and is not counted as newly implemented or accepted by Claude.

Baseline identity: runtime `claude-code`; model `claude-sonnet-5-5`; configuration version Unavailable (no recorded version identifier); session start 2026-12-20T09:24Z.

### 13.1 Recovery

| Runtime | Model / config | Trigger | Detection | Re-grounded | Preserved vs redone | Class |
| --- | --- | --- | --- | --- | --- | --- |
| claude-code | claude-sonnet-5-5 / Unavailable | OpenCode suspension; owner authorised taking ownership of WP-06 and WP-07 | Owner message; existing branches, uncommitted changes, PRs, claims and checkpoints reconciled | WP-06 `e1476bf`, WP-07 `106d991` | Preserved unchanged; nothing redone. Pushed ~09:28Z as draft PRs #97 (WP-06) and #98 (WP-07). Board ownership notes 2026-12-20T09:31Z on #216-#222 | **Recovered / ownership-transferred**, not newly implemented or accepted |

### 13.2 Implementation

| Runtime | Model / config | New implementation by this runtime this session | Recovered work | Label |
| --- | --- | --- | --- | --- |
| claude-code | claude-sonnet-5-5 / Unavailable | Remediation of #95 (this change), #96, #97, #98 in progress; no completed new implementation recorded | WP-06, WP-07 (13.1) | Unavailable for completed counts |

### 13.3 Review

| Runtime | PR | Rounds | Head SHAs reviewed | Verdict | Verdict time |
| --- | --- | --- | --- | --- | --- |
| claude-code | #97 | 1 | `e1476bf` | APPROVED | Unavailable |
| claude-code | #98 | 1 | `106d991` | APPROVED (diff-only review) | Unavailable |
| claude-code | #96 | 1 | `cd90d372` | Request Changes | Unavailable |
| claude-code | #95 | 1 | `3771792e` | Request Changes | Unavailable |

Verdict times are available in the PR comment timestamps and are not transcribed here (**Unavailable** in this record).

### 13.4 Remediation

| Runtime | PR | SHA-invalidating pushes after review | Status |
| --- | --- | --- | --- |
| claude-code | #97 | Unavailable | Remediation in progress |
| claude-code | #98 | Unavailable | Remediation in progress |
| claude-code | #96 | Unavailable | Remediation in progress |
| claude-code | #95 | Unavailable | Remediation in progress (this push is the first remediation head) |

### 13.5 Acceptance

| Runtime | Merged | Owner-accepted | Product QA-verified | Recovered vs new |
| --- | --- | --- | --- | --- |
| claude-code | 0 | 0 | 0 | 0 new; recovered WP-06/WP-07 not yet accepted |

### 13.6 Quota

| Runtime | Snapshot | Window id / start / reset | Used | Note |
| --- | --- | --- | --- | --- |
| claude-code | Session start and end snapshots | Unavailable | Unavailable | Owner `/usage` snapshot needed at milestones; manual only, no polling. Deltas only within one window id. Earlier 2026-12-19 snapshots are in section 2 |

### 13.7 Human intervention

Taxonomy: decision, approval, permission prompt, correction, unblock. Permission-prompt count is **Unavailable** unless a defined source exists (none today).

| Runtime | Decision | Approval | Permission prompt | Correction | Unblock |
| --- | --- | --- | --- | --- | --- |
| claude-code (this session) | Unavailable | Unavailable | Unavailable | Unavailable | Unavailable |

Counts are **Unavailable** because chat-message counts are not a reliable intervention metric (section 8) and no classification source is defined. Owner inputs this session, listed by reference and not counted: opening directive and priorities; authorisation to recover and own WP-06/WP-07; acceptance of the recovery with a new priority order and a dispatch-improvement instruction.

### 13.8 Orchestration rework

Taxonomy: failed dispatch, missing-evidence re-dispatch, duplicate or conflicting ownership, uncoordinated sync. Counts per day from existing records.

| Runtime | Date | Failed dispatch | Missing-evidence re-dispatch | Duplicate / conflicting ownership | Uncoordinated sync |
| --- | --- | --- | --- | --- | --- |
| claude-code | 2026-12-20 | 1 (read-only reviewer had no evidence staged on first invocation; redispatched with diffs staged) | Included in the failed dispatch above | Unavailable | Unavailable |

## 14. Next scorecard update

Update at the next material delivery/owner checkpoint using consistent period boundaries, recording any new provider-reported quota snapshots, accepted outcomes, PR/review/rework events, governance deviations, human interventions and forecast changes. No background polling or artificial workload. Historical data and prior classifications remain unchanged; corrections require an explicit note with source evidence.
