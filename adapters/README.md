# Adapters

Adapters connect the tool-agnostic core (`AGENTS.md`, `agents/`, `skills/`, `workflows/`) to specific AI coding tools.

## Canonical Adapter Contract

`AGENTS.md` and `agents/` are the tool-agnostic core; `skills/` and `workflows/` are authoritative procedures. Native agent shims (`.opencode/agents/`, `.cursor/agents/`) are discovery adapters with platform metadata plus a pointer only — no duplicated role bodies, and no platform frontmatter in `agents/`. `.cursor/rules/` holds native always-on/file-scoped guidance that points to the core without duplicating role bodies. Platform routing stays in native configuration; launch at the repository root so relative pointers resolve. Use the platform adapter Verify commands for native discovery evidence; static file checks do not prove runtime compatibility.

## Rules
- **Thin:** An adapter only points to the core. It never copies agent, skill, or workflow content.
- **Single source of truth:** Edit definitions in the core. Adapters change only when a tool's file format or location changes.
- **No generated copies:** When a tool discovers configuration from a fixed path it owns (for example `.opencode/agents/`, `.cursor/agents/`, and `.cursor/rules/`), keep the adapter at that path and document it here instead of shipping a duplicate that has to be copied and kept in sync.
- **Replaceable:** Deleting an adapter must not break the core.

## Available Adapters

| Tool | Folder | What It Provides | Install Step |
| --- | --- | --- | --- |
| Cursor | `.cursor/agents/`, `.cursor/rules/` | 24 shims (23 subagents plus 1 parent-only `project-coordinator`; reviewers and `product-manager`/`delivery-manager` set `readonly: true`; `product-qa` stays writable) plus an always-on core rule and a file-scoped backend rule. Docs in `adapters/cursor/` | None required |
| Claude Code | `.claude/agents/`, `.claude/settings.json`, `.claude/activation` | Native shims for all 25 canonical roles, including the global `platform-operator` (`tools` allowlists: reviewers, `product-qa` and the four Haiku advisory roles get `Read, Grep, Glob` only; `product-manager`, `delivery-manager` and three advisors add read-only web tools; `platform-operator` gets `Read, Grep, Glob, Bash` and no edit tools; `project-coordinator` gets an `Agent(...)` allowlist of the other 23 delivery roles, never `platform-operator`, with no Edit/Write), runtime policy settings, a wired settings-level `PreToolUse` Bash guard (`onFailure: block`) for `project-coordinator`/`task-coordinator`/`platform-operator` with a staged read-only reviewer guard, and a launcher interlock that keeps the coordinator launch disabled. No `CLAUDE.md`: it would suppress native `AGENTS.md` loading. Docs in `adapters/claude/` | None required; `./scripts/coordinate.sh <project> --cli claude` is refused until `.claude/activation` is enabled by a reviewed change |
| OpenCode | `.opencode/agents/` | Native shims for the 24 delivery roles in `agents/` (global roles such as `platform-operator` use their global native definition outside this repository; 23 subagents plus 1 parent-only `project-coordinator` with `mode: primary`; five read-only reviewers deny `edit`/`shell`; `human-assurance-reviewer` also denies `subagent` and preserves `read`/`grep`/`glob`; `product-manager`/`delivery-manager` deny `edit`/`shell`/`subagent`; `product-qa` denies `edit`/`subagent` with scoped shell approve/deny rules). OpenCode discovers this path, so it is both source and install target | None required |
| Grok CLI | No adapter required | Documentation only. Grok reads `AGENTS.md` as project rules; see [`docs/grok-cli-tutorial.md`](../docs/grok-cli-tutorial.md) | None required |
| OpenAI Codex | `adapters/openai/` | Documentation only. Codex reads `AGENTS.md` directly | None required |

## Tool-Specific Permission Enforcement

Each adapter maps the same core role constraints onto the controls its host tool supports; `./scripts/validate-agents.sh` verifies these invariants in CI:

- **Cursor (`.cursor/agents/`):** Frontmatter sets `readonly: true` on the 5 read-only reviewers and `product-manager`/`delivery-manager`; `product-qa` is intentionally writable. Because Cursor frontmatter has no granular shell-deny, subagent-deny, or primary/subagent mode field, the no-shell/no-dispatch constraints, `product-qa` boundaries, and the parent-only / no-nesting rule on `project-coordinator` are enforced via shim prompt instructions; true isolation requires environment and credential controls.
- **OpenCode (`.opencode/agents/`):** Frontmatter enforces execution mode (`mode: primary` on `project-coordinator`; `mode: subagent` on all other 23 roles) and explicit `permissions:` rules (`edit`/`shell` deny on all 5 read-only reviewers; `subagent` deny preserving `read`/`grep`/`glob` on `human-assurance-reviewer`; `edit`/`shell`/`subagent` deny on `product-manager` and `delivery-manager`; `edit`/`subagent` deny plus default-deny scoped shell allowlist/high-risk denies on `product-qa`). Shell patterns are defense-in-depth, not a secure sandbox; effective runtime verification remains a separate post-merge gate.
- **Claude Code (`.claude/agents/`, `.claude/settings.json`):** Technical controls are the `tools` allowlists (reviewers, `product-qa` and the four Haiku advisory roles `Read, Grep, Glob`; planning roles and three advisors add web discovery; no specialist has `Agent`; the coordinator's `Agent(...)` list names the other 23 roles), the spawn-depth cap, `Edit(...)` denies on `.claude/`, `AGENTS.md`, `agents/**`, `opencode.json`, `.opencode/**`, the protected launch-chain scripts (`scripts/set-mode.sh`, `doctor.sh`, `claude-operator.sh`, `claude-settings.sh`, `coordinate.sh`, `validate-claude-settings.py`, `terminal-setup.sh`, `claude-notify.sh`, `sync-main.sh`, `validate-project.sh`, `claude-provider.sh`, `validate-agents.sh`, `claude-statusline.sh`, `claude-profile.sh`, `validate-framework.sh`, `validate-workflows.sh`), `adapters/claude/iterm2/**`, `.git/hooks/**`, `.git/config` and runtime state paths (`~/.local/share/gnovoa/board/**`, `~/.local/state/gnovoa/terminal-backup/**`, `~/Library/Application Support/iTerm2/DynamicProfiles/**`) (root-anchored in launcher mode), `Read(...)` credential denies for file tools, and sandbox write/read denies for Bash. The config/script/runtime deny entries are validator-enforced, static-only pending a live probe (see the Claude README). Push to `main` is blocked server-side by branch protection; merge denies are bypassable patterns and coordinator Bash and the `gh` credential are not technically contained until L4, so `.claude/activation` keeps the launcher disabled. The sandbox is fail-closed but not a security boundary. The wired settings-level `PreToolUse` Bash guard (`onFailure: block`) allowlists commands for `project-coordinator`, `task-coordinator` and `platform-operator` (the operator launcher deep-merges its overlay to preserve that hook alongside `Notification` and the status line); its limits are stated in the Claude README. The separate reviewer guard is staged until Security Reviewer approval. See [`adapters/claude/README.md`](claude/README.md).

## Project Coordinator Launcher (`scripts/coordinate.sh`)

`scripts/coordinate.sh` is a thin, tool-agnostic preflight script at the framework root that starts a top-level `project-coordinator` session for any project (or `workspace`):

```sh
./scripts/coordinate.sh <project> [--cli <opencode|claude|codex|grok|agent|print>]
```

It verifies the workspace root, `gh auth status`, and `projects/<project>/` (skipped for `workspace`), prints read-only `gh pr list` output with full head SHAs, and launches the selected or auto-detected AI CLI with the fixed `project-coordinator` Turn-1 bootstrap prompt. If no AI CLI is on `PATH` (or `--cli print` is passed), it prints a clear message and outputs the prompt so you can paste it into an IDE chat such as Cursor.

## Adding a New Adapter
1. Create `adapters/<tool>/`.
2. Read the tool's documentation for its instruction file location and format.
3. Write a thin file that tells the tool to read `AGENTS.md` and the relevant `agents/`, `skills/`, and `workflows/` files.
4. Add a row to the table above and document the install step.
5. If the tool only reads a fixed path it owns, keep the adapter at that path instead of shipping a copy — see **No generated copies** above — and document it in `adapters/<tool>/`.
