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

### Slices
- One slice = one behavior or one acceptance-criteria group (e.g. login by email or username; account lockout; refresh-token rotation; logout; self-exclusion check at login; deposit screen & states).
- Guidance: keep the production diff under about 400 changed lines. If it grows past that, split the slice.
- Measure it before review: `git diff --numstat main...HEAD`, summing added and deleted lines for production paths and excluding the stack's test paths from the table above.
- The Code Reviewer checks this budget first. If the production diff is over about 400 lines, the reviewer requests a split and does not start the line-by-line review. The author splits the slice, or the code owner approves an exception in the PR.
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
- Before pushing, the stack gate (`./gradlew check` or `npm run check`) must pass on the branch head. Never weaken or disable a gate to make it pass.
- Framework workarounds are allowed only with the root cause written in the commit body. Do not bypass Spring-managed beans or type-safety checks to get past a wiring error. Find the cause first.
- No secrets, tokens, or local overrides in any commit.

### Pattern reference
- Before writing new code, find an existing feature that solves the same kind of problem (controller, service, persistence, error handling, config binding, UI route/state, tests). Follow it, and name that file in the PR description. This is the main protection for harmony.

## Steps

1. **Plan the slice.** Read the spec, the OpenAPI contract (and `design/ui-spec.md` + `design/tokens.json` for frontend), and the pattern reference. List the commits you expect. Confirm the slice's semantics are pinned in the spec, acceptance criteria, OpenAPI contract, or the dispatch brief's **Pinned decisions**; if unpinned, **STOP-and-report to `project-coordinator` before coding** with options — do not invent semantics or provenance claims in code, PR, or commit text, and do not cite a decision without its recorded ID.
2. **Create the slice branch** from an up-to-date `main`.
3. **Implement in small commits**, following the rules above. Keep the branch pushed so work is not lost.
4. **Open the PR** when the slice is complete. Use a draft until the stack gate (`./gradlew check` or `npm run check`) is green on the head SHA. The description includes:
   - spec link and acceptance-criteria IDs covered
   - commit list
   - pattern reference
   - what is deliberately not in this slice
   - stack gate result (`./gradlew check` or `npm run check`) on the head SHA
   - open questions
5. **Request the Code Reviewer review through `project-coordinator`** and follow `workflows/pr-review-loop.md` (plus `qa-engineer` per-slice live-browser and axe verification for frontend slices). Do not invoke reviewers directly; `project-coordinator` dispatches the reviewer and posts its SHA-bound verdict with `gh pr comment`.
6. **Respond to review in new commits.** Use `fix(<scope>): <finding ID> <summary>`. Reply on each thread with the commit SHA, or with reasoning if you disagree. Do not force-push during review unless the reviewer agrees. Keep history visible to reviewers.
7. **Hand off to the principal through `project-coordinator`** (only for slice PRs that touch a high-risk path) only after the Code Reviewer approves the head SHA. Ask `project-coordinator` to post `Ready for Principal sign-off @ <full head SHA>` and dispatch the Principal Developer.
8. **Apply principal findings** the same way as step 6. Wait for `Principal Developer: APPROVED @ <SHA>` on the current head before the code owner merges.
9. **After merge**, pull `main` and start the next slice from it.

## Quality Checklist (per slice)
- [ ] Slice is one behavior or AC group, production diff under about 400 lines.
- [ ] Every commit compiles and has one concern.
- [ ] Pattern reference named and followed.
- [ ] No suppressed gates, no weakened thresholds, no secrets.
- [ ] Stack gate (`./gradlew check` or `npm run check`) green on the head SHA.
- [ ] Code Reviewer approval (and Principal Developer approval where required) recorded for the same SHA before merge.
