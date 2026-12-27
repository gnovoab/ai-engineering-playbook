# Outcome-Driven Requirements Standard

**Status:** Owner-approved 2026-12-24 as an overlay on existing requirements; owner-approved amendment 2026-12-24 adds logical DESIGN/BUILD/VERIFY stages, Definition of Ready, BUILD grooming, Definition of Done layers, BOARD derivation requirements, and the enforcement matrix. **Authority:** GitHub issues, pull requests, and comments remain authoritative; the BOARD is a derived, read-only view. **Approval and requirement references:** owner approval 2026-12-24; requirements items `#458`, `#462`, `#298`, `#352`, `#414`, `#348`, `#235` (traceable through existing records in `gnovoab/ai-task-board`).

## Scope and status

- Applies as an outcome-driven overlay on existing requirements across workstreams, products, and runtimes, proportionate to size and risk.

- Reuses existing business objectives, requirements, epics, user stories, and tasks; it creates no new tracker, capability family, schema, agent, platform, or spend, and replaces no existing record.

- Portability is a constraint, not an integration programme: this standard introduces no cross-runtime integration platform, migration, subscription, or new tooling layer.

- GitHub is authoritative for live requirements, tasks, and evidence; BOARD remains derived and read-only. No new reporting platform, database, or duplicate source of truth is introduced.

- This standard sits alongside existing requirements and lifecycle governance; existing requirements IDs, decisions, and approvals remain in force.
- **Precedence with the Quality standard:** this standard governs the outcome hierarchy, completion versus accepted outcomes, and requirement traceability across all workstreams, products and runtimes. The `## Quality standard` in [workflows/engineering-lifecycle.md](../workflows/engineering-lifecycle.md) governs how behaviour is specified, tested and accepted. They apply together and do not contradict.
- Collaborative requirement refinement and `OWNER PROPOSAL:`/`OWNER APPROVAL:`/`OWNER DIRECTIVE:` command semantics remain governed by the [Proposal-First Intake Rule](proposal-first-intake-rule.md) (scope, precedence, and protected gates) and the [Owner Message Standard](owner-message-standard.md); this outcome standard adds no second command or message rule.

## Logical stages: DESIGN, BUILD, VERIFY

- **DESIGN** — requirement gathering and discovery shaping, mapped to evidence milestones 1–4 (outcome/problem, requirements/acceptance, design/contract, delivery plan/readiness). It is distinct from solution, UI, and architecture Design artifacts and specialist Design roles.
- **BUILD** — implementation readiness, engineering, and review, mapped to evidence milestones 5–6 (implementation/engineering verification, independent review/security).
- **VERIFY** — independent acceptance, release, and operational verification, mapped to evidence milestones 7–9 (product acceptance, operational readiness/handover, outcome/experience verification).
- These are logical, iterative evidence checkpoints — not phase gates, statuses, labels, fields, or a waterfall. Preserve the three parallel verticals, unrelated delivery while acceptance is pending, and iteration or re-verification when a material change invalidates affected evidence. Evidence milestones remain defined in [`workflows/engineering-lifecycle.md`](../workflows/engineering-lifecycle.md) (`## Operating model`).

## Mandatory standard for all new business requirements

Every new business requirement in GitHub must record, proportionate to its risk and size:

- **Business objective and expected value:** the business outcome served and why it matters.

- **Epic/objective association:** linked to an existing or new epic/objective within the existing hierarchy.

- **User stories or capabilities:** the user, operator, or business capability delivered.

- **Objective, measurable acceptance criteria:** outcome-level criteria that can be verified, not implementation activity alone.

- **Tasks and dependencies:** delivery breakdown, dependencies, blockers, and ownership needed to deliver it.

- **Accountable ownership:** an accountable owner under existing ownership conventions; no new fields.

- **Traceability:** durable links from the requirement to implementation, independent assurance, and acceptance evidence.

- **Applicable work-item fields:** Title, description, business value/purpose, acceptance criteria, Definition of Done, dependencies, business priority, accountable ownership, and objective/epic/story traceability. Reference this standard and existing artifacts by link rather than copying them; include only fields applicable to the item's scope, size, and risk.

**Proportionality:** routine maintenance, defect fixes, and minor engineering tasks must not require artificial epics or unnecessary documentation. They record only the objective/value, acceptance criteria, dependencies, and evidence needed for their scope, attaching to an existing objective or epic where one exists.

## Definition of Ready (existing items)

Requirement readiness is evidence-based, applies to existing GitHub work items, and is proportionate to risk and size. It creates no new approval stage, record, schema, label, field, or owner decision, and does not require retroactive rewrites; small or low-risk work uses a lightweight check.

- Objective and value are understood; refinement gives clear scope and expected behaviour.
- Each applicable acceptance criterion maps to an objectively testable acceptance scenario with stable ID, observable outcome, pass/fail boundary, risk, and verification method (per `## Quality standard` in [`workflows/engineering-lifecycle.md`](../workflows/engineering-lifecycle.md)).
- Material failure modes, security/abuse cases, and non-functional requirements are understood.
- Dependencies, test data, and environment availability are sufficient.
- No unresolved material ambiguity remains; delivery scope is appropriate and testable; applicable acceptance scenarios are established before implementation.
- Fail-first proof and test implementation belong to BUILD/VERIFY, not a Definition of Ready precondition. Controlled simulations cannot substitute for integrated acceptance evidence.
- Builders and verifiers return specific missing information to the Requirements Analyst or Product Manager through `delivery-lead` instead of guessing. Recheck readiness on the existing item/workflow; avoid checklist compliance and record only the evidence the risk warrants.

## BUILD grooming (separate from requirement readiness)

- Requirement readiness (Definition of Ready) and implementation readiness are distinct. After the item meets the Definition of Ready, the accountable developer, with the QA Engineer and other applicable specialists, recommends the relevant specialists and approach for the scope.
- `delivery-lead` classifies and dispatches using existing task classes, alignment tiers, and objective risk triggers (ADR-0006 status unchanged). Record the concise approach on the existing item or in the same Implementation Agreement; create no parallel record, tracker, or approval committee and do not duplicate ADR-0006 ceremony. Lightweight low-risk work uses the lightweight path.
- Implementation grooming never replaces independent review, required checks, security review, or owner-only merge; existing human gates and authority are unchanged.

## Outcome hierarchy v0

- Reuse existing business objectives, requirements, epics, user stories, and tasks. Preserve existing IDs, decisions, evidence, ownership, and history.

- Group and relate work only through existing native GitHub capability: current issue types (`Task`, `Bug`, `Feature`), native issue relationships and sub-issues, linked pull requests, and issue body or comment documentation. There are no `Epic` or `Story` issue types, dedicated outcome fields or milestones, or new labels or statuses today.

- Do not add fields, labels, statuses, or schema without explicit future owner approval. Delivery Lead remains the sole board writer, and existing issue-body and board-field ownership rules are unchanged.

- Where a native GitHub capability gap is material, a future recommendation must state its benefits, impact, and rollback before the owner decides.

- No speculative Jira, Azure DevOps, or Linear adapter, platform migration, or subscription is proposed. Any future tracker adoption or migration is per client engagement and owner decision.

## Completion versus accepted outcomes

- **Engineering completion** means the change is implemented, merged, reviewed, and its required checks and tests pass. Board `Done` or a merged PR is not by itself an accepted business outcome.

- **Product capability outcomes** require independent Product QA evidence for actual integrated behaviour, including failures, bound to the artifact, environment, dataset, timestamp, and verifier (recorded by acceptance scenario ID with any legacy journey ID preserved), aligned with [`skills/product/product-qa-journey-assurance.md`](../skills/product/product-qa-journey-assurance.md), plus a recorded Product Manager confirmation that the acceptance criteria are covered. Missing Product Manager confirmation is `awaiting` (not accepted). Batched execution is permitted only when evidence remains attributable to each accepted capability.

- **Technical, architecture, security, and operational outcomes** use the relevant independent specialist assurance (for example QA Engineer, Security Reviewer, Principal Developer, or Engineering Assurance Lead); they do not require artificial Product QA.

- Acceptance evidence must be current and traceable to the requirement. Material change invalidates earlier evidence for the affected scope and requires re-verification; unrelated delivery continues.

- Preserve every existing protected approval, merge, release, and security gate, including SHA-bound review and required status checks. The owner need not manually approve every story or epic when sufficient independent evidence exists. This concerns routine approval of individual stories and epics; the Business Owner's final acceptance at stage 8 of [`workflows/feature-development.md`](../workflows/feature-development.md) remains mandatory.

## Definition of Done layers

- **Engineering Definition of Done:** the change is implemented, applicable criteria are proven by tests/checks, required SHA-bound reviews are recorded for the head SHA, required checks are green, and it is merged. Merged or Board `Done` is engineering completion, not an accepted outcome.
- **Acceptance Definition of Done:** current independent evidence compares each applicable acceptance criterion with the verified artifact. Product capability/story acceptance needs independent product acceptance evidence bound to artifact/SHA, environment, dataset, timestamp, verifier, and scenario ID, plus a recorded Product Manager confirmation that the acceptance criteria are covered (confirmation, not a new ceremony or gate); missing confirmation is `awaiting`, not accepted. Technical, security, and operational outcomes use relevant independent specialist assurance and do not require Product QA. Batched execution is allowed only when evidence stays attributable per capability.
- **Release and operational Definition of Done:** applicable release/operational readiness, handover, monitoring, rollback, and post-release outcome verification are recorded per [`workflows/release-management.md`](../workflows/release-management.md); release and rollback decisions remain release-level unless a story or risk requires earlier verification.
- If independent verification is unavailable, record `awaiting` or `NOT VERIFIED`; never lower the standard, treat controlled simulation as integrated acceptance evidence, or treat engineering completion as accepted. Existing evidence invalidation affects only the affected scope; unaffected work continues and existing exceptions and security holds remain in force. Acceptance evidence does not create an implicit merge gate.

## Incremental alignment of existing backlogs

- Apply alignment incrementally to existing backlogs in FRAMEWORK, CASINO, TOOLING, and related work including Slots, Football, and BOARD; prioritise active and strategic work.

- Identify existing objectives and epics, stories and tasks, missing acceptance criteria, duplicates, conflicts, obsolete items, tasks without clear value, and dependencies or commitments.

- Preserve IDs, decisions, evidence, ownership, and history. No wholesale migration, blanket closure, or administrative restructuring; refine incrementally through normal delivery. Better organisation alone is not an outcome.

## Validation

- Validate on `#458` Secure Autonomous Engineering through relevant independent specialist assurance for technical and security outcomes (no artificial Product QA), and on `#462` CASINO Accounts as the product-delivery example, reusing existing epics, stories, tasks, and evidence.

- Demonstrate Definition of Ready success and rejection (missing information returned), proportionate grooming, independent acceptance, lightweight and exception paths, material-change invalidation, and recovery/continuation after interruption or context loss.

- Use existing evidence only: first-pass approval, rework/review rounds, return reasons, time to accepted, owner interventions, and resource where measurable, with a baseline from existing PR history. No new telemetry, artificial workloads, or arbitrary targets.

- Introduce no additional approval stage between phases. If these measures show shortcomings, simplify the approach before wider use. Broader adoption follows owner review of the validation evidence; this owner-approved amendment reconciles the earlier PR #151 auto-scale wording by owner decision.

## BOARD and visibility

- BOARD remains a derived, read-only stakeholder experience that refreshes from existing GitHub evidence without AI or agent action. Derive objectives, priorities, readiness, delivery stage, engineering completion, independent acceptance, blockers, ownership, expected outcomes, owner actions, evidence, and freshness from existing GitHub records; missing or stale evidence is shown as `Unavailable` or not evidenced, never inferred as accepted. Product acceptance reads the exact-form `Product QA: ACCEPTED @ <artifact/version/evidence-scope>` verdict bound to artifact/environment **and** recorded Product Manager AC confirmation; missing confirmation is `awaiting`/not accepted. Technical/security/operational outcomes read relevant specialist assurance. The BOARD derivation, readiness, outcome, and stage requirements in this section are target requirements for post-validation BOARD implementation, not current `board.py` capability; incomplete evidence is shown `Unavailable`/not evidenced.

- Progress reflects accepted outcomes, not task counts, PR counts, or general activity counts. Supporting detail is available on demand.

- Introduce no new reporting platform, database, polling watcher, fields, statuses, schema, or duplicate source of truth. Initial BOARD delivery is independent of this amendment; do not edit `board.py` or code for this standard. After successful validation and owner review of that evidence, minimal read-only BOARD improvements may proceed without separate owner approval; no schema change is made now and the earlier PR #151 wording is reconciled by this owner decision.

## Enforcement and limitations

| Area | Status today | Mechanism and limitation |
| --- | --- | --- |
| Required checks, quality gates, validators, branch protection | Mechanically enforced only where repository configuration defines them | Existing required checks and static validators only; no new enforcement is introduced |
| Definition of Ready, grooming, author ≠ acceptor, evidence freshness/staleness, BOARD semantic states | Procedural | Canonical instructions, reviewers, and owner inspection; existing validators do not semantically validate these |
| SHA-bound approvals and owner-only merge | Procedural | Approval comments verified by the owner; agents share one GitHub account and owner-only merge is not technically enforced (#257/#458; App key held; model credentials deferred). No technical enforcement is claimed; existing exceptions and security holds remain unchanged |

## Cross-runtime accountability and coordination

No new agents are created. FRAMEWORK owns the canonical model, consolidation, backlog alignment, BOARD definition, and cross-workstream views. Claude CASINO owns CASINO platform work, local acceptance, `#462`, and shared integration; Claude SLOTS owns Slots; TOOLING owns `#458` isolation, credentials, and portable environments; OpenCode FOOTBALL owns Football and integration. Delivery Lead remains sole board writer and records evidence in existing GitHub records. Equivalent governance, quality, security, and assurance standards apply in every runtime; contribute evidence to `#235` without duplicate evaluation or artificial workloads. No runtime or subscription dependency is created, and the owner is not a relay between runtimes.

**Related records:** owner approval and requirements items `#458`, `#462`, `#298`, `#352`, `#414`, `#348`, `#235`; existing requirements register [`docs/software-factory-requirements-baseline.md`](software-factory-requirements-baseline.md), and lifecycle and review workflows [`workflows/engineering-lifecycle.md`](../workflows/engineering-lifecycle.md) and [`workflows/pr-review-loop.md`](../workflows/pr-review-loop.md).
