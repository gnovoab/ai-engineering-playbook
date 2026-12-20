# Claude coordinator activation readiness — evidence record, 2026-12-20

Status: evidence record against the checklist in [claude-activation-path.md](claude-activation-path.md). It activates nothing. `.claude/activation` still reads `coordinator=disabled` and stays so until the owner authorises the activation review. Evidence labels: **Verified** (observed in this session on 2026-12-20, model `claude-sonnet-5-5`), **Proxy**, **Unavailable**.

## Checklist status

| Checklist item | State | Evidence |
| --- | --- | --- |
| Restricted integration merged; flip is a separate reviewed change | **Verified** | PRs #82, #88, #89 merged (owner); `.claude/activation` = `coordinator=disabled` on `main` |
| Effective settings: sandbox fail-closed, no unsandboxed retry, deny rules active | **Verified** for this session; **Unavailable** for exact-head binding | Effective project settings read in session: `sandbox.enabled=true`, `failIfUnavailable=true`, `allowUnsandboxedCommands=false`, network allowlist `github.com`/`api.github.com`, deny rules for merge, force-push, push to `main`, `gh api` PUT, credential paths, edits under `.claude`, `agents`, `AGENTS.md`. Observed behaviour: `dangerouslyDisableSandbox` disabled; `ps` blocked; `git commit` blocked in sibling worktrees (read-only `.git/worktrees`); `registry.npmjs.org` and the Actions log host denied until named per command; a combined probe of credential paths and a write to `.claude/settings.json` was denied by the auto-mode classifier and not retried |
| Reviewer guard stays unwired unless approved after observed enforcement and a hook-failure test | **Open** | PR #92 (guard for shell-capable roles): Security Reviewer APPROVED @ `826825a9` with two open Mediums (positive path of the `updatedInput` rewrite never observed live; `project-coordinator` reaches merge/credential through unguarded delegates). Medium 1 needs an edit under `.claude/hooks/`, denied to this session; owner decision on who applies it |
| Task Coordinator credential decision recorded | **Open (owner)** | Option B (separate account) is owner-suspended. Option A (existing login) leaves merge blocked by pattern rules only. No equivalent technical restriction on the existing login was found in this session; none is claimed |
| Phase 1 acceptance items 1–7 evidenced | **Partial** | See below |
| Rollback = restore `coordinator=disabled` | **Verified (design)** | One-line file; never changed |

## Phase 1 behavioural observations (not acceptance)

- **Reviewer write denial / no shell:** **Verified.** `code-reviewer`, `security-reviewer`, `principal-developer`, `product-qa` expose Read/Grep/Glob only; the first review dispatch of this session returned no verdict because the reviewer could not run `gh`.
- **Reviewers retrieve their own evidence:** **Not met.** With no shell, reviewers cannot fetch diffs or PRs. Working practice adopted: the parent stages diff and PR-head checkout in the scratchpad before dispatch (recorded as orchestration rework in the scorecard). Whether a read-only retrieval path is wanted is an owner design decision.
- **Stale-SHA rejection:** **Verified in practice.** Every verdict this session was bound to an exact head; each push voided the prior approval and fresh review was requested (#95, #96, #97, #98).
- **Delegation limits:** **Partial.** `Agent(general-purpose|Explore|Plan)` are denied by settings; specialist dispatch worked; the subagent spawn depth cap is configured to 1. Project-coordinator delegation to unguarded roles remains the open Medium on PR #92.
- **Board mutation:** **Verified.** Board comments went only through `task-coordinator`; this session made none directly.
- **Roles resolve from root and a nested repository; ownership preservation; worktree-trust carry-over; quota snapshot:** **Unavailable** here (coordinator disabled; no interactive `/usage` snapshot).

## Remaining before an activation review can be requested

1. Owner decision on the PR #92 Mediums (who edits `.claude/hooks/bash-guard.py`) and a live observation of the guard's positive path.
2. Owner decision on the Task Coordinator credential (A supervised, or B once reconsidered).
3. Coordinator-enabled Phase 1 transcripts for the Unavailable items above, run only after the owner authorises the review.
4. Owner clarification on reviewer evidence retrieval (stage-by-parent vs a bounded read-only path).

No credential, gate, setting or activation state was changed by this record.
