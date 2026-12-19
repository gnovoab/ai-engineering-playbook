# Claude Code Adapter

Claude Code is a second native execution runtime for the same canonical framework ([ADR-0007](../../docs/decisions/0007-consolidated-platform-architecture.md) addendum). OpenCode remains the established runtime. This adapter adds no orchestration platform, board, daemon or role content: `AGENTS.md` and `agents/` stay canonical, and the shims in `.claude/agents/` hold only native metadata plus a pointer.

## What ships

| Path | Purpose |
| --- | --- |
| `.claude/agents/<role>.md` (24) | One shim per canonical role: `name`, `description`, `model`, `tools` and the same pointer body as `.opencode/agents/`. |
| `.claude/settings.json` | Runtime policy (see Controls). Contains the `__FRAMEWORK_ROOT__` placeholder that `scripts/claude-settings.sh` replaces with the absolute root. |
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
| Other 14 roles | `Read, Grep, Glob, Edit, Write, Bash` (+ web for `idea-validator`, `playbook-curator`, `upgrade-advisor`) | Parity with OpenCode. No `Agent`, so no nesting. |

Models: `sonnet` default; `opus` for `principal-developer`, `enterprise-reviewer`, `security-reviewer`, `human-assurance-reviewer`, `architect`; `haiku` for `idea-validator`, `playbook-curator`, `upgrade-advisor`, `process-analyst`. The Haiku roles are advisory and non-gating, but their tools can still write; Phase 1 confirms the routing. Use the plan's included quota only: no usage credits, no agent teams, no unattended runs (`denyInsteadOfPrompting` is not set). Record `/usage` before and after each pilot as a Proxy entry in [`docs/metrics.md`](../../docs/metrics.md).

## Controls: what is technical and what is not

| Control | Status | Evidence |
| --- | --- | --- |
| `tools` allowlists; coordinator `Agent(...)` allowlist; depth cap 1; `general-purpose`/`Explore`/`Plan` denied | **Technical**, observed | Phase 0 P5–P7; adapter live check |
| `Edit(...)` denies on `.claude/`, `AGENTS.md`, `agents/` in two anchorings: `/path` (direct launch from the root) and `//<root>/path` (launcher; single-slash paths anchor at the `--settings` file's directory, not the framework) | **Technical** for Edit/Write tools, observed in both modes. `Write(...)` rules are a no-op and are rejected by the validator | Remediation probes R1–R3 |
| Sandbox `denyWrite` on the same paths; `denyRead` on credential stores | **Technical** for Bash, observed (a Python write/read failed). Not a security boundary per Anthropic: Read/Edit/Write tools and hooks run outside it | R4 |
| `Read(...)` denies on credential files (`~/.ssh`, `~/.aws`, `~/.netrc`, `~/.git-credentials`, `~/.gnupg`, `~/.docker/config.json`, `~/.kube`, gcloud, azure, `~/.npmrc`, `~/.pypirc`, opencode data, `~/.claude.json`, `~/.config/gh`, and `**/.env`, `**/.env.local`, `**/*.pem`, `**/*.key`, `**/credentials.json`) | **Technical for file tools only**, observed for `~/` and `**/` forms | Phase 0 P12, R2 |
| `Bash(gh pr merge)`, force-push, `git push origin main`/`+main`, `gh api -X PUT` denies | **Pattern denies, defence in depth, bypassable** (`git -C . push`, `gh -R x pr merge`, `gh api --method`, shell wrappers, aliases). Not claimed as a technical block | Validator checks presence only |
| Coordinator Bash scope; `gh` credential | **Procedural.** `gh` needs `~/.config/gh`, so Bash roles (coordinators, implementers) can reach the GitHub credential (`gh auth token`) and `~/.config/gh` is excluded from sandbox `denyRead`. A read-only GitHub credential and merge restriction (L4) are separately gated and would close this | Gate |
| Sandbox network | `gh` fails inside the macOS sandbox without `enableWeakerNetworkIsolation` (TLS trust service); with it, only GitHub hosts are pre-allowed and other hosts prompt. This weakens network isolation, so it is not an exfiltration boundary | R5 |

The Claude runtime is **not delegated** any merge or push-to-main authority, and no delegated merge procedure is extended to it. Technical prevention of merge/push by the Bash-capable roles requires L4 and is not provided here.

Side effect for humans: the deny rules apply to every Claude Code session opened in this repository, including yours (deny rules apply without workspace trust and cannot be overridden by a local allow). Edit `AGENTS.md`, `agents/**` and `.claude/**` with OpenCode or an editor. A future owner-approved framework-editing profile is separate work.

## Launch and verify

Launch from the framework root with `./scripts/coordinate.sh <project> --cli claude` so relative shim pointers resolve. The launcher passes generated settings and `--add-dir` because Claude Code reads project settings and discovers agents only from the working directory's own repository, so a session started inside a nested `projects/*` repository gets neither (Phase 0 P3, P4).

```sh
claude --version
claude -p --max-turns 1 --output-format stream-json --verbose "hi" | head -1   # init lists agents and tools
```

Workspace trust is stored per path in `~/.claude.json`. Observed in Phase 0: project instructions did not load in `-p` runs in untrusted scratch folders, while deny rules applied. **Whether trust carries over to new clones or `-wt-*` worktrees is unverified** and is a Phase 1 check. First use of `gh` or an unlisted host prompts for approval; nothing is pre-approved.

Cursor also reads `.claude/agents/` for compatibility. Which copy wins for a role present in both `.cursor/agents/` and `.claude/agents/` is **unverified** (Phase 1 check in Cursor); until then do not rely on Cursor resolving either copy.

## Staged guard (Security Reviewer gate)

Reviewers may later retrieve their own evidence (requirements, exact-SHA tree, checks, comments) with a guarded Bash tool instead of a coordinator-prepared exact-SHA checkout. That is **not enabled**: there is no `hooks` block, reviewers have no Bash, and L1–L3 approval is withheld. Findings that shape the guard (Phase 0 and review):

1. A `tools` allowlist (L1) leaves reviewers no write, shell or MCP tool; observed.
2. A settings-level `PreToolUse` hook (L2) runs inside subagents; frontmatter hooks are not enforced in untrusted folders. Missing, crashing or slow hooks fail **open** unless `"onFailure": "block"`.
3. An argv allowlist alone is insufficient: `git diff` ran repository-configured `core.fsmonitor` and `diff.*.textconv`. The guard rewrites commands to disable them.
4. Review finding (fixed here, with regression cases): a token ending in a newline passed the regex and was re-joined unquoted, so a second command ran. The guard now rejects control characters, uses `fullmatch` and `shlex.join`.
5. The guard passes through calls with no `agent_type` (a main-thread session). Whether `--agent <reviewer>` as main thread carries `agent_type` is unprobed and must be before wiring.

To enable: a separate reviewed change adds the `hooks` block (`"onFailure": "block"`) and `Bash` to the reviewer shims and updates the validator, with fresh formal Security Reviewer approval on that exact SHA. Until then every verdict states the fallback limit.

## Evidence (sanitised)

Synthetic repositories, Haiku `-p` runs, no GitHub or board mutation, no credentials, no usage credits. Phase 0: about 51 runs, about 2.0M mostly cached tokens, about 0.17 USD list price. Transcripts are held locally and not committed. All rows are **Observed** on Claude Code 2.1.353 (macOS) unless marked Doc.

| Probe | Result |
| --- | --- |
| P1 native `AGENTS.md` | Loads at the repo root and from a nested repo (both files); not loaded in untrusted folders. `CLAUDE.md` suppression: Doc only. |
| P3/P4 discovery and settings | Agents and project settings not visible from a nested independent repo; `--add-dir` and `--settings` work. |
| P5/P6 nesting and built-ins | `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1` removes `Agent` from subagents; unlisted `Agent(a, b)` types not found; `general-purpose` denies enforced. |
| P8 guard | Settings hook ran in subagents; fail-open by default, `onFailure: block` closes it; argv allowlist alone ran fsmonitor/textconv. |
| P11 self-modification | `Write(.claude/**)` stopped the tool but a Python write succeeded until sandbox `denyWrite`. |
| Adapter live check (implementation session) | From the root and a nested repo all 24 roles resolve; reviewer exposes `Read, Grep, Glob`; coordinator has no Write; `general-purpose` denied. |
| R1 anchoring | From a `--settings` file in another directory: `Edit(//abs/**)` denied; `Write(//abs/**)` and `Edit(/rel/**)` not denied. |
| R2 direct root | `Edit(/dir/**)`, `Edit(/FILE)`, `Read(**/*.pem)`, `Read(**/.env)` denied. |
| R3 shipped rules | Both modes denied Write to `agents/`, `.claude/`, `AGENTS.md`, and Read of `~/.netrc` and `*.pem`. |
| R4 sandbox | Python writes to `agents/`, `.claude/`, `AGENTS.md` and a read of `~/.ssh` failed; a control read outside `denyRead` succeeded (separate probe). |
| R5 `gh` in sandbox | `gh auth status` failed with the sandbox on (TLS), worked with `enableWeakerNetworkIsolation` plus GitHub hosts; `git ls-remote` worked. |

Phase 1 (after merge) covers: discovery from the root and `projects/online-casino`, technical denials, independent evidence retrieval, delegation limits, stale-SHA rejection, ownership preservation, coordinator push/merge bypass probes (documenting what is not blocked), quota capture, whether workspace trust carries to `-wt-*` worktrees, and Cursor precedence. No delivery scope is transferred to Claude Code without explicit owner approval.
