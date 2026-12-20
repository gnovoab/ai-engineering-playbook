# Claude Code activation path and bounded credential proposal

Status: proposal for owner decision. Nothing here activates the Claude coordinator, widens a credential or changes a gate. Restricted adapter integration (pull request #82: shims, settings, disabled launcher, staged guard) is distinct from unrestricted activation (`.claude/activation` reading `coordinator=enabled`).

## Shortest compliant sequence

1. Merge PR #82 (restricted integration; three independent approvals recorded; clean sync with `main` verified, own diff unchanged).
2. Merge the Platform Operator change (canonical runtime-neutral role, Claude shim, ADR-0007 amendment, validator exemption for global roles). It is prepared on a branch stacked on #82.
3. Decide the Task Coordinator credential (below). Without it, a Claude `task-coordinator` must not be given board write access.
4. Activation security review: Security Reviewer and Principal Developer review a small change that flips `.claude/activation` only after the checklist below is evidenced.
5. Phase 1 behavioural acceptance with recorded transcripts: all roles resolve from root and a nested repository; technical denials hold (reviewer write, shell escape, merge, push, board mutation); reviewers retrieve their own evidence; delegation limits; stale-SHA rejection; ownership preservation; quota snapshot; worktree-trust carry-over.
6. A Claude project-coordinator records review verdicts and uses `task-coordinator` for board writes. No dependency on OpenCode.

## Activation checklist (evidence required before the flip)

- Restricted integration merged; the flip is a separate reviewed change.
- Effective settings verified on the exact head: sandbox fail-closed, no unsandboxed retry, deny rules active.
- Reviewer guard remains unwired unless formally approved after observed enforcement and a hook-failure test.
- Task Coordinator credential decision recorded (below).
- Phase 1 acceptance items 1 to 7 evidenced.
- Rollback: restore `.claude/activation` to `coordinator=disabled`.

## Task Coordinator credential options

Board writes use GitHub Projects, which for a user-owned project needs a token that can also act on the account's repositories. The risk is merge capability, not board writes.

| Option | Effect | Residual risk | Recommendation |
| --- | --- | --- | --- |
| A. Reuse the owner's existing command-line login | No new credential; pattern denies, sandbox and the server-side push-to-main protection remain | Merge is blocked by pattern rules only, not technically | Acceptable only for restricted, supervised use |
| B. Separate free GitHub account with access to the private task-board repository only | Technically cannot merge or push in any code repository; board and issue writes only | New credential; owner creates account, invites it, creates a time-limited token | Recommended for unattended operation |
| C. Branch rules requiring a second approver | Blocks self-merge for everyone | Not available for a single maintainer | Not usable now |

Proposed bounded token for option B: fine-grained where the platform allows it, read and write on issues and projects of the task-board repository only, 30-day expiry, stored in the operating-system keychain through the CLI login (never in files or chat), revoked on a reviewed termination condition (activation rollback, expiry, unexpected use). A classic token would need a recorded ADR-0002 waiver and is not proposed.

## Owner decisions required

1. Choose the credential option (A for supervised restricted use, B for unattended operation).
2. Authorise the activation review once the checklist is evidenced.
3. Merge the pull requests in the order above.
