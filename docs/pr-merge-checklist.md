# PR Merge Checklist

Short operational checklist to avoid merge churn, stale approvals, and branch conflicts across sequential or batched PR merges.

## Before opening PRs

- Keep at most one open PR per shared hot-spot file at a time (`AGENTS.md`, `workflows/`, `scripts/coordinate.sh`).
- For parallel or cross-vertical streams, Delivery Lead owns shared-file hot-spot tracking and integration-readiness recommendations routed through the coordinator; sequence overlapping paths or split them. Lesson from the PR #63/#64 `AGENTS.md` conflict: when concurrent PRs touch the same canonical file, resolve the merge preserving both authorised scopes and never silently drop either side.
- Cut every new branch from the latest `origin/main`.
- Note in each PR description which shared files the PR touches.

## Before a batch of merges

- List the planned merge order up front in the coordinator's status update; Delivery Lead maintains merge-order visibility for parallel streams. Exact-SHA approvals and clean-merge carry-over follow [workflows/pr-review-loop.md](../workflows/pr-review-loop.md); this guidance introduces no merge queue, auto-merge, or branch-protection change.
- Verify each PR has `mergeStateStatus: CLEAN` and that the required `lint` and `secrets` checks are green on the exact head SHA.
- Confirm the PR's **Decision / Evidence Card** is current for that exact head SHA: what changed, decision required (if any), verification evidence and outcomes, visual evidence where applicable, authoritative evidence links, not done/residual risk, and required human action (if any). Write "None" only where linked evidence justifies it. This checks presentation of existing evidence and adds no new merge gate.
- For pilot-scoped tasks, verify the PR description carries the task reference, Alignment Tier, revision label, and private-board reference, and that the Code Reviewer verified the current agreement revision/digest supplied in the review dispatch brief is valid and matches approved scope (missing, stale, invalidated, digest-mismatched, or unexplained evidence or unapproved scope divergence is a Blocker).

## Approval freshness

- Approvals are SHA-bound. Before asking the code owner to merge, get the head SHA with `gh pr view <PR> --json headRefOid --jq .headRefOid` and confirm the newest `Code Reviewer: APPROVED @` comment—and the newest `Principal Developer: APPROVED @` comment when Tier 2 applies—names that exact SHA.
- When Security approval applies (`workflows/pr-review-loop.md`), confirm `Security Reviewer: APPROVED @` names that SHA too.
- If the branch was updated from `main`, follow the clean-merge carry-over rule in [workflows/pr-review-loop.md](../workflows/pr-review-loop.md): obtain a carry-over comment for the new head SHA before merging.

## Retired: delegated capability merge execution (closed 2026-12-24)

- The bounded "Pilot — Delegated Capability Merge Execution" exception in [workflows/pr-review-loop.md](../workflows/pr-review-loop.md) is retired and closed (owner approval 2026-12-24, #458). Only the code owner merges; agents never merge, self-approve, or bypass protected gates or checks. The owner-only merge target is GitHub-enforced, pending technical enforcement; changing the boundary requires a new explicit owner decision.
- Historical pilot approval records, proof, audit, and revocation evidence on `gnovoab/ai-task-board#215` and `#179` remain preserved and authorise no future merge; no new delegated-merge records are recorded.

## Override: merging with an open `Request Changes` verdict

- Override merges are human-only: the code owner merges, and agents never merge (the former delegated merge pilot is retired). Before the merge, the coordinator requests the owner (or owner-designated shell-capable session) record on the PR (relayed, not tamper-proof): head SHA vs latest approval comments (`gh pr view <PR> --json headRefOid --jq .headRefOid`), the open Blocker/Critical/High finding IDs, the business reason, the follow-up board issue filed before the merge and linked on the PR, the fix owner and target date, and the QA/security status. See [workflows/pr-review-loop.md](../workflows/pr-review-loop.md).
- After the merge, the fix PR is an urgent follow-up; its Tier-1 re-review on the new SHA is still required, and the original `Request Changes` verdict stays on record.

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
