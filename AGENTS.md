# AGENTS.md

Agent configuration for **gnovoa-ai-space**, a multi-project workspace with backend (Java / Spring Boot / Gradle) defaults.

## Project Context
- **Workspace:** `gnovoa-ai-space` — the framework lives at the repository root. Workspace work lives under `projects/<project>/` (software-engineering repositories) and `stations/<station>/` (non-engineering/personal station repositories). Each project or station is an independent repository; the parent framework tracks only canonical directory markers (`projects/.keep`, `stations/.keep`), never workspace contents. Canonical names exist only after owner onboarding; do not create unused workspaces or relocate/recreate existing repositories.
- **Separation rule:** never create application code, build files, project docs, or artifacts at the root. The root holds the framework (`AGENTS.md`, `agents/`, `skills/`, `workflows/`, `adapters/`, `scripts/`, `docs/`, `.opencode/agents/`, `.cursor/agents/`, `.cursor/rules/`, `.claude/`, `README.md`, `.github/`, `.gitignore`, `.cursorignore`, `.cursorindexingignore`) plus tracked workspace directory markers only; `projects/<project>/` and `stations/<station>/` are independent workspace repositories, not framework content.
- **Platform architecture and authority:** [ADR-0007](docs/decisions/0007-consolidated-platform-architecture.md) is the canonical architecture contract and [`docs/human/README.md`](docs/human/README.md) is the human handbook entry point. Project and station coordinators hold exclusive coordinator authority with no generic `build`/`general`/orchestrator fallback; the Platform Operator (visible `TOOLING`, current native ID `platform-operator`) is a distinct global runtime role, not a project/station coordinator.
- **Three-vertical operating model:** Engineering, Product Management and Assurance, and Infrastructure and Service Reliability are continuous parallel verticals, not sequential phases. Product acceptance does not block unrelated engineering; operations participates before deployment. Product Manager, Requirements Analyst, Requirements Reviewer, Product QA, Engineering Assurance Lead, and DevOps Manager are non-coordinating specialists (no subagent dispatch, no board writes, no code edits, no publication authority). `delivery-lead` is the parent-only single human entry point, retains exclusive dispatch, and is the sole `gnovoab/ai-task-board` operator; independent SHA-bound review, CI/security gates, and human authority are unchanged. Canonical rules: [workflows/engineering-lifecycle.md](workflows/engineering-lifecycle.md) and [ADR-0008](docs/decisions/0008-organisational-roles-and-operating-model.md).
- **Execution guidance:** Follow the canonical procedures in [workflows/engineering-lifecycle.md](workflows/engineering-lifecycle.md) and owning role files for minimum effective handoffs, Delivery Lead integration management, non-interruptive owner communication (`pending` pull interface), governed continuous improvement, and the native event-driven execution procedure (procedural adoption; live activation gated). No Foreman agent, merge queue, scheduler, daemon, polling watcher, memory database, or notification infrastructure is introduced.
- **Owner commands and intake:** Owner messages follow [docs/owner-message-standard.md](docs/owner-message-standard.md); incoming suggestions and requests follow [docs/proposal-first-intake-rule.md](docs/proposal-first-intake-rule.md) (`OWNER PROPOSAL:` challenge and counterpropose, `OWNER APPROVAL:` proceed only within the named approved scope, `OWNER DIRECTIVE:` execute subject to all protected gates).
- **Backend Defaults:** Java 21 (`--release 21`), Spring Boot 4.2.0, Gradle 9.9.3 via wrapper (`./gradlew`), base package `com.gnovoab.<project>`.
- **Architecture:** Layered, organized by feature package (`controller` → `service` → domain records). Each feature stays in its own package so modules can be split later if needed.
- **Profiles:** `dev` enables Swagger UI, `/v3/api-docs`, and Prometheus. `bootRun` activates `dev` by default. Deployed environments run without it.
- **Quality gates (per backend service):** `./gradlew check` (Spotless, Error Prone, NullAway, ArchUnit, tests, JaCoCo). `./gradlew pitest` for mutation testing (threshold 80%).

## Specialist Agents (`agents/`)
Organized by lifecycle stage (**when you use them**). Delegate or adopt the appropriate specialist role depending on the task:

| Stage | Role | File | Responsibility |
| --- | --- | --- | --- |
| **Delivery Management** | Delivery Lead | `agents/meta/delivery-lead.md` | Parent-only single human entry point and sole board operator; owns end-to-end delivery, planning, estimation, delegation, dependencies, tracking, forecasting, risks, completion reporting, workflow progression, operational recovery, and relaying read-only reviewer verdicts to the posting session; does not implement software or independently approve its own delivery |
| **01 Discovery** | Idea Validator | `agents/01-discovery/idea-validator.md` | Evaluates ideas, feasibility, assumptions, constraints, and business value; produces the Application Concept Brief |
| **01 Discovery** | Product Manager | `agents/01-discovery/product-manager.md` | Continuous event-triggered product strategy, discovery, customer value, capability completeness, roadmap, prioritisation, journeys, feedback, and readiness recommendations; non-coordinating; human retains priority and release authority |
| **01 Discovery** | Requirements Analyst | `agents/01-discovery/requirements-analyst.md` | Owns business analysis, requirements refinement, user stories, measurable acceptance criteria, Definition of Ready and Done, SDD/ODD development plans, and Software Factory requirements intake; no engineering implementation or external write access |
| **01 Discovery** | Requirements Reviewer | `agents/01-discovery/requirements-reviewer.md` | Independently evaluates requirements quality, completeness, business alignment, testability, and Definition of Ready; never drafts, fixes, or approves |
| **02 Design** | Architect | `agents/02-design/architect.md` | Owns application architecture, technical design, API contracts (OpenAPI 3.1 design), data architecture, technology selection, ADRs, and upgrade strategy; peer of the DevOps Manager |
| **02 Design** | Product Designer | `agents/02-design/product-designer.md` | Owns user experience, customer journeys, interface design (`design/ui-spec.md`), design tokens (`design/tokens.json`), states and WCAG 2.2 AA accessibility before frontend build |
| **03 Build** | Backend Developer | `agents/03-build/backend-developer.md` | Owns Java / Spring Boot / Gradle implementation, tests, OpenAPI 3.1 documentation, resilience, and observability |
| **03 Build** | Frontend Developer | `agents/03-build/frontend-developer.md` | Owns TypeScript / React implementation, UI components, accessibility, and client-side testing |
| **04 Verify** | QA Engineer | `agents/04-verify/qa-engineer.md` | Owns technical test strategy, test automation, integration, regression, performance, and test effectiveness |
| **04 Verify** | Product QA | `agents/04-verify/product-qa.md` | Independently validates customer journeys, product behaviour, and business acceptance criteria under controlled non-production execution only; not a SHA-bound PR review, technical QA replacement, or merge gate |
| **04 Verify** | Code Reviewer | `agents/04-verify/code-reviewer.md` | Independently assesses code quality, correctness, and maintainability; read-only |
| **04 Verify** | Principal Developer | `agents/04-verify/principal-developer.md` | Advanced technical assurance for complex and high-risk engineering: race conditions, multithreading, DB deadlocks, transaction boundaries, deep code smells, rare critical primitives; review-focused and read-only |
| **04 Verify** | Security Reviewer | `agents/04-verify/security-reviewer.md` | Independently evaluates security risks, vulnerabilities, threats, and security controls; read-only |
| **04 Verify** | Engineering Assurance Lead | `agents/04-verify/engineering-assurance-lead.md` | Owns the enterprise engineering quality checklist, independently assesses combined engineering evidence, validates Business Owner intent, identifies material risks, and provides business-oriented assurance reports; reports directly to the Business Owner; read-only advisory role, not a new mandatory gate |
| **03 Build / Operations** | DevOps Manager | `agents/03-build/devops-manager.md` | Owns architecture, design, standards, and documentation of the infrastructure and engineering ecosystem (Kubernetes, Docker, hosting, local dev/test environments, CI/CD, GitHub orgs/identities, Jira, Linear, Slack, external tooling, monitoring, backup, recovery, incident management, infrastructure cost planning); produces implementation specifications and independently reviews infrastructure implementation; peer of the Architect, non-coordinating |
| **03 Build / Operations** | DevOps / CI-CD | `agents/03-build/devops-cicd.md` | Implements and operates infrastructure, pipelines, environments, deployments, monitoring, backup, recovery, and operational troubleshooting under DevOps Manager specifications |
| **Meta** | Platform Operator (TOOLING) | `agents/meta/platform-operator.md` | Implements and maintains the Factory's own tools, scripts, connectors, guards, runtime configurations, and operational environment; runtime-neutral, on-demand global operational role; not a coordinator, no board, verdict, merge, or cross-runtime authority. Native shim: `.claude/agents/platform-operator.md`; OpenCode and Cursor use their global native definitions outside this repository |
| **Meta** | Process Analyst | `agents/meta/process-analyst.md` | Evaluates engineering effectiveness, runs retrospectives, and recommends improvements |
| **Meta** | AI Cost Optimizer | `agents/meta/ai-cost-optimizer.md` | Evaluates model usage, routing, and engineering costs; presents each saving with quality trade-off and guardrail; never removes protected gates or required reviewers without owner approval |
| **Meta** | Playbook Curator | `agents/meta/playbook-curator.md` | Maintains reusable engineering knowledge and skills; routes new external information to the right skill, agent, or workflow and proposes minimal edits for approval |

Continuous improvement roles (`process-analyst`, `ai-cost-optimizer`, `playbook-curator`) operate when needed rather than participating unnecessarily in routine delivery.

**Reviewer Routing & Model Tiering (`04-verify/`):**
- **`code-reviewer`** — Every PR (standard model: correctness, readability, OpenAPI, test assertions).
- **`principal-developer`** — PRs touching a high-risk path listed in `workflows/pr-review-loop.md` (frontier model: race conditions, multithreading, DB deadlocks, deep code smells, rare critical primitives).
- **`engineering-assurance-lead`** — Significant milestone assessments and production release readiness; independent, read-only, non-coordinating advisory owner-representing assurance (frontier model): 10-pillar engineering quality checklist, combined engineering evidence, Business Owner intent validation, material risk identification, and business-oriented assurance reports with exact-SHA/digest-bound advisory verdicts; not a required merge gate, auto-merge authority, or replacement for existing reviewers, required checks, or human merge/release/risk authority.
- **`product-qa`** — Independent product acceptance evidence from the customer perspective for customer-facing product capabilities validated for actual integrated behaviour including failures; story/capability acceptance includes attributable current evidence and Product Manager AC confirmation; technical/security/operational capabilities use relevant independent specialist assurance; not a SHA-bound PR review, not a replacement for QA Engineer technical regression or Security/Code/Principal review, and never a merge gate.
- **`requirements-reviewer`** — Independent requirements readiness review of refinement packages; not a SHA-bound PR review, security approval, Product QA, or delivery acceptance.

## Skills (`skills/`)
Task-specific, step-by-step procedures live under `skills/`. When a task matches a skill, follow its instructions in full.

### Architecture Skills (`skills/architecture/`)
| Skill | File | Purpose |
| --- | --- | --- |
| Architecture Design | `skills/architecture/architecture-design.md` | Measurable quality targets, boundaries, data, failure, security, frontend/backend default, trade-offs and decision records |
| Existing Codebase Assessment | `skills/architecture/codebase-assessment.md` | Read-only, evidence-referenced assessment of existing code; usable by any role |
| Technology Evaluation & Upgrades | `skills/architecture/technology-evaluation-and-upgrades.md` | Whether, when and how to adopt or upgrade, from actual usage and primary sources |
| AI System Design | `skills/architecture/ai-system-design.md` | Models and agents: trust boundaries, tool limits, approval points and evaluation |
| Integrity & Uncertain Outcomes | `skills/architecture/integrity-and-uncertain-outcomes.md` | Only authoritative method for actions whose outcome is unknown, plus shared idempotency, locking, outbox, compensation and reconciliation rules |

### Backend Skills (`skills/backend/`)
| Skill | File | Purpose |
| --- | --- | --- |
| Resilience Patterns | `skills/backend/resilience-patterns.md` | Timeouts, 3 retries with backoff, and circuit breakers for outbound calls |
| Observability Setup | `skills/backend/observability-setup.md` | Structured logs, metrics, and distributed tracing |
| Gradle Static Analysis & Coverage | `skills/backend/gradle-static-analysis.md` | Spotless, Error Prone, NullAway, ArchUnit, JaCoCo, and Pitest enforced via `./gradlew check` |
| OpenAPI 3.1 Documentation | `skills/backend/openapi-documentation.md` | Contract-aligned OpenAPI 3.1 docs and Swagger endpoint verification |
| Spring Boot Testing | `skills/backend/spring-boot-testing.md` | Unit, slice, integration, and deterministic concurrency testing standards |
| Concurrency & Security Hardening | `skills/backend/concurrency-and-security-hardening.md` | Row locking, lock ordering, TOCTOU closure, JPA cache hygiene, timing parity, proxy IPs, and fail-fast keys |
| API Design | `skills/backend/api-design.md` | Contract-first OpenAPI 3.1 design, naming, errors, pagination, idempotency, rate limits, auth schemes, and backward compatibility |
| Project Scaffolding | `skills/backend/project-scaffolding.md` | Walking-skeleton scaffold procedure: Gradle, static analysis, observability, test harness, Docker, CI/CD, and pre-handoff verification |
| Project Scaffolding Lessons | `skills/backend/project-scaffolding-lessons.md` | Gradle 9, Docker/Testcontainers, IDE profiles, and repository hygiene lessons for walking skeletons |
| JVM Performance & Observability | `skills/backend/jvm-performance-and-observability.md` | Measurement-first JVM/GC/container/thread/lock/pool/query/latency/async diagnostics, instrumentation stages, evidence-bound baselines, and safe synthetic monitoring |

### Frontend Skills (`skills/frontend/`)
| Skill | File | Purpose |
| --- | --- | --- |
| Design System & UX Standards | `skills/frontend/design-system-and-ux-standards.md` | Design tokens, shared primitives, required states, WCAG 2.2 AA accessibility, and budgets |
| OpenAPI, Auth, and State | `skills/frontend/openapi-auth-and-state.md` | Generated OpenAPI 3.1 types, server vs. local state, in-memory auth, idempotency, and canvas bridge |
| Frontend Testing & Gates | `skills/frontend/frontend-testing-and-gates.md` | Unified `npm run check` gate, Vitest/RTL, QA-owned Playwright/axe, and auth negative tests |

### Product & Quality Skills (`skills/product/`)
| Skill | File | Purpose |
| --- | --- | --- |
| Product QA Journey Assurance | `skills/product/product-qa-journey-assurance.md` | Acceptance-scenario-derived journey view with legacy journey ID mapping, verification levels, evidence binding and freshness, controlled non-production execution including isolated ephemeral synthetic simulated money, engineering automation reuse, and final business-state correctness |

## Workflows (`workflows/`)
End-to-end collaboration between specialist agents is defined under `workflows/`:

| Workflow | File | Purpose |
| --- | --- | --- |
| Feature Development | `workflows/feature-development.md` | Design, implementation, testing, and review of new features |
| Bug-Fixing | `workflows/bug-fixing.md` | Triage, root-cause analysis, fix, and regression verification |
| Release Management | `workflows/release-management.md` | Release readiness, sign-off, versioning, and deployment |
| Two-Tier PR Review | `workflows/pr-review-loop.md` | Code Reviewer first, author applies, principal final sign-off per head SHA, human merges |
| Slice Delivery | `workflows/slice-delivery.md` | Small commits, one slice per branch, one PR per slice, stack gate, then review |
| Engineering Lifecycle | `workflows/engineering-lifecycle.md` | Task-class applicability router; three-vertical operating model; collaborative pre-planning; parallel-first execution; competency coverage; nine evidence milestones; pilot-scoped pre-development alignment tiers/gate; lightweight paths; domain workflows remain authoritative |

## Design Principle: Tool-Agnostic Core
All definitions in `AGENTS.md`, `agents/`, `skills/`, and `workflows/` are **tool- and vendor-agnostic** plain Markdown. They must not rely on proprietary syntax, frontmatter, or features specific to Cursor, Claude, OpenAI, or any other AI coding tool.

Tool-specific configurations (rules, hooks, MCP configs, prompt wrappers) live under `adapters/` and reference the core definitions rather than duplicating them. The exception is a path a tool discovers natively and cannot be pointed elsewhere (for example `.opencode/agents/`, `.cursor/agents/`, and `.cursor/rules/`): the adapter stays there as the only copy, and `adapters/` holds its documentation.

### Context Resolution Order
When files overlap, resolve authority in this order:
1. `AGENTS.md` — canonical agent roster, skills/workflows index, and workspace policy.
2. `agents/` — source of truth for each specialist role's mission, responsibilities, and boundaries.
3. `skills/` and `workflows/` — source of truth for repeatable procedures and cross-role collaboration.
4. `.cursor/rules/` — Cursor-specific adapter detail only; references `AGENTS.md` rather than duplicating it.
5. `.cursor/agents/` and `.opencode/agents/` — thin tool shims that load the matching file in `agents/`.

## Canonical Content vs. Platform Adapters
- `agents/<stage>/<role>.md` is the canonical role content; `AGENTS.md` is the policy and roster index; `skills/` and `workflows/` are authoritative procedures.
- Native agent shims (`.opencode/agents/`, `.cursor/agents/`) hold platform-specific frontmatter, permissions, and model metadata plus a pointer to the canonical role file. `.cursor/rules/` holds native always-on/file-scoped guidance that points to the core without duplicating role bodies. Platform configuration stays in native configuration; never duplicate role bodies or add platform frontmatter to `agents/`.
- See `adapters/README.md` for the canonical adapter contract and native discovery verification.

## Source of Truth
- **Live task state/ownership:** GitHub Projects `gnovoab/ai-task-board` via `delivery-lead`.
- **SHA-bound review verdicts:** PR comments inspected with `gh pr view`; the human code owner retains merge authority.
- **Pre-development agreement records (pilot-scoped):** append-only, digest-bound Implementation Agreement comments on the authoritative task issue via `delivery-lead`, distinct from post-development PR SHA-bound verdicts; procedure in `workflows/engineering-lifecycle.md`.
- **Durable framework decisions:** `docs/decisions/` ADRs; project-specific decisions remain in each project repository.
- **Outcome-driven requirements (owner-approved 2026-12-24; amended 2026-12-24):** [docs/outcome-driven-requirements.md](docs/outcome-driven-requirements.md) — mandatory outcome-driven standard for new business requirements, reuse of existing objectives/epics/stories/tasks, incremental backlog alignment, completion versus accepted outcomes, canonical logical DESIGN/BUILD/VERIFY stages (evidence milestones 1–4/5–6/7–9), work-item fields, evidence-based Definition of Ready, separate BUILD grooming, Definition of Done layers, derived read-only BOARD visibility requirements, honest enforcement matrix, and unchanged owner command semantics (no new tracker, capability family, schema, field, status, agent, platform, gate or spend).

## Adapters (`adapters/`)
Thin bridges that point individual AI tools at the core definitions. See `adapters/README.md` for install steps.
- `adapters/cursor/` — docs for the native subagent shims in `.cursor/agents/` and rules in `.cursor/rules/` (no install step)
- `adapters/claude/` — docs for the native subagent shims in `.claude/agents/` and runtime policy in `.claude/settings.json` (no install step; no `CLAUDE.md`, which would suppress native `AGENTS.md` loading)
- `adapters/opencode/` — docs for the native subagent shims in `.opencode/agents/` (no install step)
- `adapters/openai/` — OpenAI Codex notes (Codex reads `AGENTS.md` directly)

## Branching & Pull Request Policy
- **Never push directly to `main`.** All changes go through a branch and a pull request.
- **Branch names:** `feature/<short-name>`, `fix/<short-name>`, `release/<version>`, or `chore/<short-name>`.
- **Board-first work tracking:** Every PR must link its `gnovoab/ai-task-board` issue(s); remaining work and follow-ups must live on the board (via `delivery-lead`), never only in the PR body.
- **Agent pre-review:** Before a PR is opened for human review, an agent runs the relevant checklist and records its findings in the PR description. Agents do not submit GitHub review approvals; they record SHA-bound approval comments. Use the Code Reviewer for code and config, QA Engineer for tests and coverage, and Security Reviewer for dependencies, auth, and exposed endpoints.
- **Two-tier review:** Every PR follows `workflows/pr-review-loop.md`. The Code Reviewer reviews first and approves the head SHA. The Principal Developer gives final sign-off on the same SHA only when the PR touches a high-risk path listed in that workflow. Routine PRs need only the Code Reviewer approval. Read-only reviewers never edit files, never commit, and never submit GitHub review approvals: they return their findings and SHA-bound verdict (`Code Reviewer: APPROVED @ <head SHA>`, `Principal Developer: APPROVED @ <head SHA>`, or `Request Changes`) to their parent session; the parent posts with `gh pr comment` when it has shell, otherwise `delivery-lead` has no shell and forwards the exact verdict to the author session (or another owner-designated shell-capable session) to post verbatim and record that the verdict is relayed and is not tamper-proof. The author applies every change. Approval is bound to the SHA, so any new push requires re-approval (for a clean merge from `main`, see the carry-over rule in `workflows/pr-review-loop.md`). Approval comments are checked by the owner before merge; they are not a required status check.
- **Human decision (owner-only merge target, 2026-12-24, owner approval #458):** Only the code owner performs every merge. The owner-approved target is GitHub-enforced owner-only merge; changing this boundary requires a new explicit owner decision, and technical enforcement is not yet achieved (no claim of technical enforcement). Agents never merge, self-approve, or bypass protected gates or required checks; the App key remains held. Autonomy runs through testing, review, independent assurance, and verification up to merge. The prior bounded "Pilot — Delegated Capability Merge Execution" exception in [workflows/pr-review-loop.md](workflows/pr-review-loop.md) is retired/closed (historical records on `gnovoab/ai-task-board#215` and `#179` are preserved). GitHub does not allow an author to approve their own pull request, so for a single-maintainer repository the required GitHub approval count stays at 0. The merge gate is the required status checks below, a completed agent pre-review, the Code Reviewer approval comment, and the Principal Developer approval comment when Tier 2 applies (all for the same head SHA). For PRs touching dependencies, auth/session, or exposed endpoints, the Security Reviewer returns a conditional, advisory SHA-bound verdict (`Security Reviewer: APPROVED @ <full head SHA>` or `Request Changes`), which is not part of the required merge gate. When a second maintainer joins, raise the required approvals to 1 and update this section.
- **Required status checks:** In the `projects/<project>/` service repositories, the `backend`, `frontend`, and `security` checks must be green before merge; `./gradlew check` (backend) and `npm run check` (frontend) remain the local quality gates there. The framework root repository builds no service, so there the required checks are the checks its own `.github/workflows/` defines (for example a documentation/lint job and a secret-scan job), which branch protection on `main` enforces once that workflow has landed on `main`.
- **Merge rule:** Only merge when every Blocker and Critical or High finding from the pre-review is resolved, unless the documented override path in `workflows/pr-review-loop.md` is followed and recorded on the PR. For pilot-scoped tasks, a missing, stale, invalidated, digest-mismatched, or unexplained mandatory pre-development agreement reference is a Blocker under this rule.

## General Engineering Guidelines
- Keep changes focused, minimal, and well-tested.
- Follow project conventions and existing patterns before introducing new abstractions.
- Never commit secrets, credentials, or environment-specific tokens.
- Measure outcomes with Verified, Proxy, or Unavailable evidence labels; no speculative telemetry, artificial workloads, agent-activity or ticket-count optimisation; see [docs/metrics.md](docs/metrics.md).

## Baseline Backend Standards
- **Data Models:** Use Java `record`s for DTOs, API payloads, and immutable value objects.
- **Resilience:** Apply circuit breakers and retry policies (default: 3 retries with backoff on transient failures, only where a repeat is safe) on external service calls. Unknown outcomes follow `skills/architecture/integrity-and-uncertain-outcomes.md`.
- **Observability:** Emit structured logs (never logging PII or secrets), expose metrics/health endpoints, and propagate distributed traces.
- **API Documentation:** Document all REST endpoints with OpenAPI 3.1 (Swagger / springdoc-openapi).
- **Static Analysis & Architecture:** Enforce Spotless (formatting), Error Prone + NullAway (compile-time bug & null-safety checks), and ArchUnit (architecture rules) in Gradle (`./gradlew check`).
- **Testing & Coverage:** Maintain full unit test and integration test coverage for all business logic and external boundaries, enforced with JaCoCo coverage thresholds and Pitest mutation testing in Gradle.
