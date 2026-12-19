# Claude Code Adapter

Claude Code is a second native execution runtime for the same canonical framework ([ADR-0007](../../docs/decisions/0007-consolidated-platform-architecture.md) addendum). OpenCode remains the established runtime. This adapter adds no orchestration platform, board, daemon or role content: `AGENTS.md` and `agents/` stay canonical, and the shims in `.claude/agents/` hold only native metadata plus a pointer.

## What ships

| Path | Purpose |
| --- | --- |
| `.claude/agents/<role>.md` (24) | One shim per canonical role: `name`, `description`, `model`, `tools` and the same pointer body as `.opencode/agents/`. |
| `.claude/settings.json` | Runtime policy: spawn depth 1, built-in generic agents denied, `.claude/` write-protected, credential reads denied, merge denied, bypass mode disabled, sandbox write deny on `.claude`. |
| `.claude/hooks/ro-guard.py` | **Staged, not wired.** Fail-closed read-only Bash guard for reviewers, enabled only after formal Security Reviewer approval (below). |
| `scripts/coordinate.sh --cli claude` | Starts the native `project-coordinator` shim (`--agent`) with `--settings` and `--add-dir=<framework root>`. No generic session. |

There is no `CLAUDE.md`. Claude Code reads `AGENTS.md` natively only when no `CLAUDE.md` or `CLAUDE.local.md` exists in or above the working directory, so either file would suppress it. `./scripts/validate-agents.sh` rejects a tracked `CLAUDE.md`; `*.local.md` is git-ignored.

## Permission mapping

| Role group | `tools` | Notes |
| --- | --- | --- |
| `project-coordinator` | `Agent(<the other 23 roles>), Read, Grep, Glob, Bash` | Start with `--agent`; unlisted types do not exist. No Edit/Write. |
| `task-coordinator` | `Read, Grep, Glob, Bash` | Sole board operator, unchanged. No Edit/Write. |
| 5 reviewers, `product-manager`, `delivery-manager`, `product-qa` | `Read, Grep, Glob` | Reviewer fallback: no shell, no write, no MCP. `product-qa` has no shell until a guarded profile is approved, so it cannot run journeys here. |
| Other 14 roles | `Read, Grep, Glob, Edit, Write, Bash` (+ web for `idea-validator`, `playbook-curator`, `upgrade-advisor`) | Parity with OpenCode. No `Agent`, so no nesting. |

Models: `sonnet` default; `opus` for `principal-developer`, `enterprise-reviewer`, `security-reviewer`, `human-assurance-reviewer`, `architect`; `haiku` for `idea-validator`, `playbook-curator`, `upgrade-advisor`, `process-analyst`. Use the plan's included quota only: no usage credits, no agent teams. Record `/usage` before and after each pilot as a Proxy entry in [`docs/metrics.md`](../../docs/metrics.md).

Differences from OpenCode are deliberate and visible: reviewers here are limited by an allowlist (no shell at all) rather than deny rules, and Claude `project-coordinator` keeps Bash for `gh`/`git` reads. Shell restrictions on the coordinator are procedural; the technical backstop is `gh pr merge` and force-push denies, not a sandbox. The Claude runtime holds no merge or push-to-main capability, and no delegated merge authority is extended to it. A read-only GitHub credential and merge restriction (L4) are separate owner gates.

## Launch and verify

Launch from the framework root, with `./scripts/coordinate.sh <project> --cli claude`, so relative shim pointers resolve. The launcher writes a temporary copy of `.claude/settings.json` with the absolute root and passes it with `--settings`, because Claude Code reads project settings and discovers agents only from the working directory's own repository, so nested `projects/*` sessions would otherwise get neither.

```sh
claude --version
claude -p --max-turns 1 --output-format stream-json --verbose "hi" | head -1   # init lists agents and tools
```

Workspace trust is per path. The first interactive session in a new clone or `-wt-*` worktree asks once; until accepted, project instructions are not loaded in `-p` runs. Hooks and `env` also need trust, while deny rules apply regardless. First use of `gh` or network access prompts for approval; nothing is pre-approved.

## Staged guard (Security Reviewer gate)

Reviewers may later retrieve their own evidence (requirements, exact-SHA tree, checks, comments) with a guarded Bash tool instead of the coordinator preparing it. That is **not enabled**. Preconditions, all observed in Phase 0 on Claude Code 2.1.353 (macOS):

1. `tools` allowlist (L1) leaves no write, shell or MCP tool; verified.
2. A settings-level `PreToolUse` hook (L2) runs inside subagents; frontmatter hooks are not enforced in untrusted folders. Missing, crashing or slow hooks fail **open** unless `"onFailure": "block"`.
3. An argv allowlist alone is insufficient: `git diff` still ran repository-configured `core.fsmonitor` and `diff.*.textconv`. The guard rewrites commands to disable them (`updatedInput`).
4. The sandbox (L3) blocked unlisted network hosts and `.claude` writes from Python, but Anthropic documents it as not a security boundary; Read/Edit/Write tools and hooks run outside it.

To enable: Security Reviewer approves L1-L3 on an exact SHA, then a reviewed change adds the `hooks` block (`"onFailure": "block"`) and `Bash` to the reviewer shims, and updates the validator. Until then reviewers read a coordinator-prepared exact-SHA checkout and verbatim `gh` output, and every verdict states that limit.

## Phase 0 evidence (sanitised)

Synthetic repositories, Haiku `-p` runs, no GitHub or board mutation, no credentials, no usage credits (about 51 runs, about 2.0M mostly cached tokens, about 0.17 USD list price).

| Probe | Result |
| --- | --- |
| Native `AGENTS.md` | Loads at the repo root and from a nested repo (both files). Not loaded in untrusted folders. `CLAUDE.md` suppression: documentation only, not observed. |
| Agent discovery | Not visible from a nested independent repo; `--add-dir` and `--agents` work. |
| Settings | Parent project settings not applied from a nested cwd; `--settings` is. |
| Nesting | Default depth works; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1` removes `Agent` from subagents; unlisted `Agent(a, b)` types are not found. |
| Built-in agents | `Agent(general-purpose)` and `Agent(Explore)` denies enforced at call time. |
| Config self-modification | `Write(.claude/**)` deny stops the tool, but a Python write succeeded until sandbox `denyWrite` was added. |
| Credential reads | `Read(~/...)` and `Read(//abs/**)` denies enforced for subagents; single-slash absolute paths do not match. |
| Adapter live check | From the root and a nested repo, all 24 roles resolve; reviewer reports only `Read, Grep, Glob`; coordinator has no Write; `general-purpose` denied. |

Phase 1 (after merge) covers live validation: discovery from root and `projects/online-casino`, technical denials, independent evidence retrieval, delegation limits, stale-SHA rejection, ownership preservation, quota capture, and whether workspace trust carries over to `-wt-*` worktrees. No delivery scope is transferred to Claude Code without explicit owner approval.
