# Claude Code Adapter

<!-- Install: copy this file to the repository root as CLAUDE.md. -->

@AGENTS.md

## Claude Code Notes
- The shared agent roster, skills, and workflows are defined in `AGENTS.md` and the folders it references. Read them before starting a task.
- For a specialist task, read the matching file in `agents/`.
- For a repeatable procedure, read the matching file in `skills/` (backend skills are in `skills/backend/`).
- For end-to-end collaboration, follow the matching file in `workflows/`.

## To Do (Setup)
- [ ] Copy this file to the repository root as `CLAUDE.md`.
- [ ] Confirm `AGENTS.md` sits in the same folder as the root `CLAUDE.md`, so the `@AGENTS.md` import resolves.
- [ ] Start a Claude Code session and confirm it loads `AGENTS.md` (for example, ask it to list the agent roles).

## To Check (Before Each Task)
- [ ] The task maps to a role in `agents/`. Read that file first.
- [ ] A matching skill in `skills/` or `skills/backend/` exists. Follow it step by step.
- [ ] A matching workflow in `workflows/` exists for end-to-end work. Follow its gates.
- [ ] Backend changes pass `./gradlew check`. Do not suppress Spotless, Error Prone, NullAway, ArchUnit, or JaCoCo findings.
- [ ] No secrets, tokens, or credentials are added to code, config, or docs.
- [ ] `agents/frontend-developer.md` is still a placeholder. Ask before doing frontend work that depends on it.
