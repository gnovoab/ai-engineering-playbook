# Claude runtime: autonomy gaps and GitHub authentication direction

Recorded 2026-12-20. The target is autonomous execution within approved governance boundaries. This record separates **one-time owner authorisations** (legitimate, expected) from **recurring manual intervention** (a gap to remove). Evidence labels follow [docs/metrics.md](../metrics.md).

## Gap register

| Gap | Class | Today | Path to close |
| --- | --- | --- | --- |
| Merge execution | Recurring manual | Owner merges every pull request; the pilot delegation covers only owner-listed pull requests and needs an owner-provisioned credential that Claude does not hold | Owner may later extend the bounded delegation record to Claude; separate gated decision |
| Product QA evidence collection | Recurring manual (temporary model) | Protected previews need owner-side access or a project-wide bypass secret that would also open production; the owner declined the bypass | Capability requirement: autonomous, secure, preview-scoped Product QA access (for example per-deployment access that cannot touch production, or a non-production environment with its own protection) |
| Task Coordinator and merge-execution authority | Outstanding requirement | Dedicated-account proposal suspended; Claude is to use the existing GitHub CLI authentication with equivalent technical enforcement; not yet satisfied | See the revised direction below |
| Unattended recovery | Recurring manual | An in-session scheduled prompt exists only while the terminal stays open; a closed terminal resumes only when a human starts a session | An external supervisor or scheduler outside the session (not provisioned; needs owner approval) |
| Terminal reattachment | Recurring manual | Resume by session id works from any directory, by title only from the same directory; no automatic reattach | Launcher records the last session id per role; supervised reattach |
| Shell-access containment (Security Reviewer Medium, PR #88) | Outstanding security requirement | The Platform Operator, Task Coordinator and coordinator hold shell access; containment rests on written role rules and argument-order-dependent deny patterns, so a rewritten `gh api` write is not matched | Technically enforced guard (pre-command allowlist for write-capable `gh` and `git push`) and the L4 read-only or scoped credential work; not an accepted permanent limitation |
| Preview access for Product QA | Outstanding requirement | Fine-grained tokens cannot cover user-owned Projects; a write-capable token in a read-only preview was rejected; temporary Option S: synthetic evidence now, owner checks the real board on the existing production deployment after merge, conditional on mandatory acceptance gates | Secure, autonomous, preview-scoped, read-only access that cannot touch production |
| Activation and lifecycle | One-time, then partly manual | `.claude/activation` is `coordinator=disabled`; the flip needs a reviewed change and Phase 1 acceptance; interrupted-child, stale-epoch, quota-recovery and long-run tests remain | Reviewed activation change; remaining P0 tests after the quota reset |

## GitHub authentication: revised direction (supersedes the dedicated-account proposal)

Owner direction 2026-12-20: the dedicated GitHub account, classic-token provisioning and separate-keychain proposals are **suspended** and none of the three storage options is selected. Claude should use the existing authenticated GitHub CLI architecture that the other runtimes use, with equivalent security outcomes. Findings so far (metadata and documentation only; no credential value read, no authentication changed):

| Question | Finding | Label |
| --- | --- | --- |
| Effective token scope | The existing login is a classic OAuth token with `repo`, `workflow`, `project`, `read:org` and `gist` scopes, stored in the macOS keyring. Its reach is every repository and Project the owner can access, including push, merge and administration | Verified (scope listing only) |
| Merge gate on `main` | Required checks `lint` and `secrets`, strict up-to-date, administrators included, force-push disabled, **zero required approvals**. Any write-capable token that sees green checks can merge, so approval gates are procedural, not technical | Verified |
| Where this runtime can enforce | Settings-level `PreToolUse` hooks run inside subagents and can allowlist exact argument vectors (observed in Phase 0 probes); the sandbox limits network hosts and writable paths. Pattern deny rules alone are order-dependent and incomplete (Security Reviewer Medium on PR #88) | Verified (probe) and Doc |
| What cannot be enforced in one macOS user account | Any process of the user can print the token (`gh auth token`) or read the keyring (the `security` command ran from this session's shell against a nonexistent probe item). Containment of a shell-capable role is therefore an argument-level allowlist plus denial of token-printing and interpreter or network escape routes, not credential isolation | Verified (probe, no value read) |
| Fine-grained token alternative | Not available for user-owned Projects, so the broad classic scope cannot simply be narrowed | Verified by reading documentation |
| Shortest compliant path (proposal, not implemented) | One reviewed, settings-delivered `PreToolUse` guard for Bash-capable roles that permits only exact read forms and the specific board and issue operations on `ai-task-board`, denies `gh pr merge`, `gh api` with any write method, `gh auth token`, `git push`, interpreters and raw HTTP clients, and fails closed. Merge execution stays owner-only unless a bounded delegation record exists. No new credential, no unlocking step, no change to global authentication | Proposal; needs Security Reviewer and Principal Developer review |
| Cross-factory requirement | The same argument-level enforcement, token-print denial and zero-approval-merge exposure apply to OpenCode and Cursor; they are not satisfied merely because those runtimes are established | Requirement |

Remaining Claude-specific limitation: until the guard exists and is accepted, Bash-capable roles stay under written rules and pattern denies only, so the Task Coordinator remains activation-gated.
