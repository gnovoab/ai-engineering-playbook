# Software Factory Product Requirements Register and Backlog

**Status:** Draft — preservation baseline; owner approval pending; completeness not yet independently validated  
**Owner:** Product Manager  
**Version / date:** 0.1 — 2026-12-20 (authoritative-state refresh after owner PR #82/#85 merges)  
**Canonical register:** this file is the single durable Product Requirements Register and Product Requirements Backlog.  
**As of / last verified:** 2026-12-20 ~10:00 UTC; register content as merged via PR #90 (`276582ffae19e24108326af4035f555c32450ffc`); item statuses not re-verified in this refresh  
**Status updates:** per-item statuses in this register update on merge of the PR that delivers them; open or draft PRs are not reported here as delivered. See [Permanent management views](software-factory-capability-roadmap.md#permanent-management-views).  
**Live execution authority:** GitHub Projects #3 and #4 remain authoritative for execution; Task Coordinator is sole board mutation authority.

## Purpose, governance and preservation rules

- This register preserves every discovered Software Factory requirement, idea, improvement, feedback item, outstanding commitment and historical decision, including approved, draft, implemented, partially implemented, blocked, deferred, rejected and superseded items. Capturing a requirement does not authorise implementation or dispatch.
- Permanent roles: Product Manager owns requirements completeness, refinement, value and acceptance criteria; Delivery Manager owns delivery planning, prioritisation, dependencies, estimates and forecasts; Process Analyst verifies historical requirements and decisions; Architect verifies technical completeness and architectural constraints; Product QA verifies acceptance coverage; Task Coordinator maintains authoritative execution-board traceability; Project Coordinator coordinates execution.
- Approval status is kept separate from execution/delivery status. Board `Todo` or `In Progress` never implies requirement approval. Historical explicit approvals are preserved and are not reset to Draft.
- Source references, original intent and historical approval states are retained so an independent reviewer can reconstruct and compare requirements. No requirement may exist exclusively in conversation history, coordinator memory or specialist reports.
- The owner intends to commission an independent Claude requirements audit after Claude achieves operational readiness. No direct communication or cross-runtime dependency is established; preservation and authorised delivery do not wait for that audit. The owner resolves material discrepancies before final baseline approval.
- Read-only Product Requirements Backlog visibility is captured for a subsequent Control Centre slice under existing planning without expanding active M1-A scope or creating another application, database, tracker or GitHub Project.

## State model and legends

- **Approval status:** `Approved` (historical owner/decision approval preserved; source cited), `Draft` (captured and awaiting owner/baseline approval), `Rejected`, `Superseded`.
- **Delivery state:** `Planned`, `Implemented`, `Partially implemented`, `Integrated`, `Validated`, `Activated`, `Accepted`, `Blocked`, `Deferred`; evidence label `Verified` / `Proxy` / `Unavailable`.
- **Commercial classification:** `A` minimum commercial readiness; `B` broader approved Software Factory evolution; `A+B`; `Conditional`; `Reference` (CASINO professional reference product, noncommercial simulated money).
- **Historical-source coverage status:** `Captured` (requirement preserved in this register), `Partial` (source referenced and key items captured; item-level reconciliation pending), `Pending verification` (explicit gap tracked in the reconciliation register or gap list).

## Historical source reconciliation register

| Historical source | Source reference | Coverage status | Preservation notes and gaps |
| --- | --- | --- | --- |
| Original #179 assessment and W0–W10 roadmap | `#179` | Partial / Pending item-level extraction | Source reference retained; W0–W10 item-by-item decomposition and cross-links to child requirements must be reconciled by Process Analyst. No requirement is discarded. |
| AI Engineering Platform Evolution | `#133`, `#141`, ADR-0005 | Partial | G1–G6 approved governance outcomes captured; broader Phase 1/2 V3.1 items preserved by source reference and require item-level reconciliation. |
| Task Management Evolution | ADR-0001, D1–D13 and Appendix A (owner approval 2026-12-17), ADR-0002/0003/0004/0009 | Partial | Approved baseline preserved; Stage 1A 111-operation manifest retired; Stage 1B suspended; ADR-0009 narrowly reconciles R0/M1; detailed D1–D13 child mapping pending. |
| Canonical documentation, ADRs, workflows, agents and skills | `docs/decisions/0001–0009`, `workflows/`, `agents/`, `skills/`, `docs/human/README.md`, `docs/metrics.md`, `docs/behavioural-evaluation.md`, `docs/engagement-playbook.md`, `docs/context-lifecycle/`, `docs/declarative/`, `docs/project-registry.md` | Partial | Requirements captured from these sources are itemised below; exhaustive document-to-child mapping remains pending verification. |
| Human operating handbook | `docs/human/README.md`, `#208` | Partial | Target-versus-current distinctions and governance rules preserved; handbook freshness requirement captured in SF-REQ-24; detailed content reconciliation pending. |
| Existing issues, PRs, owner decisions and specialist findings | `#179`, `#183–#223`, `#70–#87`, `#133`, `#141`, `#146`, `#149`, `#173`, `#184`, `#186`, `#188`, `#189`, `#192`, `#196`, `#201`, `#206–#220`, CASINO/board #3 reference records | Partial | Execution traceability remains via GitHub Projects #3/#4 and Task Coordinator; issue/PR mapping is partial and not duplicated here. |
| Subsequent lifecycle, portability, commercial and management requirements | Owner decisions and instructions 2026-12-19 and 2026-12-20; `#179`, `#192`, `#211`, `#215`, `#216`, `#220`, `#221` | Captured | Preserved as child requirements under SF-REQ-09, SF-REQ-10/11/22, SF-REQ-13/23, SF-REQ-14 and SF-REQ-01/02/08/21. |

## Requirements by parent category

Each parent retains the original SF-REQ identifier. Child IDs are stable `SF-REQ-XX.YY` identifiers. Shared parent metadata applies to every child unless a row states otherwise. All history and source references are retained; no prior approval is reset.

### SF-REQ-01 — Product Management

**Parent capability:** Product management; planning and requirements ownership. **Accountable:** Product Manager. **Commercial:** A+B. **Historical approval:** role/ownership approved by owner 2026-12-19; baseline content Draft.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-01.01 | Permanent Product Manager ownership of strategy, requirements completeness, refinement, value and acceptance criteria | Owner permanent ownership instruction 2026-12-19; `#179` | Approved (owner) | Canonical role definitions | Permanent role active; outputs preserved in authoritative records; no board writes or dispatch authority | `#179`; `#183`; role records | Implemented; continuous operation |
| SF-REQ-01.02 | Requirements intake, refinement, approval and change management, including draft capture before refinement and no requirement in conversation only | Owner 2026-12-20; `#179` | Draft | SF-REQ-01.03; SF-REQ-20 | Every requirement has durable ID, source, status and owner; changes recorded; no duplicate tasks | `#179` | Partially implemented; register v0.1 created; full reconciliation pending |
| SF-REQ-01.03 | Durable Product Requirements Backlog and canonical requirements register preserving all states, sources and historical decisions | Owner 2026-12-20; `#179` | Draft | Git docs governance; Task Coordinator traceability | File exists in version control; every item has stable ID and required fields; preserved independently of conversation; historical approvals retained | `#179`; this file | Implemented for v0.1 preservation baseline; item-level source reconciliation and owner approval pending |
| SF-REQ-01.04 | Approved requirements baseline and complete capability roadmap linked to the backlog | Owner 2026-12-20; prior baseline drafts | Draft | SF-REQ-01.03; SF-REQ-19 | Owner approves baseline and roadmap; every requirement maps to capability and gap; docs published | `#179`; `docs/software-factory-requirements-baseline.md` planned; roadmap draft | Draft; not yet committed as final baseline |
| SF-REQ-01.05 | Approval status separated from execution status and delivery evidence | Owner correction 2026-12-19; `#179` | Approved (owner correction) | Register state model | `approval_status` never inferred from board status, CI or merge; evidence labels recorded | `#179`; this register | Implemented in register; enforcement across artifacts pending |
| SF-REQ-01.06 | Forecast policy uses available evidence, ranges, assumptions and uncertainty; no arbitrary minimum completed-task threshold | Owner correction 2026-12-19; AT-08 | Approved (owner correction) | Delivery Manager plan; Process Analyst method | Forecasts show range/assumptions/labels and later actual comparison; no unsupported single-point dates | `#179`; AT-08 | Implemented in governance drafts; actual forecast records pending |
| SF-REQ-01.07 | Independent requirements preservation and audit preparation; preserve sources and inventory for independent reviewer; no cross-runtime communication dependency | Owner 2026-12-20; AT-01–AT-22 | Draft | SF-REQ-01.03; security/activation boundaries | Source register reconstructable; independent audit can compare inventory; no direct runtime dependency | `#179`; this register | Preservation baseline started; independent audit not commissioned; no claim of complete coverage |
| SF-REQ-01.08 | Do not reset previous explicit approvals to Draft; preserve historical disposition and superseded/rejected items | Owner 2026-12-20 | Approved (owner directive) | SF-REQ-01.03 | Historical approval values traceable to source decisions; disposition register retained | `#179`; this register | Implemented in register structure |

### SF-REQ-02 — Delivery Management

**Parent capability:** Integrated delivery management and planning; planning and prioritisation. **Accountable:** Delivery Manager. **Commercial:** A+B. **Historical approval:** role/ownership approved by owner 2026-12-19; baseline content Draft.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-02.01 | Permanent Delivery Manager ownership of integrated delivery planning, prioritisation, dependencies, resources, forecasts and outcome verification | Owner permanent ownership 2026-12-19; `#179` | Approved (owner) | Canonical role definitions | Role active; plan and forecasts maintained in existing records; no dispatch/board authority | `#179`; `#183` | Implemented role; integrated plan draft pending publication |
| SF-REQ-02.02 | Prioritised delivery backlog and executable work packages with ownership, blockers, effort, acceptance, parallel eligibility and forecasts | Owner 2026-12-20 | Draft | SF-REQ-01.03; existing task owners | Prioritised packages include all required fields and do not reassign active owners without owner authority | `#179`; existing #217–#223/#211/#216/#192 | Draft prepared; no new implementation assignments made |
| SF-REQ-02.03 | Integrated delivery planning, estimation, dependency analysis and forecasts | Owner management priorities 2026-12-19/20 | Draft | SF-REQ-19; DM role | Plan maps requirements to capabilities, gates, critical path, forecasts and owner decisions; docs published | `#179`; planned delivery-plan doc | Draft; durable docs PR pending |
| SF-REQ-02.04 | Dependency-aware parallel execution and measured delivery improvement | Owner 2026-12-19; AT-06/07/09 | Draft | SF-REQ-12; capacity ledger | Parallel lanes have explicit dependencies, isolation and measured outcomes; no duplicate assignments | `#179`; `#215`; `#179` pilot evidence | Partially implemented (pilot evidence Proxy); execution evidence pending |
| SF-REQ-02.05 | Critical-path delivery planning, recovery options, handover and outcome verification | Owner 2026-12-20; `#179` | Draft | SF-REQ-02.03 | Critical path and blockers named; recovery options tracked; handover/outcome evidence recorded | `#179`; `#221`; management package | Draft; 31 Dec recovery plan recorded in management package |
| SF-REQ-02.06 | Reconcile acceptance dependencies AT-01–AT-22 in the existing delivery plan; no duplicate assessment cycle | Owner 2026-12-19/20 | Approved (owner correction) | Product QA matrix; PM requirements | Plan reflects all acceptance dependencies and unavailable evidence honestly | `#179`; AT matrix | Draft integrated plan exists; durable publication pending |

### SF-REQ-03 — Engineering Governance and Independent Assurance

**Parent capability:** Engineering quality, security and independent assurance; governance. **Accountable:** Project Coordinator, reviewers, QA Engineer, Security Reviewer, Human Assurance Reviewer. **Commercial:** A+B. **Historical approval:** quality/review gates, G1–G6 and role decisions approved historically; broader governance work Draft.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-03.01 | Independent SHA-bound engineering and security assurance preserving mandatory review, checks and security gates | ADR-0005/0007/0008; owner 2026-12-20 | Approved (historical) | Applicable review roles; exact head checks | Required reviews/checks bound to exact SHA; findings tracked; no gate weakening | `#70–#76`, `#82`, `#192`, `#215`, `#214` | Implemented; ongoing; PR #3 findings tracked; PR #82 restricted integration owner-merged 2026-12-20 |
| SF-REQ-03.02 | Human Assurance independent reviewer capability | `#214`; Human Assurance role; prior owner decisions | Approved (historical) | Canonical role roster; reviewer independence | Role available; independent assurance findings recorded; no duplicate authority | `#214`; canonical roster | Implemented/merged previously; no live expansion claimed |
| SF-REQ-03.03 | Bounded delegated merge execution and credential lifecycle; exact-head, owner-authorised, unexpired pilot only | `#215` pilot; owner acceptance 2026-12-19 | Approved (bounded pilot) | SF-REQ-17; security gates; expiry | Merge record matches authorised head/scope; no bypass; credential lifecycle retained/expired as recorded | `#215`; Batch 2 merges | Verified for bounded pilot; no general delegation; repeated uncoordinated sync deviation recorded |
| SF-REQ-03.04 | Human decision authority without mandatory manual PR code review is compatible with mandatory independent engineering/security assurance and bounded delegated merge execution; human merge/release/risk authority retained | Owner 2026-12-20 clarification | Approved (owner clarification; not a conflict) | Mandatory assurance gates; merge authority; SF-REQ-17 | Human decisions remain authoritative; mandatory SHA-bound assurance and bounded delegated merge execution preserved; no manual code review mandated as default | Owner 2026-12-20; existing review policy | Policy clarified; existing assurance and bounded merge gates remain mandatory |
| SF-REQ-03.05 | Independent assurance and applicable bounded delivery authority as P0 operational foundation | Owner priority correction 2026-12-20 | Approved (owner directive) | SF-REQ-03.01/03.03; human authority | Assurance gates operational and bounded delivery authority scoped/recorded | `#215`; `#179`; `#192` | Partial; bounded pilot exists; no general authority |
| SF-REQ-03.06 | Sole Task Coordinator board mutation authority and ownership/concurrency controls regardless of runtime | Owner runtime correction 2026-12-19; ADR-0003 Option D | Approved (owner directive) | Board #3/#4; claim protocol | Only Task Coordinator mutates board; ownership/claims verified; conflicts escalate; no direct coordinator board mutation | `#179`; `#192`; board #3/#4 | Implemented procedure; ongoing |

### SF-REQ-04 — Product QA and Acceptance

**Parent capability:** Independent Product QA and product delivery validation; validation. **Accountable:** Product QA (with QA Engineer for technical regression and Product Manager for acceptance criteria). **Commercial:** A+B (minimum commercial capability mandatory).

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-04.01 | Independent Product QA and complete customer journeys | Owner 2026-12-19/20; Product QA role; `#217` | Draft (capability required; role existing) | Approved environment/access; journey catalogue | `Product QA: ACCEPTED @ <artifact/env/time>` only after exercising complete journeys in controlled non-production; independent of implementation | `#217`; AT-01–AT-22; `#209` reference | Role/criteria exist; runtime acceptance Unavailable; no approved environment/preview access |
| SF-REQ-04.02 | Artefact-bound and environment-bound acceptance; unrelated commits do not auto-invalidate | Owner correction 2026-12-19; AT-12 | Approved (owner correction) | Evidence binding rules | Acceptance names immutable artefact/version/SHA/digest, environment/config/dataset, timestamp, verifier, limitations and invalidation trigger; material changes require explicit revalidation | `#179`; AT-12 | Policy recorded; execution evidence pending |
| SF-REQ-04.03 | Three parallel approved delivery verticals: Build, Validate and Run | Owner 2026-12-20 clarification | Approved (owner clarification) | Roles/owners; evidence | Each approved vertical has active ownership and concurrent evidence; failed acceptance blocks only affected scope; operations participates pre-deploy | `#179`; `#217`; `#219` | Vertical labels approved; execution evidence pending |
| SF-REQ-04.04 | Deterministic local integrated environments | Owner 2026-12-20 completeness target | Draft | Environment/tooling; security gates | One-command deterministic local launch/stop/recovery for integrated product | `#179`; local preview work | Partially explored; generic Software Factory capability not yet verified |
| SF-REQ-04.05 | Stable versioned product previews | Owner 2026-12-20 completeness target | Draft | Immutable artefacts; environment; ADR-0009/security gates | Stable versioned preview independent of engineering branches; bound artefact metadata; rollback/reset | `#192`; task-board-web protected preview exists for R0/M1 context | Partial reference evidence; Product QA preview validation blocked by access; not generic capability accepted |
| SF-REQ-04.06 | Continuous owner feedback without blocking engineering | Owner 2026-12-20 completeness target; CASINO `#210` reference | Draft | Stable preview; feedback capture; Task Coordinator | Owner feedback captured with severity/expected/actual; triaged to existing board without blocking engineering delivery | `#210` reference; `#179` | Partial reference only; no continuous loop verified |
| SF-REQ-04.07 | Asynchronous processing and business-outcome validation | Owner 2026-12-20 completeness target | Draft | Product QA journeys; operations metrics | Async/scheduled work and final business state independently validated; not only synchronous UI checks | `#217`; Product QA skill | Draft; validation evidence pending |
| SF-REQ-04.08 | Continuous deterministic P1 journey monitoring | Owner 2026-12-20 completeness target | Draft | Observability; Product QA/operations | Recurring deterministic P1 journey checks with alert/history/evidence and no false reliance on one-shot smoke | `#217`; `#219`; `#35`/`#146` reference | Draft; not implemented; no new telemetry/poller authorised |
| SF-REQ-04.09 | UX and product experience distinct from functional QA | Owner 2026-12-20 completeness target; design skills | Draft | Product Designer/acceptance criteria | UX/accessibility/product experience criteria verified separately from functional QA evidence | design/UX skills; `#217` | Guidance exists partially; acceptance coverage pending |
| SF-REQ-04.10 | Minimum professional Product QA is a mandatory commercial capability, distinct from advanced maturity | Owner priority correction 2026-12-20 | Approved (owner directive) | Controlled environment/access; journey evidence | Minimum QA capability demonstrated for commercial readiness; advanced automation tracked separately | `#217`; `#221` | Outstanding; environment/access owner gate |
| SF-REQ-04.11 | CASINO remains a noncommercial simulated-money professional reference product, not a commercial gambling business | Owner 2026-12-19/20 | Approved (owner directive) | Simulated-money/security boundaries; reference scope | Reference validation uses simulated PLAY only; no real-money/commercial gambling claim; separate from Framework objectives | Board #3 CASINO records; `#179` | Preserved as reference scope; product specifics excluded except validation dependencies |

### SF-REQ-05 — CI/CD, Artefacts and Release

**Parent capability:** Build, release and promotion pipeline; infrastructure. **Accountable:** DevOps / CI-CD, with QA and Security. **Commercial:** A mandatory baseline; B advanced maturity.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-05.01 | Build once and promote immutable artefacts | Owner 2026-12-20 completeness target | Draft | CI pipeline; artefact registry/retention | Same artefact digest promoted across environments; no per-environment rebuild | `#218`; AT-13 | Draft; not implemented/verified |
| SF-REQ-05.02 | Artefact digests, SBOM, provenance and retention | Owner 2026-12-20 completeness target | Draft | Build pipeline; storage policy | Digests, SBOM and provenance recorded; retention defined and evidenced | `#218` | Draft; Unavailable |
| SF-REQ-05.03 | Deployment, promotion and rollback | Owner 2026-12-20 completeness target; AT-13 | Draft | Controlled environments; monitoring | Promotion and induced-failure rollback verified with evidence | `#218`; `#146` reference | Draft; rollback unverified |
| SF-REQ-05.04 | Minimum professional CI/CD is a mandatory commercial capability, distinct from advanced maturity | Owner priority correction 2026-12-20 | Approved (owner directive) | Existing workflows; owner environment decision | Minimum build/test/deploy evidence operational for engagement scope; gaps explicitly tracked | `#218`; `#221`; existing CI | Partial; core checks verified; deployment/promotion maturity outstanding |
| SF-REQ-05.05 | Preserve existing quality gates and owner engagement playbook/release governance | `#80`; existing CI checks; ADRs | Approved (historical) | Existing workflows | Gates not weakened; playbook/release workflow linked; changes reviewed | `#80`; CI workflows | Implemented for existing scope |

### SF-REQ-06 — Infrastructure, Environments, Remote UAT and Preview

**Parent capability:** Infrastructure, controlled environments, preview and remote UAT; Run vertical. **Accountable:** DevOps / CI-CD, Operations, owner for provisioning decisions. **Commercial:** A conditional/minimum, B advanced.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-06.01 | Controlled non-production environments | Owner 2026-12-20; AT-12/13/14 | Draft | Owner environment/access decision; security | Approved isolated non-production environment with access/revocation and synthetic data | `#222`; `#217` | Outstanding; no provisioning authorised; owner gate |
| SF-REQ-06.02 | Persistent isolated remote UAT independent of owner workstation | Owner 2026-12-20; `#222` | Draft | Owner hosting/provisioning/expenditure/security decision | Remote UAT available without owner workstation; isolated; access controls; approval recorded | `#222`; `#184` closed prep | Outstanding; not authorised/verified |
| SF-REQ-06.03 | Environment security, health and readiness | Owner 2026-12-20 | Draft | Security controls; observability | Environment protection, health checks, readiness and revocation evidence | `#222`; `#201` reference | Partial external evidence for task-board-web preview only; generic readiness pending |
| SF-REQ-06.04 | Economically sustainable infrastructure | Owner 2026-12-20; SF-REQ-23 | Draft | Owner funding decision; cost ledger | Infrastructure cost basis recorded and sustainable within existing funding or owner-approved scenario | `#220`; `#223` | Draft; actual costs Unavailable |

### SF-REQ-07 — Operations, Observability, JVM, Reliability and Capacity

**Parent capability:** Operations, observability, JVM performance and service reliability; Run vertical. **Accountable:** DevOps / CI-CD, Operations, Platform Operator. **Commercial:** A minimum baseline; B advanced depth.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-07.01 | Logging, metrics, tracing, monitoring and incident response | Owner 2026-12-20; skills/runbooks | Draft | Deployment/observability config | Structured logs/metrics/traces and incident process with evidence | `#219`; `#146` reference | Draft; deployed observability/SLOs/incident evidence unavailable |
| SF-REQ-07.02 | Asynchronous backlog and outcome metrics | Owner 2026-12-20 | Draft | Product/operations metrics | Async queue/backlog and business outcome metrics measured where applicable | `#219`; `#217` | Draft; Unavailable |
| SF-REQ-07.03 | JVM ergonomics, heap, garbage collection, JFR, threads, connection pools and performance baselines | Owner 2026-12-20; JVM skill | Draft | Service deployment; measurement | Measured baselines and diagnostics for JVM platform where applicable | `#219`; `#188` reference | Draft; unavailable/late maturity |
| SF-REQ-07.04 | Reliability, capacity and economically sustainable operations | Owner 2026-12-20; `#219` | Draft | SF-REQ-06.04/23; observability | SLO/readiness, capacity and cost evidence within sustainable operating envelope | `#219`; `#223` | Draft; not verified |
| SF-REQ-07.05 | Backup and restore verification | Owner 2026-12-20 | Draft | Persistent storage; environment | Restore drill verified with recovery evidence | `#219` | Draft; Unavailable |
| SF-REQ-07.06 | Minimum professional observability and operational reliability are mandatory commercial capabilities | Owner priority correction 2026-12-20 | Approved (owner directive) | Environment; deployment; monitoring | Minimum operational readiness evidence before commercial reliance; advanced maturity tracked separately | `#219`; `#221` | Outstanding; owner environment decisions |

### SF-REQ-08 — Management Visibility and Control Centre

**Parent capability:** Management visibility, Control Centre and read-only reporting; governance. **Accountable:** Product Manager/Delivery Manager requirements; Architect boundaries; frontend implementer; Product QA validation. **Commercial:** A optional minimum reporting; B evolution. **Owner clarification 2026-12-20:** M1-A comment omission accepted as a scoped limitation; comment-derived visibility is captured separately as future scope if required and is not part of active M1-A.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-08.01 | Portfolio, roadmap, delivery, environment, QA and platform health visibility from one read-only surface | Owner 2026-12-19/20; ADR-0009; `#223` | Draft | PM/DM definitions; authoritative GitHub/doc data; M1-A readiness | View shows required management categories with source, freshness and explicit Unavailable indicators; matches authoritative records; no write path | `#192`; `#223`; `#201` | Partial; R0 merged, M1-A PR #3 open with review findings; no Product QA acceptance |
| SF-REQ-08.02 | Read-only Product Requirements Backlog visibility through a subsequent Control Centre slice | Owner 2026-12-20 | Draft | SF-REQ-01.03; SF-REQ-08.01; ADR-0009 | Requirements and status visible read-only with source/freshness and unavailable indicators; no expanded M1-A scope and no new tracker/app/database | `#179`; `#223`; `#192` reference | Captured only; not in active M1-A scope |
| SF-REQ-08.03 | Source freshness, stale and explicit unavailable-data indicators | Owner 2026-12-19; ADR-0002/0009; AT-11 | Approved (owner correction) | Authoritative sources; UI states | Every displayed category shows freshness or Unavailable; partial/error/stale states clearly visible; no fabricated data | `#192`; `#201`; AT-11 | Partial in PR #3 review; not Product QA accepted |
| SF-REQ-08.04 | Control Centre R0/M1/M2/M3 gating and read-only/no-write architecture | ADR-0002/0004/0009; `#192` | Approved (ADR) | ADR-0009; human merge | R0 accepted; M1 read-only only after R0; M2/M3 separately gated; no write path/auth/RBAC/token-flow/database/tracker | `#192`; PR #2 merged; PR #3 open | R0 merged; M1-A in review; M2/M3 gated |

### SF-REQ-09 — Coordinator Lifecycle, Recovery and Autonomy

**Parent capability:** Runtime lifecycle, recovery and autonomous coordinator operation; execution infrastructure. **Accountable:** Project Coordinator, Platform Operator (TOOLING), Task Coordinator. **Commercial:** A manual continuity interim; B activation.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-09.01 | Automatic durable checkpoints | Owner 2026-12-20 completeness target; `#211` | Draft | Runtime integration; checkpoint schema | Checkpoint recorded at natural boundaries with SHA/slice/next action; auto durable; evidence tests | `#211`; PR #83–#84 open; `#196` closed | Partially implemented/PRs open; activation not authorised; automatic capability unverified |
| SF-REQ-09.02 | Context degradation detection and compaction recovery | Owner 2026-12-20; `#211`; compaction incident evidence | Draft | Context lifecycle contracts; tests | Degradation detected and recovery path deterministic; failed compaction never retried blindly | `#211`; `#83–#87` open; evidence `docs/context-lifecycle/` | Partial; incident evidence preserved; live activation pending |
| SF-REQ-09.03 | Pre-compaction preservation and post-compaction re-grounding | Owner 2026-12-20; `#211`; evidence PR #84 | Draft | Checkpoint contract; authoritative records | Pre-compaction checkpoint written; successor re-grounds from authoritative records, not stale summary | `#211`; `docs/context-lifecycle/evidence/incident-recovery-2026-12-19.json` | Partial; evidence preserved; full validation pending |
| SF-REQ-09.04 | Automatic session rotation, resume and terminal reattachment | Owner 2026-12-20; ADR-0007; `#211` | Draft | Identity/attachment contracts; owner safety gates | Rotation gate satisfied; successor identity/terminal verified; no misattachment; rollback safe | `#211`; ADR-0007 | Target only; not implemented; manual procedure interim |
| SF-REQ-09.05 | Quota exhaustion and reset recovery | Owner 2026-12-20; `#211`; SF-REQ-23 | Draft | Quota snapshot; checkpoint; authorised resume | Checkpoint preserved on exhaustion; suspend until authorised path; reset/usage recorded; no provider switch | `#211`; `#220`; AT-05/AT-22 | Draft; manual guidance only; no runtime execution |
| SF-REQ-09.06 | Interrupted specialist-result reconciliation | Owner 2026-12-20; `#211` | Draft | Durable outputs; callback rules | In-flight specialist results reconciled without duplicate dispatch/claims; completed work preserved | `#211`; OpenCode lifecycle rules | Partial; manual procedure; autonomous capability unimplemented |
| SF-REQ-09.07 | Exclusive ownership, duplicate prevention and stale-epoch containment | Owner 2026-12-20; ADR-0007; `#211` | Approved (owner directive) | Claims/epoch model; Task Coordinator | One owner per scope; stale epoch rejected; no auto-steal; conflicts escalate | `#211`; `#192` ownership record; Task Coordinator board protocol | Partial; board claim protocol exists; automatic epoch enforcement unavailable |
| SF-REQ-09.08 | Safe rollback and recovery | Owner 2026-12-20; `#211` | Draft | Exclusive ownership; checkpoint | Safe rollback preserves verified checkpoint and authoritative state; no destructive cleanup without authority | `#211` | Draft; manual interim |
| SF-REQ-09.09 | Continuation without routine human intervention | Owner 2026-12-20; `#211` | Draft | All above lifecycle capabilities; quota | Owner-absent progress on authorised work; only genuine gates escalate; no polling/retry loops | `#211`; AT-04 | Draft; no runtime autonomy evidence; not activated |
| SF-REQ-09.10 | Coordinator lifecycle reliability and activation under `#211` is a P0 immediate operational foundation | Owner priority correction 2026-12-20; `#211` | Approved (owner directive) | `#211` R1–R6; activation/security gates | Activation conditions evidenced; failure/recovery tests and rollout approved; no silent activation | `#211`; open PRs `#83–#87` | In progress/blocked on activation gates; not authorised live |

### SF-REQ-10 — Intra-Runtime Autonomous Orchestration and Coordination

**Parent capability:** Runtime-neutral coordination scoped within a single runtime; execution infrastructure. **Accountable:** Architect, Platform Operator (TOOLING), Project Coordinator. **Commercial:** B deferred.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-10.01 | Coordinator authority and autonomous coordination operate within one runtime; no cross-runtime communication/orchestration requirement | Owner runtime correction 2026-12-19; Architect finding | Approved (owner correction) | ADR-0007 D6 scoping; independent runtimes | Intra-runtime coordination only; no cross-runtime bridge/messaging/orchestration layer; scope clarified in architecture records | `#216`; `#204`; ADR-0007 | Draft/policy approved; docs wording correction pending |
| SF-REQ-10.02 | Native cross-coordinator communication target is scoped to coordinators inside one runtime; no inter-runtime messaging infrastructure | Owner runtime correction 2026-12-19; Architect finding | Approved (owner correction) | ADR-0007 D6 | Target documented without implying OpenCode↔Claude interoperability; no new broker/helper | `#216`; `#204`; ADR-0007 | Draft/unimplemented target; wording alignment pending |

### SF-REQ-11 — Runtime Portability, Security and Independent Operation

**Parent capability:** Runtime-independent operational capability, security and independent runtime evaluation; execution infrastructure. **Accountable:** Architect, Security Reviewer, Platform Operator (TOOLING), Product Manager. **Commercial:** A minimum independent operation; B evaluation/selection.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-11.01 | Equivalent OpenCode and Claude operational capabilities | Owner 2026-12-20 completeness target | Draft | Canonical framework; per-runtime Platform Operator/coordinator; activation gates | Each runtime independently demonstrates equivalent operational lifecycle capabilities under same governance; gaps recorded | `#216`; `#179` runtime evaluation | Partial; PR #82 restricted adapter integration owner-merged 2026-12-20; `.claude/activation` remains `coordinator=disabled` and live activation is gated; OpenCode baseline exists |
| SF-REQ-11.02 | Canonical agents, skills, workflows and independent assurance available/portable per runtime | Owner 2026-12-20; adapters | Draft | Canonical framework files; review roles; parity verification | Runtime adapters reference canonical roles without duplication; independent assurance configured; review/security gates preserved | `#216`; `#82`; adapter files | Partial; OpenCode canonical baseline; Claude adapter restricted integration merged via PR #82; activation and reviewer-guard/L4 gates remain |
| SF-REQ-11.03 | Applicable plugins, terminal profiles, status lines and notifications | Owner 2026-12-20 completeness target | Draft | Runtime capability inventory | Runtime-specific operational features documented and available where applicable; no fake parity or new tooling | `#216`; Platform Operator records | Pending inventory; no new tooling authorised |
| SF-REQ-11.04 | Funding Levels 0–4 and model routing within each runtime | Owner 2026-12-20; SF-REQ-13 | Draft | Funding policy `#220`; models | Funding-level semantics and routing documented without expenditure or upgrade | `#220` | Draft; see SF-REQ-13.01/13.06 |
| SF-REQ-11.05 | Least-privilege permissions and credential governance per runtime | Owner 2026-12-20; `#216`; security conditions | Draft | Security review; credential boundaries | Least-privilege credential/access policy evidenced; secrets not exposed; activation/L4 gates preserved; no credential expansion | `#82`; `#216`; `#201` | Partial; PR #82 restricted adapter owner-merged; `.claude/activation` disabled; Task Coordinator credential decision and L4 gates unresolved |
| SF-REQ-11.06 | Independent Project Coordinator, Platform Operator and Task Coordinator capabilities per runtime | Owner runtime correction 2026-12-19/20 | Approved (owner directive) | Per-runtime role setup; sole board authority | Each runtime has its own coordinator/Platform Operator and Task Coordinator capability or equivalent mechanism; no mutual supervision; board mutation authority controlled | `#179`; `#216`; `#192` | Draft; OpenCode roles exist; Claude runtime operational readiness pending; no assignment to Claude |
| SF-REQ-11.07 | No direct cross-runtime communication, delegation or operational dependencies; no inter-runtime messaging/bridges/polling/orchestration layers | Owner runtime correction 2026-12-19 | Approved (owner directive) | Independent runtime architecture | No bridge/messaging/polling/orchestration; shared records only with exclusive ownership; no runtime dispatches/approves/supervises/operates the other | Owner instruction; `#179`; `#216`; `#192` | Policy adopted; architecture wording alignment pending |
| SF-REQ-11.08 | Comparative quality, security, speed, reliability, autonomy, management, usability and economics evidence | Owner runtime correction 2026-12-19; SF-REQ-22/23 | Approved (owner directive) | Shared assignment evidence; cost ledger; Product QA validation | Actual delivery evidence collected per dimension with evidence labels, comparable scope and limitations; no activity-volume scoring | `#179`; AT-21/AT-22 | Draft/Pending; comparative evidence not yet sufficient/fair; no primary runtime selected |
| SF-REQ-11.09 | Final selection of one primary runtime by owner; no permanent dual-runtime operation | Owner runtime correction 2026-12-19 | Approved (owner directive) | SF-REQ-11.08; owner decision | Owner selects primary runtime after comparable actual evidence; permanent dual runtime not objective; no selection prematurely claimed | `#179` | Owner decision pending; no runtime designated |
| SF-REQ-11.10 | Independent Claude operational readiness under `#216` is a P0 immediate operational foundation | Owner priority correction 2026-12-20; `#216` | Approved (owner directive) | PR #82/activation instructions; L1–L3/L4 gates; `#211` | Claude demonstrates operational readiness under equivalent governance and security gates without cross-runtime dependency | `#216`; `#82`; `#192` reference | In progress; owner-merged restricted adapter PR #82 2026-12-20; `.claude/activation` `coordinator=disabled`; activation checklist, Task Coordinator credential decision, L1–L3/L4 gates pending; Claude runtime independently owns readiness; owner authority required for any reassignment/assignment |

### SF-REQ-12 — Parallel Execution and Delivery Optimisation

**Parent capability:** Safe parallel delivery and measured optimisation; delivery management. **Accountable:** Delivery Manager, Project Coordinator. **Commercial:** A+B.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-12.01 | Dependency-aware parallel execution with isolated active lanes and no duplicate assignments | Owner 2026-12-19/20; AT-06/07/09 | Draft | SF-REQ-02; ownership protocol | Parallel lanes have explicit scopes, dependencies and isolation; no duplicate tasks; critical path respected | `#179`; `#215` pilot | Partial; pilot evidence Proxy; no broad acceptance |
| SF-REQ-12.02 | Measured delivery improvement using actual metrics, not activity volume | Owner 2026-12-19; SF-REQ-23 | Approved (owner correction) | Measurement framework; accepted outcomes | Delivery improvement measured from actual timings/outcomes with limitations; no PR/turn/ticket volume target | `#179`; Process Analyst | Draft; comparative evidence pending |

### SF-REQ-13 — Funding, Subscription, Capacity and Economics

**Parent capability:** Funding, capacity and cost policy; economics. **Accountable:** Owner, AI Cost Optimizer, Product Manager, Delivery Manager, Process Analyst. **Commercial:** A policy clarity; B strategy.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-13.01 | Runtime-independent funding Levels 0–4 and entitlement guardrails | Owner 2026-12-19/20; prior funding policy | Approved (owner policy; correction semantics Draft) | `#220`; owner decisions | Levels 0–4 preserved; routing/guardrails documented; no additional expenditure or subscription changes | `#220` | Draft policy; semantics/correction pending owner decision |
| SF-REQ-13.02 | Separate AI subscription, provider quota, metered model cost and infrastructure expenditure ledgers | Owner 2026-12-20; SF-REQ-23 | Approved (owner directive) | Evidence sources; ledger protocol | Each ledger kept separate and labelled; no netting/confusing categories; actual vs estimate evident | `#179`; `#220`; SF-REQ-23 | Draft protocol; actual ledger snapshots pending |
| SF-REQ-13.03 | Capacity, reset windows and accepted-outcome economics | Owner 2026-12-20; SF-REQ-23 | Approved (owner directive) | Subscription/billing records; accepted outcomes | Remaining allowances, reset times, capacity constraints and cost per independently accepted outcome recorded where available; attribution limits explicit | `#179`; `#220`; AT-22; `docs/runtime-evaluation/claude-capacity-ledger.md` | Partial — timestamped Claude provider-reported snapshots merged via PR #85 (2026-12-19 23:14/23:42/23:55; five-hour/weekly usage; monthly and API-equivalent Unavailable; actual billing private); OpenCode/Go Plus ledger reconciliation open PR #86; no background polling |
| SF-REQ-13.04 | Revenue-funded scaling | Owner 2026-12-20 completeness target | Draft | Commercial revenue; funding policy | Scaling/expenditure proposals tied to evidenced revenue/owner approval; no unauthorised spend | `#220`; `#221` | Draft; not implemented; owner decision |
| SF-REQ-13.05 | Preserve existing funding levels; no additional expenditure or subscription upgrades; recorded reported subscription prices, cancellation and unverified paid-through | Owner 2026-12-19/20 | Approved (owner directive; facts unverified) | Owner billing records | Reported prices (OpenCode Go Plus USD 40/month; Claude Pro approximately USD 20/month), cancelled automatic renewals and unverified paid-through dates distinguished from actual billing; no upgrade/expense | `#179`; `#220` | Captured; actual paid-through dates Unverified |
| SF-REQ-13.06 | Model routing within funding levels | Owner 2026-12-20; SF-REQ-11.04 | Draft | Funding Levels 0–4; runtime capabilities | Model/agent routing documented per level without unapproved expenditure; capability gate respected | `#220`; `#216` | Draft; not implemented/verified |

### SF-REQ-14 — Commercial Readiness and Client Engagement

**Parent capability:** Commercial readiness and client delivery; commercial. **Accountable:** Owner, Product Manager, Delivery Manager, Product QA, Operations, Legal/Commercial. **Commercial:** A mandatory objective; B evolution.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-14.01 | Commercial client onboarding, requirements, estimation, delivery, acceptance and handover | Owner 2026-12-19/20; `#80` engagement playbook; `#179` | Draft (playbook merged historically) | Engagement playbook; templates; owner gates | End-to-end client engagement process exercised and evidenced including acceptance/handover | `#80`; `#179`; `#221` | Playbook merged; synthetic dry-run Proxy; real client acceptance Unavailable |
| SF-REQ-14.02 | Confidentiality, IP isolation, contractual and security boundaries | Owner 2026-12-20 | Draft | Legal/owner decisions; security review | Confidentiality/IP/contract/security boundaries defined and reviewed before client work | `#179`; `#221` | Owner/legal gates pending |
| SF-REQ-14.03 | External independent assurance, including funding-dependent automation | Owner 2026-12-20; SF-REQ-15 | Draft | Owner/legal decision; funding | External assurance scope/funding decided if contract requires; automation feasibility recorded without new spend | `#179`; SF-REQ-15 | Outstanding owner/legal decision |
| SF-REQ-14.04 | Internal commercial readiness by 31 December 2026 | Owner 2026-12-19/20; `#179`/`#221` | Approved (owner target) | Owner gates; PM/DM/PQA/Ops outputs; visibility; quota reserve | Contingent internal-readiness evidence recorded by 31 Dec; no claim without evidence | `#179`; `#221`; management package | In progress; conditional/at risk; no completion claim |
| SF-REQ-14.05 | Paid software development objective in early January 2027 | Owner 2026-12-20 | Approved (owner objective) | SF-REQ-14.04; client/contract/environment gates | First paid engagement achieved only after legal/security/environment/client gates and owner approval | `#179`; `#221` | Pending; not yet authorised/evidenced |
| SF-REQ-14.06 | Distinguish minimum commercial capability from advanced maturity; minimum professional CI/CD, QA, environments, deployment, rollback, observability and operations reliability are mandatory commercial capabilities | Owner priority correction 2026-12-20 | Approved (owner directive) | Corresponding capabilities SF-REQ-04/05/06/07 | Minimum commercial capabilities explicitly evidenced; advanced maturity tracked separately and not silently deferred | `#221`; `#217`; `#218`; `#219`; `#222` | Draft mapping; minimum gaps remain |
| SF-REQ-14.07 | Hypothetical client-specific commercial decisions must not block independent engineering delivery | Owner priority correction 2026-12-20 | Approved (owner directive) | Dependency classification; owner gates | Independent engineering work continues unless a genuine recorded dependency/gate applies; hypothetical client choices not treated as blockers | `#179` | Policy captured; plan/dependency notes to align |

### SF-REQ-15 — External Independent Assurance

**Parent capability:** External assurance; governance/commercial. **Accountable:** Owner, Legal/Commercial, Architect. **Commercial:** A conditional; B deferred unless required.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-15.01 | External independent assurance provider, scope and contract if required by client/legal | Owner 2026-12-19/20 | Draft | Owner/legal decision; contract | Provider/scope/independence/contract recorded and executed only if required | `#179`; SF-REQ-14.03 | Not established; owner decision pending |
| SF-REQ-15.02 | Funding-dependent automation of external assurance | Owner 2026-12-20 | Draft | Funding decision; assurance scope | Automation feasibility/cost recorded as estimate if considered; no unauthorised spend | `#179`; `#220` | Draft; not implemented/authorised |

### SF-REQ-16 — Continuous Process Improvement and Behavioural Evaluation

**Parent capability:** Continuous process improvement; process/meta. **Accountable:** Process Analyst, QA Engineer. **Commercial:** A+B.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-16.01 | Continuous behavioural evaluation and process improvement | Owner 2026-12-20; `docs/behavioural-evaluation.md`; prior pilot measurement | Draft | Evaluation fixtures; process metrics | Evaluation catalogue scenarios/fixtures maintained; observed outcomes used for improvement; no new assessment programme | `#179`; `docs/behavioural-evaluation.md`; Process Analyst | Partial; catalogue Proxy; EV fixture gaps EV-02/05/08/11/13/14 |
| SF-REQ-16.02 | Lightweight retrospectives, deviation assessment and corrective actions in existing records | Owner 2026-12-19/20; Process Analyst deviation assessment | Approved (practice established) | Existing issue/PR records | Retrospectives recorded for escapes/avoidable cycles/deviation; corrective actions followed without duplicate trackers | `#179`; `#192` deviation record | Implemented as practice; ongoing |

### SF-REQ-17 — Delegated Merge Execution and Credential Governance

**Parent capability:** Bounded delegated merge and credential governance; governance/security. **Accountable:** Owner, Task Coordinator, reviewers. **Commercial:** A optional; B evolution.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-17.01 | Bounded owner-authorised exact-head mechanical merges only within recorded unexpired pilot/scope; human authority retained | `#215` pilot; owner 2026-12-19 | Approved (bounded pilot) | Exact head approval, expiry, merge record | No merge outside recorded scope/head/expiry; no bypass; human merge authority retained | `#215`; Batch 2 evidence | Verified for bounded pilot; no general authorisation |
| SF-REQ-17.02 | Credential lifecycle least privilege, retention/revocation and expiry controls | `#215`; security conditions; owner 2026-12-19 | Approved (owner/security controls) | Credential lifecycle records; Keychain retention; expiry | Credential retained/revoked only per recorded lifecycle; no scope expansion; no secret exposure | `#215`; `#216`; `#201` | Implemented for pilot; lifecycle expiry/backlog retention recorded; L4 gaps remain for adapter activation |
| SF-REQ-17.03 | Reconcile delegated merge acceptance with demonstrated `#215` pilot only; no general agent merge claim | Owner correction 2026-12-19; AT-18 | Approved (owner correction) | SF-REQ-17.01 | Governance descriptions cite #215 limits and do not imply broad delegation | `#179`; `#215`; AT-18 | Incorporated; PR #2 owner-merged; PR #82 merged restricted integration; PR #3 no delegated authority |

### SF-REQ-18 — Requirements Lifecycle, Approval and Forecast Policy

**Parent capability:** Requirements lifecycle policy; product management. **Accountable:** Product Manager. **Commercial:** A+B.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-18.01 | Durable draft capture, PM ownership of drafts, approval-vs-execution state separation and owner approval gate | Owner 2026-12-19; AT-01/03 | Approved (owner directive) | SF-REQ-01; SF-REQ-20 | Drafts durable before next topic; not dispatch-eligible until owner approval; approval not inferred | `#179`; AT-01/03 | Policy Draft in register; execution/acceptance pending |
| SF-REQ-18.02 | Evidence-based forecast policy; ranges, assumptions, uncertainty and actual-vs-forecast; no arbitrary minimum completed tasks | Owner correction 2026-12-19; AT-08 | Approved (owner correction) | Measurement framework | Forecast records include range/assumptions/labels; later actual compared; no fixed minimum item count | `#179`; AT-08 | Policy adopted; records pending |
| SF-REQ-18.03 | Untested hypotheses, including Claude-originated hypotheses, are hypotheses not verified defects or failures | Owner correction 2026-12-19 | Approved (owner correction) | QA/review evidence rules | Hypotheses labelled and independently verified before defect/failure classification | `#179`; AT-01–AT-22 | Policy adopted; registers in matrix |
| SF-REQ-18.04 | Approval/change management preserves historical approvals; no silent deferral of approved requirements; capture does not authorise implementation | Owner 2026-12-19/20 | Approved (owner directive) | Register governance | Approvals/supersessions traceable; no silent drop/deferral; new captures marked with approval state | `#179`; this register | Implemented in register structure; ongoing use |

### SF-REQ-19 — Durable Version-Controlled Capability Roadmap and Traceability

**Parent capability:** Version-controlled roadmap/traceability; product management. **Accountable:** Product Manager. **Commercial:** A+B.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-19.01 | Single PM-owned durable version-controlled capability roadmap with stable IDs, two-way requirement↔capability↔commitment↔gap traceability and change history | Owner 2026-12-19/20; AT-10 | Draft | SF-REQ-01.03; docs governance | Roadmap committed under docs governance; every requirement maps to capability and every capability maps to requirements/gap; review/version history recorded | `#179`; planned `docs/software-factory-capability-roadmap.md` | Draft content exists; not yet committed/approved |
| SF-REQ-19.02 | No competing programme, roadmap, tracker or assessment cycle; use existing #179 management work and authoritative board | Owner 2026-12-19/20 | Approved (owner directive) | Existing framework docs; board #3/#4 | Existing canonical sources used; no duplicate tracker/board/app; no new assessment programme | `#179`; board #3/#4 | Policy adopted; docs publication pending |

### SF-REQ-20 — Task and Board Ownership Representation

**Parent capability:** Execution-board ownership/traceability; task management. **Accountable:** Task Coordinator, Owner, Project Coordinator. **Commercial:** A+B prerequisite.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-20.01 | Task Coordinator is sole board mutation authority with ownership/concurrency controls regardless of runtime | Owner runtime correction 2026-12-19; ADR-0003 Option D | Approved (owner directive) | Board #3/#4; claim protocol | All board mutations via Task Coordinator; pre-image verified; ownership/claims visible; conflicts escalated; no duplicate assignment | `#179`; `#192`; board #3/#4 | Implemented procedure; ongoing |
| SF-REQ-20.02 | Authoritative Owner field represents executing roles (PM, DM, Product QA, Human Assurance, Platform Operator and others); stale options resolved | Owner 2026-12-19/20; AT-16; TC Owner-option relay | Draft | Board schema/option change requires owner approval | Owner options can represent actual executor without mismatch; no stale options | `#179`; board #4 Owner-option evidence showing missing roles | Gap verified: Owner options lack listed roles; owner approval needed for change; no fields changed |

### SF-REQ-21 — Owner-Facing Communication and Management by Exception (Permanent)

**Parent capability:** Owner communication and exception-based management; governance. **Accountable:** Product Manager and Delivery Manager jointly; Product QA validates; Project Coordinator applies. **Commercial:** A+B. **Historical approval:** permanent owner directive 2026-12-19; compliance evidence Draft/Pending.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-21.01 | Every owner-facing report starts with one category: ACTION REQUIRED, DECISION REQUIRED (options/recommendation/impact), DELIVERED (acceptance status/evidence/limitations), or INFORMATION (optional, no response); actions first with direct links and concise instructions; explicit No owner action required when none | Owner 2026-12-19 permanent requirement | Approved (owner directive, permanent) | Communication template; Product QA AT-20 | All reports comply; actions/decisions first; no internal coordination logs/repeated context/intermediate outputs as management reports; evidence linked; routine progress consolidated; notifications only genuine ACTION/DECISION REQUIRED; owner manages by exception | `#179`; `#208`; AT-20 | Policy adopted; compliance not yet independently validated |
| SF-REQ-21.02 | PM and DM incorporate communication acceptance criteria into management visibility/communication; Product QA validates | Owner 2026-12-19 | Approved (owner directive) | SF-REQ-08; Product QA matrix | Criteria included in baseline/plan/matrix; Product QA maps and validates independently | `#179`; `#217`; AT-20 | Drafts updated; Product QA validation pending |

### SF-REQ-22 — Independent Runtime Evaluation Model (Evaluation-Period Policy)

**Parent capability:** Independent competing runtime evaluation; execution infrastructure/product. **Accountable:** Product Manager, Delivery Manager, Architect, Product QA, Platform Operator, Owner. **Commercial:** A+B. **Historical approval:** owner correction 2026-12-19; evaluation evidence Pending.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-22.01 | OpenCode and Claude Code are independent competing runtime environments during evaluation, not components of a permanent multi-runtime orchestration system | Owner correction 2026-12-19 | Approved (owner correction) | Independent runtime architecture | No permanent orchestration assumption; evaluation-period framing recorded in requirements/roadmap/plan/records | `#179`; `#216`; AT-21 | Captured; docs publication pending |
| SF-REQ-22.02 | Each runtime independently demonstrates complete Software Factory lifecycle using same canonical framework and equivalent governance; own Platform Operator, coordinator, specialists, assurance, operational environment and lifecycle subject to activation/security | Owner 2026-12-19 | Approved (owner directive) | Runtime capability inventory; activation/security gates | Each runtime has independent operational role/model and complete-lifecycle evidence; no mutual supervision | `#216`; `#179`; AT-21 | Draft; comparative evidence pending; Claude readiness P0 under SF-REQ-11.10 |
| SF-REQ-22.03 | Shared authoritative repositories, requirements, governance and tracking with exclusive non-overlapping assignment ownership; Task Coordinator sole board writer with ownership/concurrency controls | Owner 2026-12-19 | Approved (owner directive) | SF-REQ-20; shared docs | Exclusive assignment ownership enforced; no duplicate assignments; Task Coordinator sole board mutation authority regardless of runtime | `#179`; `#192` | Policy/records adopted; ongoing verification |
| SF-REQ-22.04 | No direct cross-runtime communication, delegation, orchestration or operational dependency; no inter-runtime messaging, bridges, polling services or additional orchestration layers | Owner 2026-12-19 | Approved (owner directive) | Independent runtimes; architecture scope | No bridges/pollers/orchestration; no runtime dispatches/approves/supervises/operates another; shared records only | `#216`; `#204`; ADR-0007 scope clarification | Captured; architecture wording correction pending |
| SF-REQ-22.05 | Remove unnecessary cross-runtime operational dependencies through existing authorised portability work; preserve legitimate security and activation gates | Owner 2026-12-19 | Approved (owner directive) | `#82`; `#216`; security gates | Dependencies removed/reclassified without weakening L1–L3/L4/activation/credential controls; existing portability work only | `#82`; `#216` | Partial; PR #82 restricted integration owner-merged 2026-12-20; `.claude/activation` disabled; activation/L1–L3/L4 gates preserved; docs wording alignment pending |
| SF-REQ-22.06 | Compare both runtimes through actual delivery evidence covering quality, security, speed, autonomy, reliability, management effectiveness, operational usability and subscription economics; owner selects one primary runtime; permanent dual-runtime operation is not the objective | Owner 2026-12-19/20; SF-REQ-23 | Approved (owner directive) | SF-REQ-11.08; SF-REQ-23; AT-21/AT-22 | Comparative evidence collected from existing records with labels/bias guards; no primary selection before comparable evidence; owner selects | `#179`; AT-21/AT-22 | Draft/Pending; evidence not yet sufficient/fair; no primary runtime designated |
| SF-REQ-22.07 | Continue existing authorised delivery without interruption or duplicate assignments; no additional expenditure, subscriptions, platforms or unnecessary tooling | Owner 2026-12-19/20 | Approved (owner directive) | Existing owners | Active delivery continues; no duplicate assignments; no new spend/platform/tooling | `#179`; `#192`; etc. | Maintained |

### SF-REQ-23 — Runtime-Specific Subscription Economics and Capacity Ledger

**Parent capability:** Cost/capacity evidence and sustainable economics; economics. **Accountable:** Product Manager, Delivery Manager, Process Analyst, AI Cost Optimizer, Product QA; owner decision. **Commercial:** A+B. **Historical approval:** owner directives 2026-12-19/20; ledger evidence Pending.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-23.01 | Runtime-specific cost and capacity ledger covering actual subscription cost and paid-through date; remaining 5-hour, weekly and monthly allowances where available; reset times; additional metered expenditure; model/agent consumption where attributable; implementation/review/remediation/acceptance effort; blocked time/recovery overhead/human intervention; independently accepted delivery outcomes; sustainable throughput within subscription | Owner 2026-12-19 | Approved (owner directive) | Existing billing/usage records; accepted outcomes | Ledger field set complete per runtime/assignment milestone; sources, timestamps, cost basis, limitations recorded; accepted throughput not activity volume | `#179`; `#220`; AT-22; `docs/runtime-evaluation/claude-capacity-ledger.md` | Partial — Claude provider-reported snapshots merged via PR #85; actual billing/paid-through private; monthly and API-equivalent Unavailable; OpenCode/Go Plus ledger reconciliation open PR #86; no background polling |
| SF-REQ-23.02 | Capture usage snapshots only at meaningful delivery milestones; no background polling; reuse existing delivery metrics/tracking records | Owner 2026-12-19 | Approved (owner directive) | Existing milestone cadence | Snapshots recorded at assignment/handoff/review/remediation/acceptance/release/recovery milestones; no poller/collector/new telemetry | `#179`; `#220`; AT-22 | Protocol drafted; milestone snapshots pending |
| SF-REQ-23.03 | Distinguish actual billing, provider-reported utilisation, API-equivalent estimates and unavailable attribution; do not compare provider quota percentages as equivalent compute units | Owner 2026-12-19 | Approved (owner directive) | Ledger evidence classes | Each datum labelled by evidence class; estimates never shown as verified billing; separate ledgers; no quota-percentage compute comparison | `#179`; `#220`; AT-22 | Policy recorded; execution pending |
| SF-REQ-23.04 | Evaluate sustainable operating costs at existing funding levels including lower-cost subscription options after December as scenarios; use evidence for final primary-runtime selection; no additional expenditure or subscription upgrades | Owner 2026-12-19/20 | Approved (owner directive; scenario estimates Draft) | SF-REQ-13; SF-REQ-22 | Sustainable cost/throughput assessment with assumptions/labels; lower-cost options evaluated as estimates only; no upgrade/spend without owner | `#179`; `#220`; `#221` | Draft; evidence insufficient for conclusion |
| SF-REQ-23.05 | Record reported pricing and billing facts honestly: OpenCode Go Plus USD 40/month; Claude Pro approximately USD 20/month; automatic renewals cancelled; exact paid-through dates unverified | Owner 2026-12-20 | Recorded (unverified billing facts) | Owner subscription records | Reported prices/renewal status distinguished from actual billing; paid-through dates recorded as unverified until evidence exists | `#179`; `#220`; AT-22; PR #85; PR #86 | Captured; Claude provider-reported capacity ledger merged PR #85; Go Plus ledger reconciliation open PR #86; actual billing/paid-through private/Unverified |

### SF-REQ-24 — Documentation, Architecture Diagrams and Project/Station Extensibility

**Parent capability:** Documentation, architecture communication and extensibility; governance/foundation. **Accountable:** Architect, Product Manager, Platform Operator, Playbook Curator. **Commercial:** A+B.

| Child ID | Requirement and rationale | Source / decision | Approval | Dependencies | Measurable acceptance criteria | Tracking / existing PRs | Delivery state and outstanding work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SF-REQ-24.01 | Human operating documentation and architecture diagrams | Owner 2026-12-20 completeness target; `docs/human/README.md`; `#208` | Draft | Existing docs governance; owner/architect review | Human handbook and architecture diagrams current, linked and reviewable; target-vs-current distinctions clear | `#208`; docs/human | Partial; handbook exists; diagrams/freshness pending |
| SF-REQ-24.02 | Documentation freshness and maintenance | Owner 2026-12-20 | Draft | Ownership and review cadence | Docs have owners, last-reviewed freshness or outdated indicators; stale docs flagged; maintenance recorded | `#208`; `docs/human` | Draft; no automated freshness system claimed |
| SF-REQ-24.03 | Project and station architecture and extensibility | Owner 2026-12-20; ADR-0007/0008; `docs/project-registry.md` | Draft | Framework/project boundaries; registry | Project/station workspaces remain independent repositories; framework core reusable/extensible; separation rules preserved | `docs/project-registry.md`; ADR-0007/0008 | Architecture documented; extensibility verification pending |

## Historical dispositions and preserved decisions

### Approved historical decisions (not reset to Draft)

- Task Management Evolution proposal baseline approved 2026-12-17 (D1–D13 and Appendix A; ADR-0001).
- Governance prevention G1–G6 approved (`#141`, ADR-0005); existing controls strengthened rather than duplicated.
- ADRs 0001–0009 accepted governance/architecture decisions, with ADR-0004 narrowly reconciled by ADR-0009 (R0/M1 only) and ADR-0006 inactive.
- Batch 2 framework PRs `#80` and `#70–#76` merged by owner; R4 tests 20/20 verified; `#196` closed; `#214`, `#206`, `#194`, `#207` completed.
- PR `#2` (`task-board-web` R0) merged by owner 2026-12-19; Product Requirements Backlog visibility is not part of active M1-A scope.
- PR `#82` (Claude Code adapter restricted integration) owner-merged 2026-12-20T00:25:00Z at `e07d70c36124f926fdb65c7cbb4e611b44ef956f`; `.claude/activation` remains `coordinator=disabled`; live activation/L1–L3/L4 and credential gates remain.
- PR `#85` (sanitised Claude lifecycle evidence and capacity ledger) owner-merged 2026-12-20T00:26:03Z at `529ab7675a3e6daf3b09e491fba619abcf310594`; timestamped provider-reported capacity snapshots and activation-path proposal added under `docs/runtime-evaluation/`.
- Bounded delegated merge pilot `#215` accepted for recorded exact-head mechanical merges only; credential lifecycle retention recorded; no general delegation.
- Permanent Product Manager and Delivery Manager ownership (`#179`), owner communication categories (2026-12-19), independent competing runtime evaluation model (2026-12-19), cost/capacity ledger requirement (2026-12-19/20), artifact/environment-bound Product QA acceptance and forecast-policy corrections (2026-12-19).

### Superseded, rejected and retired items (preserved, not deleted)

- External `Development/stations` layout superseded.
- Original Stage 1A 111-operation manifest retired; Stage 1B `task-board-web` evolution suspended under ADR-0004; ADR-0009 provides narrow reconciliation; ADR-0006 remains inactive; Package 4/5 paths remain held/deferred by owner status.
- Permanent dual-runtime orchestration, inter-runtime messaging/bridges/polling/orchestration layers, and cross-runtime operational dependency rejected by owner correction 2026-12-19.
- Former "Claude↔OpenCode interoperability limitation" framing superseded by independent competing runtime evaluation model.
- Prior AT-08 arbitrary minimum of 10 closed items superseded by evidence-based range/uncertainty forecast policy.
- Prior AT-12 rule that any new commit invalidates acceptance superseded by immutable artefact/environment binding with material-change invalidation.
- "CASINO as a commercial gambling business" rejected; CASINO remains a noncommercial simulated-money professional reference product.
- Prior broad agent-merge/delegation assumptions superseded by #215 bounded pilot and human authority.

## Missing, partial, conflicting and unverified requirements

### Missing or pending detailed extraction (preservation gaps)

- Item-level decomposition of original `#179` W0–W10 roadmap and each historical assessment requirement into child IDs; source retained, Process Analyst reconciliation pending.
- Full item-level mapping from AI Engineering Platform Evolution (`#133`, `#141`) and Task Management Evolution D1–D13/Appendix A into child IDs; source retained, reconciliation pending.
- Exhaustive mapping of every canonical document/ADR/workflow/agent/skill requirement into child IDs; current register captures major domains and owner-listed targets; not yet complete.
- Independent Claude requirements audit results (not commissioned; no cross-runtime communication established; do not claim complete coverage before independent validation).
- Detailed design/acceptance for read-only Product Requirements Backlog Control Centre slice (`SF-REQ-08.02`) — captured only; outside active M1-A scope.

### Partial implementation or evidence gaps

- Automatic checkpoints/degradation detection/pre-compaction re-grounding/rotation/resume/reattachment/quota recovery/exclusive stale-epoch containment/rollback/manual continuation: `#211` activation not authorised; open PRs `#83–#87` evidence not yet accepted; manual interim only.
- Independent Claude operational readiness `#216`: PR `#82` restricted adapter integration owner-merged 2026-12-20T00:25:00Z at `e07d70c…`; `.claude/activation` remains `coordinator=disabled`; Phase 1 activation checklist, Task Coordinator credential decision, L1–L3 reviewer-guard approval and L4/credential/merge-containment gates remain; no live workload transfer; Claude runtime independently owns readiness.
- M1-A PR `#3`: `c854c9f…` open with Security Reviewer APPROVED and Architect boundary CONFIRMED; Code Reviewer and Principal Developer Request Changes findings open; Product QA preview validation `NOT VERIFIED — protected preview access unavailable`; PM criteria satisfied with limitation; existing-baseline reviews not duplicated solely for runtime.
- Product QA complete journeys, controlled environments, remote UAT, deployable scratch service, promotion/rollback, observability/JVM baselines, backup/restore, async outcome validation, continuous P1 journey monitoring: evidence Unavailable/Proxy; owner environment/access/expenditure decisions pending.
- Capacity/economic ledger: Claude provider-reported milestone snapshots (2026-12-19 23:14/23:42/23:55; five-hour/weekly usage; monthly and API-equivalent UNAVAILABLE; actual billing private) merged via PR #85; OpenCode/Go Plus ledger reconciliation in open PR #86 (owner-confirmed plan designation; list price USD 40/month; meter values are quota observations not billing proof); accepted-outcome economics/remaining allowances/reset reconciliation pending; no cross-provider quota comparison; no background polling.
- Independent runtime comparative evidence across all dimensions is not yet sufficient/fair; no primary runtime designated; no permanent dual-runtime objective.
- Documentation freshness/architecture diagrams (`SF-REQ-24.01/24.02`) and project/station extensibility verification pending.
- Board Owner-field representation gap for PM, DM, Product QA, Human Assurance, Platform Operator verified; schema change requires explicit owner approval.

### Resolved clarifications and remaining conflicts requiring reconciliation

- **Resolved owner clarification 2026-12-20:** Human decision authority without mandatory manual PR code review is not a conflict with independent engineering/security assurance; mandatory independent assurance and bounded delegated merge execution are preserved. Build, Validate and Run are the approved delivery verticals. Cross-coordinator coordination is strictly intra-runtime; no direct OpenCode–Claude communication or operational dependency. M1-A comment omission is accepted as a scoped limitation; capture comment-derived visibility separately if required.
- **ADR-0007 D6/agent coordinator role wording:** scope clarification to intra-runtime only is pending documentation alignment; no cross-runtime messaging/orchestration is implied.
- **Funding scope tension:** preserve Levels 0–4/existing funding/no upgrade vs lower-cost post-December scenario evaluation and revenue-funded scaling; decision remains owner-reserved.
- **Automation/activation target vs security gates:** automatic lifecycle, resume, notifications, control-centre enrichment and delegated merges remain subject to activation/security/human authority; never treat target as authorised.

### Unverified facts and evidence

- Exact paid-through dates, actual billing/renewals and private subscription details for OpenCode Go Plus and Claude Pro remain unverified; reported prices/cancellations recorded; Claude provider-reported capacity snapshots merged via PR #85; OpenCode Go Plus ledger reconciliation open PR #86; actual billing/private tracking not in public repo.
- Historical item-level completeness of `#179` W0–W10, AI Engineering Platform Evolution, Task Management Evolution, and full canonical-document mapping is not independently validated.
- Deployed token scopes/rotation and live protection/headers beyond recorded preview evidence are external owner/Platform Operator gates; no certification claimed.
- Consolidated baseline, roadmap, delivery plan, acceptance matrix and this register remain Draft awaiting owner approval; no completion claim for full approved scope.

## Change control and ownership

- Product Manager owns requirements completeness, refinement, value, acceptance criteria and canonical register changes; Delivery Manager owns delivery planning/prioritisation/estimates/forecasts; Process Analyst verifies historical requirements/decisions; Architect verifies technical completeness/constraints; Product QA verifies acceptance coverage; Task Coordinator maintains authoritative execution-board traceability; Project Coordinator coordinates execution.
- Changes are versioned in git via normal docs PR/review; existing GitHub Projects #3/#4 remain execution source of truth; no new tracker, database, application, board or assessment cycle.
- Capturing a requirement does not authorise implementation; historical approvals, rejected/superseded items and source references are preserved across updates.
