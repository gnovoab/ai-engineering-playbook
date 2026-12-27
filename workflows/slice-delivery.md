# Slice Delivery

## Purpose
Build backend and frontend features as small, reviewable commits, grouped into one pull request per slice. Small slices let the Code Reviewer and the Principal Developer judge each change properly.

## Trigger
Any backend or frontend implementation task that comes from a spec, SDD increment, `design/ui-spec.md`, or OpenAPI contract.

## Participants
- **Developer (Backend or Frontend owner):** Plans the slice, writes the commits, opens the PR, and applies review feedback.
- **Code Reviewer (tier 1):** Reviews every slice PR.
- **Principal Developer (tier 2):** Final sign-off on slice PRs that touch a high-risk path, per `workflows/pr-review-loop.md`.

## Rules

### Stack Gates
| Stack | Local & PR Gate | Production Diff Path Exclusion | Tier-2 Principal Sign-Off |
| --- | --- | --- | --- |
| Backend (Java / Spring Boot / Gradle) | `./gradlew check` | `src/test/` | High-risk paths only (see `workflows/pr-review-loop.md`) |
| Frontend (TypeScript / React) | `npm run check` | `**/*.test.*`, `**/*.spec.*`, `e2e/` | High-risk primitives only (auth/session refresh, idempotency, self-exclusion, canvas bridge) |

### Requirement Readiness and BUILD Grooming
- Confirm the evidence-based Definition of Ready in `docs/outcome-driven-requirements.md` before slice planning; keep small/low-risk work lightweight and return specific missing information to BA/PM through `delivery-lead`.
- Requirement readiness and implementation readiness are distinct: after DOR, the accountable developer with QA Engineer and applicable specialists recommends relevant specialists; `delivery-lead` classifies and dispatches using existing task classes, alignment tiers, and objective risk triggers (ADR-0006 status unchanged). Record the approach concisely on the existing item or same Implementation Agreement; no parallel record, tracker, or approval committee; never replaces independent review, required checks, security review, or owner-only merge.

### Slices
- One slice = one behavior or one acceptance-criteria group (e.g. login by email or username; account lockout; refresh-token rotation; logout; self-exclusion check at login; deposit screen & states).
- Guidance: keep the production diff under about 400 changed lines. That default is the slice's size budget; the code owner may set a different approved ceiling in the dispatch brief or PR approval. Exceeding the default budget is normally resolved by splitting the slice — no owner approval is needed. Code-owner approval is required only to keep a slice above the applicable default budget or approved ceiling (recorded in the PR) or to stack a branch on an unmerged slice; the existing exception authority is preserved.
- Measure it before every push and before review: `git diff --numstat main...HEAD`, summing added and deleted lines for production paths and excluding the stack's test paths from the table above. Record the measured production size and the applicable budget or approved ceiling in the PR evidence.
- The Code Reviewer checks this budget first. If the production diff is over the applicable budget or approved ceiling without a recorded code-owner exception, the reviewer requests a split and does not start the line-by-line review. The author splits the slice, or the code owner approves an exception in the PR.

### Implementation Definition of Done
- A slice is ready for formal review only when every applicable normative constraint is traced, proportionate to the change's risk, to code and test evidence. Traceable sources are existing IDs and sections: `REQ-###`/`WI-###`, acceptance-criteria IDs, spec and OpenAPI/UI contract sections, ADR decisions, and security boundaries. Reuse existing IDs and name or link the source section; do not duplicate specs, copy normative prose, or build an exhaustive prose mapping for trivial changes.
- The traceability summary maps each applicable constraint (`REQ-###`, AC ID, security boundary, or named contract/ADR rule) to the code change and the test, check, or verification that proves it. Low-risk docs or trivial fixes may list applicable IDs and evidence inline; high-risk changes (high-risk paths, security boundaries, migrations, configuration or contract changes) list every applicable constraint that could regress.
- A missing applicable mapping, missing test evidence, or unexplained gap returns the slice to the author before formal review dispatch (`delivery-lead` verifies readiness evidence first).
- Early advisory reviews may be requested through `delivery-lead` before the slice is complete. Advisory feedback is not an approval, does not replace the formal SHA-bound review, and does not bypass readiness evidence.
- Never weaken or disable a test or gate to make it pass. Test and quality-gate changes state their root cause and reason in the PR, follow `## Quality standard` in `workflows/engineering-lifecycle.md` (skipped/disabled tests, lowered thresholds, weakened assertions or gates need the documented non-security exception record; narrow suppressions only otherwise), and receive the gate-integrity review in `workflows/pr-review-loop.md`.
- One slice per branch, named `feature/<spec>-<slice>` and created from `main`.
- Slices are not stacked by default. The next slice starts from `main` after the previous PR merges. Stacking needs the code owner's approval.
- Keep the working tree to the current slice. Do not leave another slice's work uncommitted in the same tree.

### Framework Docs & Chore PRs (`gnovoa-ai-space`)
- Application code under `projects/<project>/` always keeps the strict 1-behavior-per-PR rule above.
- Single-theme Markdown docs, tutorials, and non-behavioral playbook clarifications in `gnovoa-ai-space` may be batched into one PR up to `<400` total changed lines, while still respecting at most one open PR per hot-spot file.
- `.github/workflows/*`, `scripts/*`, `.gitignore` and tool ignore files, merge-gate/security policy edits in `AGENTS.md`, and reviewer shims/permissions are excluded from batching—they must stay in dedicated, single-concern PRs subject to the Human Gate.

### Commits
- One concern per commit: for example, schema or entity, repository, domain or service logic, controller and OpenAPI, UI components and tokens, behavior tests, config.
- Refactors go in their own `refactor:` commits. Never mix a refactor into a feature commit.
- Messages follow Conventional Commits: `<type>(<scope>): <summary>`, with a body that explains why.
- Each commit compiles and its touched tests pass (e.g. `./gradlew compileJava compileTestJava` plus targeted tests for backend, or `npm run typecheck` plus targeted Vitest tests for frontend). Run the formatter (`spotlessApply` or Prettier/ESLint fix) before committing.
- Before pushing, the stack gate (`./gradlew check` or `npm run check`) must pass on the branch head.
- Framework workarounds are allowed only with the root cause written in the commit body. Do not bypass Spring-managed beans or type-safety checks to get past a wiring error. Find the cause first.
- No secrets, tokens, or local overrides in any commit.

### Pattern reference
- Before writing new code, find an existing feature that solves the same kind of problem (controller, service, persistence, error handling, config binding, UI route/state, tests). Follow it, and name that file in the PR description. This is the main protection for harmony.

## Steps

1. **Plan the slice.** Read the spec, the OpenAPI contract (and `design/ui-spec.md` + `design/tokens.json` for frontend), and the pattern reference. List the commits you expect. Confirm the slice's semantics are pinned in authoritative sources (spec, acceptance criteria, OpenAPI/UI contract) or a recorded decision in the dispatch brief's **Pinned decisions**; if semantics are absent from those authoritative artifacts and not pinned in a recorded decision, **STOP-and-report to `delivery-lead` before coding** with options — do not invent semantics or provenance claims in code, PR, or commit text, and do not cite a decision without its recorded ID. For pilot-scoped tasks, confirm the pre-development alignment gate in `workflows/engineering-lifecycle.md` is approved (or a human-owner exception is recorded) before coding; the agreement cites the spec, contract, UI spec/tokens, pattern reference, and pinned decisions by reference.
2. **Create the slice branch** from an up-to-date `main`.
3. **Implement in small commits**, following the rules above. Keep the branch pushed so work is not lost.
4. **Open the PR** when the slice is complete. Use a draft until the stack gate (`./gradlew check` or `npm run check`) is green on the head SHA. The description opens with a concise **Decision / Evidence Card** per `.github/pull_request_template.md` (what changed; decision required, if any; exact applicable head SHA; verification evidence and outcomes; visual evidence; authoritative evidence links; not done/residual risk; required human action, if any), followed by the supporting detail:
   - spec link and acceptance-criteria IDs covered
   - risk-proportionate traceability summary (applicable `REQ-###`/AC/security-boundary/contract IDs mapped to code and test evidence; existing IDs reused)
   - measured production diff size and the applicable size budget or approved ceiling (default about 400 lines unless the code owner approved another ceiling)
   - commit list
   - pattern reference
   - what is deliberately not in this slice
   - stack gate result (`./gradlew check` or `npm run check`) on the head SHA
   - any quality-gate threshold, exclusion, scope, or configuration change with its justification
   - for pilot-scoped tasks: task reference, Alignment Tier, agreement revision label, and private-board reference only (never agreement body, threat details, PII, or secrets)
   - open questions
   - For the card's **Visual evidence** field on user-visible changes, provide proportionate before/after screenshots or a short recording where relevant and available (prefer existing QA/Playwright/local preview evidence with synthetic or sanitised data), or state `No visible change`, `Not applicable`, or `Visual evidence not captured — <reason/limitation>`. Do not add extra browser runs solely to populate it; if new capture would materially increase verification effort, record that limitation instead of adding proof obligations. Never include secrets, PII, real customer data, or raw sensitive logs.
5. **Request the Code Reviewer review through `delivery-lead`** and follow `workflows/pr-review-loop.md` (plus `qa-engineer` live-browser E2E and axe WCAG 2.2 AA verification for frontend slices where required by the scenario verification method and `## Quality standard`—CASINO trial per-slice scoping; other projects per-slice checks under `### Other projects during the trial`; configured required checks including Playwright/axe where required remain mandatory). Do not invoke reviewers directly; `delivery-lead` verifies the Decision / Evidence Card and readiness evidence from the authoritative evidence links without reproducing detailed traceability, then dispatches the reviewer, which returns its SHA-bound verdict to the parent session; because `delivery-lead` has no shell, it forwards the exact verdict to the author session (or another owner-designated shell-capable session), which posts it verbatim with `gh pr comment` and records that it is relayed and not tamper-proof. An early advisory review may be requested through `delivery-lead` before completion, but it is not a formal approval. Security Reviewer verdicts are the exception: they follow `## Security approval` in `workflows/pr-review-loop.md` (never posted by the author session; on a public repository, verdict line and finding IDs only).
6. **Respond to review in new commits.** Use `fix(<scope>): <finding ID> <summary>`. Reply on each thread with the commit SHA, or with reasoning if you disagree. Do not force-push during review unless the reviewer agrees. Keep history visible to reviewers.
7. **Hand off to the principal through `delivery-lead`** (only for slice PRs that touch a high-risk path) only after the Code Reviewer approves the head SHA. Ask `delivery-lead` to dispatch the Principal Developer; the author session (or another owner-designated shell-capable session) posts `Ready for Principal sign-off @ <full head SHA>` with `gh pr comment` and records that it is relayed and not tamper-proof.
8. **Apply principal findings** the same way as step 6. Wait for `Principal Developer: APPROVED @ <SHA>` on the current head before the code owner merges.
9. **After merge**, pull `main` and start the next slice from it.

## Coverage, Return Paths, Autonomy and Recovery

- Entry/trigger: any implementation slice from a spec, SDD increment, signed-off `design/ui-spec.md`, or approved OpenAPI contract; small maintenance follows the task tracks in `workflows/engineering-lifecycle.md`.
- Progression and return paths: the stack gate and readiness evidence must be current before review; incomplete evidence returns to the author; failed review returns to the author with fresh SHA-bound re-review; failed verification returns `NOT VERIFIED` gaps or defects to the owning specialist; material changes invalidate only affected evidence and trigger targeted re-verification while unrelated slices continue; unresolved blockers escalate through `delivery-lead`.
- Autonomy and recovery: agents determine the next permitted action from the work item, workflow, and recorded evidence without routine owner intervention; after interruption, context loss, or runtime handover, resume from the latest durable checkpoint and authoritative issue/PR/branch/worktree state per `agents/meta/delivery-lead.md` without duplicate branches, claims, PRs, or repeated valid work.

## Quality Checklist (per slice)
- [ ] Slice is one behavior or AC group, production diff within the default budget or code-owner-approved ceiling, with the measured size recorded in PR evidence.
- [ ] PR description opens with a current Decision / Evidence Card (exact applicable head SHA, verification outcomes, visual evidence status where applicable, not done/residual risk, required human action, authoritative links) that links detailed traceability, while the supporting PR description still retains the required risk-proportionate traceability summary (Step 4 and `workflows/pr-review-loop.md`).
- [ ] Applicable normative constraints (existing `REQ-###`/AC/security-boundary/contract IDs) are traced to code and test evidence at a risk-proportionate level.
- [ ] Every commit compiles and has one concern.
- [ ] Pattern reference named and followed.
- [ ] No unapproved suppressions or weakened thresholds; narrow suppressions only; skipped/disabled tests or weakened gates require the documented non-security exception; configured required checks (including Playwright/axe where required) remain mandatory; no secrets.
- [ ] Stack gate (`./gradlew check` or `npm run check`) green on the head SHA.
- [ ] For pilot-scoped tasks, the pre-development alignment gate is approved (or a human-owner exception is recorded) and the PR references the task, Alignment Tier, and current agreement revision label.
- [ ] Code Reviewer approval (plus Principal Developer and Security Reviewer approval where required) recorded for the same SHA before merge; early advisory feedback is not approval.
