# PR Merge Checklist

Short operational checklist to avoid merge churn, stale approvals, and branch conflicts across sequential or batched PR merges.

## Before opening PRs

- Keep at most one open PR per shared hot-spot file at a time (`AGENTS.md`, `workflows/`, `scripts/coordinate.sh`).
- Cut every new branch from the latest `origin/main`.
- Note in each PR description which shared files the PR touches.

## Before a batch of merges

- List the planned merge order up front in the coordinator's status update.
- Verify each PR has `mergeStateStatus: CLEAN` and that the required `lint` and `secrets` checks are green on the exact head SHA.

## Approval freshness

- Approvals are SHA-bound. Before asking the code owner to merge, run [scripts/check-pr-approvals.sh](../scripts/check-pr-approvals.sh) (`scripts/check-pr-approvals.sh <PR>`, advisory) and confirm the Code Reviewer approval—and Principal Developer approval when Tier 2 applies—names the exact head SHA.
- If the branch was updated from `main`, follow the clean-merge carry-over rule in [workflows/pr-review-loop.md](../workflows/pr-review-loop.md): obtain a carry-over comment for the new head SHA before merging.

## After each merge

- Re-check the remaining open PRs.
- If the next PR in order is `BEHIND`, update it from `main` once, obtain carry-over approval for the new head SHA, and re-verify checks.
- Do not update branches speculatively before the next merge is about to happen.

## Working tree hygiene

- Use a separate `git worktree` per parallel agent.
- Never switch branches in a shared checkout while another agent is working in it.

## Reviewer verification

- Reviewers must verify diffs with git (`git diff <approved> <head>`).
- If shell access is unavailable, the reviewer's verdict must state that explicitly.

## Board sync

- After each merge, close the matching `gnovoab/ai-task-board` issue and record the merge SHA in a comment.

## Repo-level fix

- Enabling the GitHub merge queue (or disabling "require branches to be up to date before merging") is the repo-level fix for sequential merge churn; changing branch protection settings is a code-owner decision.
