# OpenCode Adapter

OpenCode reads `AGENTS.md` as project instructions, then discovers agents natively from `.opencode/agents/`. That means this adapter has **no install step and no generated copy**: the files below its install path are the adapter.

## What It Provides

`.opencode/agents/<role>.md` — 16 subagent definitions, one per role in `agents/`. Each is a thin shim:

```markdown
---
description: "Reviews changes for correctness, readability, OpenAPI, and test quality, then approves a head SHA."
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
---

You are the **Code Reviewer**.

Read `agents/04-verify/code-reviewer.md` in full and follow it exactly.
It is the single source of truth for the mission, scope, standards, and output format.

You are read-only. Report findings and proposed fixes; never edit files.
```

Frontmatter carries only what OpenCode needs to route the subagent (`description`, `mode`, and reviewer permissions). The mission, checklists, and output formats stay in the core file, which the shim reads at run time.

| Agent | `edit` | `shell` |
| --- | --- | --- |
| `code-reviewer`, `security-reviewer`, `principal-developer` | deny | allow |
| `enterprise-reviewer` | deny | deny |
| all other roles | inherit | inherit |

Agent IDs come from file names. They match the role names used in `skills/` and `workflows/`.

## Why There Is No Copy Step

The other adapters ship source files that are copied into a tool's config directory. OpenCode's config directory is already the install path, so copying would create a second copy of the same 16 files and a drift risk that only a manual diff would catch. Keeping one copy makes the shim the single source of truth for the adapter, and leaves the core definitions untouched.

## Using It

Ask the primary agent for a role by name:

```text
Use the code-reviewer subagent to review my current changes.
Use the enterprise-reviewer subagent for a 10-pillar audit of the current branch.
```

Or select it directly with `Tab` / `/agents` in the TUI.

## Portability

- **Workspace:** OpenCode walks from the current directory up to the filesystem root, so `.opencode/agents/` at the repository root is available from `projects/<project>/` too.
- **Another machine:** nothing to install. Clone the repository; the agents resolve because the shim paths are relative to the repository root.
- **Another repository:** copy `.opencode/agents/` together with `AGENTS.md`, `agents/`, `skills/`, and `workflows/`. Keep `AGENTS.md` at that repository's root so the `agents/<stage>/<role>.md` paths resolve.
- **Global scope:** copying the shims to `~/.config/opencode/agents/` also works, but the shims resolve `agents/<stage>/<role>.md` from the current project, so only do this when the playbook is the workspace you work in.

## Adding or Changing a Role

1. Add or edit the role in `agents/<stage>/<role>.md` (core, tool-agnostic).
2. Add or edit the matching shim in `.opencode/agents/<role>.md` — frontmatter plus a one-line pointer. Never restate the role's mission in the shim.
3. If the role is a reviewer, deny `edit` (and `shell` where it must not run commands).

## Verify

```sh
opencode debug agents | grep -c '"mode": "subagent"'   # 16 adapter agents + built-ins
```

If a new shim is not picked up, run `/reload` in the TUI. No restart is needed.
