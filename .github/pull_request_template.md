## Decision / Evidence Card
<!-- Concise top-level card. Put detailed traceability behind the authoritative evidence links instead of repeating it here. Write "None" for a decision or human action only when the linked evidence shows none is needed. -->
- **What changed:** <!-- One or two sentences; link the requirement, ADR, or issue. -->
- **Decision required (if any):** <!-- Decision and options, or "None" when justified by linked evidence. -->
- **Applicable head SHA:** <!-- Exact full applicable head SHA; update after every push. -->
- **Verification evidence and outcomes:** <!-- Relevant checks, tests, and reviews with pass/fail outcome on this SHA. -->
- **Visual evidence:** <!-- For user-visible changes: before/after screenshot or short recording where relevant and available (prefer existing QA/Playwright/local preview evidence with synthetic or sanitised data), or `No visible change`, `Not applicable`, or `Visual evidence not captured — <reason/limitation>`. Proportionate only, not a gate: do not add browser runs solely for this field; if new capture would materially increase verification effort, record the limitation instead of adding proof obligations. Never include secrets, PII, real customer data, or raw sensitive logs. -->
- **Authoritative evidence links:** <!-- Links to traceability, spec, PR comments, CI checks, board issue, and supporting sections. -->
- **Not done / residual risk:** <!-- Deliberately out of scope, follow-ups, known limitations, or "None" only when justified. -->
- **Required human action (if any):** <!-- Such as merge decision, or "None" when justified by linked evidence. -->

## Linked Work
<!-- Required: link the gnovoab/ai-task-board issue(s). Remaining work and follow-ups live on the board. -->
- Board issue(s) (`gnovoab/ai-task-board`):
- ADR (where applicable): <!-- Link a framework ADR in docs/decisions/ or the project ADR; write "not applicable" otherwise. -->
- Spec, contract, or acceptance criteria (where applicable):
- Pre-development alignment (pilot-scoped tasks only): <!-- Task reference, Alignment Tier, agreement revision label, private-board reference. Leave blank when not pilot-scoped; never paste agreement body, threat details, PII, or secrets. -->

## Type of Change
- [ ] feat: new capability
- [ ] fix: bug fix (includes a regression test)
- [ ] refactor: no behavior change
- [ ] docs / framework: agents, skills, workflows, AGENTS.md, adapters
- [ ] build / ci: Gradle, pipeline, dependencies

## Repository Scope
Select the section that applies and complete its checks, then mark the other section not applicable.
- [ ] Framework root (`AGENTS.md`, `agents/`, `skills/`, `workflows/`, `adapters/`, `scripts/`, `docs/`, `.github/`, `.opencode/`, `.cursor/`): complete the Framework Root Checks.
- [ ] Service project (`projects/<project>/`): complete the Service Project Checks and the Quality Gates below.

### Framework Root Checks
- [ ] Markdown lint passes locally (`npx --yes markdownlint-cli2@0.24.2 "**/*.md" "#node_modules"`)
- [ ] Shell script syntax passes locally (`bash -n scripts/*.sh`)
- [ ] Relevant validators pass locally (`./scripts/validate-agents.sh`; add `./scripts/validate-workflows.sh` when workflow routing changes)
- [ ] Root `lint` and `secrets` checks are green on the head SHA
- [ ] Linked board issue(s), ADR link where applicable, and spec or doc references are updated

### Service Project Checks
- [ ] `backend`, `frontend`, and `security` checks are green on the head SHA
- [ ] Linked board issue(s) and project ADR link where applicable are recorded

## Agent Pre-Review
<!-- Record each agent's findings. Agents do not approve. Label findings Blocker, Suggestion, or Nit. -->
- [ ] Code Reviewer (`agents/04-verify/code-reviewer.md`): findings recorded below
- [ ] QA Engineer (`agents/04-verify/qa-engineer.md`): tests, coverage, and `@DisplayName` checked
- [ ] Security Reviewer (`agents/04-verify/security-reviewer.md`): needed for the triggers under `## Security approval` in `workflows/pr-review-loop.md`
- [ ] Architect (`agents/02-design/architect.md`): needed for API changes; OpenAPI summaries and tags checked

Findings:
<!-- Paste the Blocker, Critical, and High findings and how each was resolved. Public repository: give only finding IDs for security findings. -->

### SHA-bound reviewer verdict comments
<!-- Read-only reviewers return findings and SHA-bound verdicts to their parent session; the parent posts with gh pr comment when it has shell, otherwise delivery-lead has no shell and forwards the exact verdict to the author session (or another owner-designated shell-capable session), which posts it verbatim and records that it is relayed and not tamper-proof. Each verdict comment must name the relevant full head SHA (for example `Code Reviewer: APPROVED @ <full head SHA>`). These comments are not GitHub review approvals and do not replace the human code owner's merge authority. Any new push invalidates prior approval and requires a fresh SHA-bound verdict on the new full head SHA. Security Reviewer verdicts are the exception: they follow `## Security approval` in `workflows/pr-review-loop.md` (never posted by the author session; on a public repository, verdict line and finding IDs only). -->

## Quality Gates
- [ ] `./gradlew spotlessApply check` passes locally
- [ ] No suppressions added (`@SuppressWarnings`, Error Prone or NullAway exclusions) without a justification comment
- [ ] New tests have a `@DisplayName`
- [ ] OpenAPI spec loads at `/v3/api-docs` and Swagger UI loads, if the API changed

## Security
- [ ] No secrets, tokens, or PII in code, config, logs, or test data
- [ ] No new dependency, or the dependency was reviewed for known CVEs

## Human Approval
- [ ] Code owner has read the agent pre-review and made the merge decision (solo repo: no required approval count; `check` must pass)
