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
| Credential isolation | Needs a dedicated credential store (separate GitHub CLI configuration directory) so the existing owner login and other agents never share it; the CLI's account switching is global, so it must not be used | To verify |
| Revocation and recovery | Delete the token, then remove the collaborator and the project role; the account can be disabled by the owner; recovery is a new token | Procedure; to verify |

Residual risk to record: write access to the task-board repository means the account can push to that repository's branches. It holds no board-repository code, but the owner should confirm that is acceptable before classic-token creation is authorised. No setup instructions are issued until the owner confirms feasibility; nothing was created or tested.

## 2026-12-24 security containment and runtime isolation findings

Recorded 2026-12-24 from the completed P0/P1/P2 proof of concept (POC), local lifecycle scripts and an independent read-only Security review and re-validation. Tracker items: #458, #252, #382, #405, #406, plus the #276/#453 App key hold. Evidence labels follow [docs/metrics.md](../metrics.md). This section distinguishes native runtime limitations from Software Factory configuration failures.

### Scope

- POC covered the existing Colima `agents` VM/containers and local lifecycle scripts.
- Independent read-only Security review and re-validation found no Blocker, Critical or High finding after remediation.
- Live host lanes remain unverified and uncontained.
- No active sessions, CASINO repository or repository configuration were changed.

### Native runtime limitations (Verified)

- **OpenCode:** no OS sandbox; filesystem, environment and shell restrictions are application-level rules only.
- **Claude:** sandboxing is configuration- and workspace-dependent. The host user settings (`~/.claude/settings.json`) hold only partial filesystem sandbox configuration; repository and launcher settings add sandbox flags.
- **Provider and network:** model-provider processing and outbound provider network egress are inherent, not locally enforced.
- **Cross-runtime:** there is no native cross-runtime isolation between OpenCode and Claude.

### Software Factory configuration failures (Verified by configuration evidence)

- The host OpenCode/default launch environment inherits unrelated provider API keys and `SSH_AUTH_SOCK`.
- A broad personal GitHub CLI credential is reachable from same-user processes.
- Same-user configuration files are writable by the agent process.
- Platform Operator role definitions contradict each other across the canonical role file, the Claude shim and the OpenCode global configuration: canonical is non-coordinator/no-dispatch; the Claude shim exposes read-only tools plus a restricted Bash guard and no Edit/Agent; the OpenCode global configuration allows implementer/reviewer subagents.
- Required delegation and communication capabilities are missing.
- An inactive reviewer guard and unreviewed dirty host bash-guard changes were noted; they were not modified by this work.

### Reversible containment for new launches (Verified at environment/script level)

- Scrubbed launchers drop unnecessary provider keys and `SSH_AUTH_SOCK`; OpenCode retains only the required `OPENROUTER_API_KEY`.
- The Claude default launch drops Docker/socket environment variables and sanitizes settings to remove the Docker socket allowlist.
- These changes are interim launch-time containment, not OS boundaries; active host sessions are unchanged.

### Isolated runtime proof of concept (Verified container/technical; independent re-validation)

- Non-root uid/gid 10001, read-only root filesystem, dropped capabilities and no-new-privs, limits of 1 CPU, 1 GiB and 256 pids, and `NSpid`.
- Only `lo` network; host paths, sockets and credentials are invisible inside the container.
- Clean workspace archive: 428 files, hash matched.
- Lifecycle scripts provision/start/status/stop/reset/recover/cleanup/backup/restore/rollback; recovery cleans the workspace by default.
- The config volume exposes only root-owned policy/probes.
- Provisioning/install containers use dedicated firewalled networks blocking the host gateway `192.168.5.2` while public package egress works.
- Offline OpenCode and Claude Linux CLI version checks verified against public npm packages; the host OpenCode macOS 2.6.4 differs.

### CASINO workload validation in VM-local isolation (Verified; independent log review)

- Clean `origin/main` `76ae746894560b0a082204bfa06128bef715ea8a` archive hash matched.
- Frontend `npm run check`: 23 files, 419 tests pass.
- Backend `./gradlew check`: 103 suites, 836 tests pass.
- Backend `./gradlew pitest`: 1347 mutations, 86% >= 80% threshold, test strength 90%, with the documented pre-existing `partial="true"` / 63 RUN_ERROR caveat (#255).
- Testcontainers containers ran on the VM-local Docker default bridge, so the #406 host-gateway residual remains for containers: only the JVM/tests were blocked via the scoped uid OUTPUT rule; the per-container guard failed.
- No host mounts, credentials or Docker socket were used.

### Acceptance status

- **Verified:** container isolation and boundaries (not host lanes); lifecycle automation at script level; CASINO local build/test/mutation with the residual above.
- **Unavailable / blocked pending owner decisions:** live model-driven sessions, scoped model/GitHub credentials, GitHub-enforced owner-only merge restrictions, VM-global gateway firewall/proxy and managed auto-start.
- #406 remains a Medium residual; sandbox and reviewer limitations above are recorded accurately.
- Keep the #276/#453 App key hold and do not operate unattended until independently validated.
