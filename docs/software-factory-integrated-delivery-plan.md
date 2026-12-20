# Software Factory Integrated Delivery Plan

**Status:** Owner-approved deadline-free plan — authoritative management view (owner approval 2026-12-20 on #179); refreshed view in PR #96 pending fresh independent review and owner merge  
**Owner:** Delivery Manager  
**Version / date:** 0.4 — 2026-12-20  
**As of / last verified:** 2026-12-20 ~13:00 UTC (previous snapshot ~12:45 UTC); sources: merged `main` at that time (PR #92 `4b4710e`, PR #100 `2350315`, PR #101 `7218171`, PR #102 `2029910`, PR #103 `9f1ceb3`, PR #104 `34dfb11`, PR #105 `5e86d95`), PR/issue/board state and #179 owner directives/approval/transition. All forecasts and estimates are **Proxy**; no capacity baseline exists. Verified items carry SHA/date/source.  
**Connected views:** [Permanent management views](software-factory-capability-roadmap.md#permanent-management-views) (requirements register, roadmap, this plan, executive status) · [Human handbook](human/README.md)  
**Sources:** owner deadline-removal directive ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886654951)), owner plan approval ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886804573)) and Transition to Implementation directive ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887043609)), 2026-12-20; requirements register; roadmap; executive status; Task Coordinator board report (board #4: 70 items, Done 41, In Progress 14, Blocked 2, Todo 13); merged PR #82/#85/#88/#89/#90/#92/#100/#101/#102/#103/#104/#105; open drafts #95–#99; open PRs #91/#93/#94; #83/#84/#86/#87; #179/#211/#215/#216/#217–#223/#224–#230 records; runtime evaluation evidence; merged proposal documents.

This plan uses existing agents, workspaces, workflows and tracking; Task Coordinator remains sole board mutation authority and exclusive ownership is preserved. Progress is evidence-based across implementation, integration, validation, activation and acceptance; no arbitrary completion percentages or deadline-driven dates are used. The owner-approved plan is the authoritative management view; merged proposal documents are documentation/proposal acceptance only, and unapproved decisions are marked separately and are not approved by this document.

## Plan approval, authority boundaries and current non-approvals

**Owner approval (2026-12-20):** the owner approved the internally endorsed deadline-free strategic delivery plan, value-and-dependency sequencing, minimum usable verified factory definition and evidence-based commercial readiness objective. The owner accepted avoiding waiting for full maturity before bounded commercial-readiness validation; supported the proposed concurrency model as the initial operating approach subject to continuous evidence-based evaluation and improvement; confirmed that routine coordination, resource allocation, author assignment, sequencing and operational management are framework responsibilities within approved authority boundaries; confirmed that runtime allocation optimises delivery effectiveness without prejudging final runtime selection; and authorised proceeding with delivery while maintaining this plan as the authoritative management view.

**Transition to Implementation directive (2026-12-20T12:53Z):** the owner recorded that the outstanding proposal PRs are merged and that priority now is translating the approved strategic direction into usable operational capabilities, with particular emphasis on autonomous delivery management, permission resolution, session lifecycle, sustainable capacity and stakeholder visibility. The framework owns execution sequencing, resource allocation, dependencies and coordination. The next deliverable is one consolidated, internally endorsed, decision-ready package identifying the remaining implementation and authority decisions requiring owner approval, avoiding further strategic replanning or repeating completed investigations. Existing authorised delivery continues. The directive authorises no new expenditure, provisioning, security exception or activation.

**Limits of approval:** neither the plan approval nor the Transition to Implementation directive authorises expenditure, provisioning, security exceptions, activation or outstanding implementation decisions requiring separate approval. Merged proposal documents on `main` are documentation/proposal acceptance only; they do not resolve pending decisions (D1–D14, G1–G2, D-1–D-5, O1–O4, D1–D2, F6 independence disposition) or authorise implementation slices. Genuinely reserved owner decisions remain in [Risks, unknowns and genuinely reserved owner decisions](#risks-unknowns-and-genuinely-reserved-owner-decisions) and the [Executive status](software-factory-executive-status.md#4-outstanding-owner-decisions-and-risks-priority-order).

**Deadline removed:** on 2026-12-20 the owner removed the 31 December 2026 commercial readiness deadline as a planning constraint ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886654951)). Deadline-driven assumptions — time-boxed A-date protection, A1 31 December / A3 date tiers and date-based selective deferral — are withdrawn. Commercial readiness remains an objective without a date and is demonstrated by evidence, not by a calendar target. **Register reconciliation:** SF-REQ-14.04 (internal commercial readiness by 31 December 2026) and SF-REQ-14.05 (early-January 2027 paid-development objective) remain preserved unchanged as historical owner records in the requirements register; neither is a current planning constraint, and their disposition, plus the register header/status refresh (including SF-REQ-26/27 staged wording), are pending a separate Product Manager register change (this PR does not edit the baseline).

| Category | Items |
| --- | --- |
| **Owner-approved on 2026-12-20** | Deadline-free strategic delivery plan; value-and-dependency sequencing; minimum usable verified factory definition and exit criteria; evidence-based commercial readiness objective; bounded commercial-readiness validation before full maturity; proposed concurrency model as initial operating approach subject to continuous evidence-based evaluation/improvement; framework responsibilities for routine coordination, resource allocation, author assignment, sequencing and operational management within approved authority boundaries; runtime allocation optimising delivery effectiveness without prejudging final runtime selection; proceeding with authorised delivery and maintaining this plan as authoritative management view; Transition to Implementation emphasis on autonomous delivery management, permission resolution, session lifecycle, sustainable capacity and stakeholder visibility |
| **Not authorised by this approval** | Any expenditure; provisioning; security exceptions; activation; outstanding implementation decisions requiring separate approval; client/contract commitments; new subscriptions or upgrades; paid fallback or automatic provider switching; new polling, telemetry or orchestration services |
| **Merged proposal documents — documentation only, decisions pending** | Merged on `main`: [governance/visibility](software-factory-governance-visibility-proposal.md) (#100) with D1–D14 pending; [communication/execution visibility](software-factory-communication-execution-visibility-proposal.md) (#101) with G1–G2 pending and D1–D14 inherited pending; [multi-provider execution](software-factory-multi-provider-execution-proposal.md) (#102) with D1/D2 pending and #230 follow-ups; [experience/performance/session lifecycle](software-factory-experience-performance-session-lifecycle-proposal.md) (#103) with D-1–D-5 pending and proposed SF-REQ-28 not baseline; [permission interruptions](software-factory-permission-interruption-proposal.md) (#105) with O1–O4 pending and PERM slices not authorised; [cross-runtime efficiency amendment](runtime-evaluation/cross-runtime-resource-efficiency-2026-12-20.md) (#104) documentation only. F6 same-family independence disposition remains pending; #216 activation/L4 gates remain; #227 residual Medium risk unaccepted. PR #94 successor launcher body claims D1 approved 2026-12-20, but that claim has no authoritative owner/board record (D1/D2 remain pending) and is pending confirmation. |

## Minimum usable verified factory and exit criteria

**Approved definition:** the minimum usable verified factory completes a usable named-role end-to-end task in a supported environment without developer workarounds or recovery/rollback where applicable.

**Exit criteria** — all must hold for the claimed scope:

- A usable **named role** completes an end-to-end task in a supported environment without developer workarounds (or with documented recovery/rollback only where applicable).
- The outcome is **independently verified by a verifier other than the implementer** on a named immutable artifact/version/SHA, environment, configuration and dataset, with timestamp, evidence labels, limitations and invalidation trigger (SF-REQ-04.02). Documentation, self-attestation, PR approval and fixtures do not qualify.
- The **minimum capability package** is evidenced in full: approved reusable controlled non-production/preview-scoped access; reproducible immutable artifact/CI plus controlled deploy/promotion/rollback and minimum observability/handover; fresh independent Product QA acceptance of minimum P1 journeys including asynchronous processing, final business state and failure recovery; fail-closed ownership/checkpoint/manual recovery/quota-exhaustion continuity and least-privilege permission hygiene validated in a bounded isolated/effective runtime; exact-head review/security/CI green with no unresolved Blocker/High and residual Mediums tracked/accepted; recorded owner risk/limitation acceptance and operating envelope/escalation boundaries.
- **Bounded manual recovery** is acceptable only if documented and not recurring owner-per-run management.
- Full #211/#228 activation, #216 final runtime selection, #102 multi-provider implementation and #101 full communication centre are **not prerequisites**.

## Value and evidence gates

| Gate | Evidence objective | Current status (2026-12-20 ~13:00 UTC) |
| --- | --- | --- |
| **G1 — usable verified foundation** | Minimum usable verified foundation and unlockers evidenced (Stage 1) | **In progress, not achieved.** PR #98 local CI/artifact is framework-root Verified only; #97 dry run/decision packet reviewed; merged proposal docs are not G1 evidence; #211 live author assignment and #217/#219 inputs pending |
| **G2 — independent Product QA and operational acceptance** | Independent Product QA plus operational acceptance in approved controlled non-production (Stage 2) | **Not achieved. No capability is Product QA-ready today.** Controlled non-production/preview access owner decision pending; deploy/promotion/rollback/observability substrate pending |
| **G3 — minimum commercial capability evidence** | Mandatory minimum commercial capability evidence (SF-REQ-04.10, 05.04, 07.06 and related) plus a bounded controlled synthetic owner/stakeholder commercial-readiness probe without client commitment (Stage 3) | **Not achieved.** Minimum capability evidence and bounded synthetic probe pending; no commercial-readiness claim |
| **G4 — owner commercial/launch decision** | Owner commercial/launch decision plus legal/contract/client gates, no date | **Not requested or authorised.** No client/contract commitment |

## Stages in value and dependency order

Stages are sequenced by value, evidence and dependency, not dates. Detailed concurrency safeguards are in [Concurrency, ownership and runtime model](#concurrency-ownership-and-runtime-model).

### Stage 0 — owner decisions and enabling gates

- **Plan/value gates approval:** **Done (Verified)** — owner approved the deadline-free plan and value evidence gates on 2026-12-20; Transition to Implementation directive recorded 2026-12-20T12:53Z; this refreshed document still requires fresh independent review and owner merge.
- **Reusable controlled non-production/preview-scoped access (OD-09/OD-10/OD-14):** owner decision pending. Required attributes: least privilege, time-bound, auditable, revocable, synthetic-data cleanup, no production reach, no project-wide production bypass.
- **Batch PR and proposal dispositions:**
  - #92 — merged 2026-12-20T12:29:25Z (`4b4710e`; head `fab26c9b`; Code/Security/Principal approvals at `989e090`; residual Mediums tracked in #227 with no accepted risk).
  - #96 — open draft; refresh/merge of these management views (this PR); fresh independent review required; owner merge.
  - #100 — merged proposal document 2026-12-20T12:48:46Z (`2350315e5243`, head `fb3acc0`); documentation/proposal acceptance only; D1–D14 pending.
  - #101 — merged proposal document 2026-12-20T12:50:30Z (`721817174499`, head `b85b6ad`); documentation/proposal acceptance only; G1–G2 pending and D1–D14 inherited pending.
  - #103 — merged proposal document 2026-12-20T12:46:31Z (`9f1ceb3a9557`, head `34ffa2f`); documentation/proposal acceptance only; D-1–D-5 pending; proposed SF-REQ-28 is not baseline; F6 independence disposition pending.
  - #105 — merged proposal document 2026-12-20T12:44:28Z (`5e86d95a0b93`, head `efbf225`); documentation/proposal acceptance only; O1–O4 pending; PERM slices not authorised.
  - #102 D1/D2 — merged proposal document (`20299101`); D1 bounded S1–S2 implementation decision and D2 activation/operational acceptance pending; #230 security gate follow-ups. PR #94 body records D1 approved 2026-12-20 and reconciles #229/#230 SR-03–SR-06, but board has no authoritative D1 record and D1/D2 remain pending—claim pending authoritative owner/board confirmation; do not treat as approval.
  - #94 — separate open non-draft successor provider-launcher lane (S1); reported conflicting at review, latest observed head `15a4c6e` open/mergeable with lint/secrets green, no comments/approvals; not merged; no implementation/activation approval beyond body claim.
  - #95/#97/#98/#99 — open drafts pending owner ready/merge; #91/#93 open.
  - #228 D-1–D-5 — pending; no ESL implementation starts before D-1.
  - #216 — later; activation/L4 gates remain, `.claude/activation` coordinator=disabled.
  - #211 live author assignment — PRs #83/#84/#86/#87 are open with no live author.
- **Effective-runtime probe and product-repo CI scope:** define and record the bounded effective-runtime probe scope and the product-repository CI scope; keep framework-root local CI/artifact verification distinct from commercial deployment evidence.
- **SF-REQ-14.04 reconciliation:** historical 31 December target preserved in the register; disposition pending a separate Product Manager register change.

### Stage 1 — minimum usable verified foundation and unlockers

Flows below proceed in parallel subject to the ownership and concurrency safeguards; they are not a serial sequence.

**Flow B — verifiability**

- #98 local CI/artifact controls: framework-root **Verified only**, not SF-REQ-05.04/07.06 commercial evidence.
- #217 Product QA assets, journeys, criteria, verification levels, synthetic fixtures and outcome assertions.
- #219 local rollback, operability, SLI/SLO and runbook drafts.
- EV/behavioural scenarios and effective-runtime probe harness.
- #97 synthetic dry run and owner decision packet.
- Refreshed #96 minimal management visibility and SF-REQ-21.01 decision records.

**Flow A — reliability and autonomy spine**

- Assign #211 live author.
- #83 → #84 → #86 contracts and evidence.
- C0 → R2 → R1a → R1b → R3/R5 through independent review.
- Merged proposal documents #100 governance/visibility (D1–D14 pending) and #105 permission interruptions (O1–O4 pending, including O2); bounded #229 least-privilege permission slice after gates.
- #103/#228 bounded discovery after D-1–D-5 decisions (merged proposal document only; F6 disposition pending).

**Flow C — capacity and runtime**

- #216 independent Claude lane within gates.
- #102 S1–S2 profile/quota visibility after D1 (D1/D2 pending; merged proposal only; PR #94 body claim pending confirmation).
- #220 reserve.
- Milestone snapshots only.

### Stage 2 — first usable independently verified increments and G2 substrate

- Controlled non-production/preview-scoped access; deploy/promotion/rollback and minimum observability substrate.
- First Product QA candidate: task-board-web PR #3 M1-A read-only Control Centre once a stable bound artifact and preview access exist; minimum P1 journeys V2; read-only with no fabricated data; review findings are engineering gates, not Product QA acceptance.
- Product QA lane runs independently and in parallel to SHA review; defects are raised early; ACCEPTED is reserved for the final candidate.
- Parallel early candidates: checkpoint/manual-resume/quota-exhaustion simulated #211 ownership bounded isolated validation.
- Secure profile/permission boundary effective-runtime probes.
- OpenCode primary continuity blockers B1–B7 cleared (ownership/claim reconciliation, checkpoints, runtime readiness, shared quota accounting, manual resume without polling, shared-file coordination, credential boundary).
- Management decision and visibility accuracy are reviewable, not product acceptance.
- **No capability is Product QA-ready today.**

### Stage 3 — minimum usable verified factory and G3

- Meet the [minimum usable verified factory and exit criteria](#minimum-usable-verified-factory-and-exit-criteria).
- Evidence mandatory minimum commercial capabilities (SF-REQ-04.10, 05.04, 07.06 and related) and run a bounded controlled synthetic owner/stakeholder commercial-readiness probe without client commitment.
- **No paid or client work until G4.**

### Stage 4 — extended capability and maturity evolution

- Explicit re-entry/retire/accept decisions for each extended capability; no pre-approved entries.
- WP-02/WP-09/WP-10 full evaluation and final SF-REQ-11.09 selection in a bounded window.
- DG/OV S2–S10, COM/EXE and ESL/PERM full implementation after owner decisions.
- Advanced observability, JVM, remote UAT, backup and external assurance.

## Concurrency, ownership and runtime model

**Review lanes:** default one active review lane; maximum two concurrent independent read-only review lanes (one unlock-critical and one side lane) only under all safeguards: no unlock-critical work waits; quota/reserve headroom verified; disjoint changed paths; no hot-file or unmerged-predecessor overlap; dedicated non-double-booked reviewer; staged exact-SHA evidence; one reviewer per PR/session; re-reviews count; author head frozen; isolated checkouts; merges and rebases serialized; side lane suspended on any constraint.

**Author and remediation lanes:** maximum two active shared-repository author streams plus the independent Claude lane. One author/remediation lane per hot-file set: plan/baseline/human README single writer; Claude scripts/settings governed as one lane (PR #92 merged; PR #94 successor launcher lane and #102 S1 proposed/pending); #83 → #84 → #86 sequence; docs/metrics treated as shared hot files.

**Product QA lane:** separate controlled-non-production lane, not serialized behind code review.

**Gate preservation:** no gate weakening; no delegated merge approval for open PRs; #215 bounded pilot only; owner retains merge, release, risk-acceptance and activation authority.

**Runtime allocation:** OpenCode is the current operational primary execution runtime for authorised delivery (owner directive 2026-12-20), **not** final SF-REQ-11.09 selection (owner-reserved pending comparable evidence). Claude remains an independent competing runtime subject to gates and `.claude/activation` coordinator=disabled. Shared OpenCode Go and Claude Go evaluation allowance is one non-additive pool; reserve headroom is kept for assurance, rollback and continuity. OpenRouter free is bounded to Level 0/fixture use only. No new spend, upgrade, paid fallback, automatic provider switch, polling or telemetry; milestone snapshots only. There is no capacity baseline and remaining allowances are **Unavailable**.

## Minimal human intervention and delivery measurement

**Minimal human intervention** means zero routine permissions, unnecessary escalations, per-run owner sessions and credential management within the approved operating envelope — it does not mean zero human authority. Owner decisions, gates, merges, risk acceptance and activation remain reserved.

| Measure | Evidence definition | Label |
| --- | --- | --- |
| Accepted outcomes bound to artifact/environment | Accepted outcome record naming immutable artifact/version/SHA, environment, configuration and dataset | Verified |
| Review and security status | Exact-head Code Reviewer, Security Reviewer and applicable Principal Developer verdict state and open findings | Verified |
| Time approval → accepted evidence | Elapsed time from approval to accepted outcome evidence in existing records | Proxy |
| Review wait and rework | Review wait time and remediation rounds from existing PR/comment timestamps | Proxy |
| Routine human interventions per accepted outcome | Count of routine permission, escalation, per-run session and credential-management interventions | Proxy |
| Environment-gate duration | Elapsed time awaiting owner environment/access decisions | Proxy |
| Defects and reopens | Defects and reopens tied to accepted outcomes or reviewed changes | Verified/Proxy |
| Rollback and recovery success/overhead | Drill or incident outcome and overhead | Verified where executed, otherwise Proxy/Unavailable |
| Quota/context/cache delta | Milestone snapshot deltas from existing records; remaining allowances Unavailable | Proxy |

No activity-volume or utilisation targets, artificial workloads or new telemetry are introduced. Target versus current state remains explicit; no arbitrary completion percentages or dates are used.

## Current execution snapshot

**As of 2026-12-20 ~13:00 UTC.**

**Merged on `main` (Verified):**

- PR #82 (Claude adapter restricted integration, merge `e07d70c`), PR #85 (sanitised Claude lifecycle evidence and capacity ledger, merge `529ab76`), PR #88 (Platform Operator role, merge `c35770f`), PR #89 (operator launcher/profiles/autonomy record, merge `ee08094`) — all owner-merged.
- PR #90 requirements baseline (merge `276582ffae19e24108326af4035f555c32450ffc`, 2026-12-20T00:49:06Z): 24 parent categories, 119 child requirements, 143 entries; owner accepted the preservation milestone.
- PR #92 fail-closed Bash guard (merge `4b4710eff6f4af845eadc35de296725fc06fb8b6`, 2026-12-20T12:29:25Z; head `fab26c9b`; Code/Security/Principal approvals at `989e090`; residual Mediums tracked in #227 with no accepted risk).
- PR #102 sustainable multi-provider execution/capacity continuity/incident recovery proposal (merge `20299101a3db00e99bba2836ecb674d5fc1e83e9`, 2026-12-20T11:40:21Z); PR #104 cross-runtime efficiency investigation and permission-interruption defect D-01 amendment (merge `34dfb112e03e55691adbe6e857e4363ef0303012`, 2026-12-20T11:41:26Z).
- PR #100 delivery governance/operational visibility proposal (merge `2350315e52435dabde5cc69344867aa8ea59dc52`, 2026-12-20T12:48:46Z; head `fb3acc0`); PR #101 communication/execution visibility proposal (merge `7218171744993fe64888f8e83112f5b629b8b560`, 2026-12-20T12:50:30Z; head `b85b6ad`); PR #103 experience/performance/session lifecycle proposal (merge `9f1ceb3a955737e005d6d447c8d8cbfadcfb8989`, 2026-12-20T12:46:31Z; head `34ffa2f`); PR #105 permission-interruption proposal (merge `5e86d95a0b938a41eb94e8704978a2a2cba1982b`, 2026-12-20T12:44:28Z; head `efbf225`) — all merged as proposal documents only.
- Baseline SF-REQ-26/27 present on `main` after merged PR #102/#104: approval is for registration, analysis and proposal only; these proposal documents do not approve D1–D14, G1–G2, D1/D2, D-1–D-5, O1–O4, implementation or activation; #230 follow-ups remain open. Baseline header/status refresh and SF-REQ-14.04/14.05 disposition remain a separate PM register change.
- `.claude/activation` remains `coordinator=disabled`; no live #211 or #216 activation; no valid #215 delegated merge approval for open PRs.

**Open or draft PR state:**

| PR | Subject | State at snapshot (sources: PR comments/status, ~13:00 UTC) |
| --- | --- | --- |
| #96 | Management views (this PR) | Open draft; refresh in progress; fresh independent review required (prior approval at `69b03335` voided); owner merge |
| #97 | WP-06 synthetic first-engagement dry run and owner decision packet | Open draft head `6be58c4b`; Code Reviewer APPROVED @ `6be58c4b`; owner/Task Coordinator pilot-scope confirmation on #221 open (digest-bound Implementation Agreement mandatory if pilot-scoped) |
| #98 | WP-07 deterministic local CI and artifact manifest controls | Open draft head `eab2f0e0`; Code Reviewer APPROVED @ `eab2f0e0`; framework-root Verified only, not SF-REQ-05.04/07.06 commercial evidence |
| #99 | Claude coordinator activation readiness evidence (#216) | Open draft head `7b7f0342`; Code Reviewer and Security Reviewer approved; activation gates remain |
| #95 | Daily Software Factory scorecard | Open draft head `cf0e2a30`; Code Reviewer APPROVED @ `cf0e2a30` |
| #91 / #93 | Shell-containment/preview-access/credential-isolation requirements; Claude Code on OpenCode Go proposal | Open requirements/proposal PRs; not decisions or implementation |
| #94 | Separate successor provider launcher and permission resolution (S1, #224/#229) | Open non-draft; reported conflicting at review, latest observed head `15a4c6e` open/mergeable with lint/secrets green, no comments/approvals; body claims D1 approved 2026-12-20 and reconciles #229/#230 SR-03–SR-06, but board has no authoritative D1 record and D1/D2 remain pending—claim pending authoritative owner/board confirmation; not merged; no implementation/activation approval beyond body |
| #83 / #84 / #86 / #87 | #211 context-lifecycle work | Open with no live author; #83 → #84 → #86 contract/evidence sequence and C0 → R2 → R1a → R1b → R3/R5 reviews pending |

**Board and ownership state:** board #4 has 70 items (Done 41, In Progress 14, Blocked 2, Todo 13); #229 In Progress (owner architect); #228 In Progress; #211 live author assignment pending; #216 gates/activation disabled. OpenCode is the current operational primary execution runtime for authorised delivery (owner directive 2026-12-20), not final SF-REQ-11.09 selection; Claude is an independent competing runtime subject to gates. PR #94 body-claimed D1 approval has no authoritative owner/board record and is not treated as approved.

**Capacity evidence:** PR #85 merged provider-reported Claude snapshots (2026-12-19 23:14/23:42/23:55; monthly and API-equivalent `Unavailable`; billing private); PR #86 open ledger reconciliation (plan prices held privately; meter readings not billing proof); no capacity baseline; remaining allowances `Unavailable`. No polling, upgrade, additional expenditure, paid fallback or automatic switching.

**Owner direction record:** plan approval, priority alignment, deadline removal and Transition to Implementation are recorded on #179 ([deadline removal](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886654951), [plan approval](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886804573), [Transition to Implementation](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887043609)) via Task Coordinator; no board field change.

## Risks, unknowns and genuinely reserved owner decisions

Priority order with recommendation, consequence and evidence links; the [Executive status](software-factory-executive-status.md#4-outstanding-owner-decisions-and-risks-priority-order) carries the same decision list for owner reporting.

| Priority | Reserved decision or risk | Recommendation | Consequence if undecided | Evidence / affected work |
| --- | --- | --- | --- | --- |
| 1 | Reusable controlled non-production/preview-scoped access (OD-09/OD-10/OD-14) | Approve bounded reusable access with least privilege, time-bound, auditable, revocable, synthetic-data cleanup, no production reach and no project-wide production bypass | Blocks Stage 2 substrate, controlled deploy/rollback/observability, independent Product QA acceptance and G2 | PR #91; PR #97/#98; #217/#219; SF-REQ-04.10/05.04/07.06 |
| 2 | Open PR dispositions and merged-proposal decisions | Merge #96 after fresh review; decide D1–D14 (#100), G1–G2 (#101), D1/D2 (#102), D-1–D-5 (#103), O1–O4 (#105); resolve F6 same-family independence disposition; confirm #94 body-claimed D1 only via an authoritative owner/board record if the owner decides; confirm #97 pilot scope on #221; record #230 follow-ups | Merged proposal documents do not authorise implementation; Stage 1 governance/visibility/permission and Flow C profile/quota visibility remain blocked; no gate weakening | PR #96/#97/#98/#91/#93/#94; merged proposal docs #100/#101/#102/#103/#105; #221/#230; [PR review loop](../workflows/pr-review-loop.md) |
| 3 | Claude activation, L4/risk acceptance and residual #227 Medium | Decide L4 or expiring risk acceptance and residual #227 strategy; approve activation only after evidence; keep `.claude/activation` coordinator=disabled until then; treat #94 D1 claim as unconfirmed until authoritative | Independent Claude lane remains constrained; residual pathless/object/history read risk remains unaccepted; #94 body claim cannot substitute for D1 approval | PR #92/#94/#99; #227; `.claude/activation`; #216 |
| 4 | #211 live author assignment and activation | Assign a live author to #83/#84/#86/#87 within approved framework responsibilities; complete reviews/evidence; activation remains a separate owner decision when prerequisites are evidenced | Autonomy/lifecycle spine and Stage 1 Flow A remain stalled; no live activation | PR #83/#84/#86/#87; #211 R1–R6 |
| 5 | Transition to Implementation decision-ready package and proposal boundaries | Prepare/present one consolidated decision-ready package per 2026-12-20 directive (no further strategic replanning or repeated investigations); prioritise autonomous delivery management, permission resolution, session lifecycle, sustainable capacity and stakeholder visibility; decide implementation/authority decisions (D1–D14, G1–G2, D1/D2, D-1–D-5, O1–O4) | Implementation stays proposal-only; existing authorised delivery continues; permission/experience/visibility slices cannot start | [#179 Transition directive](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887043609); merged proposal docs #100/#101/#102/#103/#105; #228/#229 |
| 6 | Runtime selection and allocation | Keep OpenCode as current operational primary for authorised delivery; defer final SF-REQ-11.09 selection to the Stage 4 bounded window with comparable evidence; maintain Claude independent lane subject to gates | No premature runtime selection; no permanent dual-runtime objective | PR #102/#104; #216; WP-10 |
| 7 | Funding, reserve and board Owner options | Approve #220 reserve/admission thresholds within the existing allowance and no new spend; add missing board Owner options (PM/DM/Product QA/Human Assurance/Platform Operator) or accept interim mapping; record remaining allowances Unavailable | Quota contention/reserve risk; incomplete board representation | #220; #179; board #4 |
| 8 | Remote UAT, provisioning, expenditure and external assurance | Defer to Stage 4 unless contract/owner requires; any provisioning, expenditure or external assurance is a separate explicit owner decision | No remote UAT/deployed external assurance evidence; not required for minimum factory unless contract requires | PR #97; #216; SF-REQ-06/15; Stage 4 |

**Other risks and unknowns:**

- No capability is Product QA-ready today; G1, G2, G3 and G4 are all not achieved. No accepted outcome evidence exists yet.
- Merged proposal documents are not decisions; D1–D14, G1–G2, D1/D2, D-1–D-5, O1–O4 and F6 independence disposition remain pending.
- PR #94's body-claimed D1 approval has no authoritative owner/board record; D1/D2 remain pending and #94 is not merged or approved.
- No capacity baseline and remaining allowances are Unavailable; shared Go/Claude Go allowance is non-additive; reserve headroom must be preserved.
- Same-family Human Assurance independence limitation (F6) requires owner acknowledgement/waiver or independent re-dispatch; otherwise assurance independence claims are limited.
- Concurrency/hot-file/review rework risk is mitigated by the concurrency model and one-writer hot-file rule; review capacity is the main throughput constraint.
- Sandbox/environment limits and owner environment/access decisions constrain controlled evidence; local/eligible work continues without claiming unavailable evidence.
- Stage 4 maturity capabilities are not promised or dated; no arbitrary completion percentages are used.

## Change control and traceability

- **Versioning:** this plan is maintained by the Delivery Manager; the roadmap and requirements are maintained by the Product Manager; Task Coordinator maintains board traceability. Changes go through normal docs PR/review and owner approval for plan/gate changes.
- **Two-way traceability:** work items map to SF-REQ IDs, stages and gates; gaps and unavailable evidence are explicit. Approved plan content is separated from merged proposal documents and unapproved decisions.
- **Update triggers:** accepted outcomes, PR dispositions/reviews, merged-proposal decision dispositions, owner decisions, Transition to Implementation package, gate status changes, ownership changes, environment/access decisions, material capacity/reserve changes or board/tracking state changes. Historical records are preserved; no silent deferral of approved requirements; no background polling or duplicate assessment cycle.
