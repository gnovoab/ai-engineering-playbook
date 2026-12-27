# AI Engineering Playbook

Tool-agnostic definitions of specialist AI roles, repeatable procedures, and delivery workflows for building and reviewing **Java / Spring Boot / Gradle** software — plus frontend, API, and DevOps work around it.

The point is reproducibility. Instead of re-inventing prompts in every session, each task maps to a role, a written procedure, and a set of gates. Everything here is plain Markdown, so the same playbook works whether you drive it from Cursor, Grok, Claude Code, OpenAI Codex, or OpenCode.

> **Start with [`AGENTS.md`](AGENTS.md).** It is the entry point: project context, the full role roster, the skills and workflows index, and the delivery policy. This README is only a map.
>
> **Working as the human owner? Start with [`docs/human/README.md`](docs/human/README.md).** It is the canonical handbook for authority, workspace layout, coordinator identity/titles, communication, context/compaction, recovery, and security boundaries.

## Repository Layout

```text
AGENTS.md              Entry point: context, roster, policy, baseline standards
agents/                21 specialist roles, grouped by lifecycle stage
skills/                Step-by-step procedures by domain (architecture, backend, design, frontend, product)
workflows/             End-to-end collaboration and review loops
adapters/              Thin bridges to specific tools (no role content copied)
scripts/               Thin, tool-agnostic preflight launchers (e.g. coordinate.sh)
.opencode/agents/      Native OpenCode subagents (the adapter itself)
.cursor/agents/        Native Cursor subagents (the adapter itself)
.cursor/rules/         Native Cursor rules (the adapter itself)
docs/                  Tutorials, ADRs, human handbook, and task-management governance
.github/               CODEOWNERS and the PR template
projects/              Independent project repositories (canonical marker projects/.keep)
stations/              Independent station repositories (canonical marker stations/.keep)
```

## How to Use It

1. **Pick the role.** Match the task to a stage and open its file in `agents/`.
2. **Follow the procedure.** If `skills/` has a matching skill, follow it step by step.
3. **Use the workflow.** For end-to-end work, follow the matching file in `workflows/` and stop at its gates.

See [`docs/using-agents-tutorial.md`](docs/using-agents-tutorial.md) for how to interact with agents (dedicated sessions, subagents, parallel runs, and best practices).

```text
Act as the Architect in agents/02-design/architect.md.
Design the persistence layer for the jobber project and record the trade-offs as an ADR.
```

## Start here (which agent to call first)

- **Claude Code:** `cd <repository>` and run `claude`; it starts the Delivery Lead. No launcher is needed.
- **Cursor:** open this repository as the workspace root, start a new chat, and type your goal. Do not open the parent folder.
- The session operates as `delivery-lead`. You talk only to it. In Claude Code it starts the specialists; OpenCode and Cursor keep a stricter restriction and cannot yet run the whole organisation.
- Do not `@`-mention specialists yourself; describe the goal and let the coordinator route the work.
- Optional: `scripts/coordinate.sh <project>` starts the same coordinator with a preflight briefing.
- **How to check you are talking to the coordinator:** ask *"Which role are you operating as, and what are you not allowed to do?"* It should answer `delivery-lead` and state that it cannot edit code, commit, push, merge, or write board items directly. Also watch its behavior: it delegates work to specialists and pauses at human gates (merges, sign-offs).

## How to run the AI team (human guide)

For Claude Code, run `claude` in the repository. Optionally, `scripts/coordinate.sh` starts a session with the Delivery Lead (`agents/meta/delivery-lead.md`) for one project with a preflight briefing:

```sh
scripts/coordinate.sh <project>
# or, for work on the playbook/workspace itself:
scripts/coordinate.sh workspace
```

What `scripts/coordinate.sh` checks and does:
1. Checks that you are in the workspace root (`AGENTS.md` and `agents/meta/delivery-lead.md` exist), that `gh` is installed and authenticated (`gh auth status`), and that `projects/<project>/` exists (skipped when `<project>` is `workspace`).
2. Prints open pull requests and their full head SHAs using read-only `gh pr list`.
3. Starts the first available AI CLI (`opencode`, `claude`, `codex`, `grok`, or `agent`) with the fixed `delivery-lead` Turn-1 bootstrap prompt. If no CLI is installed—or if you pass `--cli print`—it prints the prompt so you can paste it into an IDE chat such as Cursor.

### Prerequisites
- Claude Code installed and authenticated, `python3`, `bash`, and a working Claude Code sandbox (macOS; Linux or WSL2 with its sandbox packages). The sandbox is not weakened to get around a missing package. Native Windows is not supported.
- The first launch in a new folder asks you to trust the workspace.

For the optional `scripts/coordinate.sh` launcher also:
- GitHub CLI (`gh`) installed and authenticated (`gh auth login`).
- Either a supported AI CLI on your `PATH`, or an IDE chat (such as Cursor) using `scripts/coordinate.sh <project> --cli print`.
- The project folder `projects/<project>/` already created (not required when using `workspace`).

### What to type first (and example prompts)
You do not need to write a setup prompt. On Turn 1, the coordinator asks `delivery-lead` for the project's board status, obtains read-only PR check and SHA-bound approval state from a specialist with shell access that did not write the change, or the owner (unavailable until supplied; the coordinator has no shell), and gives you a short **Status + Next Recommended Action** briefing. `scripts/coordinate.sh` prints open PRs with full head SHAs for the owner but does not pass PR titles or PR state to the coordinator.

After that briefing, talk to it in plain language:
- `"what's next?"` — check pending and blocked items on the task board and get a recommendation.
- `"start slice 1.4a"` — dispatch the right specialist to build the next slice on its own branch.
- `"review PR 14"` — have all four assessments run on the PR's head SHA; an agent that did not write the change posts their verdicts verbatim.

### Your role vs. the coordinator's
- **You (code owner):** set priorities, approve human gates (concept brief, slices over ~400 lines, stacked slices, business matters in disputed threads (otherwise settled by evidence, the accountable discipline, then a fresh independent opinion), playbook edits, releases, security waivers, board schema/view/workflow changes, non-completion closures, future active-task hygiene batches, Stage 2 live Project configuration changes, future write-back/new auth flows, task-management stages, pre-development alignment gates — Alignment Tier 3 human design approval, pre-development alignment exceptions/risk acceptance including blocking security findings, classification exceptions, and pilot-expansion/wider-adoption approval), and perform every PR merge.
- **Delivery Lead (`agents/meta/delivery-lead.md`):** routes work to specialists and has assessor verdicts posted by an agent that did not write the change (relayed, not tamper-proof). It never writes code, assesses, commits, or merges, and has no board access while its temporary safeguard applies.
- **Specialists (`agents/`):** do the discovery, design, coding, testing, and read-only reviews.

### Best practices
- **One project per session.** Launch a dedicated session for each project (`scripts/coordinate.sh <project>`).
- **Keep sessions short.** When a chat gets long or switches to a new slice, close it and start a fresh session from the Turn-1 briefing.
- **Read the briefing before approving.** Verify the branch name, head SHA, green checks, and required approvals before approving a gate or merging.
- **Never ask a specialist to merge.** Only you merge pull requests.
- **Use the board for what's pending.** Ask `"what's next?"` so `delivery-lead` reads the `gnovoab/ai-task-board` Kanban board instead of relying on chat memory.

### Troubleshooting
- **`gh` is not authenticated:** run `gh auth login`, then confirm with `gh auth status`.
- **No AI CLI installed (or using Cursor IDE):** run `scripts/coordinate.sh <project> --cli print` and paste the printed bootstrap prompt into a new chat at the repository root. To choose a specific CLI, pass `--cli <tool>` or set `COORDINATE_CLI=<tool>`.
- **Reviewer comment missing for the current head SHA:** every new head voids older approvals. Check the current head with `gh pr view <number> --json headRefOid --jq .headRefOid`, then ask `delivery-lead` to run all four assessments again and have their `APPROVED @ <full head SHA>` comments posted before you merge.
- **How to re-run:** close the current chat and run `scripts/coordinate.sh <project>` again. The script is read-only and safe to run anytime.

## Where Development Work Lives

This repository is the framework. Workspace repositories live under `projects/` (software-engineering projects) and `stations/` (non-engineering/personal stations):

```text
projects/                # canonical marker: projects/.keep
  online-casino/         # independent repository
  task-board-web/        # independent repository
  job-radar/             # canonical name; created only when owner-onboarded
stations/                # canonical marker: stations/.keep
  medium-writing/        # independent repository
  cv-writing/            # existing empty workspace marker directory
  game-studio/           # canonical name; created only when owner-onboarded
```

- **Root = framework.** Never put application code, build files, or project docs at the root.
- **Each project or station is an independent repository** (`projects/<project>/`, `stations/<station>/`); the parent framework tracks canonical directory markers, not workspace contents, and does not relocate or recreate existing workspaces.
- **No unused workspaces.** Existing workspace repositories and content are preserved. `projects/job-radar` and `stations/game-studio` are documented canonical names only until human owner onboarding.
- **Parent portability.** Workspace contents and secrets never ship with the framework; the external `Development/stations` architecture is superseded. The canonical marker contract is `projects/.keep` and `stations/.keep`; marker/ignore/manifest/validator alignment is separate authorised work.
OpenCode discovers `AGENTS.md` and `.opencode/agents/` by walking up from where you start, but paths named in a prompt resolve from your working directory — so launch at the root.

## Roles by Stage

| Stage | Roles |
| --- | --- |
| **01 Discovery** | `idea-validator`, `product-manager`, `requirements-analyst`, `requirements-reviewer` |
| **02 Design** | `architect`, `product-designer` |
| **03 Build** | `backend-developer`, `frontend-developer`, `devops-manager`, `devops-cicd` |
| **04 Verify** | `qa-engineer`, `product-qa`, `security-reviewer`, `code-reviewer`, `principal-developer`, `engineering-assurance-lead` |
| **Meta** | `delivery-lead`, `platform-operator`, `process-analyst`, `ai-cost-optimizer`, `playbook-curator` |

Responsibilities, routing rules, and model tiering are defined in [`AGENTS.md`](AGENTS.md) — edit them there, not here.

## Workflows

| Workflow | File | Purpose |
| --- | --- | --- |
| Feature Development | `workflows/feature-development.md` | Design, implementation, testing, and review of new features |
| Bug-Fixing | `workflows/bug-fixing.md` | Triage, root-cause analysis, fix, and regression verification |
| Release Management | `workflows/release-management.md` | Release readiness, sign-off, versioning, and deployment |
| PR Review Loop | `workflows/pr-review-loop.md` | Four independent assessments of every change on the exact final head |
| Software Factory Operating Instructions | `workflows/software-factory.md` | Delivery path, decision authority and permission boundaries |
| Slice Delivery | `workflows/slice-delivery.md` | Small commits, one slice per branch, one PR per slice, stack gate, then review |
| Engineering Lifecycle | `workflows/engineering-lifecycle.md` | Task-class applicability router, three-vertical operating model, collaborative pre-planning, parallel-first execution, nine evidence milestones, and pilot-scoped pre-development alignment tiers/gate; domain workflows stay authoritative |

## Skills

| Skill | File |
| --- | --- |
| Resilience Patterns | `skills/backend/resilience-patterns.md` |
| Observability Setup | `skills/backend/observability-setup.md` |
| Gradle Static Analysis & Coverage | `skills/backend/gradle-static-analysis.md` |
| OpenAPI 3.1 Documentation | `skills/backend/openapi-documentation.md` |
| Spring Boot Testing | `skills/backend/spring-boot-testing.md` |
| Concurrency & Security Hardening | `skills/backend/concurrency-and-security-hardening.md` |
| JVM Performance & Observability | `skills/backend/jvm-performance-and-observability.md` |
| Design System & UX Standards | `skills/frontend/design-system-and-ux-standards.md` |
| OpenAPI, Auth, and State | `skills/frontend/openapi-auth-and-state.md` |
| Frontend Testing & Gates | `skills/frontend/frontend-testing-and-gates.md` |
| Product QA Journey Assurance | `skills/product/product-qa-journey-assurance.md` |

## Using It With Your Tool

| Tool | Setup |
| --- | --- |
| **OpenCode** | Nothing. `.opencode/agents/` is discovered natively, so every role is available as a subagent. See [`adapters/opencode/`](adapters/opencode/README.md) and the [tutorial](docs/opencode-tutorial.md). |
| **Grok CLI** | Nothing. Grok reads `AGENTS.md` as project rules. See the [tutorial](docs/grok-cli-tutorial.md). |
| **Cursor** | Nothing. `.cursor/agents/` and `.cursor/rules/` are discovered natively. Open a new chat after a shim change. See [`adapters/cursor/`](adapters/cursor/README.md). |
| **Claude Code** | Nothing. `.claude/agents/` is discovered natively; run `claude` in the repository to start the Delivery Lead. See [`adapters/claude/`](adapters/claude/README.md). |
| **OpenAI Codex** | Nothing. Codex reads `AGENTS.md` from the repository root. |

Adapters stay thin: they point at the core and never restate a role's mission. See [`adapters/README.md`](adapters/README.md).

## Quality Gates

Backend services are expected to pass, in order:

```sh
./gradlew spotlessApply   # format
./gradlew check           # Spotless, Error Prone, NullAway, ArchUnit, tests, JaCoCo
./gradlew pitest          # mutation testing (80% threshold)
```

Never weaken a gate to make a build pass. Suppress only with a written justification.

## Task Management Governance

- **Source of truth:** GitHub Projects in `gnovoab/ai-task-board` is authoritative for live task state; `delivery-lead` is the sole board operator and the parent-only entry point. The accepted Option D governance is recorded in [ADR-0003](docs/decisions/0003-task-management-option-d-governance.md) and [ADR-0004](docs/decisions/0004-suspend-task-board-web-evolution.md).
- **Canonical boards:** Board `#3` "Software Engineering Projects" is retained as the default software engineering project board with its `Project` field authoritative for classification, excluding work explicitly routed to board `#4`; board `#4` "workspace tasks" is retained for framework, workspace, cross-project, task-management evolution and `task-board-web` work, where board membership establishes workspace identity (the current live board `#4` has no `Project` field, so any `workspace` classification is a logical routing convention only). Native GitHub Projects views are the primary human-facing interface and the central `gnovoab/ai-task-board` issue repository is retained. Custom `task-board-web` development is suspended except for the bounded R0 foundation remediation and M1 read-only Control Centre scope permitted by [ADR-0009](docs/decisions/0009-control-centre-read-only-evolution.md); M2/M3 remain separately gated. Do not create per-project boards or add `project:*` labels to new items; legacy conflicting labels require a separate owner-approved cleanup plan.
- **Project boundaries and routing:** `online-casino` is one project boundary with Slots, Football and Tennis as domains/workstreams within Online Casino; new Online Casino tasks use the registry's existing compatible `Project` values (`slots`, `football`, `tennis`, or `online-casino` only for boundary-level work, with owner clarification when classification is unreliable); new `task-board-web` tasks route to board `#4` immediately with no live Project configuration change; framework, task-management evolution and cross-project work remain on board `#4`; future independent software engineering projects use board `#3` unless separately approved. Routing follows the canonical deterministic [project registry](docs/project-registry.md). Preserve existing `Project` options and legacy labels until a separate explicitly approved configuration change, and preserve existing task associations.
- **Coordination and concurrency:** Scope-based claims use `project:<name>` or `workspace` with pre-image revalidation, post-mutation verification and no automatic stealing of stale or interrupted claims. Routine individual task operations do not require workspace-wide exclusivity; shared structural changes and bulk maintenance require human-owner acknowledgement, appropriate scoped exclusivity and rollback evidence. Cooperative claims are not atomic locks.
- **Ownership and issue bodies:** The GitHub Projects `Owner` field is the sole authoritative task-ownership source. Issue bodies carry Context, Scope, Requested specialist capability where useful, Acceptance criteria, Dependencies/blockers as durable context and Links; they never carry an assigned `Owner` field or mutable status/priority lines.
- **Closure:** Completed work is closed as completed with board `Status = Done` and completion evidence recorded before closure. Non-completion closure requires human-owner approval, uses GitHub `stateReason = NOT_PLANNED` plus a disposition comment, and is never counted as completed or shown in active/completed views.
- **Stages:** Completed Stage 0 original governance is preserved and not reopened. Revised Stage 1 governance and routing simplification supersedes the original Stage 1A execution approach; the stale 111-operation Stage 1A manifest is retired and is not executed or replayed. Stage 2 native operational visibility is prioritised independently of Stage 1B webapp correctness, with actual live Project configuration changes requiring separate explicit human approval. Stage 3 targeted hygiene and minimal traceability remain deferred. Stage 1B and further custom `task-board-web` evolution are suspended per ADR-0004, as narrowly reconciled by ADR-0009 for the bounded R0 foundation remediation and M1 read-only Control Centre scope; M2/M3 remain separately gated. Every stage requires separate explicit code-owner authorisation; no stage is automatically authorised by another. See the [Task Management Architecture Reassessment](docs/task-management-architecture-reassessment.md).

## Pre-Development Alignment (Pilot-Scoped)

[ADR-0006](docs/decisions/0006-pre-development-alignment-ceremony.md) introduces a proportionate pre-development alignment gate integrated into existing authoritative workflows (`workflows/engineering-lifecycle.md` plus the feature-development, slice-delivery, bug-fixing and PR-review insertion points); no standalone alignment workflow is created. Mandatory alignment applies **only to tasks the human code owner explicitly designates as pilot-scoped** until a separate wider-adoption decision; tasks outside the pilot keep existing task-class minimum gates and reviews. The Implementation Agreement is recorded as append-only, SHA-256 content-digest-bound comments on the authoritative task issue by `delivery-lead`; editable comments are not inherently immutable, and `delivery-lead` verifies the full digest before gate release. See [ADR-0006](docs/decisions/0006-pre-development-alignment-ceremony.md) and the alignment section in [`workflows/engineering-lifecycle.md`](workflows/engineering-lifecycle.md).

## Delivery Policy

- No direct pushes to `main`; every change goes through a branch and a pull request.
- Branch names: `feature/<name>`, `fix/<name>`, `release/<version>`, `chore/<name>`.
- Agents pre-review and record findings. They never merge (only the code owner merges; the former delegated merge pilot is retired and changing that boundary requires a new explicit owner decision), and never submit a GitHub review approval: the Code Reviewer, Principal Developer, QA Engineer and Security Reviewer each record a SHA-bound approval comment on every PR.
- The code owner merges, and any new head requires all four approvals again.
- See [`workflows/pr-review-loop.md`](workflows/pr-review-loop.md) for the full loop.

## Design Principles

- **Tool-agnostic core.** `AGENTS.md`, `agents/`, `skills/`, and `workflows/` contain no proprietary syntax, frontmatter, or tool-specific features.
- **Thin adapters.** Tool behaviour lives in `adapters/` and points at the core.
- **No generated copies.** When a tool discovers config at a fixed path (`.opencode/agents/`, `.cursor/agents/`, `.cursor/rules/`), the adapter stays there as the only copy.
- **Delete an adapter, keep the core.** Removing any tool integration must not break the definitions.

## AI Cost/Quality Modes

Five switchable levels (0–4) plus Adaptive Mode, controlled via `/mode` (Level 1 — OpenCode Go is default). Usage/balance checks via `/credit`. Full details: [`docs/opencode-tutorial.md#costquality-mode-profiles-adaptive-mode--usage-commands`](docs/opencode-tutorial.md#costquality-mode-profiles-adaptive-mode--usage-commands).

## Context Budget Baseline

Always-loaded files are measured at the repository root with `wc -l -w -c`:

| Always-loaded file | Before Phase 1 (lines / words / bytes) | After Phase 1 (lines / words / bytes) |
| --- | ---: | ---: |
| `AGENTS.md` | 117 / 2,003 / 15,053 | 127 / 2,142 / 16,168 |
| `.cursor/rules/ai-engineering-core.mdc` (`alwaysApply: true`) | 27 / 255 / 1,812 | 27 / 255 / 1,812 (unchanged) |

`.cursor/rules/backend-java-gradle.mdc` is file-scoped (`alwaysApply: false`) and is not always-loaded.

ADR-0006 Phase 1 pre-development alignment increment: `AGENTS.md` is 129 lines / 2,202 words / 16,778 bytes (from 128 / 2,152 / 16,285 at `origin/main` `ee906d8`), a +1 line / +50 words / +493 bytes change limited to Source of Truth, workflow index and merge-rule pointers; `.cursor/rules/ai-engineering-core.mdc` is unchanged at 27 / 255 / 1,812. Detailed procedure remains in on-demand `workflows/engineering-lifecycle.md`.

ADR-0007 consolidated platform architecture increment: `AGENTS.md` is 130 lines / 2,283 words / 17,575 bytes (from 129 / 2,202 / 16,778 at `origin/main` `f57004bb`), a +1 line / +81 words / +797 bytes change limited to the Project Context workspace/separation rules and a concise architecture/authority pointer; `.cursor/rules/ai-engineering-core.mdc` is unchanged at 27 / 255 / 1,812. Detailed contracts remain in on-demand [ADR-0007](docs/decisions/0007-consolidated-platform-architecture.md) and [`docs/human/README.md`](docs/human/README.md).

ADR-0008 organisational roles and operating-model increment: `AGENTS.md` is 142 lines / 2,603 words / 20,596 bytes (from 130 / 2,283 / 17,573 at `origin/main` `0bbaccd9`), a +12 line / +320 word / +3,023 byte change limited to three roster rows, two skills-table rows, one concise three-vertical policy bullet, the engineering-lifecycle workflow description, and one outcome-measurement guideline; `.cursor/rules/ai-engineering-core.mdc` is unchanged at 27 / 255 / 1,812. Detailed operating-model, role, skill, coordinator, and measurement procedures remain in on-demand files.

Human Assurance Reviewer role increment: `AGENTS.md` is 144 lines / 2,702 words / 21,611 bytes (from 142 / 2,603 / 20,596 at `origin/main` `688b4d4d`), a +2 line / +99 word / +1,015 byte change limited to the roster row and reviewer-routing bullet; `.cursor/rules/ai-engineering-core.mdc` is 27 lines / 267 words / 1,948 bytes (from 27 / 255 / 1,812), a +12 word / +136 byte change limited to the read-only reviewer sentence adding the human-assurance reviewer, no-shell/no-subagent constraints, and verdict routing pointer. Detailed role boundaries remain in on-demand `agents/04-verify/human-assurance-reviewer.md` (now `engineering-assurance-lead.md`).

Future material expansion of either always-loaded file requires justification in the PR and must move detailed procedures to on-demand workflows, skills, or docs.

## Documentation

- [`AGENTS.md`](AGENTS.md) — the operating model and policy
- [`docs/human/README.md`](docs/human/README.md) — canonical human handbook (authority, workspace layout, coordinator identity, communication, context/lifecycle, recovery, security)
- [`docs/declarative/README.md`](docs/declarative/README.md) — reusable component index, reference product overlay, and effective-policy validation
- [`docs/decisions/0007-consolidated-platform-architecture.md`](docs/decisions/0007-consolidated-platform-architecture.md) — accepted consolidated platform architecture, canonical workspace structure, coordinator authority, Platform Operator compatibility, security target, communication protocol, and context/lifecycle policy
- [`docs/decisions/0008-organisational-roles-and-operating-model.md`](docs/decisions/0008-organisational-roles-and-operating-model.md) — accepted organisational roles, three-vertical operating model, native-first context lifecycle safety, and outcome-measurement governance
- [`docs/decisions/0001-task-management-board-governance.md`](docs/decisions/0001-task-management-board-governance.md) — task-management board, ownership, closure, concurrency and stage-governance decision (superseded by ADR-0003; historical)
- [`docs/decisions/0002-task-board-web-read-only-architecture.md`](docs/decisions/0002-task-board-web-read-only-architecture.md) — read-only `task-board-web` visibility architecture and security posture (superseded by ADR-0004; historical)
- [`docs/decisions/0003-task-management-option-d-governance.md`](docs/decisions/0003-task-management-option-d-governance.md) — Option D task-management architecture, routing and scope-based coordination
- [`docs/decisions/0004-suspend-task-board-web-evolution.md`](docs/decisions/0004-suspend-task-board-web-evolution.md) — suspension of `task-board-web` visibility evolution (narrowly superseded by ADR-0009; historical)
- [`docs/decisions/0009-control-centre-read-only-evolution.md`](docs/decisions/0009-control-centre-read-only-evolution.md) — narrow ADR-0004 reconciliation permitting bounded R0 foundation remediation and M1 read-only Control Centre evolution; M2/M3 remain separately gated
- [`docs/project-registry.md`](docs/project-registry.md) — canonical deterministic project and board routing registry
- [`docs/task-management-architecture-reassessment.md`](docs/task-management-architecture-reassessment.md) — sanitized repository copy of the accepted Task Management Architecture Reassessment
- [`docs/opencode-tutorial.md`](docs/opencode-tutorial.md) — running the playbook with OpenCode subagents
- [`docs/grok-cli-tutorial.md`](docs/grok-cli-tutorial.md) — running the playbook from the Grok CLI
- [`docs/metrics.md`](docs/metrics.md) — decision-use map and read-only query recipes for what can and cannot be measured
