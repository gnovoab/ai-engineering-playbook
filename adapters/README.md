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
| Claude Code | `.claude/agents/`, `.claude/settings.json` | Native shims for all 25 canonical roles, including the global `platform-operator` (`tools` allowlists: reviewers, `product-qa` and the four Haiku advisory roles get `Read, Grep, Glob` only; `product-manager`, `delivery-manager` and three advisors add read-only web tools; `platform-operator` gets `Read, Grep, Glob, Edit, Write, Bash` for maintenance copies outside the running folder; `project-coordinator` gets an `Agent(...)` allowlist of the other 23 delivery roles, never `platform-operator`, with no Bash/Edit/Write), runtime policy settings, a wired settings-level `PreToolUse` Bash guard (`onFailure: block`) for `task-coordinator` and `platform-operator`, and a machine-wide denies/fail-closed-only overlay template (`adapters/claude/machine-settings.json`) applied to the running folder by owner activation and validated by launchers. No `CLAUDE.md`: it would suppress native `AGENTS.md` loading. Docs in `adapters/claude/` | None required; owner activation applies the machine-wide overlay (it applies to every Claude session on the machine) |
| OpenCode | `.opencode/agents/` | Native shims for the 24 delivery roles in `agents/` (global roles such as `platform-operator` use their global native definition outside this repository; 23 subagents plus 1 parent-only `project-coordinator` with `mode: primary`; five read-only reviewers deny `edit`/`shell`; `human-assurance-reviewer` also denies `subagent` and preserves `read`/`grep`/`glob`; `product-manager`/`delivery-manager` deny `edit`/`shell`/`subagent`; `product-qa` denies `edit`/`subagent` with scoped shell approve/deny rules). OpenCode discovers this path, so it is both source and install target | None required |
| Grok CLI | No adapter required | Documentation only. Grok reads `AGENTS.md` as project rules; see [`docs/grok-cli-tutorial.md`](../docs/grok-cli-tutorial.md) | None required |
| OpenAI Codex | `adapters/openai/` | Documentation only. Codex reads `AGENTS.md` directly | None required |

## Tool-Specific Permission Enforcement

Each adapter maps the same core role constraints onto the controls its host tool supports; `./scripts/validate-agents.sh` verifies these invariants in CI:

- **Cursor (`.cursor/agents/`):** Frontmatter sets `readonly: true` on the 5 read-only reviewers and `product-manager`/`delivery-manager`; `product-qa` is intentionally writable. Because Cursor frontmatter has no granular shell-deny, subagent-deny, or primary/subagent mode field, the no-shell/no-dispatch constraints, `product-qa` boundaries, and the parent-only / no-nesting rule on `project-coordinator` are enforced via shim prompt instructions; true isolation requires environment and credential controls.
- **OpenCode (`.opencode/agents/`):** Frontmatter enforces execution mode (`mode: primary` on `project-coordinator`; `mode: subagent` on all other 23 roles) and explicit `permissions:` rules (`edit`/`shell` deny on all 5 read-only reviewers; `subagent` deny preserving `read`/`grep`/`glob` on `human-assurance-reviewer`; `edit`/`shell`/`subagent` deny on `product-manager` and `delivery-manager`; `edit`/`subagent` deny plus default-deny scoped shell allowlist/high-risk denies on `product-qa`). Shell patterns are defense-in-depth, not a secure sandbox; effective runtime verification remains a separate post-merge gate.
- **Claude Code (`.claude/agents/`, `.claude/settings.json`):** Technical controls are the `tools` allowlists (reviewers, `product-qa` and the four Haiku advisory roles `Read, Grep, Glob`; planning roles and three advisors add web discovery; no specialist has `Agent`; the coordinator's `Agent(...)` list names the other 23 roles with no Bash/Edit/Write; `platform-operator` adds Edit/Write for maintenance copies), the spawn-depth cap, `Read(...)` credential denies for file tools, and sandbox write/read denies for Bash. Repository settings carry root-anchored (`__FRAMEWORK_ROOT__`) control-file `Edit(...)` denies plus sandbox `denyWrite`; relative control-path duplicates are rejected by the validator. Protection of the running folder's control files (`agents`, `AGENTS.md`, `.claude`, `.opencode`, `opencode.json`, `scripts`, `adapters`, `.git/hooks`, `.git/config`) also comes from the machine-wide denies/fail-closed-only overlay generated from `adapters/claude/machine-settings.json` and applied by owner activation. The overlay carries credential/command/agent denies, sandbox and bypass switches, absolute control-path denies and protection of `~/.claude/settings.json`; it has no permissive settings and applies to every Claude session on the machine, including unrelated projects. A maintenance copy's own `.git` metadata has no explicit relative rule; copies remain otherwise editable. The template and machine-settings validator are enforced in CI, and launchers refuse to start when the installed overlay is missing or invalid; live enforcement of the absolute rules is an acceptance test. Supported maintenance starts Claude in the running folder with `--add-dir <copy>` (a clone, never inside the copy); managed settings are deferred for later evaluation, not rejected. The sandbox is fail-closed but not a security boundary. The wired settings-level `PreToolUse` Bash guard (`onFailure: block`) allowlists commands for `task-coordinator` and `platform-operator` (the operator launcher deep-merges its overlay to preserve that hook alongside `Notification` and the status line); its limits are stated in the Claude README. See [`adapters/claude/README.md`](claude/README.md).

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
