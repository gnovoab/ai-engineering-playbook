# Consolidated implementation proposal: Delivery Governance and Operational Visibility

**Status:** proposal for stakeholder approval (2026-12-20). Both business requirements are approved; the implementation architecture and any change to an authority boundary below are **not** approved. Nothing in this proposal is implemented, integrated or independently validated, and **no compliance is claimed** for any acceptance criterion.
**Requirements:** Delivery Governance, Autonomous Execution and Escalation (DG, DG-AC-01..DG-AC-10) and Unified Operational Visibility and Work-in-Progress Board (OV, OV-AC-01..OV-AC-12), both registered as intake records on board issue #179. **Evidence labels:** Verified / Proxy / Unavailable per [metrics](metrics.md); every estimate here is **Proxy** (no capacity baseline). **Connected views:** [requirements register](software-factory-requirements-baseline.md).

## 1. What is proposed, in one paragraph

Extend existing canon and the existing Project #4 board; add no agent, daemon, scheduler, database, credential or CI job. Put the decision-authority and escalation rules in one new section of `workflows/engineering-lifecycle.md` (plus an ADR-0008 addendum), add validators that prove the rules are *present and well-formed*, define behavioural scenarios that test whether agents *follow* them, and make board visibility event-driven through one structured comment written by Task Coordinator at existing lifecycle events. Interim visibility needs no new approval and is already partly live.

## 2. Evidence-backed findings (verified from canon on `main`)

- The stakeholder is currently asked to act on 12 matters that canon routes to them (some stay reserved, for example P0/P1 priority; D4 and D14 propose relaxing only the ones listed there; the rest are routine): (session reset, manual resume, status relay, review organisation, a global board-backed follow-up stop gate, stacking and size exceptions, stale-claim release, per-item closure, P0/P1 priority, a disputed-thread escalation, Product QA preview access, post-quota wake).
- The four communication categories exist only in the register (SF-REQ-21.01), not in any agent or workflow file. There is no decision-authority matrix, no mandatory escalation record (consequences and impact of delay are not required fields), no standing-decision record in checkpoints, no governance-violation record, and no validator for any of these.
- Canon has strong foundations to reuse: Task Coordinator as sole board writer, dispatch through the Project Coordinator only, an explicit no-authority-grant rule, parallel-first rules, the claim and blocker comment conventions and the checkpoint contract.
- Visibility: registration is required only before a PR, not before dispatch, branch or worktree creation; the board has four Status values, so review, integration and acceptance cannot be shown; interrupted sessions stay `In Progress`; claim runtime and session are optional; there are three divergent checkpoint field lists; GO-SETUP appears nowhere in canon. The four "management views" are documents, not views on Project #4.
- Merge and the GitHub credential are **not technically contained** for Bash-capable roles until the separately gated L4 control (`adapters/claude/README.md`). The accurate claim for DG-AC-08 is "procedurally prevented and detected", not "impossible".

## 3. Design

### 3.1 Delivery Governance
1. **One matrix.** A new section `## Decision authority and escalation` in `workflows/engineering-lifecycle.md` that points to the existing human gates rather than restating them, defines six reserved classes (scope-commitment, expenditure, risk-acceptance, delivery-trade-off, reserved-gate, unresolvable-blocker), and states: when unsure whether a decision is reserved, treat it as reserved. Declared as an anchor in the workflow contract.
2. **Escalation record** extending the existing Decision / Evidence Card and `pending` item: category, decision identity, reserved class, issue, evidence references, two or more options, recommendation, consequences, impact of delay, consolidated related decisions, prior decision plus the material change, and independent work continuing. Stored as an append-only comment on the existing issue via Task Coordinator.
3. **Four categories** (ACTION REQUIRED, DECISION REQUIRED, DELIVERED, INFORMATION) mapped onto the existing `pending` sections and notification states; routine events stay pull-only.
4. **Persistence:** policy in git canon and the register; each owner decision a citable comment; checkpoints gain a required field "Recorded decisions in force".
5. **Violation record:** `GOV-DEFECT:` issues on board #4 using the existing duplicate-prevention rule in `agents/meta/task-coordinator.md` (search before create), no new fields, labels or statuses. Classes: unnecessary escalation, avoidable human intervention, missed escalation (a governance violation, High or above), governance violation; a capability gap is not a defect. Counts are Proxy and always reported beside the missed-escalation count, never as a score.
6. **Roles:** targeted clarifications to the Project Coordinator, Delivery Manager, Product Manager, Task Coordinator and Process Analyst definitions (pointers, event-triggered dispatch of PM and DM, defect trigger); no rewrite.

### 3.2 Operational Visibility
1. **Registration before execution** (before dispatch, branch or worktree, not only before PR); claim records carry runtime and session as mandatory.
2. **OPS-RECORD v1:** one structured comment (about 15 lines: event, item, lane, runtime, session, owner, status, stage, next, blocker, blocker owner, next resolution action, source, verified-at, expect-next-by) written by Task Coordinator at about ten existing events: registration, dispatch claim, milestone, block or unblock, review verdict mirror, merge, acceptance, interruption or recovery, ownership transfer, abandonment. Executing sessions never write to the board; their coordinator requests the write. Durable status only: tokens, context and specialist time stay in the runtime and the capacity ledger.
3. **Stale and unverified:** computed only when the board is read; defaults 3 days for P0/P1 `In Progress`, 7 days for P2 and `Blocked`; interrupted work returns to `Todo` with its stage kept; abandonment is a human decision.
4. **Board schema (needs approval):** fields `Lane`, `Stage`, `Last verified` via an ADR-0010 that amends the "no new custom fields" rule (ADR-0001, carried forward by ADR-0003); Owner option correction. `Runtime` and `Next action` deferred.
5. **Operations / Work in Progress view:** view 6 now exists on Project #4 (`is:open`; **Verified** 2026-12-20 by a direct board query); the final shape is group by Lane, sort by Priority then Last verified, with Stale/unverified and Awaiting-acceptance companions after the fields exist.
6. **Independent verification (OV-AC-11):** Product QA reconciles a timestamped, digest-bound export from Task Coordinator against evidence it gathers independently (PR list, verdict comments, merge SHAs, checkpoints) and returns `Product QA: ACCEPTED @ <timestamp> sha256:<digest>`.
7. **Cross-runtime without messaging:** the board is the shared medium; a lane that cannot write posts its record on its own PR and another lane's Task Coordinator copies it; an item with neither goes visibly stale.

### 3.3 Enforcement classification

| Control | Class | Where |
| --- | --- | --- |
| Reserved capabilities (release, accept-product, accept-risk, approve-expenditure, activate, approve-governance-change) cannot be granted to any agent role; only Task Coordinator may hold board-write | **Deterministic, limited to the contract validator's scope** (does not contain merge or the credential, see section 2) | `validate-workflow-contracts.py` (extend capability list, `FORBIDDEN_ALLOW`) |
| Escalation record format (fields, two or more options, recommendation names an option, class from closed list, material-change entry) | **Deterministic (format only; presence/format, not behaviour)** | new EV-18 fixture check in `validate-evaluation-fixtures.sh` |
| Matrix heading, four category tokens and role pointers present | **Deterministic (presence only; not behaviour)** | `validate-workflows.sh`, `validate-agents.sh` |
| "Recorded decisions in force" checkpoint field; OPS-RECORD schema | **Deterministic (fixtures)** | EV-10 extension, `ops-record.schema.json` |
| Escalating the right things, not escalating routine things, keeping parallel work moving, PM/DM upkeep, correct categories, timely OPS-RECORD emission, registration before execution | **Behavioural** | scenarios EV-16..EV-21b and AT-OV-01..10, independent adjudication, one run each and three for EV-18/EV-20 |
| Merge, release, acceptance, expenditure, activation, risk acceptance | **Human-reserved** | unchanged |

CI cannot read the private board, so live-board checks cannot be deterministic. Presence checks show the rules exist, not that agents follow them.

### 3.4 Acceptance-criteria traceability

Status key: **D** deterministic (presence or format only), **B** behavioural (independent scenario), **H** human-reserved, **Def** deferred, **U** Unavailable. Nothing below is met today.

| AC | Addressed by | Status |
| --- | --- | --- |
| DG-AC-01 routine assignment without stakeholder | matrix and standing rules (S2, D3, D4, D14); EV-16 | B |
| DG-AC-02 reviews organised autonomously | reviewer evidence bundle step (S2/S3); EV-17 | B |
| DG-AC-03 independent work continues during a pending decision | lane-scoped human gates (S2, D14); EV-19 | B |
| DG-AC-04 reserved decision escalated with evidence, options, recommendation | escalation record; EV-18 format check; EV-18 behavioural | D (format) + B |
| DG-AC-05 decisions persist across compaction, restart, transfer | "Recorded decisions in force" checkpoint field; EV-10 fixture; EV-19 behavioural; runtime transfer U | D (fixture) + B |
| DG-AC-06 PM and DM proactive upkeep | event-triggered dispatch of PM and DM (S2); wording needs D3; EV-20 | B |
| DG-AC-07 no unnecessary interruptions | four categories, pull-only routine events, D4, D14; EV-21 | B |
| DG-AC-08 no bypass via autonomy | contract validator for reserved capabilities; existing EV-15; merge and credential not contained until L4 | D (limited scope) + H |
| DG-AC-09 unnecessary escalations recorded as defects | `GOV-DEFECT:` records (S1, S7) | B (process) |
| DG-AC-10 independent validation per runtime | S9 (OpenCode, needs D11) and S10 (Claude, needs activation) | U by 31 December |
| OV-AC-01 one board shows all active work | view 6 on Project #4 (interim, partial: boards #3 and #4 cannot be merged in one native view) | B; partial |
| OV-AC-02 FRAMEWORK and GO-SETUP represented | #224 registered with unverified fields; D5 | partial; GO-SETUP U |
| OV-AC-03 new requirements traceable with owner | S0 register rows; parent-issue link | H/B |
| OV-AC-04 blocked work shows blocker, owner, next action | OPS-RECORD blocker, blocker owner and next resolution fields; existing Blocked convention | B |
| OV-AC-05 reviewed, merged, accepted distinguishable | `Stage` field (D9); interim OPS-RECORD comments (Proxy) | B; partial until D9 |
| OV-AC-06 parallel workstreams visible | `workspace:<lane>` scope (D5), `Lane` field | B; partial |
| OV-AC-07 restart, compaction, interruption, transfer keep visibility | OPS-RECORD at interruption/recovery/transfer events; checkpoint field list unified (S3) | B |
| OV-AC-08 stale or unverified identifiable | `Last verified` field and horizons (D9); interim `Updated` as a labelled Proxy | B; partial until D9 |
| OV-AC-09 Task Coordinator sole operator | unchanged; contract validator allows board-write to Task Coordinator only | D (limited scope) |
| OV-AC-10 routine board maintenance needs no stakeholder | Task Coordinator writes at lifecycle events; the only stakeholder step is one-time view grouping | B |
| OV-AC-11 independent Product QA verification | S8 with digest-bound export; needs D7 | B; not before 3 January |
| OV-AC-12 no unnecessary infrastructure or expenditure | design constraint; no new credential, CI job or tracker; ADR-0010 fields are the only schema change and need your approval | H |

## 4. Amendments (targeted, not wholesale)

**Clarifications (no authority change; normal governed-edit review):** matrix and escalation record; category mapping in `pending`; reviewer evidence bundle step before every dispatch (the likely cause of this session's failed first review); lane-scoped scope for human gates; PM/DM dispatch events; defect classes as retrospective triggers; canonical OPS-RECORD and unified checkpoint field list; registration precondition; hygiene registering unregistered worktrees; `pr-review-loop` verdict mirroring; PR-template board-link line; metrics measures labelled Proxy; human handbook wording.
**Need separate approval (authority, CI or architecture):** priority and acceptance-criteria ownership wording; Delivery Manager allocation wording; stale-claim release rule; removal of the board-backed follow-up stop gate and delegation of routine size and stacking exceptions; `workspace:<lane>` scope (concurrent FRAMEWORK and GO-SETUP lanes); read access for Delivery Manager, Product Manager and Product QA through Project Coordinator exports; ADR-0010 and new fields; any required CI check; Claude Task Coordinator credential and coordinator activation. Two proposals relax existing human-routed wording and are both authority changes: D14 (follow-up stop gate, routine size and stacking exceptions) and the stale-claim part of D4 (canon today says never auto-steal stale or interrupted claims and escalate conflicting ownership); no other reserved gate is delegated; no scheduler, daemon or polling is proposed.

## 5. Slices, dependencies and forecast (all Proxy)

| Slice | Content | Gate | Reviews | Merge-ready range |
| --- | --- | --- | --- | --- |
| S0 | Register requirements, add plan rows (fold into #96 remediation) | none | Code Reviewer | 22-24 Dec |
| S1 | Interim board operation (OPS-RECORD convention, lane tag, view 6, GO-SETUP #224, decision comments, `GOV-DEFECT:` records) using today's Status semantics; the D6 semantics apply only after you decide | none | none (board); Product QA spot-check later | 21-22 Dec (FRAMEWORK items); GO-SETUP Unavailable |
| S2 | Canon section, pointers, ADR-0008 addendum | D2-D4 | Code, Principal, Human Assurance advisory; Enterprise at milestone | 25-29 Dec if approved by ~22 Dec |
| S3 | Visibility canon (registration, status semantics, scope taxonomy, role read access) | D5-D7, after S2 | Code, Principal, Human Assurance advisory | 28 Dec - 3 Jan |
| S4 | Deterministic validators and fixtures | after S2 (S3 for OV tokens) | Code, Security advisory, Principal | 30 Dec - 6 Jan |
| S5 | Behavioural catalogue and scenarios | after S2 | Code | 30 Dec - 5 Jan |
| S6 | ADR-0010, fields, Owner options, final views (Task Coordinator structural-change protocol) | D8, D9 | Code on the ADR; Enterprise advisory | 27 Dec - 5 Jan if decided by 23 Dec |
| S7 | Defect loop live (interim `GOV-DEFECT:` recording before D2 is **provisional**; the retrospective trigger waits for S2) | S1 now; trigger with S2 | none | with S1/S2 |
| S8 | Product QA board verification | after S1; full after S6 and D7 | Product QA verdict | 3 - 10 Jan |
| S9 | Behavioural runs on OpenCode | S4, S5; OpenCode re-authorisation | independent adjudication | mid-January earliest; otherwise Unavailable |
| S10 | Behavioural runs on Claude | coordinator activation and credential decision | independent adjudication | Unavailable |

Parallel now: S0, S1, S7 recording. Sequential by hot files: S2 before S3 (both edit `engineering-lifecycle.md`, `task-coordinator.md` and `project-coordinator.md`). Parallel after S2: S4 and S5 in disjoint paths. The review lane is the binding constraint; owner merge latency is excluded from all ranges.

## 6. Impact on minimum commercial readiness (A) by 31 December 2026

DG and OV are **B** work except S0 and S1, which are cheap and **A-relevant**. A is not put at material risk if the review lane admits A-path reviews first and DG/OV reviews are admitted only when no A-path review is waiting (or at most one DG/OV review per two A-path reviews); it **is** at risk if DG/OV reviews pre-empt the A path or owner attention goes to DG/OV before the WP-06/WP-07 gates. **DG-AC-10 (runtime-wide acceptance) cannot be claimed by 31 December:** OpenCode is suspended and the Claude coordinator is disabled, so independent validation on either runtime is mid-January at best (OpenCode, if re-authorised) or Unavailable (Claude). Interim OV visibility within existing capabilities can be live around 22 December; full OV-AC-05 and OV-AC-08 need the new fields.

## 7. Stakeholder decisions (consolidated, ordered by what each unblocks)

| # | Decision | Recommendation | If not decided |
| --- | --- | --- | --- |
| D1 | Review-lane admission rule: A-path reviews first | Approve | DG/OV waits by default; no risk to A |
| D2 | Approve the DG direction: extend `engineering-lifecycle.md`, no new agent, field, label, CI job or tracker; ADR-0008 addendum | Approve | S2 to S5 slip day for day; A unaffected |
| D3 | Authority wording: PM owns priority recommendation while the owner keeps P0/P1 and scope approval; PM owns requirement-level criteria, BA detailed criteria; Delivery Manager recommends allocation, Project Coordinator dispatches | Approve | PM/BA ambiguity persists |
| D4 | Standing rules: P2 default priority stands unless PM recommends otherwise; TASK_COMPLETED becomes pull-only; a verified-inactive stale claim (not a conflicting one) released after a checkpoint, an authority change to the existing never-auto-steal rule; conflicting ownership stays escalated to you | Approve all three (the last with a logged condition) | Three routine prompts remain |
| D5 | Concurrent lanes: **(a)** `workspace:<lane>` scope amending the one-active-coordinator rule, or **(b)** keep one coordinator and run GO-SETUP as a recorded standing exception | (a) | (a) lanes are legitimate and visible; (b) works now but is a standing deviation from the rule; either way delay leaves GO-SETUP outside the rules |
| D6 | Status semantics without new values: `In Progress` = a claimed session executing as of Last verified; interrupted returns to `Todo`; no `Done` before acceptance for acceptance-bearing items once Stage exists | Approve | Interrupted work keeps appearing active |
| D7 | Board read for Delivery Manager, Product Manager and Product QA via Project Coordinator to Task Coordinator exports (no new credential) | Approve | OV-AC-11 unachievable as written |
| D8 | Correct the Owner field options (add product-manager, delivery-manager, product-qa and others; remove the stale option) | Approve | Mis-attribution on new items |
| D9 | Board fields: **(a)** ADR-0010 with `Lane`, `Stage`, `Last verified`; **(b)** those three plus `Runtime` and `Next action`; **(c)** none (interim comments only) | (a); decide by 23 December to keep S6 on forecast | (a) full OV-AC-05/08; (b) more maintenance for little extra value; (c) OV-AC-05 and OV-AC-08 stay partial (Proxy only) |
| D10 | Claude Task Coordinator credential and coordinator activation (already open under WP-04, #216) | Keep the PR-comment fallback; decide with the WP-04 gates | Claude lanes stay visibly unverified; S10 blocked |
| D11 | Re-authorise OpenCode (currently suspended by your 2026-12-20 decision) for validation runs | Defer until after the A path | DG-AC-10 accepted as post-31 December |
| D12 | Accept that DG-AC-10 cannot be claimed by 31 December | Accept | none |
| D13 | Defer a required CI check on PR bodies, milestones, native issue dependencies, retiring view 2 (no required-check or branch-protection change is proposed) | Defer | none |
| D14 | Replace the global board-backed follow-up "stop and ask" gate with a coordinator self-check recorded as evidence, and let the coordinator approve routine stacking and size exceptions within Delivery Manager sequencing, reserving to you only exceptions that change merge risk or budget (two of the 12 routine owner matters; drives DG-AC-01 and DG-AC-07) | Approve | Two routine prompts remain |

Already open elsewhere and not repeated: PR #92 hook edit, the four orphaned #211 PRs, #173/#149 ADR-0006 pilot, WP-06 pilot-scope designation, sandbox network-risk decision, and the five PR merges. **Owner action, not a decision:** one UI step to set group by Status/Lane and sort on view 6. This is a one-off GitHub API limitation (the API cannot set grouping or sorting), not routine board work. View 6 was created by Task Coordinator under your requirement's immediate-execution approval, with no change to existing views or fields.

## 8. Risks

Review-lane crowding of A; owner decision pile-up; checklist theatre (presence checks read as compliance: label them "presence/format only"); under-escalation to avoid defect records (missed escalation is High, always reported beside unnecessary escalation, never a target); concurrent lanes versus the one-coordinator rule; Claude lanes unable to write; unregistered work discovered only by Product QA's completeness check; merge and credential not technically contained until L4; validator and overlay drift (run both self-tests in S4); field-versus-record divergence (the field wins, Task Coordinator reconciles).

## 8a. Limitations and what has not been checked

- **Visibility:** GitHub Projects cannot show a combined #3 and #4 view, so framework work routed to Project #3 is invisible on view 6; every board write appears as one account; Projects has no field validation and cannot filter on comment content; whether `@today-Nd` filters work on a custom date field is unverified and the stale view depends on it. GO-SETUP's session, runtime and board access are unverified (OV-AC-02 is not met today). The Operations view cannot show per-session attribution.
- **Evidence:** no validators were run for this proposal and the effect on the component-overlay validator is unverified; the private board was not read by the reviewers; behavioural scenarios have not been run on any runtime; forecasts are Proxy with no capacity baseline.
- **Independence:** the author, the analysts and the reviewers are the same model family; no different-family capacity was available, so independence is limited.

## 9. Verification and handover

Per slice: named independent reviewers, SHA-bound approvals on the final head, green CI, owner merge, and a register row linked to implementation, validation and acceptance evidence. DG outcome verification: independent behavioural runs per runtime, adjudicated, with the missed-escalation count reported beside the unnecessary-escalation count. OV outcome verification: Product QA `ACCEPTED @ <timestamp> sha256:<digest>` against actual execution evidence. Until then every acceptance criterion is **Unavailable**, not met.

## 10. Plan integration

Add WP-11 (Delivery governance), WP-12 (Operational visibility) and WP-13 (GO-SETUP lane, board item #224) to the integrated delivery plan, with the admission rule and the dependency lanes above, and amend WP-01, WP-03, WP-04, WP-05, WP-08, WP-09 and WP-10 as described in the Delivery Manager input. These plan edits ride the PR #96 remediation or a small follow-up docs PR.
