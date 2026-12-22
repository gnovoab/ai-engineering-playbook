# Claude Code operations: parity matrix, setup and recovery

Claude Code and OpenCode are independent, competing runtimes sharing the same canonical governance and records. OpenCode is the operational reference, not the controlling runtime. Nothing here touches OpenCode, credentials, plans or billing. Status words: **Verified** (observed), **Configured** (present, not observed live), **Gated** (implemented, blocked by activation or owner action), **Unavailable**.

## Parity matrix

| Capability | OpenCode reference | Claude equivalent | Status |
| --- | --- | --- | --- |
| Roster, skills, workflows | Native shims in `.opencode/agents/` | `.claude/agents/` shims (PR #82) plus canonical Markdown | Verified in isolated sessions; merge pending |
| Platform Operator | Global role | Canonical `agents/meta/platform-operator.md` plus Claude shim | Configured (branch); merge pending |
| Notifications | `macos-notifications` plugin | `scripts/claude-notify.sh` Notification hook (generic text, de-dupe, no content) | Configured; real hook delivery unverified (hook never fired in `-p`) |
| Status line | Subagent status line plugin | `scripts/claude-statusline.sh`: session, role, profile, model, workspace and branch, context, 5h and 7d use with resets, PR | Verified offline with sample input; interactive render unverified |
| PR sidebar | `opencode-pr-sidebar` plugin | PR number and state in the status line (read-only `gh`, 2-minute cache) | Configured; no sidebar equivalent |
| Quota and capacity | `opencode-quota` plugin | Native `/usage`, status-line rate limits, `usage-snapshot` at milestones | Verified |
| Secret guard | `envsitter-guard` | Settings deny rules on credential paths, sandbox | Verified by validators |
| Docs lookup | Context7 MCP | Not installed; web fetch is available; no MCP added (security and redundancy) | Unavailable by decision |
| Funding Levels 0-4 | `.opencode/modes/level-*.json`, `/mode` | `adapters/claude/operating-profiles.json`, `scripts/claude-profile.sh`; only the Pro evaluation profile is ACTIVE | Verified; other levels UNVERIFIED, not invented |
| Model routing | Per-agent models per level | Sonnet default; Opus and Haiku per shim; Pro access to Opus unverified | Configured |
| Terminal identity | OpenCode terminal profiles | iTerm2 dynamic profiles `TOOLING (Claude)` and `FRAMEWORK (Claude)` (distinct colours, badge, window title) | Configured; owner opens them |
| Session naming and resume | Session titles | `--name`; resume by id from any directory, by title only from the same directory; fork | Verified (scratch) |
| Compaction continuity | Context-lifecycle work | `PreCompact`, `SessionStart`, `PostCompact` hooks can inject a checkpoint | Verified (scratch); not enabled in live sessions |
| Independent assurance | Reviewer shims | Isolated read-only reviewer sessions; SHA-bound; evidence records | Verified on M1-A; authoritative recording gated |
| Project coordination | Project coordinator | `project-coordinator` shim | Gated (`.claude/activation` is `coordinator=disabled`) |
| Task Coordinator board writes | Task coordinator | Same role; no bounded credential yet | Gated; owner decision pending |
| Merge execution | Pilot delegated capability | None; owner merges | Not delegated |
| Parallel execution | Subagents | Spawn depth 1; six-session ceiling; one active session recommended | Configured |
| Autonomous wake after quota reset | Not applicable | In-session scheduled prompt only; dies if the session ends | Partial; no unattended resume |

## Setup

1. Merge PR #82 and the Platform Operator change, then `git pull` in your checkout.
2. iTerm2 loads `adapters/claude/iterm2/gnovoa-claude-profiles.json` as a dynamic profile when copied to `~/Library/Application Support/iTerm2/DynamicProfiles/`. Edit the two paths inside to your checkout. Open a window with the profile; remove the copied file to undo.
3. `scripts/claude-operator.sh TOOLING` starts the Platform Operator. `FRAMEWORK` refuses until activation is enabled by a reviewed change. `--dry-run` prints the effective settings summary without starting a session. Canonical `.claude/settings.json` now carries the reviewed Claude-runtime permission resolution from the merged #229 proposal: `permissions.defaultMode: acceptEdits`, `sandbox.autoAllowBashIfSandboxed: true` and eight narrowly scoped read-only GitHub query allow rules (`gh pr view|list|diff|checks`, `gh issue view|list`, `gh run view`, `gh repo view`), alongside the existing deny list, fail-closed sandbox and wired Bash-guard hook. The operator deep-merges hooks (preserving `PreToolUse` + adding `Notification`) and rejects merged settings that weaken deny/sandbox/network/hook/model invariants before launch; no Auto or bypass mode is used. This reconciles the Claude-runtime side of cross-runtime permission defect #229 with its accepted proposal and avoids a competing settings authority; the OpenCode side remains tracked under #229.
4. Profiles: `scripts/claude-profile.sh status|list|set <profile>`. Only ACTIVE profiles can be selected; this never changes billing.
5. Manual provider profiles: `scripts/claude-provider.sh --profile <opencode-go-via-claude-code|openrouter-free> [--dry-run] TOOLING|FRAMEWORK`. Selection is explicit/manual only; no automatic provider switch or paid fallback is implemented. Both profiles pin every model alias and subagent to one model, retrieve the credential from macOS Keychain through fixed `/usr/bin/security`, and fail closed on missing/malformed credentials, unexpected route variables, unknown/unsupported profiles, provider/model-list failures, missing models or (for free OpenRouter) non-zero published pricing. The child process receives a scrubbed minimal environment; unrelated provider keys, cloud-route variables and shell-injection variables are not inherited. Profiles remain `UNVERIFIED` manual-launch evaluation profiles until independent review/evaluation and a separate owner activation/acceptance decision (D2); manual selection/resume is interim, not final acceptance of autonomous continuity.
6. One-time Keychain setup (value is typed at the prompt, never on a command line or in a file; never use a plaintext `.env`): for OpenCode Go `security add-generic-password -a "$USER" -s opencode-go-claude-code -T /usr/bin/security -w` (already established); for free OpenRouter `security add-generic-password -a "$USER" -s openrouter-claude-code -T /usr/bin/security -w`. Model contract: OpenCode Go `https://opencode.ai/inference/go/anthropic` with `deepseek-v4.1-flash`; free OpenRouter `https://openrouter.ai/api` with `z-ai/glm-5.3:free` (exact `:free` id verified with all published pricing fields zero before launch). Provider API keys remain provider-side revocable; rotation is delete + re-add of the Keychain item and revocation/reissue in the provider console; same-user processes can read a Keychain item (recorded platform limitation). Credential setup for OpenRouter is required before its manual profile can launch; no credential is requested/stored by this repository.

7. Provider `--dry-run` is a launch preview, not offline mode: it still reads the Keychain credential and performs the model/pricing preflight network request. Known residual limits pending #229/#230 effective-runtime probes and Platform Operator verification: operator validates canonical/merged settings fail-closed but user/local settings precedence over `--settings` has not been probed; the provider token is held in the Claude process environment (required by Claude Code) and may be visible to inherited child/hook processes until a short-lived helper is approved; preflight relies on standard HTTPS/DNS trust and pricing is time-of-check; same-user Keychain readability applies. Secrets are never passed in operator/curl argv or written to a key file: the provider hands the key to the `env -i` child wrapper over an inherited pipe on fd 3 (the wrapper reads it, closes fd 3, exports `ANTHROPIC_AUTH_TOKEN`, then execs the operator); the launcher unsets its local `KEY` variable after creating the pipe. The token remains in the final Claude process environment as documented above.

## Recovery

- Session ended or terminal closed: start `scripts/claude-operator.sh <NAME>`, then resume by session id, or read the latest continuity checkpoint on the assignment's pull request.
- Quota exhausted: stop; checkpoint is already durable; resume after the reset time in the status line. No paid fallback, no credits.
- Undo everything: delete the copied iTerm2 profile file and the state file `~/.claude/gnovoa-profile`; the scripts change nothing else.

## Environment diagnostic (`scripts/doctor.sh`)

Agents run `scripts/doctor.sh` (or `--json`) to read the environment state; the owner does not. It is read-only: no network calls, no secrets, no writes outside `$TMPDIR`. Each check carries a status (`PASS`, `FAIL`, `INFO`, `UNAVAILABLE`) and an evidence label (`Verified`, `Unavailable`). Exit codes: `0` no check failed (`UNAVAILABLE` does not fail), `1` at least one `FAIL`, `2` usage error. Inside the Claude sandbox, checks that need writes outside `$TMPDIR` (the guard tests) and the Docker socket report `UNAVAILABLE` with the reason; rerun outside the sandbox to verify them.
