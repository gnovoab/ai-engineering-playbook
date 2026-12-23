# Owner Message Standard: Claude enforcement and checkout currency

Owner directive of 2026-12-23. Tracking: [gnovoab/ai-task-board#275](https://github.com/gnovoab/ai-task-board/issues/275).

## Why part of this is a patch file

`protected-changes.patch` holds the changes to `AGENTS.md`, `.claude/settings.json`, the new hook `.claude/hooks/owner-state.py`, the two validators and the hook test. Claude sessions are denied edits to `AGENTS.md` and `.claude/`, so these go through the protected-path route. The hook belongs in `.claude/hooks/` so a Claude session cannot edit its own check. **Nothing in the patch is in force until it is applied, reviewed and merged.**

The patch was built and tested in a scratch clone: hook tests 15 of 15, framework validation passed, and agent validation passed except the existing Bash guard test, which cannot write to `/tmp` inside the Claude sandbox (ai-task-board#397). CI must confirm it.

## Steps for TOOLING (outside the Claude sandbox)

1. On this branch: `git apply --index docs/owner-standard-enforcement/protected-changes.patch`, then delete the patch file, run `./scripts/validate-agents.sh`, commit and push.
2. Code and Security review of that head; the owner merges.
3. Bring the main checkout current once: `scripts/sync-main.sh --catch-up`. Uncommitted changes are saved as a patch and a kept stash before anything moves. A trial three-way merge of the uncommitted `bash-guard.py` change onto main (`7d48035`) had no conflicts; the other two changed files have no upstream commits.
4. Prove it: `scripts/prove-owner-standard.sh`. Record the output on ai-task-board#275.

## How the checkout stays current

The main checkout stays on `main`; work happens in worktrees. `scripts/coordinate.sh` runs `scripts/sync-main.sh` at every launch, which only fast-forwards and warns when it cannot. A direct `claude` launch does not sync.

## Limits

- The hook checks line 1 only. It cannot tell whether the chosen state is true.
- A rejected reply is already on screen; Claude is made to send it again. A second invalid reply shows a warning instead of looping.
- On each computer, Claude Code must be given workspace trust once, or project hooks may not load.
- Sessions started inside a nested `projects/*` repository do not load framework settings or `AGENTS.md`. This is not covered.
- OpenCode has the standard through `AGENTS.md` but no equivalent hook.
