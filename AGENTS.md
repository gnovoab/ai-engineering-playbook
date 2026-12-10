# AGENTS.md

Agent configuration for **gnovoa-ai-space**, a multi-project workspace with backend (Java / Spring Boot / Gradle) defaults.

## Project Context
- **Workspace:** `gnovoa-ai-space` — projects live under `projects/<project>/` (starting with `projects/jobber/`).
- **Backend Defaults:** Java 21 (`--release 21`), Spring Boot 4.2.0, Gradle 9.9.3 via wrapper (`./gradlew`), base package `com.gnovoab.<project>`.
- **Architecture:** Layered, organized by feature package (`controller` → `service` → domain records). Each feature stays in its own package so modules can be split later if needed.
- **Profiles:** `dev` enables Swagger UI, `/v3/api-docs`, and Prometheus. `bootRun` activates `dev` by default. Deployed environments run without it.
- **Quality gates (per backend service):** `./gradlew check` (Spotless, Error Prone, NullAway, ArchUnit, tests, JaCoCo). `./gradlew pitest` for mutation testing (threshold 80%).

## Specialist Agents (`agents/`)
Delegate or adopt the appropriate specialist role depending on the task:

| Role | File | Responsibility |
| --- | --- | --- |
| Business Analyst | `agents/business-analyst.md` | Requirements, human-readable solution docs, SDD/ODD development plans |
| Architect | `agents/architect.md` | System design, architecture decisions, ADRs, scalability |
| API Designer | `agents/api-designer.md` | Contract-first OpenAPI 3.1 design, endpoints, payloads, DX & backward compatibility |
| Backend Developer | `agents/backend-developer.md` | Java / Spring Boot / Gradle implementation, tests, OpenAPI 3.1, resilience & observability |
| Frontend Developer | `agents/frontend-developer.md` | Frontend implementation, UI components, accessibility, client-side testing |
| QA Engineer | `agents/qa-engineer.md` | Test strategy, unit/integration/contract tests, quality gates |
| Security Reviewer | `agents/security-reviewer.md` | Threat modeling, vulnerability review, OWASP & dependency checks |
| Code Reviewer | `agents/code-reviewer.md` | PR reviews, maintainability, style, best practices |
| DevOps / CI-CD | `agents/devops-cicd.md` | Pipelines, containers, infrastructure, deployment |
| Upgrade & Modernization Advisor | `agents/upgrade-advisor.md` | Deprecation tracking, dependency/runtime currency, and incremental upgrade plans |

## Skills (`skills/`)
Task-specific, step-by-step procedures live under `skills/`. When a task matches a skill, follow its instructions in full.

### Backend Skills (`skills/backend/`)
| Skill | File | Purpose |
| --- | --- | --- |
| Resilience Patterns | `skills/backend/resilience-patterns.md` | Timeouts, 3 retries with backoff, and circuit breakers for outbound calls |
| Observability Setup | `skills/backend/observability-setup.md` | Structured logs, metrics, and distributed tracing |
| Gradle Static Analysis & Coverage | `skills/backend/gradle-static-analysis.md` | Spotless, Error Prone, NullAway, ArchUnit, JaCoCo, and Pitest enforced via `./gradlew check` |
| OpenAPI 3.1 Documentation | `skills/backend/openapi-documentation.md` | Contract-aligned OpenAPI 3.1 docs and Swagger endpoint verification |
| Spring Boot Testing | `skills/backend/spring-boot-testing.md` | Unit, slice, and integration testing standards |

## Workflows (`workflows/`)
End-to-end collaboration between specialist agents is defined under `workflows/`:

| Workflow | File | Purpose |
| --- | --- | --- |
| Feature Development | `workflows/feature-development.md` | Design, implementation, testing, and review of new features |
| Bug-Fixing | `workflows/bug-fixing.md` | Triage, root-cause analysis, fix, and regression verification |
| Release Management | `workflows/release-management.md` | Release readiness, sign-off, versioning, and deployment |

## Design Principle: Tool-Agnostic Core
All definitions in `AGENTS.md`, `agents/`, `skills/`, and `workflows/` are **tool- and vendor-agnostic** plain Markdown. They must not rely on proprietary syntax, frontmatter, or features specific to Cursor, Claude, OpenAI, or any other AI coding tool.

Tool-specific configurations (rules, hooks, MCP configs, prompt wrappers) belong under `adapters/` and should reference the core definitions rather than duplicating them.

## Adapters (`adapters/`)
Thin bridges that point individual AI tools at the core definitions. See `adapters/README.md` for install steps.
- `adapters/cursor/` — Cursor `.mdc` rules (copy to `.cursor/rules/`)
- `adapters/claude/` — `CLAUDE.md` that imports `AGENTS.md` (copy to the repository root)
- `adapters/openai/` — OpenAI Codex notes (Codex reads `AGENTS.md` directly)

## Branching & Pull Request Policy
- **Never push directly to `main`.** All changes go through a branch and a pull request.
- **Branch names:** `feature/<short-name>`, `fix/<short-name>`, `release/<version>`, or `chore/<short-name>`.
- **Agent pre-review:** Before a PR is opened for human review, an agent runs the relevant checklist and records its findings in the PR description. Agents do not approve PRs. Use the Code Reviewer for code and config, QA Engineer for tests and coverage, and Security Reviewer for dependencies, auth, and exposed endpoints.
- **Human decision:** The code owner reads the agent pre-review and makes the final merge decision. GitHub does not allow an author to approve their own pull request, so for a single-maintainer repository the required approval count is 0. The merge gate is the `check` status check plus a completed agent pre-review. When a second maintainer joins, raise the required approvals to 1 and update this section.
- **Required status checks:** `./gradlew check` must pass before merge.
- **Merge rule:** Only merge when every Blocker and Critical or High finding from the pre-review is resolved.

## General Engineering Guidelines
- Keep changes focused, minimal, and well-tested.
- Follow project conventions and existing patterns before introducing new abstractions.
- Never commit secrets, credentials, or environment-specific tokens.

## Baseline Backend Standards
- **Data Models:** Use Java `record`s for DTOs, API payloads, and immutable value objects.
- **Resilience:** Apply circuit breakers and retry policies (default: 3 retries with backoff on transient failures, only for idempotent operations) on external service calls.
- **Observability:** Emit structured logs (never logging PII or secrets), expose metrics/health endpoints, and propagate distributed traces.
- **API Documentation:** Document all REST endpoints with OpenAPI 3.1 (Swagger / springdoc-openapi).
- **Static Analysis & Architecture:** Enforce Spotless (formatting), Error Prone + NullAway (compile-time bug & null-safety checks), and ArchUnit (architecture rules) in Gradle (`./gradlew check`).
- **Testing & Coverage:** Maintain full unit test and integration test coverage for all business logic and external boundaries, enforced with JaCoCo coverage thresholds and Pitest mutation testing in Gradle.
