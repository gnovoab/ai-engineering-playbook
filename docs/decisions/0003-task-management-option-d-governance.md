# ADR-0003: Task-management Option D architecture, routing and scope-based coordination

- **ID / Title:** `ADR-0003` — Task-management Option D architecture, routing and scope-based coordination
- **Status:** `accepted`
- **Date:** 2026-12-17
- **Owner:** Human code owner

## Context

The accepted [Task Management Architecture Reassessment](../task-management-architecture-reassessment.md) evaluated the Stage 1A execution incident: a requested global workspace-wide maintenance window and single-mutator approach proved unenforceable across concurrent independent project sessions, and the accepted 111-operation manifest became stale before execution. The reassessment recommended Option D: retain the shared boards and native GitHub Projects visibility, adopt project-scoped coordination and scope-based concurrency safeguards, keep the central issue repository, and suspend custom `task-board-web` development. The code owner accepted Option D. Completed Stage 0 governance and historical decisions are preserved and are not reopened.

## Decision

- **Option D accepted architecture:** Retain board `#3` “Software Engineering Projects” for software engineering projects and board `#4` “workspace tasks” for workspace tasks. Native GitHub Projects views are the primary human-facing interface. Retain the central `gnovoab/ai-task-board` issue repository. Suspend custom `task-board-web` development per `ADR-0004`. Do not create separate boards for Slots, Football or Tennis; reconsider independent project boards only when demonstrated operational independence, access-control requirements, repository ownership or maintenance boundaries justify them.
- **Project boundaries and deterministic routing:** `online-casino` is one project boundary; Slots, Football and Tennis are domains/workstreams within Online Casino. Route `task-board-web` tasks to board `#4` as workspace work. Framework evolution, task-management evolution and cross-project work remain on board `#4`. Future independent software engineering projects use board `#3` unless a separately approved architecture decision establishes otherwise. The canonical minimal deterministic project registry is `docs/project-registry.md`; each task has one authoritative board for its task-management fields. Preserve `task-coordinator` as sole board operator, `project-coordinator` as the parent orchestration entry point, one-level delegation, and existing human decision, merge and release authority.
- **Live configuration compatibility and activation dependencies:** Do not immediately rename, remove or consolidate existing `Project` options or legacy labels. Preserve workstream visibility, existing task associations and active coordinator routing until configuration-change implications are verified and explicitly approved. Governance establishes target routing while remaining compatible with live configuration and documents configuration-dependent activation dependencies: existing `slots`, `football` and `tennis` values and the `task-board-web` board `#3` option are preserved for now; new `task-board-web` tasks route to `#4` per approved target routing; existing task associations are preserved until coordinated migration approval.
- **Scope-based concurrency governance:** Use scope-based claims with `project:<name>` or `workspace` and explicit session/worktree identification where available. Do not automatically steal stale or interrupted claims. Revalidate the pre-image before mutations, use small scope-local maintenance batches, verify after mutation, and check idempotent retries. Remove workspace-wide maintenance-window reliance for routine project work. Routine individual task creation, updates, issue-body changes, comments, status transitions and closures remain authorised via `task-coordinator` under existing lifecycle rules and do not automatically require workspace-wide exclusivity. Shared structural changes and bulk maintenance affecting fields, options, views, workflows, labels or multiple project scopes require human-owner acknowledgement, appropriate scoped exclusivity and rollback evidence. Cooperative claims are accepted as the initial model and are not atomic locks. Distinguish architectural isolation, workflow-enforced authority and technically enforced concurrency. Do not introduce a database, distributed lock, message broker or new coordination infrastructure without demonstrated requirement.
- **Preserved ADR-0001 decisions:** ADR-0001’s other decisions not changed by Option D remain in force and are carried forward—source-of-truth roles, board/fields/no-new-custom-fields rules, issue-body ownership and durable structure, blocker/completion/non-completion semantics, and human authority—while ADR-0001 is marked superseded historically; its historical decision body is preserved unchanged.
- **Stage 1A disposition and revised implementation roadmap:** Retire the stale 111-operation manifest from the active execution roadmap; do not execute or replay it and do not assume the proposed 107-operation reduction is valid. Preserve the original manifest, archive, recovered proposal and reconciliation evidence, and the completed Stage 0 governance and historical decisions. Defer bulk closed-history backfill, legacy label cleanup and closed-body cleanup. Do not reverse legitimate engineering progress. Future active-task hygiene requires fresh authoritative evidence, small project-scoped batches and separate explicit authorisation; no active-task cleanup is authorised by this ADR, and the previous Stage 1A maintenance window is cancelled. Revised sequencing: Stage 0 original governance remains completed and preserved, not reopened or repeated; Revised Stage 1 governance and routing simplification (this amendment) supersedes the original Stage 1A execution approach; Stage 2 native operational visibility is prioritised independently of Stage 1B webapp correctness, with a configuration plan under authorisation and actual live Project configuration changes requiring separate explicit human approval; Stage 3 targeted hygiene and minimal traceability remain only as justified and deferred; webapp evolution/Stage 1B is suspended and removed from the active implementation roadmap, with speculative automation, custom portfolio aggregation, webapp API enrichment and token-scope expansion deferred. Update the active roadmap without rewriting historical proposals or approval evidence.

## Alternatives considered

- **Option A — shared board with global maintenance:** rejected; the Stage 1A incident showed workspace-wide pauses and single-mutator assumptions are not operationally enforceable and still fail to guarantee exclusivity.
- **Option B/C — independent project boards, with or without optional aggregation:** rejected as premature; they add fields, options, views, workflows, routing and maintenance overhead while leaving shared repository, identity, comment, closure and same-project concurrency risks intact, and current project boundaries do not justify them.
- **Option D — shared boards, native views, scope-based coordination in this ADR:** chosen; lowest architectural and maintenance cost with a clean future trigger for independent boards.
- **Project-local issue repositories:** rejected now; central issues preserve numbers, links, comments, claims and cross-project history without a demonstrated access or retention boundary.
- **Workspace-wide exclusivity for routine work:** rejected; routine project updates use scope-based coordination only. Cooperative claims are explicitly not atomic locks and shared structural or bulk changes require owner-acknowledged scoped exclusivity.

## Consequences

- Governance and agent/workflow routing documentation reflect Option D without changing live board configuration, `Project` options, views, workflows, labels or item associations.
- The stale Stage 1A manifest is retired from active execution; no cleanup, backfill or label removal occurs under this decision.
- `ADR-0001` is superseded by this ADR for the board model, routing and concurrency governance it replaces; its historical decision body is preserved.
- Stage 2 native view configuration requires a separate plan and explicit human approval before any live Project configuration change; Stage 1B remains suspended per `ADR-0004`.

## Links

- Board issue and PR: [gnovoab/ai-task-board#136](https://github.com/gnovoab/ai-task-board/issues/136); governance amendment PR opened from branch docs/task-management-governance-option-d.
- Related ADRs or specs: `ADR-0001`, `ADR-0002`, `ADR-0004`; [Task Management Architecture Reassessment](../task-management-architecture-reassessment.md).

## Supersession

- Supersedes: `ADR-0001`.
- Superseded by: none.
