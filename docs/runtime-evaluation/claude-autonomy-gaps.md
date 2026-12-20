# Claude runtime: autonomy gaps and Task Coordinator credential feasibility

Recorded 2026-12-20. The target is autonomous execution within approved governance boundaries. This record separates **one-time owner authorisations** (legitimate, expected) from **recurring manual intervention** (a gap to remove). Evidence labels follow [docs/metrics.md](../metrics.md).

## Gap register

| Gap | Class | Today | Path to close |
| --- | --- | --- | --- |
| Merge execution | Recurring manual | Owner merges every pull request; the pilot delegation covers only owner-listed pull requests and needs an owner-provisioned credential that Claude does not hold | Owner may later extend the bounded delegation record to Claude; separate gated decision |
| Product QA evidence collection | Recurring manual (temporary model) | Protected previews need owner-side access or a project-wide bypass secret that would also open production; the owner declined the bypass | Capability requirement: autonomous, secure, preview-scoped Product QA access (for example per-deployment access that cannot touch production, or a non-production environment with its own protection) |
| Task Coordinator credential | One-time | Not provisioned; classic token not yet authorised | See feasibility below |
| Unattended recovery | Recurring manual | An in-session scheduled prompt exists only while the terminal stays open; a closed terminal resumes only when a human starts a session | An external supervisor or scheduler outside the session (not provisioned; needs owner approval) |
| Terminal reattachment | Recurring manual | Resume by session id works from any directory, by title only from the same directory; no automatic reattach | Launcher records the last session id per role; supervised reattach |
| Shell-access containment (Security Reviewer Medium, PR #88) | Outstanding security requirement | The Platform Operator, Task Coordinator and coordinator hold shell access; containment rests on written role rules and argument-order-dependent deny patterns, so a rewritten `gh api` write is not matched | Technically enforced guard (pre-command allowlist for write-capable `gh` and `git push`) and the L4 read-only or scoped credential work; not an accepted permanent limitation |
| Preview access for Product QA | Outstanding requirement | Fine-grained tokens cannot cover user-owned Projects; a write-capable token in a read-only preview was rejected; temporary Option S: synthetic evidence now, owner checks the real board on the existing production deployment after merge, conditional on mandatory acceptance gates | Secure, autonomous, preview-scoped, read-only access that cannot touch production |
| Activation and lifecycle | One-time, then partly manual | `.claude/activation` is `coordinator=disabled`; the flip needs a reviewed change and Phase 1 acceptance; interrupted-child, stale-epoch, quota-recovery and long-run tests remain | Reviewed activation change; remaining P0 tests after the quota reset |

## Task Coordinator account: feasibility findings

| Question | Finding | Source or label |
| --- | --- | --- |
| Collaborator roles on a personal-account repository | A single collaborator level: read and write, including pushing and merging pull requests in that repository. No Triage level; read-only is not possible on private personal repositories | GitHub documentation, permission levels for a personal account repository (Verified by reading) |
| Can Triage and Writer be combined as proposed | No. Triage does not exist for a personal repository; the account would hold write access to the task-board repository itself | Same source |
| User-owned Projects | Project collaborators get Read, Write or Admin on the project; an item is visible only with permission on the repository it belongs to | GitHub documentation, managing access to projects |
| Fine-grained token for user-owned Projects | The fine-grained permission reference lists no user-level Projects permission; its Projects entries are organisation-level. So a fine-grained token cannot be relied on for a user-owned board | Verified by reading; behaviour to be confirmed by a test once an account exists |
| Minimum token | Classic token with `project` and `repo` scopes is the likely minimum; its reach is bounded by what the account can access | Likely, unverified until tested |
| Effective boundary | The account would have write access to the private task-board repository only, and none to any code repository, so it could not push or merge there | Design intent; verify with denied-push and denied-merge tests |
| Credential isolation | A separate GitHub CLI configuration directory isolates configuration only. The macOS Keychain protects the token at rest but does not isolate it from other processes of the same macOS user: the `security` command runs from this session's shell against the login keychain (probe with a nonexistent item; no credential read). Access isolation therefore comes from the token's bounded reach (the account can access only the board repository), the 30-day expiry and revocation, not from storage. A dedicated auto-locking keychain unlocked by the owner per working session limits the exposure window; a separate macOS user would isolate fully | Verified (probe) |
| Revocation and recovery | Delete the token, then remove the collaborator and the project role; the account can be disabled by the owner; recovery is a new token | Procedure; to verify |

Residual risk to record: write access to the task-board repository means the account can push to that repository's branches. It holds no board-repository code, but the owner should confirm that is acceptable before classic-token creation is authorised. No setup instructions are issued until the owner confirms feasibility; nothing was created or tested.
