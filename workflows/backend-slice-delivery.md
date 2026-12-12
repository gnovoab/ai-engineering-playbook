# Backend Slice Delivery

## Purpose
Build backend features as small, reviewable commits, grouped into one pull request per slice. Small slices let the Code Reviewer and the Principal Developer judge each change properly.

## Trigger
Any backend implementation task that comes from a spec, SDD increment, or OpenAPI contract.

## Participants
- **Backend Developer (owner):** Plans the slice, writes the commits, opens the PR, and applies review feedback.
- **Code Reviewer (tier 1):** Reviews every slice PR.
- **Principal Developer (tier 2):** Final sign-off on every slice PR, per `workflows/pr-review-loop.md`.

## Rules

### Slices
- One slice = one behavior or one acceptance-criteria group (e.g. login by email or username; account lockout; refresh-token rotation; logout; self-exclusion check at login).
- Guidance: keep the production diff under about 400 changed lines. If it grows past that, split the slice.
- Measure it before review: `git diff --numstat main...HEAD`, summing added and deleted lines for production paths and excluding test paths (`src/test/`).
- The Code Reviewer checks this budget first. If the production diff is over about 400 lines, the reviewer requests a split and does not start the line-by-line review. The author splits the slice, or the code owner approves an exception in the PR.
- One slice per branch, named `feature/<spec>-<slice>` and created from `main`.
- Slices are not stacked by default. The next slice starts from `main` after the previous PR merges. Stacking needs the code owner's approval.
- Keep the working tree to the current slice. Do not leave another slice's work uncommitted in the same tree.

### Commits
- One concern per commit: for example, schema or entity, repository, domain or service logic, controller and OpenAPI, behavior tests, config.
- Refactors go in their own `refactor:` commits. Never mix a refactor into a feature commit.
- Messages follow Conventional Commits: `<type>(<scope>): <summary>`, with a body that explains why.
- Each commit compiles and its touched tests pass (`./gradlew compileJava compileTestJava` plus the targeted tests). Run `spotlessApply` before committing.
- Before pushing, `./gradlew check` must pass on the branch head. Never weaken or disable a gate to make it pass.
- Framework workarounds are allowed only with the root cause written in the commit body. Do not bypass Spring-managed beans to get past a wiring error. Find the cause first.
- No secrets, tokens, or local overrides in any commit.

### Pattern reference
- Before writing new code, find an existing feature that solves the same kind of problem (controller, service, persistence, error handling, config binding, tests). Follow it, and name that file in the PR description. This is the main protection for harmony.

## Steps

1. **Plan the slice.** Read the spec, the OpenAPI contract, and the pattern reference. List the commits you expect.
2. **Create the slice branch** from an up-to-date `main`.
3. **Implement in small commits**, following the rules above. Keep the branch pushed so work is not lost.
4. **Open the PR** when the slice is complete. Use a draft until `check` is green on the head SHA. The description includes:
   - spec link and acceptance-criteria IDs covered
   - commit list
   - pattern reference
   - what is deliberately not in this slice
   - `./gradlew check` result on the head SHA
   - open questions
5. **Request the Code Reviewer review** and follow `workflows/pr-review-loop.md`.
6. **Respond to review in new commits.** Use `fix(<scope>): <finding ID> <summary>`. Reply on each thread with the commit SHA, or with reasoning if you disagree. Do not force-push during review unless the reviewer agrees. Keep history visible to reviewers.
7. **Hand off to the principal** only after the Code Reviewer approves the head SHA. Comment `Ready for Principal sign-off @ <full head SHA>`.
8. **Apply principal findings** the same way as step 6. Wait for `Principal Developer: APPROVED @ <SHA>` on the current head before the code owner merges.
9. **After merge**, pull `main` and start the next slice from it.

## Quality Checklist (per slice)
- [ ] Slice is one behavior or AC group, production diff under about 400 lines.
- [ ] Every commit compiles and has one concern.
- [ ] Pattern reference named and followed.
- [ ] No suppressed gates, no weakened thresholds, no secrets.
- [ ] `./gradlew check` green on the head SHA.
- [ ] Code Reviewer approval and principal approval recorded for the same SHA before merge.
