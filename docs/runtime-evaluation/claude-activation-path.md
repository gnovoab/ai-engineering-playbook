# Claude Code activation path and bounded credential proposal

Status: owner decision recorded (2026-12-20): Option A, restricted supervised use only. The former `.claude/activation` file-based launcher interlock is removed; no `.claude/activation` stop switch exists. Machine-wide protections are enforced through the installed `~/.claude/settings.json` overlay (denies and fail-closed switches only; it applies to every Claude session on the machine), validated by the Claude launchers and reported by `scripts/doctor.sh`; the replacement stop procedure is below. No new credential is created; the historical proposal and checklist below are retained with the current stop procedure.

## Recorded owner decision (2026-12-20)

**Decision (owner, 2026-12-20): Option A.** The Claude runtime reuses the owner's existing GitHub CLI login (`gnovoab`, scopes `gist`, `project`, `read:org`, `repo`, `workflow`) for Task Coordinator board writes. No new credential is created.

**Use limit:** restricted, supervised use only, as the activation path rates Option A. The owner stays reachable and reads progress from `#238` and the board. Unattended operation requires switching to Option B (separate free account) as a separate, reviewed decision.

**Delegation and credential limitation:** no merge or push-to-main authority is delegated to the Claude runtime; the owner performs every merge. Option A reuses the owner's existing login, so merge and push capability is limited by pattern denies and the sandbox only, not technically; the L4 credential-containment and merge-restriction control ([gnovoab/ai-task-board#227](https://github.com/gnovoab/ai-task-board/issues/227)) remains open, and Option B is required before any unattended use. No new credential, token scope or credential flow is created.

**Residual risk accepted by the owner:**

- The login can merge pull requests, push and change boards. Merge is limited for Claude by pattern denies and the sandbox only (documented gap L4), not technically.
- `main` on the framework and `online-casino` requires 0 approving reviews, so a write token can merge.
- A Claude Bash role can reach the login (evidence: `gh auth status` succeeds inside the Claude sandbox).

**Compensating controls in force:** installed machine-wide overlay (`~/.claude/settings.json`) carries only denies and fail-closed switches and applies to every Claude session on the machine; launch wrappers validate the installed overlay and refuse to launch when missing or invalid; `scripts/doctor.sh` reports `overlay.installed`; deny rules for merge, force-push, push to `main`, `gh api` PUT; root-anchored Edit/denyWrite on `.claude/**`, `AGENTS.md`, `agents/` and framework control files; subagent depth 1; read-only reviewer shims; the owner performs every merge. Use remains restricted and supervised only.

**Replacement stop procedure (no `.claude/activation` switch):** on unexpected merge/push/board action, on a failed Phase 1 probe, or on the owner's instruction:
1. Stop active Claude sessions.
2. Owner removes or restores `~/.claude/settings.json` from the pre-activation backup (and restores any approved repository settings change if needed).
3. New launches through `scripts/claude-operator.sh`, `scripts/claude-provider.sh` and `scripts/coordinate.sh --cli claude` refuse to start while the overlay is missing or invalid, and `scripts/doctor.sh` reports `overlay.installed` `FAIL` until a valid overlay is reinstalled.
4. This is not a technical kill switch for already-running or direct sessions; the owner stops those directly. Revisit Option B if supervision becomes a bottleneck.

## Shortest compliant sequence

1. Merge PR #82 (restricted integration; three independent approvals recorded; clean sync with `main` verified, own diff unchanged).
2. Merge the Platform Operator change (canonical runtime-neutral role, Claude shim, ADR-0007 amendment, validator exemption for global roles). It is prepared on a branch stacked on #82.
3. Decide the Task Coordinator credential (below). Without it, a Claude `task-coordinator` must not be given board write access.
4. Activation security review: Security Reviewer and Principal Developer review a small change that installs the machine-wide overlay (denies and fail-closed switches only) after the checklist below is evidenced; launchers validate the installed overlay before launch.
5. Phase 1 behavioural acceptance with recorded transcripts: all roles resolve from root and a nested repository; technical denials hold (reviewer write, shell escape, merge, push, board mutation); reviewers retrieve their own evidence; delegation limits; stale-SHA rejection; ownership preservation; quota snapshot; worktree-trust carry-over.
6. A Claude project-coordinator records review verdicts and uses `task-coordinator` for board writes. No dependency on OpenCode.

## Activation checklist (evidence required before installation)

- Restricted integration merged; overlay installation is a separate reviewed change.
- Effective settings verified on the exact head: sandbox fail-closed, no unsandboxed retry, deny rules active.
- Reviewer shims remain read-only with no shell, write or MCP; any guarded reviewer shell profile is separate work.
- Task Coordinator credential decision recorded (below), and delegation/credential limits above remain stated.
- Phase 1 acceptance items 1 to 7 evidenced.
- Rollback: follow the replacement stop procedure above (owner stops sessions and removes or restores the installed overlay).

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

1. Choose the credential option (A for supervised restricted use, B for unattended operation). **Decided 2026-12-20: Option A for supervised use only; Option B remains required for unattended operation.**
2. Authorise the overlay activation review once the checklist is evidenced.
3. Merge the pull requests in the order above.
