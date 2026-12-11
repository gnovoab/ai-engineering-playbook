# Adapters

Adapters connect the tool-agnostic core (`AGENTS.md`, `agents/`, `skills/`, `workflows/`) to specific AI coding tools.

## Rules
- **Thin:** An adapter only points to the core. It never copies agent, skill, or workflow content.
- **Single source of truth:** Edit definitions in the core. Adapters change only when a tool's file format or location changes.
- **Replaceable:** Deleting an adapter must not break the core.

## Available Adapters

| Tool | Folder | What It Provides | Install Step |
| --- | --- | --- | --- |
| Cursor | `adapters/cursor/` | `.mdc` rules with frontmatter (always-on core rule, file-scoped backend rule, and the read-only enterprise reviewer) | Copy `adapters/cursor/rules/*.mdc` to `.cursor/rules/` |
| Claude Code | `adapters/claude/` | `CLAUDE.md` that imports `AGENTS.md`, plus a read-only `enterprise-reviewer` subagent (tools limited to `Read, Grep, Glob`) | Copy `adapters/claude/CLAUDE.md` to the repository root and `adapters/claude/agents/*.md` to `.claude/agents/` |
| OpenAI Codex | `adapters/openai/` | Documentation only. Codex reads `AGENTS.md` directly | None required |

## Adding a New Adapter
1. Create `adapters/<tool>/`.
2. Read the tool's documentation for its instruction file location and format.
3. Write a thin file that tells the tool to read `AGENTS.md` and the relevant `agents/`, `skills/`, and `workflows/` files.
4. Add a row to the table above and document the install step.
