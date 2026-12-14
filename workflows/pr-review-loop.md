# Two-Tier PR Review Loop

## Purpose
Review every backend pull request—and any frontend pull request touching high-risk primitives (auth/session refresh, idempotency, self-exclusion, canvas bridge)—in two tiers, each with a clear job, and merge only when both approve the same commit (routine frontend PRs require only Tier-1 Code Reviewer approval):
1. **Code Reviewer** (first tier): correctness, spec conformance, tests, OpenAPI, readability, and quality gates.
2. **Principal Developer** (final sign-off, when Tier 2 applies): harmony and consistency with the codebase, plus a deep concurrency, transaction, and security audit on high-risk areas.

Authors apply every change. Read-only reviewers return findings and SHA-bound verdicts to the parent `project-coordinator` to post via `gh pr comment`; reviewers never commit to the PR branch and never submit GitHub review approvals.

## Trigger
- Every backend PR (code owner decision, 2026-12-11).
- Frontend PRs touching high-risk primitives (auth/session refresh, client-side idempotency, self-exclusion, or the React-to-canvas bridge) follow both tiers.
- Routine frontend-only UI/styling, docs, pure CI, and formatting-only changes follow the Code Reviewer step only.

## Participants
- **Developer (Backend or Frontend author):** Owns the slice branch and PR, applies every comment, re-runs the stack gate, and replies on each thread. Follows `workflows/slice-delivery.md`.
- **Code Reviewer (tier 1):** Reviews every backend and frontend PR first. Approves when no Blocker is open.
- **Principal Developer (tier 2):** Final sign-off after the Code Reviewer approves on every backend PR (harmony review on all; deep audit on high-risk areas) and on frontend PRs touching high-risk primitives.
- **DevOps / CI-CD:** Owns the `check` status check on the PR head.
- **Code owner (human):** Performs the merge.

## Prerequisites
- Each PR comes from one slice branch (`feature/<spec>-<slice>`) created from `main`.
- The target repo has a `main` branch, and every slice branch is cut from it.
- Commit identity and push credentials are set by the code owner.

## Steps

### 1. Open the PR
- Open as draft. Description includes: spec link, acceptance criteria covered, commit list, pattern reference (the existing file the new code follows), and the stack gate (`./gradlew check` or `npm run check`) result on the head SHA.
- Mark ready for review when the stack gate is green on the head SHA.

### 2. Automated gate
- The stack gate (`./gradlew check` for backend; `npm run check` for frontend) must be green on the head SHA. If it is not, the author fixes it before any reviewer is engaged.

### 3. Tier 1: Code Reviewer review
- Review the PR diff against `main`.
- Classify findings as Blocker, Suggestion, or Nit, with `file:line` and a concrete fix.
- Mark any pattern or naming concern that goes beyond the spec as `[harmony]` so the principal can weigh in at tier 2.
- Verdict: `Request Changes` while any Blocker is open; `Approve` when none are open.

### 4. Author applies the Code Reviewer findings
- Read all review comments in full before making any edits so related findings are addressed together.
- Verify each finding against the actual code and spec before changing anything; do not apply suggestions blindly.
- If any comment is ambiguous or conflicts with another requirement, ask for clarification before starting partial implementation.
- Reply on each thread with technical facts (what changed and the commit SHA) or a reasoned rejection—avoid performative agreement.
- Apply every finding. For each, either:
  - push a fix commit and reply with its SHA, or
  - reply with a reasoned rejection.
- Commit each fix group with the finding ID in the message (e.g. `fix(auth): CR-3 reject blank identifier`).
- Re-run the stack gate (`./gradlew check` or `npm run check`) on the new head SHA before pushing. Do not weaken or disable any gate.
- The Code Reviewer re-reviews the delta. Repeat until approval.
- **Any push after an approval needs a fresh review.** This includes a fix commit that looks small. The author does not request Principal sign-off, and does not rely on an earlier `APPROVED` comment, until the Code Reviewer has re-approved the new head SHA.
- If a thread is disputed twice, escalate to the code owner. Neither side overrides the other.

### 5. Code Reviewer approval (bound to a SHA)
- As a read-only reviewer, return the exact SHA-bound verdict (`Code Reviewer: APPROVED @ <full head SHA>`) to the parent `project-coordinator`, which posts it on the PR with `gh pr comment`. Reviewers never submit GitHub review approvals.
- When Tier 2 applies (every backend PR, plus frontend PRs touching high-risk primitives: auth/session refresh, idempotency, self-exclusion, canvas bridge), hand off through `project-coordinator` so it comments `Ready for Principal sign-off @ <full head SHA>` and dispatches the Principal Developer. Routine frontend PRs do not require Tier 2 and are ready for human merge once CI and Tier 1 are green.

### 6. Tier 2: Principal sign-off
- Review the whole PR diff against `main`, using the Code Reviewer's approved threads as context. Do not reopen resolved Code Reviewer threads unless you find a higher-severity issue.
- As a read-only reviewer, return findings (with severity, `file:line`, failure interleaving or reproduction, and the fix) and the SHA-bound verdict to the parent `project-coordinator`, which posts them on the PR with `gh pr comment`. Do **not** commit or push to the PR branch, and never submit GitHub review approvals.
- Verdict: `Request Changes` while any Blocker, Critical, or High finding is open. Otherwise return `Principal Developer: APPROVED @ <full head SHA>` for `project-coordinator` to post with `gh pr comment`.
- Any push after an approval voids that approval. The Code Reviewer re-approves the delta first, then the principal re-approves the new SHA.

### Clean merge from `main` (approval carry-over)
- When a PR branch is updated only by merging `main` (for example via the GitHub "Update branch" button) with no merge conflicts and no edits beyond the merge commit, existing tier 1 and tier 2 approvals carry over if:
  - The required status checks for the repository (see `AGENTS.md`, Branching & Pull Request Policy) are green on the new head SHA.
  - Both the Code Reviewer and the Principal Developer (when Tier 2 applies) return a short carry-over verdict naming the approved SHA, the new head SHA, and the verification that `git diff <approved-SHA> <new-head>` shows only changes from `main` to the parent `project-coordinator`, which posts each carry-over comment on the PR with `gh pr comment`.
- Full tier 1 and tier 2 re-review is required if the PR's own changes differ from the approved diff, if any conflict is resolved, or if any file is edited beyond the merge commit.
- The merge commit itself does not require a new author approval, but both carry-over comments must exist before a human merges.
- Agents still never merge. The code owner merges.

### 7. Merge (human only)
Merge to `main` only when all of these hold for the same head SHA:
- The required status checks for the repository (see `AGENTS.md`, Branching & Pull Request Policy) are all green.
- `Code Reviewer: APPROVED @ <SHA>` exists.
- `Principal Developer: APPROVED @ <SHA>` exists when Tier 2 applies (every backend PR, plus frontend PRs touching high-risk primitives: auth/session refresh, idempotency, self-exclusion, canvas bridge). Routine frontend PRs need only Tier-1 Code Reviewer approval.
- No open Blocker, Critical, or High thread from either reviewer.

Before the human merges, check that the head SHA matches the approvals:
```
gh pr view <number> --json headRefOid --jq .headRefOid
```
Compare the result with the newest `Code Reviewer: APPROVED @` comment and, when Tier 2 applies, the newest `Principal Developer: APPROVED @` comment. If a required approval names an older SHA, the merge is blocked until the reviewer approves the current head. You can also run `scripts/check-pr-approvals.sh` (advisory by default; pass `--strict` to exit non-zero on stale or missing approvals) to inspect open PRs at once.

See [docs/pr-merge-checklist.md](../docs/pr-merge-checklist.md) for the operational merge checklist.

Agents never merge.

### 8. Journal (every verdict and merge)
Only `build-chronicler` writes `journal/<project>/build-log.md`. Subagents (authors and read-only reviewers) return event facts for each event—PR opened, each `Request Changes` or `APPROVED @ <SHA>` verdict, and the merge—and the parent `project-coordinator` launches `build-chronicler` in the same turn.
Facts use the UTC timestamp `YYYY-MM-DD HH:MM UTC`, plus stage, role, technique, artifacts (paths, PR numbers, SHAs, and GitHub comment URLs), and key decisions. Follow the Journal Duty section of `AGENTS.md`.

## Handoff Summary
| From | To | Artifact |
| --- | --- | --- |
| Developer (Backend/Frontend) | Code Reviewer | PR with commit list, pattern reference, and stack gate result |
| Code Reviewer | Developer (Backend/Frontend) | Findings (Blocker, Suggestion, Nit) and `APPROVED @ <SHA>` |
| Developer (Backend/Frontend) | Principal Developer | `Ready for Principal sign-off @ <SHA>` (all backend PRs; high-risk frontend primitives) |
| Principal Developer | Developer (Backend/Frontend) | Harmony and deep-audit findings, then `APPROVED @ <SHA>` |
| Code owner | `main` | Merge commit |

## Exit Criteria
- The merged head SHA has a green stack gate (`./gradlew check` or `npm run check`), a Code Reviewer approval, a Principal Developer approval when Tier 2 applies (every backend PR and high-risk frontend PRs), and zero open Blocker, Critical, or High threads.
