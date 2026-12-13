# AI Engineering Playbook

Tool-agnostic definitions of specialist AI roles, repeatable procedures, and delivery workflows for building and reviewing **Java / Spring Boot / Gradle** software — plus frontend, API, and DevOps work around it.

The point is reproducibility. Instead of re-inventing prompts in every session, each task maps to a role, a written procedure, and a set of gates. Everything here is plain Markdown, so the same playbook works whether you drive it from Cursor, Grok, Claude Code, OpenAI Codex, or OpenCode.

> **Start with [`AGENTS.md`](AGENTS.md).** It is the entry point: project context, the full role roster, the skills and workflows index, and the delivery policy. This README is only a map.

## Repository Layout

```text
AGENTS.md              Entry point: context, roster, policy, baseline standards
agents/                20 specialist roles, grouped by lifecycle stage
skills/                Step-by-step procedures (skills/backend/ and skills/frontend/)
workflows/             End-to-end collaboration and review loops
adapters/              Thin bridges to specific tools (no role content copied)
scripts/               Thin, tool-agnostic preflight launchers (e.g. coordinate.sh)
.opencode/agents/      Native OpenCode subagents (the adapter itself)
.cursor/agents/        Native Cursor subagents (the adapter itself)
.cursor/rules/         Native Cursor rules (the adapter itself)
docs/                  Tutorials
.github/               CODEOWNERS and the PR template
projects/<project>/    Your work, e.g. projects/jobber/ (gitignored)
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

## Where Development Work Lives

This repository is the framework. Real work goes in `projects/`, one folder per product or experiment:

```text
projects/
  jobber/            (example) Gradle build, source, tests, Docker, docs for that product
```

- **Root = framework.** Never put application code, build files, or project docs at the root.
- **`projects/` = work.** Each project is self-contained and owns its own toolchain (and its own git repository if it needs history).
- **Work stays local.** `projects/*` is gitignored except `.gitkeep`, so experiments never ship with the framework and the playbook stays portable.
- **Journals follow suit.** Build logs go in `journal/<project>/`, also gitignored.

OpenCode discovers `AGENTS.md` and `.opencode/agents/` by walking up from where you start, but paths named in a prompt resolve from your working directory — so launch at the root.

## Roles by Stage

| Stage | Roles |
| --- | --- |
| **01 Discovery** | `idea-validator`, `business-analyst` |
| **02 Design** | `architect`, `api-designer`, `product-designer` |
| **03 Build** | `project-scaffolder`, `backend-developer`, `frontend-developer`, `devops-cicd` |
| **04 Verify** | `qa-engineer`, `security-reviewer`, `code-reviewer`, `principal-developer`, `enterprise-reviewer` |
| **Meta** | `project-coordinator`, `build-chronicler`, `process-analyst`, `upgrade-advisor`, `playbook-curator`, `task-coordinator` |

Responsibilities, routing rules, and model tiering are defined in [`AGENTS.md`](AGENTS.md) — edit them there, not here.

## Workflows

| Workflow | File | Purpose |
| --- | --- | --- |
| Feature Development | `workflows/feature-development.md` | Design, implementation, testing, and review of new features |
| Bug-Fixing | `workflows/bug-fixing.md` | Triage, root-cause analysis, fix, and regression verification |
| Release Management | `workflows/release-management.md` | Release readiness, sign-off, versioning, and deployment |
| Two-Tier PR Review | `workflows/pr-review-loop.md` | Code Reviewer first, author applies, Principal Developer signs off per head SHA |
| Slice Delivery | `workflows/slice-delivery.md` | Small commits, one slice per branch, one PR per slice, stack gate, then review |

## Skills

| Skill | File |
| --- | --- |
| Resilience Patterns | `skills/backend/resilience-patterns.md` |
| Observability Setup | `skills/backend/observability-setup.md` |
| Gradle Static Analysis & Coverage | `skills/backend/gradle-static-analysis.md` |
| OpenAPI 3.1 Documentation | `skills/backend/openapi-documentation.md` |
| Spring Boot Testing | `skills/backend/spring-boot-testing.md` |
| Concurrency & Security Hardening | `skills/backend/concurrency-and-security-hardening.md` |
| Design System & UX Standards | `skills/frontend/design-system-and-ux-standards.md` |
| OpenAPI, Auth, and State | `skills/frontend/openapi-auth-and-state.md` |
| Frontend Testing & Gates | `skills/frontend/frontend-testing-and-gates.md` |

## Using It With Your Tool

| Tool | Setup |
| --- | --- |
| **OpenCode** | Nothing. `.opencode/agents/` is discovered natively, so every role is available as a subagent. See [`adapters/opencode/`](adapters/opencode/README.md) and the [tutorial](docs/opencode-tutorial.md). |
| **Grok CLI** | Nothing. Grok reads `AGENTS.md` as project rules. See the [tutorial](docs/grok-cli-tutorial.md). |
| **Cursor** | Nothing. `.cursor/agents/` and `.cursor/rules/` are discovered natively. Open a new chat after a shim change. See [`adapters/cursor/`](adapters/cursor/README.md). |
| **Claude Code** | Copy `adapters/claude/CLAUDE.md` to the repository root and `adapters/claude/agents/*.md` to `.claude/agents/`. |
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

## Delivery Policy

- No direct pushes to `main`; every change goes through a branch and a pull request.
- Branch names: `feature/<name>`, `fix/<name>`, `release/<version>`, `chore/<name>`.
- Agents pre-review and record findings. They never merge, and never submit a GitHub review approval: the Code Reviewer records a SHA-bound approval comment on every PR, and the Principal Developer on every backend PR and on high-risk frontend PRs (required at merge only when Tier 2 applies).
- The code owner merges, and any new push requires re-approval.
- See [`workflows/pr-review-loop.md`](workflows/pr-review-loop.md) for the full loop.

## Design Principles

- **Tool-agnostic core.** `AGENTS.md`, `agents/`, `skills/`, and `workflows/` contain no proprietary syntax, frontmatter, or tool-specific features.
- **Thin adapters.** Tool behaviour lives in `adapters/` and points at the core.
- **No generated copies.** When a tool discovers config at a fixed path (`.opencode/agents/`, `.cursor/agents/`, `.cursor/rules/`), the adapter stays there as the only copy.
- **Delete an adapter, keep the core.** Removing any tool integration must not break the definitions.

## Documentation

- [`AGENTS.md`](AGENTS.md) — the operating model and policy
- [`docs/opencode-tutorial.md`](docs/opencode-tutorial.md) — running the playbook with OpenCode subagents
- [`docs/grok-cli-tutorial.md`](docs/grok-cli-tutorial.md) — running the playbook from the Grok CLI
