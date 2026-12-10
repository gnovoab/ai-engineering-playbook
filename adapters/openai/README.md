# OpenAI Codex Adapter

OpenAI Codex reads `AGENTS.md` from the repository root automatically, so no copied or generated file is needed. The core definitions in `AGENTS.md`, `agents/`, `skills/`, and `workflows/` apply directly.

## Setup
1. Keep `AGENTS.md` at the repository root.
2. Start Codex from the repository root (or a subdirectory, which picks up `AGENTS.md` from parent folders).

## Notes
- If your Codex version or configuration uses different instruction file names, add them to the Codex configuration rather than copying the core files.
- Keep any OpenAI-specific settings in this folder so they stay separate from the core.
