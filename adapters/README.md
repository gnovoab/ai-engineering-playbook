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
| Cursor | `.cursor/agents/`, `.cursor/rules/` | 20 shims (19 subagents plus 1 parent-only `delivery-lead`; reviewers, `product-manager`, `delivery-lead`, `devops-manager` and the two requirements roles set `readonly: true`; `product-qa` stays writable) plus an always-on core rule and a file-scoped backend rule. Docs in `adapters/cursor/` | None required |
| Claude Code | `.claude/agents/`, `.claude/settings.json` | Native shims for all 21 canonical roles, including the global `platform-operator` (`tools` allowlists: reviewers, `product-qa`, `devops-manager`, `requirements-reviewer` and `process-analyst` get `Read, Grep, Glob` only; `product-manager`, `idea-validator` and `playbook-curator` add read-only web tools; `platform-operator` gets `Read, Grep, Glob, Edit, Write, Bash` for maintenance copies outside the running folder; `delivery-lead` is the default agent and may start 19 named specialists, not `platform-operator`; no specialist starts another, and `delivery-lead` and `requirements-analyst` have no Bash/Edit/Write), runtime policy settings, and a wired settings-level `PreToolUse` Bash guard (`onFailure: block`) for `platform-operator`, with `delivery-lead` and the retired coordinator names deny-all. No machine-wide overlay is used; no activation step is required. No `CLAUDE.md`: it would suppress native `AGENTS.md` loading. Docs in `adapters/claude/` | None required |
| OpenCode | `.opencode/agents/` | Native shims for the 20 delivery roles in `agents/` (global roles such as `platform-operator` use their global native definition outside this repository; 19 subagents plus 1 parent-only `delivery-lead` with `mode: primary`; four read-only reviewers deny `edit`/`shell`/`subagent`; `engineering-assurance-lead` preserves `read`/`grep`/`glob`; `product-manager`/`devops-manager` deny `edit`/`shell`/`subagent`; `product-qa` denies `edit`/`subagent` with scoped shell approve/deny rules). OpenCode discovers this path, so it is both source and install target | None required |
| Grok CLI | No adapter required | Documentation only. Grok reads `AGENTS.md` as project rules; see [`docs/grok-cli-tutorial.md`](../docs/grok-cli-tutorial.md) | None required |
| OpenAI Codex | `adapters/openai/` | Documentation only. Codex reads `AGENTS.md` directly | None required |

## Tool-Specific Permission Enforcement

Each adapter maps the same core role constraints onto the controls its host tool supports; `./scripts/validate-agents.sh` verifies these invariants in CI:

- **Cursor (`.cursor/agents/`):** Frontmatter sets `readonly: true` on the 4 read-only reviewers and `product-manager`, `delivery-lead`, `devops-manager` and the two requirements roles; `product-qa` is intentionally writable. Because Cursor frontmatter has no granular shell-deny, subagent-deny, or primary/subagent mode field, the no-shell/no-dispatch constraints, `product-qa` boundaries, and the parent-only / no-nesting rule on `delivery-lead` are enforced via shim prompt instructions; true isolation requires environment and credential controls.
- **OpenCode (`.opencode/agents/`):** Frontmatter enforces execution mode (`mode: primary` on `delivery-lead`; `mode: subagent` on all other 19 roles) and explicit `permissions:` rules (`edit`/`shell`/`subagent` deny on all 4 read-only reviewers, preserving `read`/`grep`/`glob` on `engineering-assurance-lead`; `edit`/`shell`/`subagent` deny on `product-manager` and `devops-manager`; `delivery-lead` denies `edit`/`shell` and may start only `requirements-analyst`; `edit`/`subagent` deny plus default-deny scoped shell allowlist/high-risk denies on `product-qa`). Shell patterns are defense-in-depth, not a secure sandbox; effective runtime verification remains a separate post-merge gate.
- **Claude Code (`.claude/agents/`, `.claude/settings.json`):** Technical controls are the `tools` allowlists (reviewers, `product-qa`, `devops-manager`, `requirements-reviewer` and `process-analyst` `Read, Grep, Glob`; `product-manager` and two advisors add web discovery; only `delivery-lead` has `Agent`, limited to 19 named specialists and not `platform-operator`; `.claude/settings.json` makes it the default agent; it and `requirements-analyst` have no Bash/Edit/Write; `platform-operator` adds Edit/Write for maintenance copies), the spawn-depth cap, `Read(...)` credential denies for file tools, and sandbox write/read denies for Bash. Repository settings carry both relative and root-anchored (`__FRAMEWORK_ROOT__`) control-file `Edit(...)` denies plus sandbox `denyWrite` for the running framework controls (`agents`, `AGENTS.md`, `.claude`, `.opencode`, `opencode.json`, `scripts`, `adapters/claude/iterm2`, `.git/hooks`, `.git/config`). No machine-wide overlay is used; controls cover project-scoped sessions in the running folder and launcher-generated `--settings`. Sessions started outside the running folder and protection of user settings outside framework sessions are not covered. A maintenance copy's own `.git` metadata has no explicit relative rule; copies remain otherwise editable. The settings validator and removal-mutation self-tests are enforced in CI; live enforcement of the controls is an acceptance test. Supported maintenance starts Claude in the running folder with `--add-dir <copy>` (a clone, never inside the copy); managed settings are deferred for later evaluation, not rejected. The sandbox is fail-closed but not a security boundary. The wired settings-level `PreToolUse` Bash guard (`onFailure: block`) allowlists commands for `platform-operator`, with `delivery-lead` and the retired coordinator names deny-all (the operator launcher deep-merges its overlay to preserve that hook alongside `Notification` and the status line); its limits are stated in the Claude README. See [`adapters/claude/README.md`](claude/README.md).

## Delivery Lead Launcher (`scripts/coordinate.sh`)

Claude Code needs no launcher: `claude` in the repository starts the Delivery Lead. `scripts/coordinate.sh` is an optional, thin, tool-agnostic preflight script at the framework root that starts a top-level `delivery-lead` session for any project (or `workspace`):

```sh
./scripts/coordinate.sh <project> [--cli <opencode|claude|codex|grok|agent|print>]
```

It verifies the workspace root, `gh auth status`, and `projects/<project>/` (skipped for `workspace`), prints read-only `gh pr list` output with full head SHAs, and launches the selected or auto-detected AI CLI with the fixed `delivery-lead` Turn-1 bootstrap prompt. If no AI CLI is on `PATH` (or `--cli print` is passed), it prints a clear message and outputs the prompt so you can paste it into an IDE chat such as Cursor.

## Adding a New Adapter
1. Create `adapters/<tool>/`.
2. Read the tool's documentation for its instruction file location and format.
3. Write a thin file that tells the tool to read `AGENTS.md` and the relevant `agents/`, `skills/`, and `workflows/` files.
4. Add a row to the table above and document the install step.
5. If the tool only reads a fixed path it owns, keep the adapter at that path instead of shipping a copy — see **No generated copies** above — and document it in `adapters/<tool>/`.
