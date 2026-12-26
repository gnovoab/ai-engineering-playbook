# OpenCode Adapter

OpenCode reads `AGENTS.md` as project instructions, then discovers agents natively from `.opencode/agents/`. That means this adapter has **no install step and no generated copy**: the files below its install path are the adapter.

## Software Factory bootstrap state

The operating instructions are [`workflows/software-factory.md`](../../workflows/software-factory.md), with the human guide in [`SOFTWARE-FACTORY-GUIDE.md`](../../SOFTWARE-FACTORY-GUIDE.md). During the bootstrap restriction, **OpenCode dispatch of engineering and review specialists is suspended**. `project-coordinator` is read-only and may start only the `requirements` subagent; `requirements` may start only `requirements-reviewer`. Other subagent shims remain installed for their canonical roles but must not be dispatched during bootstrap.

## What It Provides

`.opencode/agents/<role>.md` — 24 canonical role shims (23 subagents plus 1 parent-only `project-coordinator` with `mode: primary`), one per role in `agents/`, plus two authorised OpenCode-only requirements subagents (`requirements.md` and `requirements-reviewer.md`): **26 shims in total**, whose exact ordered permission lists are validated. The tracked `opencode.json` sets `default_agent: project-coordinator` and the portable Jira tool deny/allow policy. Connector/MCP configuration and machine-specific paths stay local and untracked in `.opencode/opencode.json` (gitignored). Each canonical shim is:

```markdown
---
description: "Reviews changes for correctness, readability, OpenAPI, and test quality, then approves a head SHA."
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
---

You are the **Code Reviewer**.

Read `agents/04-verify/code-reviewer.md` in full and follow it exactly.
It is the single source of truth for the mission, scope, standards, and output format.

You are read-only. Report findings and proposed fixes; never edit files.
```

Frontmatter carries only what OpenCode needs to route the subagent (`description`, `mode`, and `permissions`). The mission, checklists, and output formats stay in the core file, which the shim reads at run time.

| Agent | `edit` | `shell` | `subagent` |
| --- | --- | --- | --- |
| `project-coordinator` | deny (read/glob/grep only; `.env` reads denied) | deny | only `requirements` |
| `requirements` | only `stations/requirements/output/*` | deny | only `requirements-reviewer` |
| `requirements-reviewer` | only `stations/requirements/output/reviews/*` | deny | deny |
| `code-reviewer`, `security-reviewer`, `principal-developer`, `enterprise-reviewer` | deny | deny | unset (base policy: allow) |
| `human-assurance-reviewer` | deny | deny | deny |
| `product-manager`, `delivery-manager` | deny | deny | deny |
| `product-qa` | deny | scoped approval profile (default deny; narrow verification allows; explicit high-risk denies) | deny |
| all other roles | unset (default base policy: allow) | unset (default base policy: allow) | unset (default base policy: allow) |

OpenCode V2 subagents use their own permissions/base policy and do not inherit parent permissions; unset entries therefore follow the default base policy (allow). `product-manager` and `delivery-manager` retain read-only file and web discovery (`read`, `glob`, `grep`, `webfetch`, `websearch` follow base allow) for product/delivery planning; `edit`, `shell`, and `subagent` are denied. `human-assurance-reviewer` denies `edit`, `shell`, and `subagent` while preserving read-only `read`/`grep`/`glob` discovery. `product-qa` keeps shell for controlled non-production browser/API/journey verification: its ordered rules deny unjustified commands by default, allow a narrow verification allowlist (`curl`, Playwright, existing test/e2e scripts, git inspection, non-production log reads), and explicitly deny board/GitHub, publication, deployment, and admin commands. OpenCode shell patterns are static defense-in-depth, not a secure sandbox: alternative tools/commands, URLs, and credentials can bypass text matching, so true non-production isolation requires environment, least-privilege credential, and access-control boundaries. Repository edits do not change shared-runtime configuration; effective-config/runtime verification and rollback remain a separate post-merge gate.

Agent IDs are the file basenames, written kebab-case to mirror `agents/<stage>/<role>.md`.

During bootstrap, only the `project-coordinator`, `requirements` and `requirements-reviewer` profiles participate in authorised work; the other agent rows remain defined for their canonical roles but are suspended from dispatch. `project-coordinator` may start only `requirements`, and `requirements` may start only `requirements-reviewer`.

## Why There Is No Copy Step

Claude Code, Cursor and OpenCode are each discovered from their own directory (`.claude/agents/`, `.cursor/agents/`, `.opencode/agents/`) and need no copy. OpenCode's config directory is already the install path, so copying would create a second copy of the same shim files and a drift risk that only a manual diff would catch. Keeping one copy makes the shim the single source of truth for the adapter, and leaves the core definitions untouched.

## Using It

**Bootstrap restriction:** do not ask `project-coordinator` to dispatch engineering or review specialists. Submit requirements through `@requirements`; the Coordinator's only authorised delegation is to `requirements`.

When the bootstrap restriction is lifted, ask the primary agent for a role by name:

```text
Use the code-reviewer subagent to review my current changes.
Use the enterprise-reviewer subagent for a 10-pillar audit of the current branch.
```

The 23 canonical specialist shims plus the two OpenCode-only requirements subagents use `mode: subagent`, so the primary agent launches them — a subagent cannot be selected as the session's primary agent. `project-coordinator` uses `mode: primary` so it can run as the top-level coordinator session (for example via `opencode mini --agent project-coordinator --prompt "..."`; the full-screen TUI has no `--agent` flag). `agent.list` (`<leader>a`) shows what is configured.

## Portability

- **Workspace:** OpenCode discovers `.opencode/agents/` by walking from the current directory up to the filesystem root, so the shims load even when you start below the repository root. Relative paths do not follow that walk: a shim's `agents/<stage>/<role>.md` and any path in a prompt resolve from your working directory. **Launch at the repository root.**
- **Another machine:** nothing to install. Clone the repository and launch at its root.
- **Another repository:** copy `AGENTS.md`, `agents/`, `skills/`, `workflows/`, and `.opencode/agents/`. Keep `AGENTS.md` at that repository's root so the shim paths resolve.
- **Global scope:** copying the shims to `~/.config/opencode/agents/` works for discovery, but the shims then read `agents/<stage>/<role>.md` from whichever project you are in. Only do this when the playbook is the workspace you work in.

## Adding or Changing a Role

1. Add or edit the role in `agents/<stage>/<role>.md` (core, tool-agnostic).
2. Add or edit the matching shim in `.opencode/agents/<role>.md` — frontmatter plus a one-line pointer. Never restate the role's mission in the shim.
3. If the role is a reviewer, deny `edit` and `shell`; `human-assurance-reviewer` also denies `subagent` and preserves `read`/`grep`/`glob`. For hardened planning and Product QA roles follow the permission matrix above.

## Optional Notification-State Adapter

If the local environment provides an `opencode-notify-state` command on `PATH`, a parent `project-coordinator` session may use it to emit and resolve the optional semantic notification states defined in `agents/meta/project-coordinator.md`. The helper is an externally provided, optional local command; this adapter does not install or ship it. It is local delivery transport only, not task-board state or an approval source of truth; if the command is unavailable or fails, continue the engineering work normally.

```sh
opencode-notify-state emit --project "<project>" --ref "<issue/pr/proposal>" \
  --category HUMAN_APPROVAL_REQUIRED --state-key "<stable-condition-id>" \
  --decision-id "<decision-id>" --approval-target "<head-sha>" \
  --reason "<concise reason>" --action "<required human action>" \
  --session-id "<originating-session-id>" --parent-session-id "<parent-session-id>"
opencode-notify-state resolve --project "<project>" --state-key "<stable-condition-id>" \
  --approval-target "<head-sha>" --reason "<why resolved>"
```

## Verify

```sh
opencode --version                                   # record installed version
opencode debug agents | grep -c 'You are the \*\*'   # 25 shim body matches (26 shim files; REQUIREMENTS opens differently)
```

Counting the shim body marker rather than `"mode": "subagent"` keeps built-in agents out of the count; global agent shims you install add to the total. To assert one specific role:

```sh
opencode debug agents | grep -q '"id": "code-reviewer"'
```

Inspect `opencode debug agents` to confirm `project-coordinator` (`mode: primary`; bootstrap read-only profile with `requirements` as its only subagent), `requirements` and `requirements-reviewer` (`mode: subagent`; requirements-only profiles), and `code-reviewer` (`mode: subagent`, edit deny, shell deny); static file checks do not prove runtime discovery or enforcement.

If a new shim is not picked up, run `/reload` in the TUI. No restart is needed.
