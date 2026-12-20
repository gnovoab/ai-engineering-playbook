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

## Security advisory on option B (2026-12-20, design only)

The stakeholder approved option B in principle, subject to least privilege, Security Review and no additional expenditure. Nothing is provisioned. The Security Reviewer advisory is `ACCEPTABLE WITH CONDITIONS`; its platform statements are recollections that could not be verified from the repository and must be confirmed against GitHub documentation before use.

- **Fine-grained token is probably not achievable as written.** Fine-grained tokens have historically not covered user-owned Projects (v2), and one token covers one resource owner, so a collaborator account may not use it against another user's personal repository. The practical fallback is a classic token (`repo` and `project`, possibly `read:org` for `gh`), which needs a recorded ADR-0002 waiver. Least privilege then comes from the account boundary, not the token scope.
- **Account conditions:** repository role Triage (not Write) on `gnovoab/ai-task-board` and project collaborator role Write (not Admin); no organisation membership, SSH keys, OAuth or GitHub apps or other tokens; two-factor on with recovery material held by the owner; compliance of a machine account with GitHub terms confirmed.
- **Token conditions:** expiry at most 30 days, one live token at a time; revoked on activation rollback, expiry or unexpected use (activity outside the task-board repository or project, an `auth token` call, or the token appearing in a transcript, log or file).
- **Isolation:** subagents in one macOS user and session share the environment and keychain, so the bot credential must not be added to the owner's `gh` keyring. The task-coordinator runs in its own session with a dedicated `GH_CONFIG_DIR` holding only the bot credential, the guard keeps denying `gh auth` (except `status`) and `security`, and the shim has no `Agent` tool. Option B does not by itself provide L4 for the runtime because the owner's credential stays reachable by other Bash roles.
- **Before activating the task-coordinator:** the waiver decision is recorded; the isolation above is probed; a denial probe shows push, merge and access to any other repository fail for the bot; termination conditions are recorded. Board actions are attributed to the bot account; check last-used date and its security log at each rotation (full API audit logs for personal accounts are unverified).

## Owner decisions required

1. Choose the credential option (A for supervised restricted use, B for unattended operation).
2. Authorise the activation review once the checklist is evidenced.
3. Merge the pull requests in the order above.
