# Software Factory Integrated Delivery Plan

**Status:** Owner-approved deadline-free plan — authoritative management view (owner approval 2026-12-20 on #179); refreshed view in PR #96 pending fresh independent review and owner merge  
**Owner:** Delivery Manager  
**Version / date:** 0.5 — 2026-12-20  
**As of / last verified:** 2026-12-20 ~13:15 UTC (previous snapshot ~13:00 UTC); sources: merged `main` at that time (PR #92 `4b4710e`, PR #100 `2350315`, PR #101 `7218171`, PR #102 `2029910`, PR #103 `9f1ceb3`, PR #104 `34dfb11`, PR #105 `5e86d95`), PR/issue/board state and #179 owner directives/approval/transition/implementation and controlled-environment decisions. All forecasts and estimates are **Proxy**; no capacity baseline exists. Verified items carry SHA/date/source.  
**Connected views:** [Permanent management views](software-factory-capability-roadmap.md#permanent-management-views) (requirements register, roadmap, this plan, executive status) · [Human handbook](human/README.md)  
**Sources:** owner deadline-removal directive ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886654951)), owner plan approval ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886804573)), Transition to Implementation directive ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887043609)), Implementation Authorisation ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887232893)) and Controlled Environment/Provider Evaluation decision ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887354534)), 2026-12-20; companion records #216/#220/#221/#224/#201/#192; requirements register; roadmap; executive status; Task Coordinator board report (board #4: 70 items, Done 41, In Progress 14, Blocked 2, Todo 13); merged PR #82/#85/#88/#89/#90/#92/#100/#101/#102/#103/#104/#105; open drafts #95–#99; open PRs #91/#93/#94; #83/#84/#86/#87; #179/#211/#215/#216/#217–#223/#224–#230 records; runtime evaluation evidence; merged proposal documents.

This plan uses existing agents, workspaces, workflows and tracking; Task Coordinator remains sole board mutation authority and exclusive ownership is preserved. Progress is evidence-based across implementation, integration, validation, activation and acceptance; no arbitrary completion percentages or deadline-driven dates are used. The owner-approved plan is the authoritative management view; merged proposal documents are documentation/proposal acceptance only, implementation is authorised only within the recorded owner boundaries, and genuinely reserved decisions are marked separately.

## Plan approval, authority boundaries and current non-approvals

**Owner approval (2026-12-20):** the owner approved the internally endorsed deadline-free strategic delivery plan, value-and-dependency sequencing, minimum usable verified factory definition and evidence-based commercial readiness objective. The owner accepted avoiding waiting for full maturity before bounded commercial-readiness validation; supported the proposed concurrency model as the initial operating approach subject to continuous evidence-based evaluation and improvement; confirmed that routine coordination, resource allocation, author assignment, sequencing and operational management are framework responsibilities within approved authority boundaries; confirmed that runtime allocation optimises delivery effectiveness without prejudging final runtime selection; and authorised proceeding with delivery while maintaining this plan as the authoritative management view.

**Transition to Implementation directive (2026-12-20T12:53Z):** the owner recorded that the outstanding proposal PRs are merged and that priority now is translating the approved strategic direction into usable operational capabilities, with particular emphasis on autonomous delivery management, permission resolution, session lifecycle, sustainable capacity and stakeholder visibility. The framework owns implementation design, execution sequencing, resource allocation, dependencies, coordination and independent verification; TOOLING and GO-SETUP activities are reconciled to prevent duplicate execution. Working capabilities are prioritised over additional proposal documentation; the next deliverable is one consolidated, internally endorsed, decision-ready package of remaining genuinely reserved implementation and authority decisions, avoiding further strategic replanning or repeating completed investigations. Existing authorised delivery continues.

**Implementation authorisation (2026-12-20T13:06Z, [#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887232893)):** the owner approved PR #102 **D1 bounded S1–S3** within existing funding and security boundaries (no spend or production activation), with **D2 activation/acceptance remaining a separate future gate and NOT approved**; PR #100 **D1–D14** including deadline-free reconciliation and bounded authority changes; PR #101 **G1/G2**; PR #103 **D-1–D-5**; and PR #105 **O1–O4**. The owner prioritised **permission resolution, autonomous delivery management, session lifecycle and sustainable provider availability** as operational value unlockers. **O2 is narrowed** to routine authorised PR communication and existing author-role feature-branch operations under appropriate controls, with no additional push authority for restricted roles. **F6** same-model-family limitation is acknowledged for the merged proposals only, without a standing assurance exception. **WP-06 is confirmed internal synthetic, non-pilot work** ([#221](https://github.com/gnovoab/ai-task-board/issues/221#issuecomment-7887235010)): no digest-bound pre-development agreement is required for this synthetic scope and no real-client commitment is present. **OpenCode's operational-primary designation is temporary** and does not determine final runtime selection ([#216](https://github.com/gnovoab/ai-task-board/issues/216#issuecomment-7887234525)); Claude activation, credential and L1–L3/L4 gates remain unchanged and `.claude/activation` remains `coordinator=disabled`. **#220 quota reserve/admission** is approved within existing funding with no new spend or upgrade and numeric thresholds deferred until a capacity baseline exists ([#220](https://github.com/gnovoab/ai-task-board/issues/220#issuecomment-7887234761)). Board representation D8 Owner-option correction and D9(a) ADR-0010 minimal fields are approved, but no board schema, field, option or view changes are applied until a pre-change snapshot/rollback plan and ADR-0010 implementation plan are presented. Security gate conditions **#230 SR-01–SR-08 and #227 remain mandatory**, with no residual risk waiver and no credential expansion; independent Security approval of the concrete access/credential design is required.

**Controlled environment and provider evaluation (2026-12-20T13:14Z, [#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887354534)):** the owner approved the Stage 1 controlled non-production approach using the **existing `task-board-web` protected preview at $0** (OD-09/OD-10 approved, [#221](https://github.com/gnovoab/ai-task-board/issues/221#issuecomment-7887355042)). **OD-11** narrowly scoped read-only credential is approved **in principle only**, subject to independent Security approval of the concrete access design before any credential or configuration change (least-privilege read-only token on `gnovoab/ai-task-board` only, or classic PAT only with an ADR-0002 waiver; no broader authority, security exception, production reach or project-wide bypass, [#201](https://github.com/gnovoab/ai-task-board/issues/201#issuecomment-7887355290), [#192](https://github.com/gnovoab/ai-task-board/issues/192#issuecomment-7887355552)). **OD-14** Product QA preview-scoped independent access is planned. Framework owns environment ownership, access allocation, duration and operational management within the recommended security boundaries. No dedicated cloud provisioning, expenditure, production access or unrestricted activation is authorised; dedicated cloud Stage 2 is deferred/not authorised. **S4 controlled provider evaluation is confirmed** ([#224](https://github.com/gnovoab/ai-task-board/issues/224#issuecomment-7887354815)) after S1–S3 and evidence within existing funding/capacity/security constraints; **D2 remains a future gate**. PR #94 is the **single S1 lane** (TOOLING owns S1 implementation; FRAMEWORK coordinates S1–S4 scheduling, independent exact-head review dispatch, board traceability and owner merge gate; no duplicate S1/S3 work, [#224 coordination](https://github.com/gnovoab/ai-task-board/issues/224#issuecomment-7887365885)); it remains open, not merged.

**Limits of authorisation:** neither the plan approval nor the implementation/controlled-environment decisions authorise new expenditure, dedicated cloud provisioning, production access, unrestricted activation, residual security risk waiver, credential expansion, broader credential authority or additional push authority for restricted roles. D2 activation/acceptance remains a separate future gate. F6 acknowledgement applies to merged proposals only and creates no standing assurance exception. Merged proposal documents are documentation/proposal acceptance only; implementation proceeds only within the approved boundaries and mandatory security/independent-assurance gates. Genuinely reserved decisions remain in [Risks, unknowns and genuinely reserved owner decisions](#risks-unknowns-and-genuinely-reserved-owner-decisions) and the [Executive status](software-factory-executive-status.md#4-outstanding-owner-decisions-and-risks-priority-order).

**Deadline removed:** on 2026-12-20 the owner removed the 31 December 2026 commercial readiness deadline as a planning constraint ([#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886654951)). Deadline-driven assumptions — time-boxed A-date protection, A1 31 December / A3 date tiers and date-based selective deferral — are withdrawn. Commercial readiness remains an objective without a date and is demonstrated by evidence, not by a calendar target. **Register reconciliation:** SF-REQ-14.04 (internal commercial readiness by 31 December 2026) and SF-REQ-14.05 (early-January 2027 paid-development objective) remain preserved unchanged as historical owner records in the requirements register; neither is a current planning constraint. This PR does not change baseline requirement rows, version or status; it adds two baseline header lines; further header/status refresh (including SF-REQ-26/27 staged wording) and SF-REQ-14.04/14.05 disposition are left to a separate Product Manager register change.

| Category | Items |
| --- | --- |
| **Owner-approved on 2026-12-20** | Deadline-free strategic delivery plan; value-and-dependency sequencing; minimum usable verified factory definition and exit criteria; evidence-based commercial readiness objective; bounded commercial-readiness validation before full maturity; proposed concurrency model as initial operating approach subject to continuous evidence-based evaluation/improvement; framework responsibilities for routine coordination, resource allocation, author assignment, sequencing, operational management, implementation design, dependencies, coordination and independent verification; runtime allocation optimising delivery effectiveness without prejudging final runtime selection; Transition to Implementation; PR #102 D1 bounded S1–S3; PR #100 D1–D14; PR #101 G1–G2; PR #103 D-1–D-5; PR #105 O1–O4 (O2 narrowed); WP-06 internal synthetic non-pilot; temporary OpenCode operational-primary designation; #220 quota reserve/admission within existing funding; Stage 1 preview-scoped $0 existing protected preview; S4 controlled provider evaluation; D8/D9(a) board representation direction |
| **Not authorised** | Any new expenditure; dedicated cloud provisioning; production access; unrestricted activation; D2 activation/acceptance (future gate); residual security risk waiver; credential expansion or broader credential authority/security exception; broader credential change before independent Security approval of concrete design; additional push authority for restricted roles; board schema/field/option/view changes before pre-change snapshot/rollback/ADR-0010 implementation plan; new subscriptions/upgrades; paid fallback or automatic provider switching; new polling, telemetry or orchestration services; client/contract commitments |
| **Merged proposal documents — documentation only; decisions recorded** | Merged on `main`: [governance/visibility](software-factory-governance-visibility-proposal.md) (#100) with D1–D14 approved including deadline-free reconciliation and bounded authority changes; [communication/execution visibility](software-factory-communication-execution-visibility-proposal.md) (#101) with G1–G2 approved and D1–D14 inherited; [multi-provider execution](software-factory-multi-provider-execution-proposal.md) (#102) with D1 approved bounded S1–S3 and D2 future gate, #230 follow-ups; [experience/performance/session lifecycle](software-factory-experience-performance-session-lifecycle-proposal.md) (#103) with D-1–D-5 approved and proposed SF-REQ-28 not baseline; [permission interruptions](software-factory-permission-interruption-proposal.md) (#105) with O1–O4 approved and O2 narrowed; [cross-runtime efficiency amendment](runtime-evaluation/cross-runtime-resource-efficiency-2026-12-20.md) (#104) documentation only. F6 acknowledged for merged proposals only, no standing assurance exception; #230 SR-01–SR-08 and #227 mandatory; PR #94 single S1 lane open/not merged; D2 future gate. |

## Minimum usable verified factory and exit criteria

**Approved definition:** the minimum usable verified factory completes a usable named-role end-to-end task in a supported environment without developer workarounds or recovery/rollback where applicable.

**Exit criteria** — all must hold for the claimed scope:

- A usable **named role** completes an end-to-end task in a supported environment without developer workarounds (or with documented recovery/rollback only where applicable).
- The outcome is **independently verified by a verifier other than the implementer** on a named immutable artifact/version/SHA, environment, configuration and dataset, with timestamp, evidence labels, limitations and invalidation trigger (SF-REQ-04.02). Documentation, self-attestation, PR approval and fixtures do not qualify.
- The **minimum capability package** is evidenced in full: approved reusable controlled non-production/preview-scoped access; reproducible immutable artifact/CI plus controlled deploy/promotion/rollback and minimum observability/handover; fresh independent Product QA acceptance of minimum P1 journeys including asynchronous processing, final business state and failure recovery; fail-closed ownership/checkpoint/manual recovery/quota-exhaustion continuity and least-privilege permission hygiene validated in a bounded isolated/effective runtime; exact-head review/security/CI green with no unresolved Blocker/High and residual Mediums tracked/accepted; recorded owner risk/limitation acceptance and operating envelope/escalation boundaries.
- **Bounded manual recovery** is acceptable only if documented and not recurring owner-per-run management.
- Full #211/#228 activation, #216 final runtime selection, #102 multi-provider implementation and #101 full communication centre are **not prerequisites**.

## Value and evidence gates

| Gate | Evidence objective | Current status (2026-12-20 ~13:15 UTC) |
| --- | --- | --- |
| **G1 — usable verified foundation** | Minimum usable verified foundation and unlockers evidenced (Stage 1) | **In progress, not achieved.** Owner implementation decisions recorded; PR #94 single S1 lane open (fresh reviews dispatched); PR #98 local CI/artifact framework-root Verified only; #97 confirmed synthetic non-pilot; merged proposal docs are not G1 evidence; #211 live author assignment and #217/#219 inputs pending |
| **G2 — independent Product QA and operational acceptance** | Independent Product QA plus operational acceptance in approved controlled non-production (Stage 2) | **Not achieved. No capability is Product QA-ready today.** Stage 1 preview-scoped $0 access approved; narrow read-only credential pending independent Security approval; OD-14 Product QA preview access planned; deploy/promotion/rollback/observability substrate pending |
| **G3 — minimum commercial capability evidence** | Mandatory minimum commercial capability evidence (SF-REQ-04.10, 05.04, 07.06 and related) plus a bounded controlled synthetic owner/stakeholder commercial-readiness probe without client commitment (Stage 3) | **Not achieved.** Minimum capability evidence and bounded synthetic probe pending; no commercial-readiness claim |
| **G4 — owner commercial/launch decision** | Owner commercial/launch decision plus legal/contract/client gates, no date | **Not requested or authorised.** No client/contract commitment |

## Stages in value and dependency order

Stages are sequenced by value, evidence and dependency, not dates. Detailed concurrency safeguards are in [Concurrency, ownership and runtime model](#concurrency-ownership-and-runtime-model).

### Stage 0 — owner decisions and enabling gates

- **Plan/value gates approval and implementation authorisation:** **Done (Verified)** — owner approved the deadline-free plan and value evidence gates 2026-12-20; Transition to Implementation directive recorded 2026-12-20T12:53Z; Implementation Authorisation recorded 2026-12-20T13:06Z (PR #102 D1 bounded S1–S3, D2 future gate; PR #100 D1–D14; PR #101 G1–G2; PR #103 D-1–D-5; PR #105 O1–O4; O2 narrowed; F6 acknowledged merged proposals only; #230/#227 mandatory); controlled-environment decision recorded 2026-12-20T13:14Z; this refreshed document still requires fresh independent review and owner merge.
- **Stage 1 preview-scoped controlled non-production access:** **OD-09/OD-10 approved**: existing `task-board-web` protected preview at $0; no dedicated cloud provisioning, expenditure, production access or unrestricted activation; dedicated cloud Stage 2 deferred/not authorised. **OD-11** narrowly scoped read-only credential approved **in principle only**, pending independent Security approval of concrete access design before any credential or configuration change (least-privilege read-only token on `gnovoab/ai-task-board` only, or classic PAT only with ADR-0002 waiver; no broader authority/security exception/production reach/project-wide bypass). **OD-14** Product QA preview-scoped independent access planned. Framework owns environment ownership/access allocation/duration/operations within security boundaries.
- **Batch PR and proposal dispositions:**
  - #92 — merged 2026-12-20T12:29:25Z (`4b4710e`; head `fab26c9b`; Code/Security/Principal approvals at `989e090`; residual Mediums tracked in #227 with no accepted risk; #227 conditions mandatory, no waiver).
  - #96 — open draft; refresh/merge of these management views (this PR); fresh independent review required; owner merge.
  - #100 — merged proposal document (`2350315`, 2026-12-20T12:48:46Z, head `fb3acc0`); documentation/proposal acceptance only; D1–D14 approved including deadline-free reconciliation and bounded authority changes.
  - #101 — merged proposal document (`7218171`, 2026-12-20T12:50:30Z, head `b85b6ad`); documentation/proposal acceptance only; G1–G2 approved and D1–D14 inherited.
  - #102 D1/D2 — merged proposal document (`20299101`); **D1 approved bounded S1–S3** within existing funding/security; **D2 activation/acceptance future gate, not approved**; #230 follow-ups and SR-01–SR-08 conditions mandatory, no waiver.
  - #103 — merged proposal document (`9f1ceb3`, 2026-12-20T12:46:31Z, head `34ffa2f`); documentation/proposal acceptance only; D-1–D-5 approved; proposed SF-REQ-28 not baseline.
  - #105 — merged proposal document (`5e86d95`, 2026-12-20T12:44:28Z, head `efbf225`); documentation/proposal acceptance only; O1–O4 approved; O2 narrowed to routine authorised PR communication and existing author-role feature-branch operations under appropriate controls, no additional push authority for restricted roles.
  - #94 — single S1 lane (TOOLING owns S1 implementation; FRAMEWORK coordinates S1–S4 scheduling, independent exact-head review dispatch, board traceability and owner merge gate; no duplicate S1/S3 work); open non-draft, not merged; head `470d6292` (`470d629278dc27f6b51dbcf8d916ddf7d72757c5`), mergeable/CLEAN, lint/secrets green, fresh exact-head Code/Security/Principal reviews dispatched, no approvals recorded yet; D1 approved bounded S1–S3; D2 future gate; no activation/credential/funding/security-control change.
  - #97 — WP-06 confirmed internal synthetic, non-pilot work; no digest-bound pre-development agreement required for synthetic scope; no real-client commitment; open draft head `6be58c4b`.
  - #95/#98/#99 — open drafts pending owner ready/merge; #91/#93 open.
  - #228 D-1–D-5 and #229 O1–O4 approved implementation within approved boundaries; no activation or expenditure.
  - #216 — Claude activation/credential/L1–L3/L4 gates remain unchanged, `.claude/activation` coordinator=disabled; temporary OpenCode operational-primary designation does not determine final runtime selection.
  - #211 live author assignment — PRs #83/#84/#86/#87 are open with no live author.
  - #220 — quota reserve/admission approved within existing funding; numeric thresholds deferred until capacity baseline; no new spend/upgrade.
  - D8/D9(a) — board representation direction approved; no board schema/field/option/view changes applied until pre-change snapshot/rollback and ADR-0010 implementation plan are presented.
- **Effective-runtime probe and product-repo CI scope:** define and record the bounded effective-runtime probe scope and the product-repository CI scope; keep framework-root local CI/artifact verification distinct from commercial deployment evidence. S4 controlled provider evaluation is confirmed after S1–S3 and evidence; D2 remains future gate.
- **SF-REQ-14.04 reconciliation:** historical 31 December target preserved in the register; disposition pending a separate Product Manager register change.

### Stage 1 — minimum usable verified foundation and unlockers

Flows below proceed in parallel subject to the ownership and concurrency safeguards; they are not a serial sequence.

**Flow B — verifiability**

- #98 local CI/artifact controls: framework-root **Verified only**, not SF-REQ-05.04/07.06 commercial evidence.
- #217 Product QA assets, journeys, criteria, verification levels, synthetic fixtures and outcome assertions.
- #219 local rollback, operability, SLI/SLO and runbook drafts.
- EV/behavioural scenarios and effective-runtime probe harness.
- #97 synthetic dry run and owner decision packet (confirmed internal synthetic non-pilot; no digest-bound pre-development agreement required; no real-client commitment).
- Refreshed #96 minimal management visibility and SF-REQ-21.01 decision records.

**Flow A — reliability and autonomy spine**

- Assign #211 live author.
- #83 → #84 → #86 contracts and evidence.
- C0 → R2 → R1a → R1b → R3/R5 through independent review.
- Implementation within approved boundaries: D1–D14 (#100 governance/visibility), D-1–D-5 (#103 experience/performance/session lifecycle), O1–O4 (#105 permission interruptions; O2 narrowed); bounded #229 least-privilege permission slice and #103/#228 implementation follow approved boundaries and security gates.
- F6 acknowledgement applies to merged proposals only; no standing assurance exception; #230/#227 conditions mandatory.

**Flow C — capacity and runtime**

- #216 independent Claude lane within gates; Claude activation/credential/L1–L3/L4 gates unchanged; `.claude/activation` coordinator=disabled; OpenCode operational-primary designation is temporary.
- #102 D1 bounded S1–S3 approved (PR #94 single S1 lane; S2/S3 follow without duplicate work); S4 controlled provider evaluation confirmed after S1–S3 and evidence; D2 future gate.
- #220 reserve/admission approved within existing funding (numeric thresholds deferred until capacity baseline).
- Milestone snapshots only.

### Stage 2 — first usable independently verified increments and G2 substrate

- Stage 1 preview-scoped controlled non-production access approved at $0 using the existing protected preview; OD-14 Product QA preview-scoped access planned; OD-11 narrow read-only credential pending independent Security approval of concrete design; dedicated cloud Stage 2 deferred/not authorised.
- Deploy/promotion/rollback and minimum observability substrate.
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
- DG/OV S2–S10, COM/EXE and ESL/PERM implementation within approved boundaries and future gates.
- Advanced observability, JVM, remote UAT, backup and external assurance.
- D2 activation/acceptance and any dedicated cloud provisioning remain separate future owner gates.

## Concurrency, ownership and runtime model

**Review lanes:** default one active review lane; maximum two concurrent independent read-only review lanes (one unlock-critical and one side lane) only under all safeguards: no unlock-critical work waits; quota/reserve headroom verified; disjoint changed paths; no hot-file or unmerged-predecessor overlap; dedicated non-double-booked reviewer; staged exact-SHA evidence; one reviewer per PR/session; re-reviews count; author head frozen; isolated checkouts; merges and rebases serialized; side lane suspended on any constraint.

**Author and remediation lanes:** maximum two active shared-repository author streams plus the independent Claude lane. One author/remediation lane per hot-file set: plan/baseline/human README single writer; Claude scripts/settings governed as one lane (PR #92 merged; PR #94 is the single S1 lane under TOOLING implementation, FRAMEWORK coordinates scheduling/review/merge gate; #102 S1–S3 approved without duplicate S1/S3 work); #83 → #84 → #86 sequence; docs/metrics treated as shared hot files.

**Product QA lane:** separate controlled-non-production lane, not serialized behind code review; Stage 1 preview-scoped $0 access uses existing protected preview; OD-14 preview access planned.

**Gate preservation:** no gate weakening; no delegated merge approval for open PRs; #215 bounded pilot only; owner retains merge, release, risk-acceptance and activation authority; #230 SR-01–SR-08 and #227 conditions mandatory with no waiver.

**Runtime allocation:** OpenCode's operational-primary designation is temporary and does not determine final SF-REQ-11.09 selection (owner-reserved pending comparable evidence). Claude remains an independent competing runtime subject to gates and `.claude/activation` coordinator=disabled; Claude activation/credential/L1–L3/L4 gates unchanged. Shared OpenCode Go and Claude Go evaluation allowance is one non-additive pool; #220 reserve/admission approved within existing funding (numeric thresholds deferred until capacity baseline) and reserve headroom is kept for assurance, rollback and continuity. OpenRouter free is bounded to Level 0/fixture use only. No new spend, upgrade, paid fallback, automatic provider switch, polling or telemetry; milestone snapshots only. There is no capacity baseline and remaining allowances are **Unavailable**.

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

**As of 2026-12-20 ~13:15 UTC.**

**Merged on `main` (Verified):**

- PR #82 (Claude adapter restricted integration, merge `e07d70c`), PR #85 (sanitised Claude lifecycle evidence and capacity ledger, merge `529ab76`), PR #88 (Platform Operator role, merge `c35770f`), PR #89 (operator launcher/profiles/autonomy record, merge `ee08094`) — all owner-merged.
- PR #90 requirements baseline (merge `276582ffae19e24108326af4035f555c32450ffc`, 2026-12-20T00:49:06Z): 24 parent categories, 119 child requirements, 143 entries; owner accepted the preservation milestone.
- PR #92 fail-closed Bash guard (merge `4b4710eff6f4af845eadc35de296725fc06fb8b6`, 2026-12-20T12:29:25Z; head `fab26c9b`; Code/Security/Principal approvals at `989e090`; residual Mediums tracked in #227 with no accepted risk; #227 conditions mandatory, no waiver).
- PR #102 sustainable multi-provider execution/capacity continuity/incident recovery proposal (merge `20299101a3db00e99bba2836ecb674d5fc1e83e9`, 2026-12-20T11:40:21Z); PR #104 cross-runtime efficiency investigation and permission-interruption defect D-01 amendment (merge `34dfb112e03e55691adbe6e857e4363ef0303012`, 2026-12-20T11:41:26Z).
- PR #100 delivery governance/operational visibility proposal (merge `2350315e52435dabde5cc69344867aa8ea59dc52`, 2026-12-20T12:48:46Z; head `fb3acc0`); PR #101 communication/execution visibility proposal (merge `7218171744993fe64888f8e83112f5b629b8b560`, 2026-12-20T12:50:30Z; head `b85b6ad`); PR #103 experience/performance/session lifecycle proposal (merge `9f1ceb3a955737e005d6d447c8d8cbfadcfb8989`, 2026-12-20T12:46:31Z; head `34ffa2f`); PR #105 permission-interruption proposal (merge `5e86d95a0b938a41eb94e8704978a2a2cba1982b`, 2026-12-20T12:44:28Z; head `efbf225`) — all merged as proposal documents only; owner implementation decisions recorded separately 2026-12-20 (D1 bounded S1–S3; D2 future gate; D1–D14; G1–G2; D-1–D-5; O1–O4 with O2 narrowed; F6 acknowledged merged proposals only; #230/#227 mandatory).
- Baseline SF-REQ-26/27 present on `main` after merged PR #102/#104: approval is for registration, analysis and proposal only; baseline content as of ~10:00 UTC (view checked ~13:15 UTC); no requirement rows, version or status changed by PR #96 (two header lines added); further header/status refresh and SF-REQ-14.04/14.05 disposition remain a separate PM register change; #230 follow-ups remain open.
- `.claude/activation` remains `coordinator=disabled`; Claude activation/credential/L1–L3/L4 gates unchanged; no live #211 or #216 activation; no valid #215 delegated merge approval for open PRs.

**Open or draft PR state:**

| PR | Subject | State at snapshot (sources: PR comments/status, ~13:15 UTC) |
| --- | --- | --- |
| #96 | Management views (this PR) | Open draft; refresh in progress; fresh independent review required (prior approval at `69b03335` voided); owner merge |
| #97 | WP-06 synthetic first-engagement dry run and owner decision packet | Open draft head `6be58c4b`; Code Reviewer APPROVED @ `6be58c4b`; WP-06 confirmed internal synthetic non-pilot work (no digest-bound pre-development agreement required for synthetic scope; no real-client commitment) |
| #98 | WP-07 deterministic local CI and artifact manifest controls | Open draft head `eab2f0e0`; Code Reviewer APPROVED @ `eab2f0e0`; framework-root Verified only, not SF-REQ-05.04/07.06 commercial evidence |
| #99 | Claude coordinator activation readiness evidence (#216) | Open draft head `7b7f0342`; Code Reviewer and Security Reviewer approved; activation gates remain |
| #95 | Daily Software Factory scorecard | Open draft head `cf0e2a30`; Code Reviewer APPROVED @ `cf0e2a30` |
| #91 / #93 | Shell-containment/preview-access/credential-isolation requirements; Claude Code on OpenCode Go proposal | Open requirements/proposal PRs; not decisions or implementation |
| #94 | Single S1 lane — successor provider launcher and permission resolution (S1, #224/#229) | Open non-draft, not merged; head `470d6292` (`470d629278dc27f6b51dbcf8d916ddf7d72757c5`), mergeable/CLEAN, lint/secrets green; fresh exact-head Code/Security/Principal reviews dispatched, no approvals recorded yet; TOOLING owns S1 implementation; FRAMEWORK coordinates S1–S4 scheduling, exact-head review, board traceability and owner merge gate; D1 approved bounded S1–S3; D2 future gate |
| #83 / #84 / #86 / #87 | #211 context-lifecycle work | Open with no live author; #83 → #84 → #86 contract/evidence sequence and C0 → R2 → R1a → R1b → R3/R5 reviews pending |

**Board and ownership state:** board #4 has 70 items (Done 41, In Progress 14, Blocked 2, Todo 13); #229 In Progress (owner architect); #228 In Progress; #211 live author assignment pending; #216 gates/activation disabled. D8 Owner-option correction and D9(a) ADR-0010 minimal fields approved; no board schema/field/option/view changes applied until a pre-change snapshot/rollback plan and ADR-0010 implementation plan are presented. OpenCode operational-primary designation is temporary and does not determine final SF-REQ-11.09 selection; Claude is an independent competing runtime subject to gates. TOOLING/GO-SETUP activities are reconciled to prevent duplicate execution.

**Capacity evidence:** PR #85 merged provider-reported Claude snapshots (2026-12-19 23:14/23:42/23:55; monthly and API-equivalent `Unavailable`; billing private); PR #86 open ledger reconciliation (plan prices held privately; meter readings not billing proof); #220 quota reserve/admission approved within existing funding, numeric thresholds deferred until capacity baseline; no capacity baseline; remaining allowances `Unavailable`. No polling, upgrade, additional expenditure, paid fallback or automatic switching.

**Owner direction record:** plan approval, priority alignment, deadline removal, Transition to Implementation, Implementation Authorisation and Controlled Environment/Provider Evaluation are recorded on #179 ([deadline removal](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886654951), [plan approval](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7886804573), [Transition to Implementation](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887043609), [Implementation Authorisation](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887232893), [Controlled Environment](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887354534)) and companion records #216/#220/#221/#224/#201/#192 via Task Coordinator; no board field change.

## Risks, unknowns and genuinely reserved owner decisions

Priority order with recommendation, consequence and evidence links; the [Executive status](software-factory-executive-status.md#4-outstanding-owner-decisions-and-risks-priority-order) carries the same decision list for owner reporting.

| Priority | Reserved decision or risk | Recommendation | Consequence if undecided | Evidence / affected work |
| --- | --- | --- | --- | --- |
| 1 | Independent Security approval of concrete Stage 1 read-only credential/access design (OD-11) | Approve only the concrete narrowly scoped read-only design (read-only token on `gnovoab/ai-task-board` only, or classic PAT only with ADR-0002 waiver) under #230 SR-01–SR-08 and #227 conditions; no broader authority/security exception/production reach/project-wide bypass | Credential-dependent preview/OD-14 Product QA access remains blocked; no credential change; Stage 2 G2 evidence delayed | [#221](https://github.com/gnovoab/ai-task-board/issues/221#issuecomment-7887355042); [#201](https://github.com/gnovoab/ai-task-board/issues/201#issuecomment-7887355290); [#192](https://github.com/gnovoab/ai-task-board/issues/192#issuecomment-7887355552); [#230/#227]; #217/#219 |
| 2 | D2 activation/acceptance and dedicated cloud Stage 2 (future gates) | Decide D2 only after S1–S3, S4 evidence and independent assurance; keep `.claude/activation` coordinator=disabled and no cloud provisioning/expenditure/production access until then | No provider/runtime activation or acceptance; dedicated cloud Stage 2 remains deferred; Stage 1 preview-scoped $0 work proceeds independently | [#224](https://github.com/gnovoab/ai-task-board/issues/224#issuecomment-7887354815); [#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887354534); #102/#216 |
| 3 | Open PR dispositions, independent reviews and merge gates | Merge #96 after fresh review; complete #94 fresh exact-head Code/Security/Principal reviews and owner merge; #95/#97/#98/#99 open drafts; #91/#93 open; #230/#227 mandatory with no waiver; F6 acknowledged merged proposals only, no standing exception | Implementation outcomes cannot land; no gate weakening; owner retains merge authority | PR #96/#97/#98/#99/#95/#94/#91/#93; #230/#227; [PR review loop](../workflows/pr-review-loop.md) |
| 4 | #211 live author assignment and activation | Assign a live author to #83/#84/#86/#87 within approved framework responsibilities; complete reviews/evidence; activation remains a separate owner decision when prerequisites are evidenced | Autonomy/lifecycle spine and Stage 1 Flow A remain stalled; no live activation | PR #83/#84/#86/#87; #211 R1–R6 |
| 5 | Transition to Implementation operational follow-through | Deliver working capabilities within approved boundaries prioritising permission resolution, autonomous delivery management, session lifecycle, sustainable provider availability and stakeholder visibility; consolidate remaining genuinely reserved decisions; no further strategic replanning or repeated investigations | Value unlockers and implementation progress slow; existing authorised delivery continues | [#179 Implementation Authorisation](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887232893); [#179 Transition](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887043609); merged proposal docs |
| 6 | Runtime final selection and allocation | Keep temporary OpenCode operational-primary designation for authorised delivery; defer final SF-REQ-11.09 selection to a bounded window with comparable evidence; maintain Claude independent lane subject to unchanged gates | No premature runtime selection; no permanent dual-runtime objective | #216; #102/#104; WP-10 |
| 7 | Quota reserve thresholds and board representation changes | Apply approved #220 reserve/admission policy within existing funding; establish capacity baseline before numeric thresholds; present pre-change snapshot/rollback and ADR-0010 implementation plan before applying D8/D9(a) board changes | Reserve thresholds remain deferred; board Owner options/fields unchanged and incomplete until plan/snapshot approved | [#220](https://github.com/gnovoab/ai-task-board/issues/220#issuecomment-7887234761); [#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7887232893); board #4 |
| 8 | Remote UAT, external assurance and any future provisioning/expenditure | Defer unless contract/owner requires; any dedicated cloud/provisioning/expenditure/external assurance is a separate explicit owner decision | No provisioned remote UAT/deployed external assurance evidence; not required for minimum factory unless contract requires | #179; #224; SF-REQ-06/15; Stage 4 |

**Other risks and unknowns:**

- No capability is Product QA-ready today; G1, G2, G3 and G4 are all not achieved. No accepted outcome evidence exists yet.
- Owner implementation decisions are recorded for bounded scopes; D2 activation/acceptance is not approved; independent Security approval of the concrete credential design is pending; #230 SR-01–SR-08 and #227 conditions are mandatory with no residual risk waiver.
- F6 same-family limitation is acknowledged for merged proposals only; no standing assurance exception exists.
- PR #94 is open, not merged; fresh exact-head Code/Security/Principal reviews are dispatched and no approvals are recorded yet.
- No capacity baseline and remaining allowances are Unavailable; shared Go/Claude Go allowance is non-additive; reserve headroom must be preserved; numeric reserve thresholds deferred.
- Concurrency/hot-file/review rework risk is mitigated by the concurrency model and one-writer hot-file rule; review capacity is the main throughput constraint.
- Sandbox/environment limits and independent Security approval gates constrain controlled evidence; local/eligible work continues without claiming unavailable evidence.
- Stage 4 maturity capabilities are not promised or dated; no arbitrary completion percentages are used.

## Change control and traceability

- **Versioning:** this plan is maintained by the Delivery Manager; the roadmap and requirements are maintained by the Product Manager; Task Coordinator maintains board traceability. Changes go through normal docs PR/review and owner approval for plan/gate changes.
- **Two-way traceability:** work items map to SF-REQ IDs, stages and gates; gaps and unavailable evidence are explicit. Approved plan content is separated from merged proposal documents and genuinely reserved decisions.
- **Update triggers:** accepted outcomes, PR dispositions/reviews, implementation outcomes within approved boundaries, independent Security approval of concrete credential design, D2 future gate, owner decisions, gate status changes, ownership changes, environment/access decisions, D8/D9(a) pre-change plan, material capacity/reserve changes or board/tracking state changes. Historical records are preserved; no silent deferral of approved requirements; no background polling or duplicate assessment cycle.
