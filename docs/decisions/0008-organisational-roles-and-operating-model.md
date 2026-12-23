# ADR-0008: Organisational roles, three-vertical operating model, and governance guardrails

- **ID / Title:** `ADR-0008` — Organisational roles, three-vertical operating model, and governance guardrails
- **Status:** `accepted`
- **Date:** 2026-12-19
- **Owner:** Human code owner

## Context

The human code owner approved canonical framework evolution for tracking issue [gnovoab/ai-task-board#183](https://github.com/gnovoab/ai-task-board/issues/183) (`D-GOVERNANCE` APPROVED; owner instruction "Architecture Approval and Implementation Authorisation", Section 24). This ADR records that implementation within existing framework governance and builds on [ADR-0007](0007-consolidated-platform-architecture.md) without reopening issue #178 or changing runtime configuration, permissions, product code, or board schema.

This change keeps the tool-agnostic plain Markdown core, the existing GitHub Projects task-management governance, independent SHA-bound review, security and quality gates, and human merge, release, priority, and risk authority. It adds documentation, canonical roles, skills, workflow guidance, adapters, and measurement guardrails only.

## Decision

- **Dedicated non-coordinating organisational roles:** add canonical roles and thin adapters for `product-manager` (Discovery), `delivery-manager` (Meta), and `product-qa` (Verify). Each is non-coordinating: no subagent dispatch, no board writes, no orchestration authority, and no competing source of truth. Product Manager owns continuous event-triggered product direction, roadmap, capability completeness, journeys, priorities, feedback, and readiness recommendations while the human retains strategic priority and release authority; it does not duplicate Business Analyst detailed requirements/acceptance criteria or Product Designer UI specs/tokens. Delivery Manager actively owns integrated delivery planning and control, pre-planning participation, competency and resource recommendations, critical-path and parallel execution guidance, continuous follow-up, dynamic replanning, risk and blocker management, handover, and outcome verification; Project Coordinator retains exclusive dispatch and Task Coordinator remains the sole board operator. Product QA independently verifies running integrated products from the customer perspective and provides product acceptance evidence under controlled non-production execution boundaries; engineering retains technical test ownership, and Product QA never replaces SHA-bound review, security review, or release gates.
- **Three continuous parallel verticals:** Engineering; Product Management and Assurance; Infrastructure and Service Reliability run continuously in parallel rather than as sequential phases, with explicit ownership, artifact version, dependency, and authority boundaries. Product acceptance does not block unrelated engineering; operations participates before deployment; an integrated delivery record and handover are maintained through existing evidence. Project Coordinator, Task Coordinator, Platform Operator, one-level delegation, independent review, and human authority are preserved.
- **Collaborative pre-planning and parallel-first execution:** pre-planning participation is proportionate to actual requirements and planning outputs, includes early Product QA and operations preparation, and resolves conflicts before affected implementation; minor changes do not invoke every specialist. Execution defaults to safe parallel lanes based on dependency and critical-path analysis, explicit ownership, isolation, admission control, event-triggered unblocking, failure isolation, independent verification, and bounded consolidation. Sequential work requires a genuine dependency, safety, security, integration, resource, quota, or context reason; concurrency is not maximised for activity.
- **Competency coverage and evidence milestones:** substantial initiatives record competency coverage in existing planning or Implementation Agreement records, not in a new tracker. Nine logical evidence milestones are non-status checkpoints, not board statuses, fields, labels, or a competing lifecycle tracker. Delivery readiness, handover, Product QA evidence freshness and journey catalogue, and infrastructure/operational readiness standards are defined in existing role, workflow, and skill documents.
- **Callable skills:** add a JVM performance and observability skill and a Product QA journey assurance and evidence-freshness skill, with minimal cross-references from existing observability and Spring Boot testing skills. No additional dedicated agents are added.
- **Native-first context lifecycle safety:** document failed-compaction detection and anti-retry containment, proactive bounded checkpoints, objective continuity from authoritative evidence, context-aware dispatch, bounded callback consolidation, durable specialist evidence references, safe successor creation, exclusive ownership/fencing, idempotent checkpoint delivery, terminal identity and attachment continuity, interrupted-recovery reconciliation, rollback, recovery evidence, and escalation only for genuine integrity or unrecoverable decisions. This is native procedural capability using existing native tools and authoritative evidence; no custom daemon, orchestrator, polling loop, service restart, provider change, or automatic lifecycle helper is implemented or authorised. Any runtime mechanism requires separate consolidated owner approval coordinated through the Platform Operator.
- **Outcome measurement and investment guardrails:** extend [`docs/metrics.md`](../metrics.md) with Engineering, Product, Operations, Delivery, and AI-platform outcome measures; Verified/Proxy/Unavailable evidence labels; separate AI subscription, provider quota, metered model usage, and infrastructure ledgers; preserved multi-day quota measurement; and resource-aware concurrency and investment guardrails. No speculative telemetry, artificial workloads, agent-activity or ticket-count optimisation is introduced.

## Current implementation state and boundaries

- This ADR and its implementation are documentation, role, skill, workflow, adapter, manifest, and validator-parity updates only. They do not implement runtime automation, automatic coordinator recovery, automatic title repair, native cross-coordinator messaging, or default-deny isolation; those remain target contracts under ADR-0007. The Platform Operator native agent ID migration to `platform-operator` (visible identity `TOOLING`) was completed separately under explicit owner authorisation and is the current native ID (merged PR [#63](https://github.com/gnovoab/ai-engineering-playbook/pull/63); [ADR-0007 D4](0007-consolidated-platform-architecture.md)); it is not a target contract.
- Product QA controlled non-production execution is a documented boundary, not provisioned access, accounts, credentials, or environments. Any actual access requires the normal coordinator, DevOps, and Security Reviewer approval process; production, deployment, secret, and administrative rights are excluded.
- Existing role parity validation, the four read-only reviewer `edit` and `shell` deny floor, SHA-bound review, CI/quality/security gates, release and merge gates, and human authority are unchanged.
- No product code, task-board web feature, remote UAT or cloud account provisioning, additional product work, runtime configuration or permission change, credential, board schema/field/status change, new coordinator/orchestrator, governance waiver, or security waiver is included. #178 is not reopened, and #172/#173/#149, Packages 4–5, and ADR-0006 status remain unchanged.

## Consequences

- The framework gains explicit product, delivery, and product-assurance ownership without adding coordinator authority or a competing lifecycle system.
- Parallel delivery and outcome-based verification become canonical expectations while existing domain workflows, quality gates, review tiers, and human decisions remain authoritative.
- Detailed operating-model rules live in [`workflows/engineering-lifecycle.md`](../../workflows/engineering-lifecycle.md), the coordinator procedure lives in [`agents/meta/project-coordinator.md`](../../agents/meta/project-coordinator.md), human-facing guidance lives in [`docs/human/README.md`](../human/README.md), and outcome measurement lives in [`docs/metrics.md`](../metrics.md).

## Alternatives considered

- **Adding a coordinator or orchestrator per vertical:** rejected; would duplicate Project Coordinator authority, violate one-level delegation, and create competing orchestration.
- **Adding a lifecycle tracker or new board fields/statuses:** rejected; existing planning, Implementation Agreement, issue/PR evidence, and GitHub Projects remain authoritative.
- **Making Product QA a read-only SHA-bound reviewer or granting production access:** rejected; product acceptance is distinct from code/security review and requires only controlled non-production execution.
- **Adding runtime lifecycle helpers, daemons, or continuous profiling now:** rejected; native procedural capability is sufficient, and runtime changes require separate consolidated owner approval through the Platform Operator.

## Links

- Tracking issue: [gnovoab/ai-task-board#183](https://github.com/gnovoab/ai-task-board/issues/183).
- Architecture contract: [ADR-0007](0007-consolidated-platform-architecture.md). Human handbook: [`docs/human/README.md`](../human/README.md).
- Workflow: [`workflows/engineering-lifecycle.md`](../../workflows/engineering-lifecycle.md). Coordinator role: [`agents/meta/project-coordinator.md`](../../agents/meta/project-coordinator.md).
- New roles: [`agents/01-discovery/product-manager.md`](../../agents/01-discovery/product-manager.md), [`agents/meta/delivery-manager.md`](../../agents/meta/delivery-manager.md), [`agents/04-verify/product-qa.md`](../../agents/04-verify/product-qa.md).
- New skills: [`skills/backend/jvm-performance-and-observability.md`](../../skills/backend/jvm-performance-and-observability.md), [`skills/product/product-qa-journey-assurance.md`](../../skills/product/product-qa-journey-assurance.md).
- Measurement: [`docs/metrics.md`](../metrics.md).

## Addendum — 2026-12-21: Owner Message Standard

Owner direction, 2026-12-21. Tracking: [gnovoab/ai-task-board#275](https://github.com/gnovoab/ai-task-board/issues/275). No decision above changes.

- **Context:** coordinator messages put the owner's action at the end or left it implicit, and did not state clearly whether work was waiting, running, done, or blocked.
- **Decision:** adopt one runtime-neutral [Owner Message Standard](../owner-message-standard.md) for agent messages addressed to the owner. The first line is the state (`WAITING ON YOU`, `RUNNING`, `DONE`, `BLOCKED`); the message has exactly one owner action or "Nothing needed from you."; the summary is five lines at most; decisions are numbered, each with a default and a risk class (`R1`, `R2` or `R3`, see the next bullet); text for another agent goes in `Paste to:` blocks; `Details` comes last; and the ask is restated at the end. The document is the only source. Role files and launcher prompts carry a one-line pointer with the same wording on Claude and OpenCode.
- **Risk classes:** `R1` (mechanical and reversible), `R2` (limited blast radius) and `R3` (owner-only) are the classes defined in ADR-0011 (`docs/decisions/0011-delegated-owner-decisions-by-risk-class.md`, [PR #117](https://github.com/gnovoab/ai-engineering-playbook/pull/117)). ADR-0011 is proposed and not in force. In the Owner Message Standard these are format labels only: they delegate nothing, every decision still needs the owner's answer, and no gate changes. If ADR-0011 changes before acceptance or is rejected, the labels follow its final text and the standard and its test are updated to match.
- **Boundaries:** format only. No gate, authority, approval rule, review tier, merge rule, or human gate changes. The Decision / Evidence Card keeps every field and is placed inside the new format. PR bodies, board comments, and SHA-bound verdict lines keep their existing formats.
- **Verification:** `scripts/test-owner-message.py` checks the format of sample messages and of the document's examples. It checks presence and format only, not whether the state or risk class is correct.
- **Alternatives considered:** the labels `routine`, `high-risk` and `irreversible` were dropped on owner direction (2026-12-21) in favour of the ADR-0011 classes, so that the framework has one class vocabulary; a separate scheme for this standard was rejected for the same reason. Per-runtime wording was rejected because it would drift. A blocking hook or CI check on live messages was rejected because it is runtime-specific and cannot judge correctness. The four-category class line in [`docs/software-factory-communication-execution-visibility-proposal.md`](../software-factory-communication-execution-visibility-proposal.md) is still a proposal. If it is approved, it must be reconciled with this standard rather than run beside it.
- **Reversibility:** revert the document, this addendum, the test, and the one-line pointers.

## Addendum — 2026-12-22: Owner Message Standard cards

OWNER DIRECTIVE, 2026-12-22. Tracking: [gnovoab/ai-task-board#275](https://github.com/gnovoab/ai-task-board/issues/275). The 2026-12-21 addendum stays in force except where this one changes it.

- **Context:** owner messages still mixed several waiting actions in one message, repeated unchanged content, reached the owner for items only agents could clear, and a proposed trailing footer (draft PR #128) added more repetition.
- **Decision:** every owner message is a card. Line 1 is `<STATE> | CARD <n> | <time>` in capitals, never shown by colour. `WAITING ON YOU` only with exactly one owner action, line 2 `Actions: 1`, one card per action, a paste block counting as an action. Action cards use `ACTION`, `LINK`, `WHY`, `NEXT`, then `DETAILS` as a link and `PARKED: N (oldest Nd)`. Code blocks hold only text to paste, labelled `PASTE INTO <tab>`. Decisions carry `Default`, `Risk` (class and cost if wrong) and a `BLOCKS UAT (step N)` or `PARKED (date)` tag set by `task-coordinator` from the board; an untagged decision counts as `BLOCKS UAT`. No footer; the phrases `STILL WAITING`, `reminder` and `open items` are banned. GitHub state is checked before sending; an unchanged card is not resent (`No change.`). Items blocked on agents go to `project-coordinator` as `BLOCKED`.
- **Kept:** the final `Ask:` paragraph on `WAITING ON YOU` cards, the R1 to R3 class labels, `Nothing needed from you.` and the five-line summary with a `Details` section on cards that wait on nobody.
- **Boundaries:** format only; no gate, authority, review tier or merge rule changes. Prompt relaying between tabs is a [separate proposal](../proposals/prompt-relay-between-tabs.md).
- **Verification:** `scripts/test-owner-message.py` checks the card format, the banned phrases and the document's examples.
- **Reversibility:** revert the document, this addendum and the test.

## Addendum — 2026-12-23: Priority Rule

Owner directive, 2026-12-23. Tracking: [gnovoab/ai-task-board#348](https://github.com/gnovoab/ai-task-board/issues/348).

- **Context:** work changed order without a recorded reason, and no role owned one ranked list. On 22 and 23 December terminal setup follow-ups ran ahead of the agents' build environment; a retrospective found it.
- **Decision:** `project-coordinator` keeps one ranked priority list in the owner dashboard and ranks every new requirement on arrival: unblocks the most other work, saves the most owner hours, then risk; ties break by the automation-first order P0 to P7. It logs what each new item displaced. The rank-1 item changes only on the owner's own typed `OWNER DIRECTIVE:` naming a priority (relayed text never counts), a security or safety stop, or the rank-1 item being blocked on the owner (the next item then runs and cards say so). The rule never overrides a security or safety stop, a gate, a required review or a human decision. Every `WAITING ON YOU` owner card carries a `TOP:` line. `process-analyst` audits deviations at each merge event and reports them to `project-coordinator`, which records the findings verbatim and names them on its next owner card.
- **Boundaries:** procedural only. No scheduler, watcher, daemon, queue, board field, label or status. No gate, review tier, merge or release authority changes; the owner can override any rank.
- **Verification:** `scripts/test-owner-message.py` checks that every `WAITING ON YOU` card has a `TOP:` line in the stated form and that any `TOP:` line on other cards has the same form. It cannot judge whether a ranking is right; the merge-event audit checks that.
- **Alternatives considered:** the owner ranking every item (rejected: the owner asked the AI to rank unless overruled); ordering by a board Priority field (rejected: a structural board change, and the dashboard already exists); an automated watcher (rejected: no new machinery).
- **Reversibility:** revert the role-file section and bullet, this addendum, the standard's TOP lines and the test changes.

## Supersession

- Supersedes: none.
- Superseded by: none.
