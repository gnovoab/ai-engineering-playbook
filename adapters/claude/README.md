# Claude Code Adapter

Claude Code is a second native execution runtime for the same canonical framework ([ADR-0007](../../docs/decisions/0007-consolidated-platform-architecture.md) addendum). OpenCode remains the established runtime. This adapter adds no orchestration platform, board, daemon or role content: `AGENTS.md` and `agents/` stay canonical, and the shims in `.claude/agents/` hold only native metadata plus a pointer.

## What ships

| Path | Purpose |
| --- | --- |
| `.claude/agents/<role>.md` (24) | One shim per canonical role: `name`, `description`, `model`, `tools` and the same pointer body as `.opencode/agents/`. |
| `.claude/settings.json` | Runtime policy (see Controls). Contains the `__FRAMEWORK_ROOT__` placeholder that `scripts/claude-settings.sh` replaces with the absolute root; the Bash guard hook and the `WorktreeCreate`/`WorktreeRemove` hooks execute only the absolute generated root path or a `CLAUDE_PROJECT_DIR` fallback, never a relative placeholder path. |
| `scripts/claude-worktree-hook.py` | **Wired** via `WorktreeCreate`/`WorktreeRemove` (`onFailure: block`, timeout 30). Creates hook-managed worktrees in the sibling `<framework-root>-worktrees/<name>` base outside `.claude` and the main checkout, branches new worktrees from `origin/main` (fallback local `HEAD`), refuses unsafe names/paths/branches, and removes only clean managed worktrees. Behavioural tests: `scripts/test-claude-worktree.py`. |
| `.claude/activation` | Launcher interlock. Reads `coordinator=enabled` under the recorded owner Option A decision (supervised use only; see Activation boundary and [`claude-activation-path.md`](../../docs/runtime-evaluation/claude-activation-path.md)); `scripts/coordinate.sh --cli claude` refuses to start if it reads `coordinator=disabled` (below). Protected from Claude sessions by the `.claude/**` Edit deny and sandbox write deny. |
| `.claude/hooks/bash-guard.py` | **Wired** (`PreToolUse`, `Bash`, `onFailure: block`). Role-specific argument-level allowlist for `project-coordinator`, `task-coordinator` and `platform-operator`; see "Bash guard" below. Behavioural tests: `scripts/test-bash-guard.py`. |
| `.claude/hooks/ro-guard.py` | **Staged, not wired.** Read-only Bash guard for reviewers; enabled only after formal Security Reviewer approval (below). |
| `scripts/claude-settings.sh` | Prints the settings for one root; refuses roots that could corrupt JSON. |
| `scripts/coordinate.sh --cli claude` | Starts the native `project-coordinator` shim (`--agent`) with `--settings <generated, 0600 temp>` and `--add-dir=<framework root>` from the framework root. No generic session. |

There is no `CLAUDE.md`. Claude Code reads `AGENTS.md` natively only when no `CLAUDE.md` or `CLAUDE.local.md` exists in or above the working directory. That suppression is documented, not observed here. `./scripts/validate-agents.sh` rejects `CLAUDE.md`, `CLAUDE.local.md` and `.claude/CLAUDE.md`; `*.local.md` is git-ignored.

## Permission mapping

| Role group | `tools` | Notes |
| --- | --- | --- |
| `project-coordinator` | `Agent(<the other 23 roles>), Read, Grep, Glob, Bash` | Start with `--agent`; unlisted types do not exist. No Edit/Write. |
| `task-coordinator` | `Read, Grep, Glob, Bash` | Sole board operator, unchanged. No Edit/Write. |
| 5 reviewers, `product-qa` | `Read, Grep, Glob` | Reviewer fallback: no shell, write or MCP. `product-qa` cannot run journeys in Claude until a guarded profile is approved. |
| `product-manager`, `delivery-manager` | `Read, Grep, Glob, WebFetch, WebSearch` | Canonical text permits read-only web discovery; no shell or write. |
| `idea-validator`, `playbook-curator`, `upgrade-advisor`, `process-analyst` | `Read, Grep, Glob` (+ `WebFetch, WebSearch` for the first three) | Haiku advisory roles, non-mutating as planned: they return findings and briefs in chat; they cannot write files or run commands in this runtime. |
| Other 10 roles | `Read, Grep, Glob, Edit, Write, Bash` | Parity with OpenCode. No `Agent`, so no nesting. |

Models: `sonnet` default; `opus` for `principal-developer`, `enterprise-reviewer`, `security-reviewer`, `human-assurance-reviewer`, `architect`; `haiku` for `idea-validator`, `playbook-curator`, `upgrade-advisor`, `process-analyst`. Phase 1 confirms the Haiku routing. Use the plan's included quota only: no usage credits, no agent teams, no unattended runs (`denyInsteadOfPrompting` is not set). Record `/usage` before and after each pilot as a Proxy entry in [`docs/metrics.md`](../../docs/metrics.md).

## Controls: what is technical and what is not

| Control | Status | Evidence |
| --- | --- | --- |
| `tools` allowlists; coordinator `Agent(...)` allowlist; depth cap 1; `general-purpose`/`Explore`/`Plan` denied | **Technical**, observed | Phase 0 P5–P7; adapter live check |
| `Edit(...)` denies on `.claude/`, `AGENTS.md`, `agents/` in two anchorings: `/path` (direct launch from the root) and `//<root>/path` (launcher; single-slash paths anchor at the `--settings` file's directory, not the framework) | **Technical** for Edit/Write tools, observed in both modes. `Write(...)` rules are a no-op and are rejected by the validator | Remediation probes R1–R3 |
| Sandbox `denyWrite` on the same paths and `.claude/activation`; `denyRead` on credential stores and workspace secrets (`**/.env`, `**/*.pem`, ...) | **Technical** for Bash, observed (Python write/read failed). **Fail-closed**: `allowUnsandboxedCommands: false` and `failIfUnavailable: true`. Without them a denied write succeeded on an unsandboxed retry (observed control). Not a security boundary per Anthropic: Read/Edit/Write tools and hooks run outside it | R4, R7 |
| `Read(...)` denies on credential files (`~/.ssh`, `~/.aws`, `~/.netrc`, `~/.git-credentials`, `~/.gnupg`, `~/.docker/config.json`, `~/.kube`, gcloud, azure, `~/.npmrc`, `~/.pypirc`, opencode data, `~/.claude.json`, and `**/.env`, `**/.env.local`, `**/*.pem`, `**/*.key`, `**/credentials.json`) | **Technical for file tools only**, observed for `~/` and `**/` forms | Phase 0 P12, R2 |
| Push to `main` | **Technical, outside the runtime.** Server-side protection on `main` (read-only API check, 2026-12-19): pull request required, strict `lint` and `secrets` checks, `enforce_admins`, no force-push, no deletion. A direct push to `main` is rejected for any token, including the owner's | R8 |
| `Bash(gh pr merge)`, force-push, `git push origin main`/`+main`, `gh api -X PUT` denies | **Pattern denies, defence in depth, bypassable** (`git -C . push`, `gh -R x pr merge`, `gh api --method`, shell wrappers, aliases). Not claimed as a technical block | Validator checks presence only |
| Merge; coordinator Bash scope; `gh` credential | **Partly contained by the Bash guard (below); not isolated: gated by L4 and the activation boundary.** `main` requires 0 approvals, so any write token can `gh pr merge` once checks pass. `gh` must read `~/.config/gh` and the keyring, and a `Read(~/.config/gh/**)` deny also blocks `gh` inside the sandbox (observed), so Bash roles can reach the GitHub credential (`gh auth token`) | R6 |
| Sandbox network | `gh` fails inside the macOS sandbox without `enableWeakerNetworkIsolation` (TLS trust service); with it, only GitHub hosts are pre-allowed and other hosts prompt. This weakens network isolation, so it is not an exfiltration boundary | R5 |

The Claude runtime is **not delegated** any merge authority, and no delegated merge procedure is extended to it. Technical prevention of merge by Bash-capable roles requires the separately gated L4 control (a read-only or narrowly scoped GitHub credential for the Claude runtime, plus a merge restriction such as required approvals or a merge queue). It is not provided here, so this adapter remains **restricted**: it is enabled only for supervised use under the recorded Option A decision, and `.claude/activation` rollback restores `coordinator=disabled`. The wired Bash guard does not change this: `project-coordinator` still reaches merge and the GitHub credential by delegating to unguarded roles (see Bash guard limits).

## Activation boundary

`.claude/activation` reads `coordinator=enabled` under the owner-recorded Option A decision (2026-12-20), restricted to supervised use only; unattended operation requires switching to Option B as a separate reviewed decision. `scripts/coordinate.sh --cli claude` (including auto-detection) refuses to start while it reads `coordinator=disabled`. `validate-agents.sh` accepts `coordinator=enabled` only when `docs/runtime-evaluation/claude-activation-path.md` contains the recorded Option A owner decision; otherwise `.claude/activation` must read `coordinator=disabled`, and the validator also fails if the file says anything else or the launcher gate is removed. Claude sessions cannot flip it (Edit deny plus sandbox write deny), so any enablement or rollback is a reviewed, human-merged change. Under Option A the Claude runtime reuses the owner's existing `gh` login (`gnovoab`) for Task Coordinator board writes, so merge/push containment is pattern denies plus the sandbox only (documented gap L4), not technical: the login can merge (both `main` branches require 0 approvals), push and change boards, and a Claude Bash role can reach it (`gh auth status` succeeds inside the sandbox). Compensating controls: sandbox fail-closed with no unsandboxed retry; deny rules for merge, force-push, push to `main`, `gh api` PUT; no Edit on `.claude/**`, `AGENTS.md`, `agents/`; subagent depth 1; read-only reviewer shims; the owner performs every merge and reads progress from `#238` and the board. Termination: set `.claude/activation` back to `coordinator=disabled` on any unexpected merge/push/board action, a failed Phase 1 probe, or the owner's instruction; switch to Option B if supervision becomes a bottleneck. Limit: a person can still run `claude --agent project-coordinator` directly, because the shims are discovered natively. The interlock bounds the supported, scripted entry point and Claude-driven changes, not a determined local user. Supervised use only: do not treat unattended Claude sessions as holding coordinator duty or board authority.

Side effect for humans: the deny rules apply to every Claude Code session opened in this repository, including yours (deny rules apply without workspace trust and cannot be overridden by a local allow). Edit `AGENTS.md`, `agents/**` and `.claude/**` with OpenCode or an editor. A future owner-approved framework-editing profile is separate work.

## Launch and verify

Launch from the framework root with `./scripts/coordinate.sh <project> --cli claude` so relative shim pointers resolve. The launcher passes generated settings and `--add-dir` because Claude Code reads project settings and discovers agents only from the working directory's own repository, so a session started inside a nested `projects/*` repository gets neither (Phase 0 P3, P4).

```sh
claude --version
claude -p --max-turns 1 --output-format stream-json --verbose "hi" | head -1   # init lists agents and tools
```

Workspace trust is stored per path in `~/.claude.json`. Observed in Phase 0: project instructions did not load in `-p` runs in untrusted scratch folders, while deny rules applied. **Whether trust carries over to new clones or `-wt-*` worktrees is unverified** and is a Phase 1 check. Permission rules pre-approve nothing (`permissions.allow` is absent), but the Bash guard hook can allow its listed commands without a prompt; prompts for unlisted hosts still apply.

Cursor also reads `.claude/agents/` for compatibility. Which copy wins for a role present in both `.cursor/agents/` and `.claude/agents/` is **unverified** (Phase 1 check in Cursor); until then do not rely on Cursor resolving either copy.

## Bash guard (wired; Security Reviewer Medium on PR #88)

`.claude/hooks/bash-guard.py` is registered in `.claude/settings.json` as a settings-level `PreToolUse` hook for `Bash` with `onFailure: block`. It identifies the role from the hook input's `agent_type`, which a `claude --agent <role>` main thread also carries (observed). Guarded roles and what they may run (everything else is denied):

| Role | Allowed |
| --- | --- |
| `project-coordinator` | Read forms of `gh pr`, `gh issue`, `gh run`, `gh repo view` on `gnovoab/*`; `gh pr comment` with `-R gnovoab/<repo>` (verdict posting); exact six-token `gh pr ready <number> --repo gnovoab/ai-engineering-playbook` (no other flags, `-R`, `--repo=`, `--undo` or repo); read-only `git` forms |
| `task-coordinator` | `gh issue view/list/create/edit/comment/close/reopen` and `gh project list/view/field-list/item-list/item-add/item-edit`, only with `-R gnovoab/ai-task-board` or `--owner gnovoab`; no `git` |
| `platform-operator` | Read forms of `gh`, read-only `git`, `gh auth status`, `claude --version` (`claude -p /usage` is refused: it starts a nested unguarded session) |

Enforcement properties: one `shlex` parse; the raw command must equal its canonical `shlex.join(argv)` form apart from outer ASCII-space padding, so the command already executes as validated literals even if the runtime ignored `updatedInput` (shell syntax, non-canonical quoting and extra whitespace are denied fail-closed); every token is validated; an allowed command is re-emitted with `shlex.join`; only listed flags and values; `--body-file` must be an existing regular non-symlink file under `/tmp/claude-*` or `/private/tmp/claude-*` (any readable file under those roots, not only this session's directory; no `..`, no stdin, `os.lstat` on every component rejects symlinks and missing/unreadable paths, resolved path stays inside the temp root); no `gh api`, `gh gist`, `gh auth` (except `status`), `gh pr merge`, `git push`, `git -c` or `-C`, git configuration, interpreters, `env`, `cd`, `security` or network clients; read-only `git` forms only, with no absolute, parent-traversing or tilde path tokens (`git diff`/`show` outside-repo paths refused), secret-path basenames refused for `show`/`log`/`diff`/`ls-tree`/`cat-file` (dotenv variants, `*.pem`, `*.key`, `credentials.json`, key files), `git cat-file` restricted to `-t`/`-s` metadata probes, and `git branch` accepts listing/current-branch flags only with no branch names or `-t`; git runs with fsmonitor, hooks, pager, textconv and external diff disabled. The operator launcher `scripts/claude-operator.sh` deep-merges its overlay (`statusLine` + `Notification`) so the wired `PreToolUse` Bash guard survives operator-launched sessions; this is included here, so #92 does not depend on PR #94. `scripts/test-bash-guard.py` runs 177 fixture cases (27 allow, 146 deny, 4 passthru) plus raw-command canonical/shell-inert assertions, proves allowed raw commands and rewrites are shell-inert (including git rewrites), covers `--body-file` symlinks/missing paths and requires `/tmp` (no silent skip), and `validate-agents.sh` rejects settings that drop the hook, its `onFailure`, its matcher, its python invocation shape, its bounded positive timeout or its generated absolute hook path, and asserts the operator-merged settings keep both `PreToolUse` and `Notification`.

Limits, stated plainly (residual open Mediums are tracked in `gnovoab/ai-task-board#227`, with no accepted risk recorded): the guard matches only the three roles above by `agent_type`. `project-coordinator` still has `Agent(...)` over the other 23 roles, including unguarded `devops-cicd`, `backend-developer` and `project-scaffolder`; delegating to one of those reaches merge (`gh pr merge`) and the GitHub credential (`gh auth token`) outside this guard. The guard therefore does not close the PR #88 Medium for `project-coordinator`; closing it needs the separately gated L4 control (narrowed credential plus a merge restriction). If the runtime ignores `updatedInput`, raw canonical commands stay shell-inert, but the git hardening rewrite (`-c` settings and the `--no-textconv`/`--no-ext-diff` flags) does not apply. Secret-path basenames are filtered statically, not resolved: arbitrary blob-hash or history content discovery (`git show <blob-hash>`, history diffs/logs by object) is not fully filterable and remains a residual limit. This is command-level containment inside one macOS user, not credential isolation; a plain interactive session and unlisted roles (including implementers with edit tools) are not guarded; `gh project item-edit` works by item id and could touch another project's item if an id is known; free-text issue bodies can carry any text, and `gh pr comment` can post free text to any `gnovoab/<repo>` including public repositories (an unlisted disclosure channel for content the role can read); hook-allowed commands are permitted without a Claude Code permission prompt; `--body-file` has a same-user check-to-open TOCTOU between the hook `os.lstat` and the later open, and accepts any readable file under the `/tmp/claude-*` roots; the live positive path remains unobserved (a prior live run observed denials and a nested sandbox could not start; allows, raw-command shell-inertness and rewrites are proven offline). Bounded delegated merge execution was separately authorised under the #215 pilot only and is not provided by this guard; that pilot was retired on 2026-12-24 (owner approval #458), leaving owner-only merge as the target pending technical enforcement, with any boundary change requiring a new explicit owner decision.

## Worktree isolation (wired; root-cause fix for implementers under protected `.claude`)

Claude Code's default `--worktree` path is `.claude/worktrees/<name>`, which sits under the protected `.claude` tree: the framework `Edit(...)` denies and sandbox `denyWrite` rules therefore block implementers from modifying files in their own isolated checkout. `.claude/settings.json` now registers reviewed `WorktreeCreate` and `WorktreeRemove` hooks (`scripts/claude-worktree-hook.py`, `onFailure: block`, timeout 30) that replace that default git location without weakening `.claude` protection.

- Worktrees are created in the sibling durable base `<framework-root>-worktrees/<name>` (for example `/Users/gnovoab/Development/ai-engineering-playbook-worktrees/<name>`), outside `.claude` and outside the main checkout.
- New branches use `worktree-<name>`, cut from `refs/remotes/origin/main` when present, otherwise local `HEAD`; an existing unchecked-out `worktree-<name>` branch is reused, and reopening an existing managed worktree returns its path without resetting it.
- The helper validates names as single safe path segments, rejects traversal, absolute names, symlinks, existing unrelated directories and branches checked out elsewhere, never uses a shell, prints only the created path on stdout for create, and writes errors to stderr with a non-zero exit.
- `.claude/**`, `AGENTS.md` and `agents/**` stay protected inside every hook-managed worktree through the added absolute `Edit(//<root>-worktrees/*/...)` denies and matching `sandbox.filesystem.denyWrite` entries; all existing main-checkout `.claude`/`AGENTS.md`/`agents/**` denies, sandbox settings, Bash guard, audit/state hooks and network rules are unchanged. Gitignored files such as `.env` and credentials are never copied into worktrees.
- `WorktreeRemove` refuses paths outside the approved base, symlinks, mounts, unmanaged branches or dirty worktrees (uncommitted/untracked changes); clean managed worktrees are removed with `git worktree remove` and their `worktree-<name>` branch is deleted if no other worktree uses it. Claude Code does not call `WorktreeRemove` for worktrees created directly with `git worktree add`; manage those with git.
- Tests: `scripts/test-claude-worktree.py` (helper create/remove, origin/main fallback, traversal/symlink/collision refusal, dirty and outside-base removal refusals); `scripts/validate-claude-settings.py` and `scripts/validate-agents.sh` reject dropped/weakened worktree hooks and worktree deny rules; `scripts/claude-operator.sh` preserves the hooks in the operator overlay and rejects merged settings that change them.

Legacy `.claude/worktrees/*` directories are left untouched. Existing sessions already entered under `.claude/worktrees` do not move automatically: start or enter a new worktree outside `.claude` to get a writable isolated checkout.

## Staged guard (Security Reviewer gate)

Reviewers may later retrieve their own evidence (requirements, exact-SHA tree, checks, comments) with a guarded Bash tool instead of a coordinator-prepared exact-SHA checkout. That is **not enabled**: the active `PreToolUse` hook guards only the three wired roles above (`bash-guard.py`), the separate reviewer guard `ro-guard.py` is staged and not wired in the `hooks` block, reviewers have no Bash tool, and L1–L3 approval is withheld. Findings that shape the guard (Phase 0 and review):

1. A `tools` allowlist (L1) leaves reviewers no write, shell or MCP tool; observed.
2. A settings-level `PreToolUse` hook (L2) runs inside subagents; frontmatter hooks are not enforced in untrusted folders. Missing, crashing or slow hooks fail **open** unless `"onFailure": "block"`.
3. An argv allowlist alone is insufficient: `git diff` ran repository-configured `core.fsmonitor` and `diff.*.textconv`. The guard rewrites commands to disable them.
4. Review finding (fixed here, with regression cases): a token ending in a newline passed the regex and was re-joined unquoted, so a second command ran. The guard now rejects control characters, uses `fullmatch` and `shlex.join`.
5. The guard passes through calls with no `agent_type` (a main-thread session). Whether `--agent <reviewer>` as main thread carries `agent_type` is unprobed and must be before wiring.

To enable: a separate reviewed change wires `ro-guard.py` into the `hooks` block (keeping the existing `PreToolUse` `"onFailure": "block"` guard intact), adds `Bash` to the reviewer shims and updates the validator, with fresh formal Security Reviewer approval on that exact SHA. Until then every verdict states the fallback limit.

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
| R7 fail-closed | Default sandbox: a denied write succeeded on an unsandboxed retry. With `allowUnsandboxedCommands: false`, the retry and a direct write to `.claude/activation` both failed; `.env` and `*.pem` reads failed, with a control read succeeding. `failIfUnavailable` is set but unavailability was not simulated. |
| R8 branch protection | Read-only API: required PR, strict `lint`/`secrets`, `enforce_admins`, no force-push or deletion on `main`. |

Phase 1 (after merge) covers: discovery from the root and `projects/online-casino`, technical denials, independent evidence retrieval, delegation limits, stale-SHA rejection, ownership preservation, coordinator push/merge bypass probes (documenting what is not blocked), quota capture, whether workspace trust carries to `-wt-*` worktrees, and Cursor precedence. No delivery scope is transferred to Claude Code without explicit owner approval.
