# Human Handbook

> **Superseded 25 December 2026.** The operating model described on this page was shut down. It is kept as history and is no longer the entry point. Start at the [Software Factory Operating Guide](../../SOFTWARE-FACTORY-GUIDE.md).

Canonical human entry point for operating `gnovoa-ai-space` / `ai-engineering-playbook`. This handbook summarizes authority, workspace layout, coordinator identity, communication, context and lifecycle, recovery, and security boundaries; the detailed architecture contract is [ADR-0007](../decisions/0007-consolidated-platform-architecture.md). Use placeholders such as `<session-id>`, `<issue-number>`, and `<head-sha>` in examples; never paste secrets, credentials, PII, private board content, or real session IDs into tracked docs or chats.

**Target versus current state:** sections marked as target contracts are design decisions, not claimed implemented runtime capabilities. Automatic recovery, automatic title/lifecycle helper, native cross-coordinator messaging helper, default-deny isolation, and other target items remain unimplemented and are not claimed by this handbook; any persistent runtime change requires separate consolidated owner approval through TOOLING. The Platform Operator migration to native agent ID `platform-operator` (visible identity `TOOLING`) is complete. Canonical marker/validator alignment (PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60)) and project reviewer shell deny (PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61)) were merged by the human code owner; effective runtime configuration was verified after post-merge sync on `40c5157386b23afeb05edc927cbc5f26f8ee7a30` without session disruption. This handbook records target contracts without itself applying runtime changes.

## Software Factory management views

Four permanent, version-controlled views give the owner the overall delivery picture; ownership, update triggers and as-of stamps are in the [Permanent management views](../software-factory-capability-roadmap.md#permanent-management-views) table.

- [Requirements register](../software-factory-requirements-baseline.md)
- [Capability roadmap](../software-factory-capability-roadmap.md)
- [Integrated delivery plan](../software-factory-integrated-delivery-plan.md)
- [Executive delivery status](../software-factory-executive-status.md)

Live, read-only visibility from the owner's terminal: the `BOARD` iTerm2 profile opens `scripts/board-tab.sh`, which clears the screen and refreshes the existing `scripts/board.py` view (open PRs, stream counts, active/blocked board items, WAITING ON YOU, CI, `PARTIAL`/`STALE`) immediately and every 15 minutes in the foreground until interrupted or the tab closes. It starts no daemon, scheduler, state or AI coordinator, and GitHub Projects/PRs remain authoritative; see [Board command](../board-command.md).

**Core-first clarity (2026-12-20):** the immediate priority is a reliable, autonomous, high-quality Software Factory that demonstrably delivers business requirements through named roles with traceability, independent verification and minimal human intervention; the Business Owner retains WHAT/WHY and reserved human boundaries. Agent-facing operational visibility is core. Human-facing visualisation, persistent-inbox/UI/chat and Control Centre presentation (#238, PR #107 P1–P3, Control Centre #192/PR #3) are optional human-facing extensions that consume authoritative records through supported boundaries and are not prerequisites for core framework completion; existing tools such as GitHub Projects, Jira, Slack, Confluence or Control Centre may provide that experience independently. See [Integrated delivery plan](../software-factory-integrated-delivery-plan.md#core-first-strategic-alignment-2026-12-20) and [Capability roadmap](../software-factory-capability-roadmap.md#core-first-classification-taxonomy-2026-12-20).

## Authority model

| Actor | Authority and boundary |
| --- | --- |
| Human code owner | Sets priorities; approves human gates, security waivers, risk acceptance, releases, and governance changes; performs every merge (only the code owner merges per [workflows/pr-review-loop.md](../../workflows/pr-review-loop.md); owner-only merge target pending GitHub technical enforcement; the former delegated merge pilot is retired and changing the boundary requires a new explicit owner decision). Final authority for merge, release, and risk. |
| Project / station coordinator | Single human entry point for its assigned project, station, or workspace; parent-only; owns workflow progression and dispatch; one-level delegation; exclusive coordinator authority. |
| Platform Operator (`TOOLING`) | Global on-demand runtime/tooling role; runtime and configuration operations only; distinct from project/station coordinators; not their parent and never takes over delivery. Current native ID `platform-operator` (migrated from decision-time `tooling-coordinator`). |
| `task-coordinator` | Sole operator of GitHub Projects in `gnovoab/ai-task-board`; coordinators delegate all board reads and writes. |
| Product Manager | Continuously owns product strategy, discovery, customer value, capability completeness, roadmap, journeys, priorities, UX direction, feedback, and readiness recommendations; event-triggered, non-coordinating; no dispatch, board writes, or code edits; human retains priority and release authority. |
| Delivery Manager | Actively owns integrated delivery planning and control: decomposition, competencies and resources, collaborative pre-planning, critical path, parallel execution, dependencies, milestones, replanning, risks/blockers, handover, and outcome verification; non-coordinating; does not dispatch subagents or write the board. |
| Product QA | Independently verifies running integrated products from the customer perspective and provides product acceptance evidence; controlled non-production execution only; does not replace QA Engineer technical regression or SHA-bound/security review; product acceptance does not block unrelated engineering. |
| Specialists | Discovery, design, build, verify, and meta work within their canonical role; reviewers are read-only and never edit, commit, merge, or approve on GitHub. |

- **Exclusive coordinator authority:** no generic `build`, `general`, or orchestrator fallback; specialists do not gain orchestration authority.
- **No routine human operations target:** the human owner focuses on decisions, gates, merge/release, and risk; routine coordination, board operations, and cross-coordinator messaging are delegated, not manually relayed.
- Preserve one-level delegation, SHA-bound independent review, existing security/quality gates, and human authority at all times.

## Three-vertical operating model

- **Continuous parallel verticals:** Engineering; Product Management and Assurance; Infrastructure and Service Reliability run continuously in parallel, not as sequential phases, with explicit ownership, artifact version, dependency, and authority boundaries. Product acceptance does not block unrelated engineering, and operations participates before deployment.
- **Collaborative pre-planning:** participation is proportionate to actual requirements and required planning outputs, includes early Product QA and operations preparation, and resolves conflicts before affected implementation; minor changes do not invoke every specialist.
- **Parallel-first execution:** dependency analysis, critical path, explicit ownership, worktree/interface isolation, admission control, safe concurrent dispatch, event-triggered activation of newly unblocked work, failure isolation, independent verification, bounded consolidation, and context/quota-aware scheduling. Sequential work requires a genuine dependency, safety, security, integration, resource, quota, or context reason; concurrency is not maximised for activity.
- **Competency coverage:** for substantial initiatives only, recorded in the existing planning or Implementation Agreement record, not a tracker.
- **Evidence milestones:** nine logical non-status checkpoints (outcome and problem; requirements and acceptance; design and contract; delivery plan and readiness; implementation and engineering verification; independent review and security; product acceptance; operational readiness and handover; outcome and experience verification) are defined in [engineering-lifecycle](../../workflows/engineering-lifecycle.md). They are not board statuses, fields, labels, or a new tracker.
- **Delivery readiness and handover:** the integrated delivery record references existing plans and evidence, fresh product acceptance evidence, operational readiness, residual risks, and handover; the human owner retains release authority.
- **Product roadmap, capability hierarchy, and visibility governance:** Product Manager owns direction in existing project artifacts; visibility is explicit, with no secrets, PII, or private board content and no external publication without human approval.
- **Authority preserved:** `project-coordinator` retains exclusive dispatch, `task-coordinator` remains sole board operator, Platform Operator (`TOOLING`) remains separate runtime support, and [ADR-0008](../decisions/0008-organisational-roles-and-operating-model.md) records the governance.

## Framework execution guidance (procedural adoption)

- **Minimum effective handoffs (E3):** Keep related research, implementation, developer-owned testing, correction, refactoring, and verification preparation in one coherent implementation context; delegate only for competency, independence, permissions, genuine parallelism, resource constraints, or demonstrated quality, preserving mandatory independent reviewer, QA Engineer, and Product QA responsibilities. Measure with existing proxies and separate role coverage from per-task team size; see [engineering-lifecycle](../../workflows/engineering-lifecycle.md).
- **Integration management (E6):** Delivery Manager owns dependency sequencing, shared-file hot-spot tracking, integration readiness, and merge-order visibility through the coordinator; exact-SHA approvals and clean-merge carry-over rules are unchanged; no merge queue, auto-merge, or branch-protection change is introduced. See [delivery-manager](../../agents/meta/delivery-manager.md) and [PR merge checklist](../pr-merge-checklist.md).
- **Non-interruptive owner communication (E7):** `pending` is the default pull interface; status is derived from authoritative evidence without messaging active workers, and reports consolidate decisions, genuine blockers, verified milestones, and expected next outcomes. Use existing coordinator, Delivery Manager, and read-only Control Centre capabilities; no Foreman agent or new notification infrastructure is added.
- **Governed continuous improvement (E9):** Observed problem → Evidence → Targeted proposal → Representative evaluation → Independent review → Human merge → Operational outcome measurement; existing Process Analyst and focused-retrospective triggers apply; no memory database, autonomous instruction modification, or unreviewed governance change. See [process-analyst](../../agents/meta/process-analyst.md).
- **Native event-driven execution procedure (E4):** The owner-approved E4 event matrix, invariants, and coordinator procedure for native GitHub/OpenCode events are adopted as manual procedural guidance; validation/prototypes are authorised while live event activation remains gated, and manual procedural adoption is interim rather than final autonomous completion. Events never grant scope, permissions, approval, or merge authority; no custom broker, scheduler, daemon, or polling watcher is introduced, and the external event-verification gap and prototype validation are tracked with the Platform Operator and context workstream. See [engineering-lifecycle](../../workflows/engineering-lifecycle.md).

## Canonical workspace layout

```text
ai-engineering-playbook/
  projects/
    .keep
    online-casino/
    task-board-web/
    job-radar/
  stations/
    .keep
    medium-writing/
    cv-writing/
    game-studio/
```

- `projects/` holds software-engineering workspace repositories; `stations/` holds non-engineering/personal station repositories.
- Each project or station is an **independent repository**; the parent framework tracks only canonical directory markers (`projects/.keep`, `stations/.keep`), never workspace contents.
- Existing workspaces and content are preserved; do not relocate, recreate, or overwrite them. Unused workspaces are not created until owner onboarding; `projects/job-radar` and `stations/game-studio` are documented canonical names only until onboarded.
- Current verified state: `projects/online-casino` and `projects/task-board-web` are independent repositories; `stations/medium-writing` is an independent repository; `stations/cv-writing` is an existing empty workspace marker directory. The superseded external `Development/stations` architecture is not used.
- Canonical marker/ignore/manifest/validator alignment was delivered by PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60), merged by the human code owner; this handbook records the canonical layout without itself applying marker, ignore, manifest, or validator changes.

## Coordinator identity and canonical titles

| Canonical title | Workspace |
| --- | --- |
| `FRAMEWORK` | Framework workspace (`ai-engineering-playbook`) |
| `TOOLING` | Platform Operator visible identity |
| `CASINO` | `projects/online-casino` |
| `TASK-BOARD-WEB` | `projects/task-board-web` |
| `JOB-RADAR` | `projects/job-radar` |
| `MEDIUM-WRITING` | `stations/medium-writing` |
| `CV-WRITING` | `stations/cv-writing` |
| `GAME-STUDIO` | `stations/game-studio` |

- All canonical titles are unique and ≤40 characters; format `[A-Z0-9][A-Z0-9._-]*` (uppercase letters, digits, dot, underscore, hyphen). Use an owner-approved alias only when unavoidable; reject collisions.
- `WRITING` and `AI-COUNCIL` are retired and must not be recreated.
- **Target lifecycle contract:** future session creation/onboarding assigns the canonical title automatically through the native session title create/PATCH API; resume, recovery, and authorised rotation preserve or restore it; the native `terminal.title` mechanism displays it; no custom presentation plugin is added.
- **Current state:** automatic title assignment/lifecycle helper is not implemented. Follow the current native/manual procedure until separately approved, and never claim automatic assignment exists.

## Communication and cross-coordinator protocol (target)

- Use only supported native session prompt/API surfaces; no broker, plugin, or custom helper.
- Allowlist verified coordinator identities/targets; verify the exact session ID, workspace, and agent before sending.
- Structured envelope: sender, purpose, task/PR/decision/condition reference, urgency, requested action, scope, idempotency/condition ID.
- Bounded retries and idempotency, duplicate/loop suppression, and quota awareness; no routine human relay.
- Receiver authority, approval gates, and workspace boundaries are unchanged: no approval bypass or cross-workspace mutation.
- Record consequential messages in existing evidence; fail safe to the human owner/TOOLING; no secrets or PII.
- See [ADR-0007 D6](../decisions/0007-consolidated-platform-architecture.md).

## Identity, attach, and resume

- Before messaging, attaching, or resuming, verify the exact session ID, workspace directory, active agent, and canonical title; treat a mismatch as a stop condition and escalate to the human owner/TOOLING.
- Resume from the latest durable checkpoint in existing authoritative evidence (issue/PR/session/handoff), not from memory.
- Never auto-steal stale claims, escalate permissions, or bypass approvals.
- Parent-coordinator interruption: manual human resume from the checkpoint per Package 2; automatic parent recovery is not implemented.

## Context, compaction, and quota interpretation

- Native summary compaction is the default unless verified provider-specific support and portability justify otherwise; no cache warming, new telemetry, or artificial workloads.
- Keep context lean: load the active role, relevant skill/workflow, and scoped files; link evidence instead of restating it.
- Rotation target and safety gate: never rotate on idle alone; verify parent and children are inactive/completed, no pending input/permissions/approvals, authoritative board/PR state is checked, identity is certain, and a checkpoint is present. Minimal successor context target is about 500–1,500 tokens.
- Preserve multi-day quota measurement in [`docs/metrics.md`](../metrics.md); distinguish provider-reported quota, metered/subscription cost, cache, output, reasoning, specialist, recovery, and outcome evidence. Do not infer precise attribution from overlapping sessions.
- **Failed compaction:** treat a known-failing compaction as a stop condition; never retry it in a loop, restart the service, or change provider to work around it. Preserve a checkpoint from authoritative evidence and follow the coordinator procedure.
- **Native-first context lifecycle safety (native procedural capability, not runtime automation):** failed-compaction detection and anti-retry containment; proactive bounded checkpoints; objective continuity from authoritative evidence; context-aware dispatch; bounded callback consolidation; durable specialist evidence references; safe successor creation; exclusive ownership and fencing; idempotent checkpoint delivery; terminal identity and attachment continuity, including attaching the correct successor after a client relaunch; interrupted-recovery reconciliation; rollback; and recovery evidence. Escalate only for genuine integrity or unrecoverable operational decisions. The canonical procedure is in [`agents/meta/project-coordinator.md`](../../agents/meta/project-coordinator.md) (`### Context Lifecycle Safety Procedure (native-first)`). No custom daemon, orchestrator, polling loop, service restart, provider change, automatic recovery, or automatic title repair is implemented or authorised; any runtime mechanism requires separate consolidated owner approval coordinated through Platform Operator (`TOOLING`).
- No new telemetry, cache warming, provider migration, or artificial workload is introduced.

## Recovery and reporting (Package 2 summary)

- Recoverable specialist interruption: the active coordinator revalidates authoritative state and may perform one bounded re-dispatch of the same scoped work.
- Parent-coordinator interruption: manual human resume from the durable checkpoint; autonomous parent recovery is not claimed.
- Temporary provider/quota exhaustion: preserve the checkpoint and suspend; no polling/retry loops or unauthorised provider switching.
- Blocker, permission/authorisation boundary, required approval, conflicting claim, or non-recoverable failure: hard stop and escalate to the human owner.
- Checkpoints reuse existing authoritative issue/PR/session/handoff evidence, capturing task identity/ownership, session/branch/worktree, last verified SHA, gate, completed work/evidence, outstanding findings/next action, board/PR status, and reason where known. No new storage is introduced.
- Reporting uses the existing Decision / Evidence Card in [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md) and the coordinator's `pending` report structure; preserve SHA-bound approvals and existing gates.

## Security, permissions, and isolation

- **Target default-deny:** staged default-deny and explicit external-directory restriction are targets, not current implementation. Permissions are scoped technical controls; human gates, merge/release/risk authority, SHA-bound review, board ownership, and gate preservation are hard policies that still apply regardless of permissions.
- **Reviewer read-only:** all reviewers deny `edit`; `enterprise-reviewer` and global `reviewer` deny `shell`; project `code-reviewer`, `principal-developer`, and `security-reviewer` deny both `edit` and `shell`. The project reviewer shim correction was merged in PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61) and its effective runtime configuration was verified after post-merge sync on `40c5157386b23afeb05edc927cbc5f26f8ee7a30`, preserving enterprise/global restrictions without session disruption. Reviewers never commit, merge, or submit GitHub approvals.
- **Allowlists:** coordinators and subagents use verified allowlisted targets; Platform Operator subagents allow only `implementer`/`reviewer`; no generic fallback or broad delegation.
- **Explicit config inheritance:** global and project `.opencode` profiles resolve explicitly; do not widen permissions through ambiguous inheritance or broad approvals.
- **No weakening:** never weaken, skip, or broadly approve gates, permissions, reviews, or human authority.
- **Runtime change authority:** persistent runtime/configuration/permission changes require one consolidated explicit owner approval coordinated through TOOLING, with effective-config verification, backup/rollback, denied-operation validation, and no active-session disruption.
- See the workspace and agent isolation contract in [ADR-0007](../decisions/0007-consolidated-platform-architecture.md).

## Common tasks and existing documentation

Typical coordinator requests: `"what's next?"`, `"start <slice>"`, and `"review PR <number>"`.

| Need | Where to go |
| --- | --- |
| Run OpenCode, launch a role, manage modes/usage | [`docs/opencode-tutorial.md`](../opencode-tutorial.md) |
| Choose dedicated session vs subagent vs parallel runs | [`docs/using-agents-tutorial.md`](../using-agents-tutorial.md) |
| Measure context, cycle time, outcomes, and limits | [`docs/metrics.md`](../metrics.md) |
| Follow merge checklist and SHA-bound approvals | [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md) |
| Product QA journey assurance and evidence freshness | [`skills/product/product-qa-journey-assurance.md`](../../skills/product/product-qa-journey-assurance.md) |
| JVM performance and observability standards | [`skills/backend/jvm-performance-and-observability.md`](../../skills/backend/jvm-performance-and-observability.md) |
| Organisational roles and operating-model governance | [ADR-0008](../decisions/0008-organisational-roles-and-operating-model.md) |
| Task-board governance and routing | [`docs/project-registry.md`](../project-registry.md) and [ADR-0003](../decisions/0003-task-management-option-d-governance.md) |
| Framework ADR policy and template | [`docs/decisions/README.md`](../decisions/README.md) |
| Role roster and operating policy | [`AGENTS.md`](../../AGENTS.md) |
| Repository map and tutorials | [`README.md`](../../README.md) |
| Platform architecture contract | [ADR-0007](../decisions/0007-consolidated-platform-architecture.md) |
| Coordinator operating boundaries | [`agents/meta/project-coordinator.md`](../../agents/meta/project-coordinator.md) |
