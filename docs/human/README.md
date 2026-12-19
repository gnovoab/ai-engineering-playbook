# Human Handbook

Canonical human entry point for operating `gnovoa-ai-space` / `ai-engineering-playbook`. This handbook summarizes authority, workspace layout, coordinator identity, communication, context and lifecycle, recovery, and security boundaries; the detailed architecture contract is [ADR-0007](../decisions/0007-consolidated-platform-architecture.md). Use placeholders such as `<session-id>`, `<issue-number>`, and `<head-sha>` in examples; never paste secrets, credentials, PII, private board content, or real session IDs into tracked docs or chats.

**Target versus current state:** sections marked as target contracts are design decisions, not claimed implemented runtime capabilities. Automatic recovery, automatic title/lifecycle helper, native cross-coordinator messaging helper, default-deny isolation, and other target items remain unimplemented and are not claimed by this handbook; any persistent runtime change requires separate consolidated owner approval through TOOLING. The Platform Operator migration to native agent ID `platform-operator` (visible identity `TOOLING`) is complete. Canonical marker/validator alignment (PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60)) and project reviewer shell deny (PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61)) were merged by the human code owner; effective runtime configuration was verified after post-merge sync on `40c5157386b23afeb05edc927cbc5f26f8ee7a30` without session disruption. This handbook records target contracts without itself applying runtime changes.

## Authority model

| Actor | Authority and boundary |
| --- | --- |
| Human code owner | Sets priorities; approves human gates, security waivers, risk acceptance, releases, and governance changes; performs every merge. Final authority for merge, release, and risk. |
| Project / station coordinator | Single human entry point for its assigned project, station, or workspace; parent-only; owns workflow progression and dispatch; one-level delegation; exclusive coordinator authority. |
| Platform Operator (`TOOLING`) | Global on-demand runtime/tooling role; runtime and configuration operations only; distinct from project/station coordinators; not their parent and never takes over delivery. Current native ID `platform-operator` (migrated from decision-time `tooling-coordinator`). |
| `task-coordinator` | Sole operator of GitHub Projects in `gnovoab/ai-task-board`; coordinators delegate all board reads and writes. |
| Specialists | Discovery, design, build, verify, and meta work within their canonical role; reviewers are read-only and never edit, commit, merge, or approve on GitHub. |

- **Exclusive coordinator authority:** no generic `build`, `general`, or orchestrator fallback; specialists do not gain orchestration authority.
- **No routine human operations target:** the human owner focuses on decisions, gates, merge/release, and risk; routine coordination, board operations, and cross-coordinator messaging are delegated, not manually relayed.
- Preserve one-level delegation, SHA-bound independent review, existing security/quality gates, and human authority at all times.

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
| Measure context, cycle time, and limits | [`docs/metrics.md`](../metrics.md) |
| Follow merge checklist and SHA-bound approvals | [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md) |
| Task-board governance and routing | [`docs/project-registry.md`](../project-registry.md) and [ADR-0003](../decisions/0003-task-management-option-d-governance.md) |
| Framework ADR policy and template | [`docs/decisions/README.md`](../decisions/README.md) |
| Role roster and operating policy | [`AGENTS.md`](../../AGENTS.md) |
| Repository map and tutorials | [`README.md`](../../README.md) |
| Platform architecture contract | [ADR-0007](../decisions/0007-consolidated-platform-architecture.md) |
| Coordinator operating boundaries | [`agents/meta/project-coordinator.md`](../../agents/meta/project-coordinator.md) |
