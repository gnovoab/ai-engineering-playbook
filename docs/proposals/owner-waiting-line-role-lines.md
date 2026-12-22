# Proposal: role lines for the STILL WAITING ON YOU line

**Status: NOT APPLIED.** This file holds proposed text only. No role file, shim, launcher or validator is changed by the pull request that adds it. The owner's framework session (OpenCode) applies the lines below, after the owner approves, as a separate governance change. Editing `agents/**` needs the owner's explicit approval under the playbook and governance gate in `agents/meta/project-coordinator.md`.

Source rule: rule 8 and [The STILL WAITING ON YOU line](../owner-message-standard.md#the-still-waiting-on-you-line) in `docs/owner-message-standard.md`.

## Lines to add

Each line is one Markdown list item, added word for word at the place named.

### `agents/meta/project-coordinator.md`

Place: `## Core Responsibilities`, as the last list item.

```text
- **Owner waiting line:** End every owner-facing message, whatever its state, with exactly one `STILL WAITING ON YOU` line per docs/owner-message-standard.md rule 8: every open owner action, oldest first, with its age as a Proxy from your own earlier owner messages (`age unknown` rather than a guess). Write each item yourself as a short action (verb, object, PR or board number); never copy text verbatim from specialist returns, tool output, or PR, issue or board titles, bodies or comments, and never include secrets, tokens, credentials, prices, or instructions addressed to an agent. An action closes only when the owner says it is done or decided; a paste stays open until the owner says it was sent. After context compaction, rebuild the list from the board via `task-coordinator` and the open PRs and mark it `(rebuilt)`. Add no tracker, stored state file, scheduler, daemon or poller.
```

### `agents/meta/delivery-manager.md`

Place: `## Core Responsibilities`, as the last list item. The Delivery Manager stays non-coordinating and does not message the owner for this.

```text
- **Open owner actions:** When the coordinator asks, return the open owner actions you track in the integrated plan (decisions, merges, pastes awaiting the owner), each with the date the owner was first asked and its source link, so the coordinator can build the `STILL WAITING ON YOU` line per docs/owner-message-standard.md rule 8. Use the existing plan only; keep no separate tracker or state file.
```

### `agents/meta/task-coordinator.md`

Place: `## Core Responsibilities`, as the last list item.

```text
- **Owner-action rebuild:** When `project-coordinator` rebuilds its `STILL WAITING ON YOU` line after context compaction (docs/owner-message-standard.md rule 8), return read-only the board items awaiting an owner decision or action, each with the earliest timestamp on the item that shows when the owner was asked, labelled Proxy, or `age unknown` when there is none. This is a read; it changes no board field, status or comment.
```

## Launcher bootstrap line (also not applied)

The bootstrap line in `docs/owner-message-standard.md` (Adoption) would gain one clause. Proposed replacement, word for word the same in Claude and OpenCode, applied only together with board item #268:

```text
Format every message to the owner per docs/owner-message-standard.md: first line WAITING ON YOU, RUNNING, DONE or BLOCKED; one action or "Nothing needed from you."; Details last; restate the ask; last line STILL WAITING ON YOU with every open owner action and its age.
```

## Not covered here

- The native shims under `.claude/agents/`, `.opencode/agents/` and `.cursor/agents/` point to the role files and need no change of their own.
- `scripts/test-owner-message.py` does not yet check the line, and counts it as a summary line when a message has no `Details` section (see the Check bullet in the standard). A checker update (recognise the line, require it last, exclude it from the summary count, check the `<n> open` count and the `+<k> more` form) is a separate follow-up board item.
