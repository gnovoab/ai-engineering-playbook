# Request to TOOLING: ring or badge when a session ends its turn WAITING ON YOU

**Status: request, NOT APPLIED.** The owner pastes the block below to TOOLING (the Platform Operator, native ID `platform-operator`). TOOLING is a distinct global runtime role, not a project or station coordinator. Nothing in this file changes a setting, hook or script.

Risk class of the settings change: `R3` (a hook and settings change). The class is a label only; ADR-0011 is proposed and not in force, and the owner decides.

## Why

The owner misses `WAITING ON YOU` messages because later `RUNNING` and `DONE` messages push them out of view. Rule 8 of [`docs/owner-message-standard.md`](../owner-message-standard.md) repeats the open actions at the bottom of every message. This hook adds a signal outside the chat: when a session stops and waits on the owner, the terminal rings once or the iTerm2 tab shows a badge.

## Paste to: TOOLING

```text
Request from the owner (owner-pasted), risk class R3 (label only; ADR-0011 is proposed, not in force).

Goal: when a Claude Code session ends its turn with a final assistant message whose first line begins with "WAITING ON YOU", give one signal the owner notices: ring the terminal bell once and/or set an iTerm2 tab badge (OSC 1337 SetBadgeFormat, or the owner's existing it2 tooling). On the next turn end that is not WAITING ON YOU, clear the badge.

Mechanism: a native Claude Code hook only. Stop is the first choice; Notification only if Stop cannot see the message. Proposed shape: on every main-session Stop, read the hook input once; if the final message starts with "WAITING ON YOU", ring once and set the badge; otherwise clear the badge. Because every Stop sets or clears, no state is needed to remember the badge. Optionally clear the badge on UserPromptSubmit as well, only as part of the same R3 decision and counted against requirement 7; it writes nothing to stdout.

Requirements:
1. No daemon, no poller, no timer, no background process left running after the hook returns. Makes no network call and sends nothing off the machine; the only output is the bell and the fixed badge written to the local terminal.
2. No stored state: writes no file, no de-dupe stamp, no cache, no log. (The existing Notification hook script keeps de-dupe stamps under TMPDIR; this hook must not.)
3. Reads only the hook input it is given (stdin JSON). If that input does not contain the final message text, stop and tell me before reading anything else (see question 1).
4. Prints nothing sensitive: no message text, paths, tool names or session IDs in the badge, bell, stdout or stderr. Badge text is fixed, for example "WAITING". Compare in-process with a literal, case-sensitive prefix test on the first line only (no regex built from input, no shell evaluation). Never interpolate any input field (message, cwd, session_id, transcript_path) into the escape sequence, a shell command or an it2 argument. Write the bell and OSC sequence only to the terminal device, never to stdout. Prefer writing the OSC 1337 sequence straight to the terminal device; if the owner's it2 tooling is used, give its absolute path, pass fixed arguments only, and flag its unprotected location (outside .claude/**) to me in the R3 decision.
5. Fails open: always exits 0, writes nothing to stdout (a Stop hook's JSON output can make the session continue), bounded short timeout, never blocks or delays the turn, never alters the transcript.
6. Runs only on the owner's Claude Code sessions, main session only (not SubagentStop), at the narrowest settings scope that achieves that. Tell me which scope you propose and why.
7. Minimum scope: one hook entry and one small script; no other permission, sandbox, network or deny-list change. The script lives under .claude/hooks/ (covered by the Edit deny and sandbox denyWrite), is invoked by absolute path in the same form as the bash-guard entry (python3 -B -I, no shell interpolation of input), and is not placed in scripts/ or any other agent-writable path.
8. Hooks live in protected .claude/**. Apply it through the reviewed route: a PR with the settings validator passing, Code Reviewer and Security Reviewer on the exact head, and my merge. If you believe user-level settings are the only scope that works, stop and bring me the exact proposed diff and the reason as an R3 decision; do not apply anything outside the repository yourself. Do not apply it directly.

Acceptance tests (show evidence for each, labelled Verified, Proxy or Unavailable):
A. A turn whose final message starts with "WAITING ON YOU" rings exactly once and sets the badge.
B. Turns ending RUNNING, DONE or BLOCKED do not ring and clear the badge, including when their last line is a STILL WAITING ON YOU line with open items.
C. A failing hook (script missing, bad input, tty not writable) does not block or delay the turn and leaves the transcript unchanged.
D. No file is written by the hook (compare a listing of TMPDIR and the project before and after).
E. Subagent turn ends do not ring.
F. The existing PreToolUse Bash guard and Notification hook still work and still pass the settings validators.

Questions, please answer before building (do not assume):
1. Does the Stop hook input carry the final assistant message text, or only a transcript path? If only a path, is reading the transcript acceptable under requirement 3, or should we stop here?
2. Can a hook process write the bell and the OSC 1337 sequence to the session's terminal, given that hooks run without the terminal as stdout and under the sandbox? Which route works: /dev/tty, the it2 tool, or neither?
3. Does the Notification hook (idle_prompt) carry any message text? If not, it cannot tell WAITING ON YOU from other idle states.
4. Does this conflict with the playbook line that no notification infrastructure is introduced, or is a stateless native hook on the existing hook transport within it? Give me the facts; I decide.
5. Does the operator launcher's deep-merged hook overlay need a change for this hook to survive operator-launched sessions?
```

## Existing Notification hook script

`scripts/claude-notify.sh` is already used as a Claude Code `Notification` hook and already fires on `idle_prompt` ("is waiting for your input"). It is not wired in `.claude/settings.json`: it is added through the operator launcher overlay (`scripts/claude-operator.sh`), its path is checked by `scripts/validate-agents.sh`, and `scripts/test-claude-provider.sh` copies it. That does not meet this need: a session goes idle after a turn whatever its state, and the script reads only the notification type, a cleaned session ID and the folder name (no message text), so it cannot tell a `WAITING ON YOU` turn from a `RUNNING`, `DONE` or `BLOCKED` one, and it de-dupes with stamp files under `TMPDIR`, which requirement 2 rules out for this hook.

The script is also a pre-existing hook script in an agent-writable path (`scripts/`), unlike `.claude/hooks/`, which the Edit deny and sandbox `denyWrite` protect. Moving it under `.claude/hooks/` is recommended as a separate owner decision (`R3`, label only). The move is bigger than it looks: the hook is added through the overlay in `scripts/claude-operator.sh`, `scripts/validate-agents.sh` checks its path, `scripts/test-claude-provider.sh` copies it, and an environment variable (`TN_BIN`) can choose the program it runs. The `R3` decision must cover all of them. This change set does not touch it.

## What is not known

This request rests on documentation and the owner's description only; no hook has been run or tested.

These are open questions for TOOLING, not assumptions of this proposal:

- Whether the Stop hook receives the final message text or only a transcript path.
- Whether the sandbox lets a hook write to the terminal, and whether the bell or the badge reaches the right iTerm2 tab.
- Whether the Notification hook carries enough to recognise `WAITING ON YOU`.
- Which settings scope limits the hook to the owner's own sessions.

If question 1 or 2 has no workable answer, the hook cannot meet these requirements, and the `STILL WAITING ON YOU` line (rule 8) remains the only signal.
