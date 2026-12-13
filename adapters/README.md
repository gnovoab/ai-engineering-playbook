# Adapters

Adapters connect the tool-agnostic core (`AGENTS.md`, `agents/`, `skills/`, `workflows/`) to specific AI coding tools.

## Rules
- **Thin:** An adapter only points to the core. It never copies agent, skill, or workflow content.
- **Single source of truth:** Edit definitions in the core. Adapters change only when a tool's file format or location changes.
- **No generated copies:** When a tool discovers configuration from a fixed path it owns (for example `.opencode/agents/`, `.cursor/agents/`, and `.cursor/rules/`), keep the adapter at that path and document it here instead of shipping a duplicate that has to be copied and kept in sync.
- **Replaceable:** Deleting an adapter must not break the core.

## Available Adapters

| Tool | Folder | What It Provides | Install Step |
| --- | --- | --- | --- |
| Cursor | `.cursor/agents/`, `.cursor/rules/` | 20 shims (19 subagents plus 1 parent-only `project-coordinator`; reviewers set `readonly: true`) plus an always-on core rule and a file-scoped backend rule. Docs in `adapters/cursor/` | None required |
| Claude Code | `adapters/claude/` | `CLAUDE.md` that imports `AGENTS.md`, plus a read-only `enterprise-reviewer` subagent (tools limited to `Read, Grep, Glob`) | Copy `adapters/claude/CLAUDE.md` to the repository root and `adapters/claude/agents/*.md` to `.claude/agents/` |
| OpenCode | `.opencode/agents/` | Native shims for all 20 roles in `agents/` (19 subagents plus 1 parent-only `project-coordinator` with `mode: primary`; reviewers deny `edit`; the enterprise reviewer also denies `shell`). OpenCode discovers this path, so it is both source and install target | None required |
| Grok CLI | No adapter required | Documentation only. Grok reads `AGENTS.md` as project rules; see [`docs/grok-cli-tutorial.md`](../docs/grok-cli-tutorial.md) | None required |
| OpenAI Codex | `adapters/openai/` | Documentation only. Codex reads `AGENTS.md` directly | None required |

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
