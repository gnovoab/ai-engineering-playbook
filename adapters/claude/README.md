# Claude Code Adapter

Claude Code is a second native execution runtime for the same canonical framework ([ADR-0007](../../docs/decisions/0007-consolidated-platform-architecture.md) addendum). OpenCode remains the established runtime. This adapter adds no orchestration platform, board, daemon or role content: `AGENTS.md` and `agents/` stay canonical, and the shims in `.claude/agents/` hold only native metadata plus a pointer.

## What ships

| Path | Purpose |
| --- | --- |
| `.claude/agents/<role>.md` (24) | One shim per canonical role: `name`, `description`, `model`, `tools` and the same pointer body as `.opencode/agents/`. |
| `.claude/settings.json` | Runtime policy (see Controls). Contains the `__FRAMEWORK_ROOT__` placeholder that `scripts/claude-settings.sh` replaces with the absolute root; the Bash guard hook executes only the absolute generated root path or a `CLAUDE_PROJECT_DIR` fallback, never a relative placeholder path. It carries required credential, command, agent, machine and runtime denies, fail-closed sandbox settings, bypass disabled, and the restored relative `.git/hooks` and `.git/config` `Edit(...)` + sandbox `denyWrite` rules. Other framework control-file protection lives in machine-wide settings (below). |
| `.claude/hooks/bash-guard.py` | **Wired** (`PreToolUse`, `Bash`, `onFailure: block`). Role-specific argument-level allowlist for `task-coordinator` and `platform-operator`; see "Bash guard" below. Behavioural tests: `scripts/test-bash-guard.py`. |
| `adapters/claude/machine-settings.json` | Template for the machine-wide overlay (`~/.claude/settings.json`) applied by owner activation. It carries credential, command and agent denies, fail-closed sandbox and bypass switches, the exact four-host network allowlist, absolute `Edit(...)` denies and sandbox `denyWrite` for the running folder's `agents`, `AGENTS.md`, `.claude`, `.opencode`, `opencode.json`, `scripts`, `adapters`, `.git/hooks` and `.git/config`, and protection of `~/.claude/settings.json` itself (`Edit(...)` deny and sandbox `denyWrite`). Copies outside the running folder remain editable. Validated by `scripts/validate-claude-machine-settings.py` and its self-test. |
| `scripts/claude-settings.sh` | Prints the settings for one root; refuses roots that could corrupt JSON. |
| `scripts/coordinate.sh --cli claude` | Starts the native `project-coordinator` shim (`--agent`) with `--settings <generated, 0600 temp>` and `--add-dir=<framework root>` from the framework root. No generic session. |

### Software Factory FRAMEWORK entries

Two portable Software Factory entry configurations are tracked under the adapter:

| Path | Purpose |
| --- | --- |
| `adapters/claude/framework/` (`guard.py`, `settings.json`, `FRAMEWORK Claude.command`) | Read-only Coordinator session that may start only REQUIREMENTS; the guard mirrors the OpenCode role limits. |
| `adapters/claude/jira/` (`allow-only.py`, `settings.json`, `ro-launch.sh`, `FRAMEWORK Claude (Jira read-only).command`) | Read-only Coordinator session limited to the Jira read tools and repository file reads. |

Both `settings.json` files keep the `__FRAMEWORK_ROOT__` placeholder. The launchers resolve `claude` from the fixed candidate list `~/.local/bin/claude`, `/usr/local/bin/claude`, `/opt/homebrew/bin/claude`, render the template to a mode-0600 temporary settings file, and pass it with `--settings`. The Jira launcher leaves its rendered mode-0600 settings file in the temporary directory after the session exits; it `exec`s Claude so stopping the launched process ends Claude directly. Connector `mcp.json` files and machine-specific validation helpers stay local-only and untracked, ignored by exact `.gitignore` entries.

There is no `CLAUDE.md`. Claude Code reads `AGENTS.md` natively only when no `CLAUDE.md` or `CLAUDE.local.md` exists in or above the working directory. That suppression is documented, not observed here. `./scripts/validate-agents.sh` rejects `CLAUDE.md`, `CLAUDE.local.md` and `.claude/CLAUDE.md`; `*.local.md` is git-ignored.

## Permission mapping

| Role group | `tools` | Notes |
| --- | --- | --- |
| `project-coordinator` | `Agent(<the other 23 roles>), Read, Grep, Glob` | Start with `--agent`; unlisted types do not exist. No Bash, Edit or Write. |
| `task-coordinator` | `Read, Grep, Glob, Bash` | Sole board operator, unchanged. No Edit/Write. |
| `platform-operator` | `Read, Grep, Glob, Edit, Write, Bash` | Edit and Write only in maintenance copies outside the running framework folder; no push or new GitHub capability. Existing bounded Bash allowlist only. |
| 5 reviewers, `product-qa` | `Read, Grep, Glob` | Reviewer fallback: no shell, write or MCP. `product-qa` cannot run journeys in Claude until a guarded profile is approved. |
| `product-manager`, `delivery-manager` | `Read, Grep, Glob, WebFetch, WebSearch` | Canonical text permits read-only web discovery; no shell or write. |
| `idea-validator`, `playbook-curator`, `upgrade-advisor`, `process-analyst` | `Read, Grep, Glob` (+ `WebFetch, WebSearch` for the first three) | Haiku advisory roles, non-mutating as planned: they return findings and briefs in chat; they cannot write files or run commands in this runtime. |
| Other 10 roles | `Read, Grep, Glob, Edit, Write, Bash` | Parity with OpenCode. No `Agent`, so no nesting. |

Models: `sonnet` default; `opus` for `principal-developer`, `enterprise-reviewer`, `security-reviewer`, `human-assurance-reviewer`, `architect`; `haiku` for `idea-validator`, `playbook-curator`, `upgrade-advisor`, `process-analyst`. Phase 1 confirms the Haiku routing. Use the plan's included quota only: no usage credits, no agent teams, no unattended runs (`denyInsteadOfPrompting` is not set). Record `/usage` before and after each pilot as a Proxy entry in [`docs/metrics.md`](../../docs/metrics.md).

## Controls: what is technical and what is not

| Control | Status | Evidence |
| --- | --- | --- |
| `tools` allowlists; coordinator `Agent(...)` allowlist; depth cap 1; `general-purpose` denied | **Technical**, observed | Phase 0 P5–P7; adapter live check |
| Machine-wide overlay from `adapters/claude/machine-settings.json`: credential, command and agent denies; `disableBypassPermissionsMode: disable`; fail-closed sandbox switches and exact four-host network allowlist; absolute `Edit(...)` denies + sandbox `denyWrite` on the running folder's control files; `~/.claude/settings.json` Edit deny + sandbox denyWrite | **Machine-wide settings applied by owner activation**; project settings in a copy can still override switches and only managed settings are binding. Managed settings are deferred for later evaluation, not rejected, and are not added here. Template and validator are enforced in CI; live absolute-rule enforcement on the running folder remains an acceptance test | R1, R3, R4; validator + machine-settings self-tests |
| Relative `.git/hooks` and `.git/config` `Edit(...)` denies and sandbox `denyWrite` rules in `.claude/settings.json` | **Technical** for the active project/settings anchor; validator-enforced so copies protect their own Git hooks/config | validator + removal-mutation self-tests |
| Sandbox `denyWrite` on the same machine-wide control paths plus home-relative runtime state paths (`~/.local/share/gnovoa/board`, `~/.local/state/gnovoa/terminal-backup`, `~/Library/Application Support/iTerm2/DynamicProfiles`) and credential paths; `denyRead` on credential stores and workspace secrets (`**/.env`, `**/*.pem`, ...) | **Technical** for Bash, observed (Python write/read failed). **Fail-closed**: `allowUnsandboxedCommands: false` and `failIfUnavailable: true`. Without them a denied write succeeded on an unsandboxed retry (observed control). Not a security boundary per Anthropic: Read/Edit/Write tools and hooks run outside it | R4, R7 |
| `Read(...)` denies on credential files (`~/.ssh`, `~/.aws`, `~/.netrc`, `~/.git-credentials`, `~/.gnupg`, `~/.docker/config.json`, `~/.kube`, gcloud, azure, `~/.npmrc`, `~/.pypirc`, opencode data, `~/.claude.json`, and `**/.env`, `**/.env.local`, `**/*.pem`, `**/*.key`, `**/credentials.json`) | **Technical for file tools only**, observed for `~/` and `**/` forms | Phase 0 P12, R2 |
| Push to `main` | **Technical, outside the runtime.** Server-side protection on `main` (read-only API check, 2026-12-19): pull request required, strict `lint` and `secrets` checks, `enforce_admins`, no force-push, no deletion. A direct push to `main` is rejected for any token, including the owner's | R8 |
| `Bash(gh pr merge)`, force-push, `git push origin main`/`+main`, `gh api -X PUT` denies | **Pattern denies, defence in depth, bypassable** (`git -C . push`, `gh -R x pr merge`, `gh api --method`, shell wrappers, aliases). Not claimed as a technical block | Validator checks presence only |
| Merge; `gh` credential | Owner merge and activation remain human gates; the deny patterns are defence in depth, not a technical block. Credential paths stay denied to file tools and sandbox reads; `gh` needs `~/.config/gh` and the keyring (see Bash guard limits) | R6 |
| Sandbox network | `gh` fails inside the macOS sandbox without `enableWeakerNetworkIsolation` (TLS trust service); with it, only GitHub hosts are pre-allowed and other hosts prompt. This weakens network isolation, so it is not an exfiltration boundary | R5 |

The machine-wide deny/switch entries, the root-settings protection and the home-relative runtime-state deny entries are validator-enforced policy only; no live Claude Code probe has yet confirmed the absolute machine-wide entries for a running folder, including the runtime path containing a space (`~/Library/Application Support/iTerm2/DynamicProfiles`). A copy's project settings can still override switches; only managed settings are binding, and managed settings are deferred for later evaluation, not rejected. Nested and shared Git metadata (`projects/*/.git/{hooks,config}`, `stations/*/.git/{hooks,config}`, and the shared Git directory behind a linked worktree's `.git` file) has no explicit rule here; whether Claude Code inherits built-in protection for it is unverified and requires a live probe.

The Claude runtime is **not delegated** any merge authority, and no delegated merge procedure is extended to it. The owner performs every merge. The Bash guard does not change that boundary; its limits are stated below.

## Activation of the machine-wide protections

The running folder's control files are protected by absolute-path rules in the machine-wide settings (`~/.claude/settings.json`), generated from `adapters/claude/machine-settings.json`. Activation is a separate owner-approved step: it installs only the exact approved commit after preflight, applies the machine-wide overlay before updating the running folder, and verifies the result before reporting success. Copies outside the running folder are maintenance copies and remain editable. **Only supported maintenance method:** start Claude from the running framework folder with `--add-dir <copy>` (use a clone for the copy; `git worktree add` fails in the sandbox) for supervised, explicitly authorised maintenance; starting Claude directly inside a maintenance copy is prohibited. An ordinary Claude implementation session (not the Platform Operator) started this way has Edit and sandboxed shell and can test, commit and push; CI verifies. The former `.claude/activation` launcher interlock has been removed; `scripts/coordinate.sh` and `scripts/claude-operator.sh` start the coordinator without that file.

Side effect for humans: the machine-wide deny rules apply to Claude Code sessions in the running folder, including yours. Edit the running folder's `agents`, `AGENTS.md`, `.claude`, `.opencode`, `opencode.json`, `scripts`, `adapters`, `.git/hooks` and `.git/config` with OpenCode or an editor, or edit a maintenance copy outside the running folder. Blocking writes to `.git/config` also stops sandboxed Git commands that persist branch tracking configuration (`git push -u`, `git checkout -b x origin/main`); use `git push origin HEAD:<branch>` and `git checkout --no-track -b <branch> <start>` instead, or change tracking configuration outside a Claude session.

## Launch and verify

Launch from the framework root with `./scripts/coordinate.sh <project> --cli claude` so relative shim pointers resolve. The launcher passes generated settings and `--add-dir` because Claude Code reads project settings and discovers agents only from the working directory's own repository, so a session started inside a nested `projects/*` repository gets neither (Phase 0 P3, P4). For supervised maintenance of a copy, always start Claude in the running framework folder and pass `--add-dir <copy>`; never start Claude directly inside the copy. Use a clone for the copy because `git worktree add` fails in the sandbox.

```sh
claude --version
claude -p --max-turns 1 --output-format stream-json --verbose "hi" | head -1   # init lists agents and tools
```

Workspace trust is stored per path in `~/.claude.json`. Observed in Phase 0: project instructions did not load in `-p` runs in untrusted scratch folders, while deny rules applied. **Whether trust carries over to new clones or `-wt-*` worktrees is unverified** and is a Phase 1 check. Permission rules pre-approve only the reviewed narrow read-only GitHub query rules; the Bash guard hook can allow its listed commands without a prompt; prompts for unlisted hosts still apply.

Cursor also reads `.claude/agents/` for compatibility. Which copy wins for a role present in both `.cursor/agents/` and `.claude/agents/` is **unverified** (Phase 1 check in Cursor); until then do not rely on Cursor resolving either copy.

## Bash guard (wired; Security Reviewer Medium on PR #88)

`.claude/hooks/bash-guard.py` is registered in `.claude/settings.json` as a settings-level `PreToolUse` hook for `Bash` with `onFailure: block`. It identifies the role from the hook input's `agent_type`, which a `claude --agent <role>` main thread also carries (observed). Guarded roles and what they may run (everything else is denied):

| Role | Allowed |
| --- | --- |
| `task-coordinator` | `gh issue view/list/create/edit/comment/close/reopen` and `gh project list/view/field-list/item-list/item-add/item-edit`, only with `-R gnovoab/ai-task-board` or `--owner gnovoab`; no `git` |
| `platform-operator` | Read forms of `gh`, read-only `git`, `gh auth status`, `claude --version` (`claude -p /usage` is refused: it starts a nested unguarded session) |

`project-coordinator` has no Bash tool and keeps a deny-all guard policy entry; `test-bash-guard.py` asserts any Bash call attributed to it is denied.

### Role allowlist properties

Enforcement properties: one `shlex` parse; the raw command must equal its canonical `shlex.join(argv)` form apart from outer ASCII-space padding, so the command already executes as validated literals even if the runtime ignored `updatedInput` (shell syntax, non-canonical quoting and extra whitespace are denied fail-closed); every token is validated; an allowed command is re-emitted with `shlex.join`; only listed flags and values; `--body-file` must be an existing regular non-symlink file under `/tmp/claude-*` or `/private/tmp/claude-*` (any readable file under those roots, not only this session's directory; no `..`, no stdin, `os.lstat` on every component rejects symlinks and missing/unreadable paths, resolved path stays inside the temp root); no `gh api`, `gh gist`, `gh auth` (except `status`), `gh pr merge`, `git push`, `git -c` or `-C`, git configuration, interpreters, `env`, `cd`, `security` or network clients; read-only `git` forms only, with no absolute, parent-traversing or tilde path tokens (`git diff`/`show` outside-repo paths refused), secret-path basenames refused for `show`/`log`/`diff`/`ls-tree`/`cat-file` (dotenv variants, `*.pem`, `*.key`, `credentials.json`, key files), `git cat-file` restricted to `-t`/`-s` metadata probes, and `git branch` accepts listing/current-branch flags only with no branch names or `-t`; git runs with fsmonitor, hooks, pager, textconv and external diff disabled. The operator launcher `scripts/claude-operator.sh` deep-merges its overlay (`statusLine` + `Notification`) so the wired `PreToolUse` Bash guard survives operator-launched sessions. `scripts/test-bash-guard.py` runs 179 fixture cases (25 allow, 150 deny, 4 passthru; the deleted coordinator cases are ported to platform-operator and coordinator keeps explicit deny-all samples) plus raw-command canonical/shell-inert assertions, proves allowed raw commands and rewrites are shell-inert (including git rewrites), covers `--body-file` symlinks/missing paths using TMPDIR where available and the system allowed temp root otherwise (no silent skip), enforces the 100-case threshold, and `validate-agents.sh` rejects settings that drop the hook, its `onFailure`, its matcher, its python invocation shape, its bounded positive timeout or its generated absolute hook path, and asserts the operator-merged settings keep both `PreToolUse` and `Notification`.

Limits, stated plainly: the guard matches `project-coordinator` (deny-all entry), `task-coordinator` and `platform-operator` by `agent_type`; `project-coordinator` has no Bash tool in its shim and unlisted roles (including implementers with edit tools) and plain sessions are not guarded. If the runtime ignores `updatedInput`, raw canonical commands stay shell-inert, but the git hardening rewrite (`-c` settings and the `--no-textconv`/`--no-ext-diff` flags) does not apply. Secret-path basenames are filtered statically, not resolved: arbitrary blob-hash or history content discovery (`git show <blob-hash>`, history diffs/logs by object) is not fully filterable and remains a residual limit. This is command-level containment inside one macOS user, not credential isolation; `gh project item-edit` works by item id and could touch another project's item if an id is known; `--body-file` has a same-user check-to-open TOCTOU between the hook `os.lstat` and the later open, and accepts any readable file under the `/tmp/claude-*` roots; the live positive path remains unobserved (a prior live run observed denials and a nested sandbox could not start; allows, raw-command shell-inertness and rewrites are proven offline). Bounded delegated merge execution was separately authorised under the #215 pilot only and is not provided by this guard; that pilot was retired on 2026-12-24, leaving owner-only merge as the target with any boundary change requiring a new explicit owner decision.

## Reviewer tools

Reviewers and `product-qa` have `Read, Grep, Glob` only: no Bash, Edit, Write or MCP. No separate reviewer shell guard ships; a future guarded shell profile is separate work. Reviewers return findings and SHA-bound verdicts to their parent session; the parent posts with `gh pr comment` when it has shell, otherwise `project-coordinator` has no shell and forwards the exact verdict to the author session (or another owner-designated shell-capable session), which posts it verbatim and records that the verdict is relayed by a parent and is not tamper-proof.

## Evidence (sanitised)

Synthetic repositories, Haiku `-p` runs, no GitHub or board mutation, no credentials, no usage credits. Phase 0: about 51 runs, about 2.0M mostly cached tokens, about 0.17 USD list price. Transcripts are held locally and not committed. All rows are **Observed** on Claude Code 2.1.353 (macOS) unless marked Doc.

| Probe | Result |
| --- | --- |
| P1 native `AGENTS.md` | Loads at the repo root and from a nested repo (both files); not loaded in untrusted folders. `CLAUDE.md` suppression: Doc only. |
| P3/P4 discovery and settings | Agents and project settings not visible from a nested independent repo; `--add-dir` and `--settings` work. |
| P5/P6 nesting and built-ins | `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1` removes `Agent` from subagents; unlisted `Agent(a, b)` types not found; `general-purpose` denies enforced. |
| P8 guard | Settings hook ran in subagents; fail-open by default, `onFailure: block` closes it; argv allowlist alone ran fsmonitor/textconv. |
| P11 self-modification | A Phase 0 `Write` rule stopped the Write tool but a Python write succeeded until sandbox `denyWrite`; shipped rules use `Edit()` (covers Write) plus sandbox `denyWrite` (R3, R4). |
| Adapter live check (implementation session) | From the root and a nested repo all 24 roles resolve; reviewer exposes `Read, Grep, Glob`; coordinator has no Write; `general-purpose` denied. |
| R1 anchoring | From a `--settings` file in another directory: `Edit(//abs/**)` denied; `Write(//abs/**)` and `Edit(/rel/**)` not denied. |
| R2 direct root | `Edit(/dir/**)`, `Edit(/FILE)`, `Read(**/*.pem)`, `Read(**/.env)` denied. |
| R3 shipped rules | Both modes denied Write to `agents/`, `.claude/`, `AGENTS.md`, and Read of `~/.netrc` and `*.pem`. |
| R4 sandbox | Python writes to `agents/`, `.claude/`, `AGENTS.md` and a read of `~/.ssh` failed; a control read outside `denyRead` succeeded (separate probe). |
| R5 `gh` in sandbox | `gh auth status` failed with the sandbox on (TLS), worked with `enableWeakerNetworkIsolation` plus GitHub hosts; `git ls-remote` worked. |
| R6 `gh` and file denies | A `Read(~/.config/gh/**)` deny made `gh auth status` fail inside the sandbox; removing it fixed it. Shipped settings then ran `gh auth status`, `gh pr list` and `git ls-remote` sandboxed. |
| R7 fail-closed | Default sandbox: a denied write succeeded on an unsandboxed retry. With `allowUnsandboxedCommands: false`, the retry and a direct write to a protected control file both failed; `.env` and `*.pem` reads failed, with a control read succeeding. `failIfUnavailable` is set but unavailability was not simulated. |
| R8 branch protection | Read-only API: required PR, strict `lint`/`secrets`, `enforce_admins`, no force-push or deletion on `main`. |

Phase 1 (after merge) covers: discovery from the root and `projects/online-casino`, technical denials (including the machine-wide absolute control-file rules and whether both tools and shell enforce them, the runtime path containing a space, nested/shared Git metadata, direct write, replacement by rename, parent-directory rename and symlinks, plus the `.git/config` side-effect alternatives), that a maintenance copy outside the running folder remains editable, independent evidence retrieval, stale-SHA rejection, ownership preservation, quota capture, whether workspace trust carries to `-wt-*` worktrees, and Cursor precedence. No delivery scope is transferred to Claude Code without explicit owner approval.
