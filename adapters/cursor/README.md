# Cursor Adapter

Cursor reads `AGENTS.md` as project instructions, then discovers subagents from `.cursor/agents/` and rules from `.cursor/rules/`. Those directories are the adapter. There is no install step and no copy under `adapters/cursor/`.

This is the adapter for Cursor, including Grok running inside Cursor. The `grok` CLI still follows [`docs/grok-cli-tutorial.md`](../../docs/grok-cli-tutorial.md): it reads `AGENTS.md` and you name the role file in the prompt.

## What It Provides

### Subagents (`.cursor/agents/<role>.md`)

24 thin shims (23 subagents plus 1 parent-only `project-coordinator`), one per role in `agents/`. Each shim's body only points at the core file:

```markdown
---
name: code-reviewer
description: "Reviews changes for correctness, readability, OpenAPI, and test quality, then approves a head SHA."
model: claude-sonnet-5-5-medium
readonly: true
---

You are the **Code Reviewer**.

Read `agents/04-verify/code-reviewer.md` in full and follow it exactly.
It is the single source of truth for the mission, scope, standards, and output format.

You are read-only. Report findings and proposed fixes; never edit files.
```

Frontmatter carries only what Cursor needs to route the subagent (`name`, `description`, `model`, and `readonly` for reviewers). The mission, checklists, and output formats stay in the core file, which the shim reads at run time.

| Agent | `readonly` |
| --- | --- |
| `code-reviewer`, `security-reviewer`, `principal-developer`, `enterprise-reviewer`, `human-assurance-reviewer`, `product-manager`, `delivery-manager` | `true` |
| `product-qa` | omit (writable; prompt-only non-editing/no-dispatch boundary) |
| all other roles | omit (writable) |

`readonly: true` blocks edits and state-changing shell commands. Cursor has no granular permission that hard-denies every shell command or subagent dispatch. The enterprise reviewer, human-assurance reviewer, and `product-manager`/`delivery-manager` shims therefore also instruct the subagent not to run shell (and human-assurance reviewer and planning roles not to dispatch); that instruction is a prompt constraint. `product-manager`/`delivery-manager`/`human-assurance-reviewer` are compatible with `readonly: true` because they return artifacts in their report without file writes or state-changing shell. `product-qa` is intentionally not `readonly: true` because controlled non-production browser/API/journey verification needs shell; it relies on prompt boundaries plus OpenCode's scoped shell profile and environment/credential controls, not a Cursor sandbox. OpenCode enforces `edit`/`shell`/`subagent` deny for all five read-only reviewers (`human-assurance-reviewer` also preserves `read`/`grep`/`glob`), and the planning/Product QA profiles with permission denies.

### Model Tiers

Subagent shims pin `model:` explicitly so Frontier reviewers never silently inherit a Standard parent model or drift under automatic model routing. This table is the single canonical tier-to-slug map for Cursor (kept in sync with Check 9 of `scripts/validate-agents.sh`):

| Tier | Cursor `model:` slug | Agents |
| --- | --- | --- |
| **Frontier** | `claude-opus-5-5-high` | `principal-developer`, `enterprise-reviewer`, `human-assurance-reviewer`, `security-reviewer`, `architect` |
| **Standard** | `claude-sonnet-5-5-medium` | All other 17 subagents |
| **Economy** | `grok-4.7-low` | `task-coordinator` (verified by the live 3-operation smoke test, [gnovoab/ai-task-board#50](https://github.com/gnovoab/ai-task-board/issues/50); `-fast` variant deprecated 2026-12-16) |
| **Parent-only** | *(omit `model:`)* | `project-coordinator` (runs as the parent session, not a subagent) |

### Recording Approvals

`readonly: true` also blocks state-changing shell commands, so a Cursor reviewer cannot post its own PR comment. The subagent returns the exact `Code Reviewer: APPROVED @ <full SHA>` (or `Principal Developer: APPROVED @ <full SHA>`) line in its report, and the parent agent posts it with `gh pr comment`. Reviewers treat the PR's `check` status as gate evidence instead of running Gradle, because a build writes to disk.

Agent names are the file basenames, kebab-case, matching `agents/<stage>/<role>.md`.

### Rules (`.cursor/rules/*.mdc`)

| Rule | When it applies |
| --- | --- |
| `ai-engineering-core.mdc` | Every chat. Tells the parent agent to launch the matching subagent and follow `skills/` and `workflows/`. |
| `backend-java-gradle.mdc` | When a matching file is in context. `globs` is one comma-separated string. |

Rules cannot restrict tools. Read-only review is a subagent with `readonly: true`, not a rule. There is no enterprise-reviewer rule.

## Ignore Files (`.cursorignore`, `.cursorindexingignore`)

Two root files control what Cursor sees. Place them at the opened workspace root.

`.cursorignore` is best-effort. Terminal commands and MCP tool calls may not honor it, so it is not a secrets control. Keep secrets out of the repository and out of the workspace; do not rely on these files to hide them.

| File | Effect | Holds |
| --- | --- | --- |
| `.cursorignore` | Blocks agent reads and indexing | Generated dependencies and build output (`node_modules/`, `build/classes/`, `build/libs/`, `.gradle/`, `dist/`) |
| `.cursorindexingignore` | Removes files from the index only; agents can still read them on request | Gate evidence and lockfiles (`build/reports/`, `build/test-results/`, `build/jacoco/`, `build/generated/`, `coverage/`, lockfiles) |

Keep reviewer evidence in `.cursorindexingignore`, never in `.cursorignore`.

## Parent Model Picker Guidance

When opening the `project-coordinator` parent session in Cursor, **do not use `Auto Balanced`**. It tends to route to high-cost models for routine coordination. Instead:

- **Trial `Auto Cost`** — lets Cursor pick a cost-optimized model for the parent role.
- **Or pin an explicit mid-tier model** (e.g., `claude-sonnet-5-5-medium`) if you want deterministic routing.
- **Never add a `model:` line to `.cursor/agents/project-coordinator.md`** — the parent session is not a subagent and must not have its model pinned in the shim.
- **No unverified pricing claims** — do not document model costs or tier pricing in the adapter; the single source of truth for model tiering is the Model Tiers table in this file and `scripts/validate-agents.sh` Check 9/10.

## Why There Is No Copy Step

Cursor discovers project subagents only from fixed paths (`.cursor/agents/`, plus `.claude/agents/` and `.grok/agents/` for compatibility; `.claude/agents/` shims carry Claude-specific `tools`, so keep Cursor resolving its own `.cursor/agents/` copy) and rules only from `.cursor/rules/*.mdc`. It never reads `adapters/cursor/` or `agents/`. Keeping the shims on the discovery path avoids a second copy that has to be kept in sync. `adapters/cursor/` holds this document only.

## Using It

Cursor reads the subagent list when a chat starts. If a role is missing from the list, start a new chat.

```text
Use the code-reviewer subagent to review my current changes.
Use the enterprise-reviewer subagent for a 10-pillar audit of the current branch.
```

Launch at the repository root. A shim's `agents/<stage>/<role>.md` path resolves from the working directory.

## Portability

- **This repository:** nothing to install. Clone it and open a new chat at the root.
- **Another repository:** copy `AGENTS.md`, `agents/`, `skills/`, `workflows/`, `.cursor/agents/`, and `.cursor/rules/`. Keep `AGENTS.md` at that repository's root so the shim paths resolve.
- **User-level agents:** copying the shims to `~/.cursor/agents/` makes the names available in every project, but they still read `agents/<stage>/<role>.md` from the project you have open. Do that only when this playbook is the workspace.
- **Editor vs CLI:** the `.mdc` rules load in the editor and Agents Window. The Terminal UI does not read `.mdc`; there, `AGENTS.md` carries the operating model and you name the role file in the prompt.

## Adding or Changing a Role

1. Add or edit the role in `agents/<stage>/<role>.md` (core, tool-agnostic).
2. Add or edit the matching shim in `.cursor/agents/<role>.md` — frontmatter plus a pointer. Never restate the role's mission in the shim.
3. Add the equivalent shim under `.opencode/agents/` using that adapter's frontmatter (`mode: subagent` plus the reviewer `edit`/`shell`/`subagent` denies; `human-assurance-reviewer` also preserves `read`/`grep`/`glob`); see [`adapters/opencode/README.md`](../opencode/README.md).
4. Set `model:` to the tier slug from the Model Tiers table above (omit `model:` only for parent-only `project-coordinator`).
5. Set `readonly: true` for reviewers and the planning roles (`product-manager`, `delivery-manager`); never set it on `product-qa`.
6. Add the role to the roster in `AGENTS.md` (only update `.cursor/rules/ai-engineering-core.mdc` when adding a new read-only reviewer).

## Verify

```sh
cursor --version                                  # or record Cursor IDE version from About if CLI unavailable
find .cursor/agents -name '*.md' | wc -l          # 24
grep -l '^readonly: true$' .cursor/agents/*.md    # the five reviewers plus product-manager and delivery-manager
```

Static `find`/`grep` checks verify shim files only; they do not prove runtime discovery.

Ask the current chat to launch one role, for example `code-reviewer`. If that name is missing from its subagent list, start a new chat and ask again.
