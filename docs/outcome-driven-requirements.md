# Outcome-Driven Requirements Standard

**Status:** Owner-approved 2026-12-24 as an overlay on existing requirements. **Authority:** GitHub issues, pull requests, and comments remain authoritative; the BOARD is a derived, read-only view. **Approval and requirement references:** owner approval 2026-12-24; requirements items `#458`, `#462`, `#298`, `#352`, `#414`, `#348`, `#235` (traceable through existing records in `gnovoab/ai-task-board`).

## Scope and status

- Applies as an outcome-driven overlay on existing requirements across workstreams, products, and runtimes, proportionate to size and risk.

- Reuses existing business objectives, requirements, epics, user stories, and tasks; it creates no new tracker, capability family, schema, agent, platform, or spend, and replaces no existing record.

- Portability is a constraint, not an integration programme: this standard introduces no cross-runtime integration platform, migration, subscription, or new tooling layer.

- GitHub is authoritative for live requirements, tasks, and evidence; BOARD remains derived and read-only. No new reporting platform, database, or duplicate source of truth is introduced.

- This standard sits alongside existing requirements and lifecycle governance; existing requirements IDs, decisions, and approvals remain in force.
- **Precedence with the Quality standard:** this standard governs the outcome hierarchy, completion versus accepted outcomes, and requirement traceability across all workstreams, products and runtimes. The `## Quality standard` in [workflows/engineering-lifecycle.md](../workflows/engineering-lifecycle.md) governs how behaviour is specified, tested and accepted. They apply together and do not contradict.
- Collaborative requirement refinement and `OWNER PROPOSAL:`/`OWNER APPROVAL:`/`OWNER DIRECTIVE:` command semantics remain governed by the [Proposal-First Intake Rule](proposal-first-intake-rule.md) (scope, precedence, and protected gates) and the [Owner Message Standard](owner-message-standard.md); this outcome standard adds no second command or message rule.

## Mandatory standard for all new business requirements

Every new business requirement in GitHub must record, proportionate to its risk and size:

- **Business objective and expected value:** the business outcome served and why it matters.

- **Epic/objective association:** linked to an existing or new epic/objective within the existing hierarchy.

- **User stories or capabilities:** the user, operator, or business capability delivered.

- **Objective, measurable acceptance criteria:** outcome-level criteria that can be verified, not implementation activity alone.

- **Tasks and dependencies:** delivery breakdown, dependencies, blockers, and ownership needed to deliver it.

- **Accountable ownership:** an accountable owner under existing ownership conventions; no new fields.

- **Traceability:** durable links from the requirement to implementation, independent assurance, and acceptance evidence.

**Proportionality:** routine maintenance, defect fixes, and minor engineering tasks must not require artificial epics or unnecessary documentation. They record only the objective/value, acceptance criteria, dependencies, and evidence needed for their scope, attaching to an existing objective or epic where one exists.

## Outcome hierarchy v0

- Reuse existing business objectives, requirements, epics, user stories, and tasks. Preserve existing IDs, decisions, evidence, ownership, and history.

- Group and relate work only through existing native GitHub capability: current issue types (`Task`, `Bug`, `Feature`), native issue relationships and sub-issues, linked pull requests, and issue body or comment documentation. There are no `Epic` or `Story` issue types, dedicated outcome fields or milestones, or new labels or statuses today.

- Do not add fields, labels, statuses, or schema without explicit future owner approval. Task Coordinator remains the sole board writer, and existing issue-body and board-field ownership rules are unchanged.

- Where a native GitHub capability gap is material, a future recommendation must state its benefits, impact, and rollback before the owner decides.

- No speculative Jira, Azure DevOps, or Linear adapter, platform migration, or subscription is proposed. Any future tracker adoption or migration is per client engagement and owner decision.

## Completion versus accepted outcomes

- **Engineering completion** means the change is implemented, merged, reviewed, and its required checks and tests pass. Board `Done` or a merged PR is not by itself an accepted business outcome.

- **Product capability outcomes** require independent Product QA evidence for actual integrated behaviour, including failures, bound to the artifact, environment, dataset, timestamp, and verifier (recorded by acceptance scenario ID with any legacy journey ID preserved), aligned with [`skills/product/product-qa-journey-assurance.md`](../skills/product/product-qa-journey-assurance.md), plus Product Manager confirmation that the acceptance criteria are covered. Batched execution is permitted only when evidence remains attributable to each accepted capability.

- **Technical, architecture, security, and operational outcomes** use the relevant independent specialist assurance (for example QA Engineer, Security Reviewer, Principal Developer, or Enterprise Review Board); they do not require artificial Product QA.

- Acceptance evidence must be current and traceable to the requirement. Material change invalidates earlier evidence for the affected scope and requires re-verification; unrelated delivery continues.

- Preserve every existing protected approval, merge, release, and security gate, including SHA-bound review and required status checks. The owner need not manually approve every story or epic when sufficient independent evidence exists.

## Incremental alignment of existing backlogs

- Apply alignment incrementally to existing backlogs in FRAMEWORK, CASINO, TOOLING, and related work including Slots, Football, and BOARD; prioritise active and strategic work.

- Identify existing objectives and epics, stories and tasks, missing acceptance criteria, duplicates, conflicts, obsolete items, tasks without clear value, and dependencies or commitments.

- Preserve IDs, decisions, evidence, ownership, and history. No wholesale migration, blanket closure, or administrative restructuring; refine incrementally through normal delivery. Better organisation alone is not an outcome.

## Validation

- Validate on `#458` Secure Autonomous Engineering and `#462` CASINO Accounts as complementary engineering-security and product-delivery examples, reusing existing epics, stories, tasks, and evidence.

- Demonstrate clarity, traceability, accepted outcomes, reduced duplication, less owner intervention, better coordination and visibility, and sustainable consumption using existing measurement (no new telemetry or reporting).

- Introduce no additional approval stage between phases. If these measures show shortcomings, simplify the approach before wider use.

- After successful validation, proceed at scale without another general owner approval.

## BOARD and visibility

- BOARD remains a derived, read-only stakeholder experience showing objectives and epic progress, delivered and accepted capabilities, outstanding stories, material progress, dependencies and blockers, priority and ownership, genuine owner actions, evidence, and expected outcomes where reliable.

- Progress reflects accepted outcomes, not task counts, PR counts, or general activity counts. Supporting detail is available on demand.

- Introduce no new reporting platform, database, polling watcher, or duplicate source of truth. After successful validation, minimal read-only BOARD improvements may proceed without separate owner approval; no schema change is made now.

## Cross-runtime accountability and coordination

No new agents are created. FRAMEWORK owns the canonical model, consolidation, backlog alignment, BOARD definition, and cross-workstream views. Claude CASINO owns CASINO platform work, local acceptance, `#462`, and shared integration; Claude SLOTS owns Slots; TOOLING owns `#458` isolation, credentials, and portable environments; OpenCode FOOTBALL owns Football and integration. Task Coordinator remains sole board writer and records evidence in existing GitHub records. Equivalent governance, quality, security, and assurance standards apply in every runtime; contribute evidence to `#235` without duplicate evaluation or artificial workloads. No runtime or subscription dependency is created, and the owner is not a relay between runtimes.

**Related records:** owner approval and requirements items `#458`, `#462`, `#298`, `#352`, `#414`, `#348`, `#235`; existing requirements register [`docs/software-factory-requirements-baseline.md`](software-factory-requirements-baseline.md), and lifecycle and review workflows [`workflows/engineering-lifecycle.md`](../workflows/engineering-lifecycle.md) and [`workflows/pr-review-loop.md`](../workflows/pr-review-loop.md).
