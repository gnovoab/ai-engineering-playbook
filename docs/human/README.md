# Human Handbook

Canonical human entry point for operating `gnovoa-ai-space` / `ai-engineering-playbook`. This handbook summarizes quick start and who to ask, authority, workspace layout, coordinator identity, operational visibility, Human Assurance state, communication, context and lifecycle, recovery, and security boundaries; the detailed architecture contract is [ADR-0007](../decisions/0007-consolidated-platform-architecture.md). Use placeholders such as `<session-id>`, `<issue-number>`, and `<head-sha>` in examples; never paste secrets, credentials, PII, private board content, or real session IDs into tracked docs or chats.

**Target versus current state:** sections marked as target contracts are design decisions, not claimed implemented runtime capabilities. Automatic recovery, automatic title/lifecycle helper, native cross-coordinator messaging helper, default-deny isolation, and other target items remain unimplemented and are not claimed by this handbook; any persistent runtime change requires separate consolidated owner approval through TOOLING. The Platform Operator migration to native agent ID `platform-operator` (visible identity `TOOLING`) is complete. Canonical marker/validator alignment (PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60)) and project reviewer shell deny (PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61)) were merged by the human code owner; effective runtime configuration was verified after post-merge sync on `40c5157386b23afeb05edc927cbc5f26f8ee7a30` without session disruption. The dated rows under `## Current capability status` below are the snapshot for this revision; when another section and that table disagree on delivery status, the table's status labels control. This handbook records target contracts without itself applying runtime changes.

> **Operational verification:** Operational instructions verified by TOOLING on 2026-12-19 (read-only runtime verification). Client-dependent behaviours — interactive `/usage` rendering, session-picker keybindings, notification delivery, and client-specific terminal behaviour — were not audited and remain owner-local TUI/client caveats; repository state facts cite merged PRs/ADRs or local files.

## Authority model

| Actor | Authority and boundary |
| --- | --- |
| Human code owner | Sets priorities; approves human gates, security waivers, risk acceptance, releases, and governance changes; performs every merge. Final authority for merge, release, and risk. |
| Project / station coordinator | Single human entry point for its assigned project, station, or workspace; parent-only; owns workflow progression and dispatch; one-level delegation; exclusive coordinator authority. |
| Platform Operator (`TOOLING`) | Global on-demand runtime/tooling role; runtime and configuration operations only; distinct from project/station coordinators; not their parent and never takes over delivery. Current native ID `platform-operator` (migrated from decision-time `tooling-coordinator`). Also the owner's operational information point for runtime/tooling; see below. |
| `task-coordinator` | Sole operator of GitHub Projects in `gnovoab/ai-task-board`; coordinators delegate all board reads and writes. |
| Product Manager | Continuously owns product strategy, discovery, customer value, capability completeness, roadmap, journeys, priorities, UX direction, feedback, and readiness recommendations; event-triggered, non-coordinating; no dispatch, board writes, or code edits; human retains priority and release authority. |
| Delivery Manager | Actively owns integrated delivery planning and control: decomposition, competencies and resources, collaborative pre-planning, critical path, parallel execution, dependencies, milestones, replanning, risks/blockers, handover, and outcome verification; non-coordinating; does not dispatch subagents or write the board. |
| Product QA | Independently verifies running integrated products from the customer perspective and provides product acceptance evidence; controlled non-production execution only; does not replace QA Engineer technical regression or SHA-bound/security review; product acceptance does not block unrelated engineering. |
| Specialists | Discovery, design, build, verify, and meta work within their canonical role; reviewers are read-only and never edit, commit, merge, or approve on GitHub. |

- **Exclusive coordinator authority:** no generic `build`, `general`, or orchestrator fallback; specialists do not gain orchestration authority.
- **No routine human operations target:** the human owner focuses on decisions, gates, merge/release, and risk; routine coordination, board operations, and cross-coordinator messaging are delegated, not manually relayed.
- Preserve one-level delegation, SHA-bound independent review, existing security/quality gates, and human authority at all times.

## Quick start and daily operation

1. **Choose the session.** Work on the framework/workspace with the `FRAMEWORK` coordinator; work on an onboarded project with its own coordinator (such as `CASINO` or `TASK-BOARD-WEB`, and `JOB-RADAR` once onboarded) and on an onboarded station with its station coordinator (such as `MEDIUM-WRITING` or `CV-WRITING`, and `GAME-STUDIO` once onboarded). Start or attach from the repository root as described in [README.md](../../README.md) and [`docs/opencode-tutorial.md`](../opencode-tutorial.md); for example `scripts/coordinate.sh workspace` or `scripts/coordinate.sh <project>`. Before attaching or resuming, verify the exact session ID, workspace, active agent, and canonical title read-only; never rely on the title alone, and never pass an unverified or missing ID to `opencode --session <id>` because the CLI can create a new session when the ID does not exist. Use the `TOOLING` session for runtime, configuration, provider/quota, session-health, incident, and recovery operations. Do not open a parent folder or create a fallback generic coordinator.
2. **Ask for the pull briefing first.** In the workspace coordinator say `"Give me the pending report and the next recommended action."` It consolidates what needs your decision or merge, what is running, idle lanes with ready next work, and the blocked chain from authoritative evidence without messaging active workers. `"What's next?"` asks `task-coordinator` for the current board view.
3. **State the request in plain language.** Give the workspace, desired outcome, constraints, and whether you are asking, approving, or exploring. The coordinator dispatches through one-level delegation and stops at human gates; you do not need to name a specialist unless you want to.
4. **Decide at gates using evidence.** Read the Decision / Evidence Card and its linked evidence, confirm the exact head SHA, green checks, and current SHA-bound approval comments using [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md), then decide or merge yourself. Agents never merge, and you retain priority, release, security-waiver, and risk-acceptance authority.
5. **Keep work on the board.** Ask the coordinator to capture follow-ups and outcomes through `task-coordinator`; do not treat chat, PR bodies, or a session note as a tracker. Native GitHub Projects views in `gnovoab/ai-task-board` are the authoritative live task view, with the read-only Control Centre as complementary derived visibility once authorised and accepted.
6. **Escalate runtime problems to TOOLING on request.** Runtime/service health; session identity, execution state, attachment, and exact-ID resolution; terminal-detachment/session incident diagnosis and recovery within approved procedure; OpenCode install, config, plugin, provider, routing, and availability status; read-only model-catalog/quota/cost visibility; notifications/tooling integrations; local AI infrastructure; rollback/effective-runtime verification support; and operational support for coordinator runtime requests go to TOOLING. TOOLING has no daemon, polling monitor, dashboard, autonomous notification, or background alerting (existing client/plugin notifications are not a monitoring service): initiate in the native TOOLING session/terminal (`OC | TOOLING`) or have the workspace coordinator route the runtime request. Roadmap, workstreams, priorities, blockers, task ownership, pending dispatch, delivery decisions, approvals, and board state stay with the workspace coordinator and `task-coordinator`.

## Who to ask for common requests

Talk to your workspace coordinator for delivery, product, and governance requests; it is the exclusive single entry point and routes specialists through one-level delegation. Talk directly to `TOOLING` for runtime/tooling operations and operational information; TOOLING is not the owner of roadmap, workstreams, priorities, blockers, task ownership, pending dispatch, delivery decisions, approvals, or board state. Ask through the coordinator when you want a non-coordinating role (`product-manager`, `delivery-manager`, `product-qa`, `task-coordinator`) to contribute; never ask a specialist to bypass the coordinator, write the board directly, or merge.

| Request | Who to approach | Example prompt |
| --- | --- | --- |
| Framework/workspace status, next work, or gate decisions | `FRAMEWORK` `project-coordinator` | `"What's next for the framework workspace? Give me the pending report and Decision / Evidence Cards for gate-ready PRs."` |
| Project or station delivery | Matching workspace coordinator for an onboarded workspace (for example `CASINO`, `TASK-BOARD-WEB`, `MEDIUM-WRITING`, `CV-WRITING`; `JOB-RADAR` and `GAME-STUDIO` once onboarded) | `"Start the next authorised slice for this workspace on its own branch, and show the Decision / Evidence Card before the gate."` |
| Capture a follow-up or reprioritise work | Workspace coordinator → `task-coordinator` | `"Add this as a follow-up on the board with acceptance criteria and a proposed owner; don't open a PR yet."` |
| Roadmap progress, capability gaps, or product priority recommendation | Workspace coordinator → `product-manager` | `"Ask the product-manager for current roadmap progress, capability gaps, and the next priority recommendation; I retain priority and release authority."` |
| Active workstreams, critical path, blockers, or merge order | Workspace coordinator → `delivery-manager` | `"Ask the delivery-manager for active workstreams, the critical path, blockers, and recommended merge order across parallel lanes."` |
| Customer-perspective product acceptance | Workspace coordinator → `product-qa` | `"Ask product-qa to verify journey <journey-id> in the controlled non-production environment and record fresh evidence bound to the artifact and environment."` |
| Runtime/service health, session identity/attachment/exact-ID resolution, config/plugin/provider/routing/availability, read-only quota/cost visibility, notifications/tooling integrations, local AI infrastructure, rollback/effective-runtime verification, or recovery coordination | `TOOLING` (`platform-operator`), initiated in the native TOOLING session/terminal (`OC \| TOOLING`) or via coordinator runtime request | `"TOOLING, check runtime/service health and exact session identity for <session-id> read-only; report quota/provider availability; do not change configuration, restart shared services, or create/delete/rotate sessions without my approval."` |
| Merge, release, risk acceptance, or security waiver | You (human code owner), using coordinator evidence | `"Present the Decision / Evidence Card for PR <number> at <head-sha>; confirm green checks and current required approvals."` Then decide or merge yourself. |
| Governance or playbook change | Workspace coordinator → owning specialist (`playbook-curator`, `process-analyst`, or role owner) | `"Propose the minimal playbook change for this finding and wait for my approval before editing agents/, skills/, workflows/, or AGENTS.md."` |

## Current capability status

Status reflects the repository at this revision (2026-12-19), the owner-recorded state, and TOOLING read-only runtime verification on 2026-12-19; verify live runtime and board state before acting. A merged repository change is not automatically an effective runtime capability.

| Capability | Status | Evidence / boundary |
| --- | --- | --- |
| Organisational roles and three-vertical operating model | **Verified current** | ADR-0008 and merged governance PR #64 add non-coordinating `product-manager`, `delivery-manager`, and `product-qa` roles, skills, and workflow guidance; no new coordinator authority. |
| Platform Operator identity | **Verified current** | Active global on-demand role, visible identity `TOOLING`, current native agent ID `platform-operator`; migration complete under ADR-0007 D4; distinct from project/station coordinators and not their parent. |
| Workspace markers, reviewer permissions, and new-role profiles | **Verified repository baseline; shared runtime adoption pending** | Marker/validator alignment PR #60 and project reviewer `shell` deny PR #61 merged; PR #61 effective runtime configuration was verified at `40c5157386b23afeb05edc927cbc5f26f8ee7a30`. PR #69 canonical profiles are merged on `main` at `688b4d4`, but at verification time the active local checkout was still older (`d1c1a5f` behind `origin/main`), so active shared-runtime adoption and effective config are not assumed; effective-runtime verification and adoption remain separately gated. |
| Declarative workflow pilot E1 and E5 | **Verified current** | E1 workflow contracts/validator (PR #67) and E5 deterministic evaluation fixtures/rubric (PR #66) are merged. |
| Execution guidance E3/E4/E6/E7/E9 | **Authorised, pending human merge** | PR #77 is merge-ready/pending; adoption is manual and procedural, live E4 activation remains gated, and it is not effective on `main` until merged. |
| E2 component index and reference product overlay | **Drafted, pending normal review and merge** | Branch work adds the schema/validator/fixtures and reference overlay; not merged on `main` at this revision and no runtime effect. |
| Context-lifecycle PRs #70–#76 | **Held for Human Assurance pilot** | Not merged on `main` at this revision. Native-first procedural guidance and Package 2 manual parent resume remain; no automatic lifecycle helper or parent recovery is claimed. |
| `task-board-web` Control Centre | **R0 open/unmerged preview; M1 pending/not implemented; M2/M3 separately gated** | `gnovoab/task-board-web` PR #2 is open/unmerged at head `8d9f46e6cde71ddf07c11822f3abf222343e8256`; Vercel project is Hobby/active with Deployment Protection enabled (all deployments, 0 automation bypass secrets), preview READY at that head and Vercel status success. The restored preview is **not production activation**. ADR-0009 permits R0 and M1 only after R0 acceptance and required merges; M2/M3 require separate approval. Native GitHub Projects remain primary; derived read-only is not source of truth; no competing writable tracker, write-back, local database/read model, webhook receiver, scheduled snapshot, or sensitive runtime telemetry. |
| Human Assurance and independent assurance | **Current pilot running; permanent reviewer implementation approved/in progress (role not yet available); external assurance not established** | Active internal pilot uses the existing `enterprise-reviewer` role with a session-level `opencode-go/kimi-k3.1-pro#max` override (child of FRAMEWORK, running); default `enterprise-reviewer` model remains `opencode-go/deepseek-v4.1-flash`. Dedicated permanent internal Human Assurance Reviewer implementation is approved and in progress against the target architecture, but the dedicated role/agent is not yet implemented or available; external independent assurance is not implemented and no provider is configured. |
| Owner merge execution model | **Verified current: owner performs individual merges; delegated execution is proposed only, not approved or active** | Human owner retains merge/release/risk authority and performs every merge after required reviews/checks; no automatic merge or delegated merge authority exists. See `## Proposed delegated execution model — not active pending owner approval` below. |
| Target-only platform items | **Target / future proposal** | Automatic title/lifecycle helper, automatic parent recovery, native cross-coordinator messaging, default-deny isolation, and broader external-directory restriction remain target contracts (ADR-0007). M2/M3 Control Centre capabilities, external assurance, and any new telemetry or aggregation are future proposals requiring separate owner approval. |

## Platform Operator (TOOLING) as operational information point

- **Verified current role:** active global on-demand Platform Operator, visible identity `TOOLING`, current native agent ID `platform-operator`. It is distinct from project/station coordinators, is not their parent, and never takes over delivery. Its owner-facing scope covers runtime/service health; session identity, execution state, attachment, and exact-ID resolution; terminal-detachment/session incident diagnosis and recovery within approved procedure; OpenCode install, config, plugin, provider, routing, and availability status; read-only model-catalog/quota/cost visibility; notifications/tooling integrations; local AI infrastructure; rollback/effective-runtime verification support; and operational support for coordinator runtime requests.
- **Owner access is on demand:** the owner initiates in the native TOOLING session/terminal (`OC | TOOLING`) or the workspace coordinator routes a runtime request. There is no TOOLING daemon, polling monitor, dashboard, autonomous notification, or background alerting; existing client/plugin notifications are not a monitoring service.
- **Not TOOLING authority:** roadmap, workstreams, priorities, blockers, task ownership, pending dispatch, delivery decisions, approvals, and board state belong to the project coordinator (exclusive delivery) and `task-coordinator` (sole board operator). GitHub Projects in `gnovoab/ai-task-board` remains authoritative, and derived read-only Control Centre views remain complementary. TOOLING reports and coordinates runtime operations but does not dispatch delivery work, approve gates, or self-authorise changes; operational visibility is not centralised delivery orchestration.
- **Runtime changes and recovery:** TOOLING safe actions are read-only diagnosis, exact-ID terminal restoration for a healthy session, evidence preservation, rollback preparation, and coordinator coordination. Owner or separate approval is required for shared-service restart, interrupting sessions, creating/deleting/rotating sessions, config/permission/plugin changes, provider changes, and cost. Persistent runtime, configuration, permission, provider, or telemetry changes require one consolidated explicit owner approval coordinated through TOOLING, with effective-config verification, backup/rollback, denied-operation validation, and no active-session disruption. For interrupted sessions TOOLING helps verify identity, attach/resume, compaction health, and recovery evidence; Package 2 manual parent resume and the recovery matrix still apply, and automatic recovery is not implemented.

## Owner visibility: roadmap, workstreams, blockers, decisions, costs, quota

Ask the workspace coordinator for delivery and product visibility; ask TOOLING for runtime and operational visibility. GitHub Projects in `gnovoab/ai-task-board` remains authoritative for live task state and `task-coordinator` remains its sole operator; derived views never become a writable tracker.

| Information need | Authoritative source or route | How the owner gets it |
| --- | --- | --- |
| Roadmap progress, capability completeness, priorities | Product Manager through the workspace coordinator; existing project artifacts | Ask `"Ask the product-manager for roadmap progress and the top capability gaps."` Product Manager recommends; you retain priority and release authority. |
| Active workstreams, dependencies, critical path, merge order | Delivery Manager through the coordinator; coordinator `pending` report | Ask `"Ask the delivery-manager for active workstreams and the critical path."` `pending` reports Running now, Idle lanes + ready next, and the Blocked chain. |
| Blockers and dependencies | Board `Status = Blocked` plus blocker-link comment via `task-coordinator`; `pending` Blocked chain | Ask the coordinator `"What is blocked, who owns each blocker, and what is the next step?"` Critical path is manual; ordinary sequencing links are not blockers. |
| Board state, ownership, priority | Native GitHub Projects views in `gnovoab/ai-task-board` (primary human interface); routed through the coordinator to `task-coordinator` | Use native views or ask `"What's next?"`; keep board content private out of tracked docs. `Owner` is the authoritative ownership field. |
| Decisions, approvals, and gates | Coordinator `pending` "Yours to decide/merge"; Decision / Evidence Card; PR comments; board records | Verify the exact head SHA and SHA-bound comments (`Code Reviewer: APPROVED @ <head-sha>`, plus `Principal Developer: APPROVED @ <head-sha>` when Tier 2 applies) with [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md). |
| Verification and review history | PR checks, comments and commits; [`docs/metrics.md`](../metrics.md) read-only recipes | Treat timestamps and counts as Proxy evidence and missing attribution as Unavailable; never present a Proxy as Verified. |
| Costs, quota, and budgets | [`docs/opencode-tutorial.md`](../opencode-tutorial.md) (`/credit`, `/usage`), [`.opencode/budget.json`](../../.opencode/budget.json), [`docs/metrics.md`](../metrics.md) ledgers, TOOLING for read-only model-catalog/quota/cost visibility and provider availability | `/credit` is a heuristic account-level OpenRouter/free/OpenCode-Go-status check and **does not measure Go usage**; `/usage` is the documented manual TUI Go meter (interactive rendering is client-dependent and was not audited). A read-only quota view shows OpenCode Go 5-hour/weekly/monthly windows and provider availability; numeric OpenRouter/OpenAI/Google balances are not visible through that read-only output. `opencode stats` reports aggregate project/day windows and cannot attribute overlapping sessions to tasks or agents. Local budget config is a soft planning guardrail, not a billing hard cap; provider-side billing caps are the only hard enforcement. Keep AI subscription, provider quota/credit, metered model usage, and infrastructure ledgers separate and never sum or net them; per-agent/task/PR attribution is Unavailable; never expose secrets/tokens. |
| Product acceptance and release readiness | Product QA evidence via the coordinator; release workflow and the nine evidence milestones in [`workflows/engineering-lifecycle.md`](../../workflows/engineering-lifecycle.md) with DevOps participation | Product QA verifies from the customer perspective in controlled non-production environments and does not block unrelated engineering; you retain release authority. |
| Session health, incidents, recovery | `TOOLING`; checkpoints in existing issue/PR/handoff evidence; Package 2 recovery matrix | Ask TOOLING in its session/terminal for runtime/service health, exact session identity/execution/attachment state, incident diagnosis, and recovery coordination. Read-only owner checks include the native session/terminal view, `opencode service status`, `opencode api get /api/info`, `/api/session/active`, `/api/session/<id>`, and native session picker/terminal titles; healthy terminal detachment can be restored by exact-ID reattachment without a successor, while failed parent sessions require the coordinator recovery/rotation gate. Manual parent resume applies and automatic recovery is not implemented. |

### Control Centre progressive role

- **Current:** native GitHub Projects views, coordinator `pending`, and read-only terminal/`gh`/metrics queries remain the source of routine status gathering. In `gnovoab/task-board-web`, R0 PR #2 is open/unmerged at head `8d9f46e6cde71ddf07c11822f3abf222343e8256`; the Vercel project is Hobby/active with Deployment Protection enabled (all deployments, 0 automation bypass secrets), preview READY at that head, and Vercel status success. The restored preview is **not production activation**. M1 read-only Control Centre is pending/not implemented; [ADR-0009](../decisions/0009-control-centre-read-only-evolution.md) permits R0 and M1 only after R0 acceptance and required merges, with M2/M3 separately gated.
- **Progressive role:** within the bounded R0/M1 scope, the Control Centre is intended to replace routine terminal-based information gathering for read-only GitHub-derived visibility (board and PR state, SHA-bound approvals, workstreams, blockers) without becoming a competing tracker. It remains derived visibility only: no write path, write-back, local database/read model, webhook receiver, scheduled snapshot, in-app auth/RBAC, token-scope expansion, or sensitive runtime telemetry. GitHub remains authoritative and the Control Centre is complementary, not primary.
- **Boundaries and until then:** the Control Centre does not replace coordinator dispatch, `task-coordinator` board ownership, human merge/release authority, or TOOLING runtime operations, and its security/exposure limits stay as recorded in [ADR-0002](../decisions/0002-task-board-web-read-only-architecture.md) and [ADR-0009](../decisions/0009-control-centre-read-only-evolution.md). Until R0 acceptance and M1 implementation/acceptance, use the current coordinator/board/PR/TOOLING routes above and do not claim M1 or later scope is live; a restored R0 preview does not activate production.

## Human Assurance and independent assurance

- **Current pilot:** an active internal Human Assurance pilot is running on the context-lifecycle PRs #70–#76 using the existing `enterprise-reviewer` role with a session-level `opencode-go/kimi-k3.1-pro#max` model override (child of FRAMEWORK, running); the default `enterprise-reviewer` model remains `opencode-go/deepseek-v4.1-flash`. This is a temporary pilot arrangement, not a permanent deployed role, new gate, or new source of truth; the witness uses existing evidence and reporting channels, and the pilot is not a replacement for required reviewers, security gates, or human authority.
- **Dedicated permanent internal Human Assurance Reviewer (implementation approved/in progress; target not yet available):** a permanent dedicated internal reviewer role/agent is target architecture and its implementation is approved and in progress, but the dedicated role/agent is not yet implemented or available, so do not assume it exists or invoke it. No new agent, skill, workflow, or permission profile is created by this handbook; design and implementation require separate owner approval, independent review, and adapter/validator parity.
- **External independent assurance (future proposal):** external independent assurance is not implemented and no provider is configured. Independence, scope, data access and privacy, contracting, cadence, and evidence handling remain future proposals requiring separate owner decision and security review; no external party, data sharing, credential, or report source is claimed or authorised.
- **Boundaries:** Human Assurance, whether the current pilot witness or a future dedicated reviewer, does not replace SHA-bound Code Reviewer, Principal Developer, Enterprise, or Security review, QA Engineer testing, Product QA acceptance, or human merge/release/risk authority. It adds no new infrastructure, telemetry, or aggregate reporting source; any future design/implementation state is recorded through existing governance before it is claimed here.

## Proposed delegated execution model — not active pending owner approval

**Status:** governance proposal only from the Process Analyst — not approved, active, implemented, or authorised. The current model below remains in force; the authoritative proposal/tracking issue reference will be added when supplied. This section claims no activation, no delegated merge authority, and no new agent or service. It remains subject to the existing governance path and human approval in [`docs/decisions/README.md`](../decisions/README.md) and existing ADR authority boundaries.

### Current owner operating model (verified active)

- The human code owner retains human merge, release, and risk authority and performs individual PR merge decisions after the required independent reviews, checks, and approvals (SHA-bound Code Reviewer approval, Tier 2 Principal Developer approval where applicable, Security/QA/Product QA evidence as applicable, and mergeability/carry-over rules).
- There is no automatic merge, delegated merge authority, or capability-level merge approval in the active model.
- Human Assurance remains the active internal pilot using the existing `enterprise-reviewer` role with the premium `opencode-go/kimi-k3.1-pro#max` session override; the dedicated permanent Human Assurance Reviewer implementation is approved/in progress as a target, but the dedicated role/agent is not yet available. FRAMEWORK, TOOLING, coordinator, and `task-coordinator` authority boundaries are unchanged.

### Proposed delegated execution model (governance proposal only — not approved or active)

- **One capability-level owner approval record:** the owner records a single approval covering a precise PR set, exact head SHAs, and merge order as an authoritative tracking issue comment with canonical digest, scope, and expiry.
- **Prerequisites before any delegated merge:** a Human Assurance verdict for the covered scope; required independent technical, Security, Principal Developer, QA Engineer, and Product QA reviews/evidence/checks; no open Blocker/Critical/High findings; and mergeability plus clean-merge carry-over rules satisfied.
- **Immediate pre-merge revalidation:** the bounded executor revalidates live GitHub state immediately before each merge (exact heads, base, checks, approvals/assurance, conflicts, scope, and credentials) and stops automatically on any scope, head, base, check, conflict, approval, assurance, credential, or repository-state anomaly.
- **Partial completion and recovery:** reconcile partial completion against authoritative evidence, never blindly retry, record post-merge verification, and route Task Coordinator tracking updates through `task-coordinator`; board state remains GitHub Projects in `gnovoab/ai-task-board`.
- **Least-privilege bounded executor recommendation:** Project Coordinator as the sole bounded executor, only under a new owner-approved governance exception and a dedicated revocable repo-scoped credential; `task-coordinator` remains board-only, Platform Operator (`TOOLING`) remains runtime-only, and no new agent, service, queue, auto-merge, force-push, bypass, branch-protection change, or scope expansion is introduced.
- **Rollback and revocation:** append-only record, credential revocation, and normal revert PR path; pilot only after owner governance approval. PRs #70–#76 remain excluded while the Human Assurance hold and live-activation boundaries stand.

## Three-vertical operating model

- **Continuous parallel verticals:** Engineering; Product Management and Assurance; Infrastructure and Service Reliability run continuously in parallel, not as sequential phases, with explicit ownership, artifact version, dependency, and authority boundaries. Product acceptance does not block unrelated engineering, and operations participates before deployment.
- **Collaborative pre-planning:** participation is proportionate to actual requirements and required planning outputs, includes early Product QA and operations preparation, and resolves conflicts before affected implementation; minor changes do not invoke every specialist.
- **Parallel-first execution:** dependency analysis, critical path, explicit ownership, worktree/interface isolation, admission control, safe concurrent dispatch, event-triggered activation of newly unblocked work, failure isolation, independent verification, bounded consolidation, and context/quota-aware scheduling. Sequential work requires a genuine dependency, safety, security, integration, resource, quota, or context reason; concurrency is not maximised for activity.
- **Competency coverage:** for substantial initiatives only, recorded in the existing planning or Implementation Agreement record, not a tracker.
- **Evidence milestones:** nine logical non-status checkpoints (outcome and problem; requirements and acceptance; design and contract; delivery plan and readiness; implementation and engineering verification; independent review and security; product acceptance; operational readiness and handover; outcome and experience verification) are defined in [engineering-lifecycle](../../workflows/engineering-lifecycle.md). They are not board statuses, fields, labels, or a new tracker.
- **Delivery readiness and handover:** the integrated delivery record references existing plans and evidence, fresh product acceptance evidence, operational readiness, residual risks, and handover; the human owner retains release authority.
- **Product roadmap, capability hierarchy, and visibility governance:** Product Manager owns direction in existing project artifacts; visibility is explicit, with no secrets, PII, or private board content and no external publication without human approval.
- **Authority preserved:** `project-coordinator` retains exclusive dispatch, `task-coordinator` remains sole board operator, Platform Operator (`TOOLING`) remains separate runtime support, and [ADR-0008](../decisions/0008-organisational-roles-and-operating-model.md) records the governance.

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

- Before messaging, attaching, or resuming, verify the exact session ID, workspace directory, active agent, and canonical title read-only; never rely on the title alone, and treat a mismatch as a stop condition and escalate to the human owner/TOOLING. Read-only checks available to the owner include the native session/terminal view, `opencode service status`, `opencode api get /api/info`, `/api/session/active`, `/api/session/<id>`, and native session picker/terminal titles (client-dependent picker keybindings and terminal behaviour were not audited).
- **Exact-ID warning:** `opencode --session <id>` CLI help says "continue, or create if it does not exist". Verify that the exact existing session ID exists read-only first; never pass an unverified or missing ID to `--session`, because it can create a new session.
- **Healthy terminal detachment versus failed parent recovery:** a healthy terminal detachment can be restored by exact-ID reattachment of the same session without creating a successor. A failed parent session requires the coordinator recovery/rotation gate — verify parent and children are inactive/completed, no pending input/permissions/approvals exist, authoritative board/PR state is checked, coordinator identity is certain, and a durable checkpoint is present. Automatic recovery, custom daemons, and polling are not implemented.
- Resume from the latest durable checkpoint in existing authoritative evidence (issue/PR/session/handoff), not from memory.
- Never auto-steal stale claims, escalate permissions, or bypass approvals.
- Parent-coordinator interruption: manual human resume from the checkpoint per Package 2; automatic parent recovery is not implemented.

## Context, compaction, and quota interpretation

- Native summary compaction is the default unless verified provider-specific support and portability justify otherwise; no cache warming, new telemetry, or artificial workloads.
- Keep context lean: load the active role, relevant skill/workflow, and scoped files; link evidence instead of restating it.
- Rotation target and safety gate: never rotate on idle alone; verify parent and children are inactive/completed, no pending input/permissions/approvals, authoritative board/PR state is checked, identity is certain, and a checkpoint is present. Minimal successor context target is about 500–1,500 tokens.
- Preserve multi-day quota measurement in [`docs/metrics.md`](../metrics.md); distinguish provider-reported quota, metered/subscription cost, cache, output, reasoning, specialist, recovery, and outcome evidence. Do not infer precise attribution from overlapping sessions. `/credit` is a heuristic account-level OpenRouter/free/Go-status check and does not measure OpenCode Go usage; `/usage` is the documented manual TUI Go meter; local `.opencode/budget.json` is a soft planning guardrail, not a billing hard cap (provider-side caps are the hard enforcement).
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

## Documentation maintenance

Material behavioural or operational changes include corresponding human-facing documentation updates in the same PR: update this handbook or the relevant linked tutorial when the owner experience, coordinator/role routing, visibility source, operational procedure, or capability state changes, and state why no update is needed otherwise. This is proportionate to the change and uses the existing task-class path (docs-only updates remain lightweight), code review, and human merge; it adds no separate documentation gate, new tracker, or new agent. The delivery integration is in [`workflows/engineering-lifecycle.md`](../../workflows/engineering-lifecycle.md) and the coordinator review-readiness check in [`agents/meta/project-coordinator.md`](../../agents/meta/project-coordinator.md), with the operational reminder in [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md).

## Existing documentation index

| Need | Where to go |
| --- | --- |
| Run OpenCode, launch a role, manage modes/usage | [`docs/opencode-tutorial.md`](../opencode-tutorial.md) |
| Choose dedicated session vs subagent vs parallel runs | [`docs/using-agents-tutorial.md`](../using-agents-tutorial.md) |
| Measure context, cycle time, outcomes, and limits | [`docs/metrics.md`](../metrics.md) |
| Follow merge checklist and SHA-bound approvals | [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md) |
| Product QA journey assurance and evidence freshness | [`skills/product/product-qa-journey-assurance.md`](../../skills/product/product-qa-journey-assurance.md) |
| JVM performance and observability standards | [`skills/backend/jvm-performance-and-observability.md`](../../skills/backend/jvm-performance-and-observability.md) |
| Organisational roles and operating-model governance | [ADR-0008](../decisions/0008-organisational-roles-and-operating-model.md) |
| Control Centre read-only scope and task-management governance | [ADR-0009](../decisions/0009-control-centre-read-only-evolution.md) and [`docs/project-registry.md`](../project-registry.md) |
| Task-board governance and routing | [`docs/project-registry.md`](../project-registry.md) and [ADR-0003](../decisions/0003-task-management-option-d-governance.md) |
| Framework ADR policy and template | [`docs/decisions/README.md`](../decisions/README.md) |
| Role roster and operating policy | [`AGENTS.md`](../../AGENTS.md) |
| Repository map and tutorials | [`README.md`](../../README.md) |
| Platform architecture contract | [ADR-0007](../decisions/0007-consolidated-platform-architecture.md) |
| Coordinator operating boundaries | [`agents/meta/project-coordinator.md`](../../agents/meta/project-coordinator.md) |
