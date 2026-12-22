# Request to TOOLING: ring or badge when a session ends its turn WAITING ON YOU

**Status: request, NOT APPLIED.** The owner pastes the block below to TOOLING (the Platform Operator, native ID `platform-operator`). TOOLING is a distinct global runtime role, not a project or station coordinator. Nothing in this file changes a setting, hook or script.

Risk class of the settings change: `R3` (a hook and settings change). The class is a label only; ADR-0011 is proposed and not in force, and the owner decides.

## Why

The owner misses `WAITING ON YOU` messages because later `RUNNING` and `DONE` messages push them out of view. Rule 8 of [`docs/owner-message-standard.md`](../owner-message-standard.md) repeats the open actions at the bottom of every message. This hook adds a signal outside the chat: when a session stops and waits on the owner, the terminal rings once or the iTerm2 tab shows a badge.

## Paste to: TOOLING

```text
Request from the owner (owner-pasted), risk class R3 (label only; ADR-0011 is proposed, not in force).

Goal: when a Claude Code session ends its turn with a final assistant message whose first line begins with "WAITING ON YOU", give one signal the owner notices: ring the terminal bell once and/or set an iTerm2 tab badge (OSC 1337 SetBadgeFormat, or the owner's existing it2 tooling). On the next turn end that is not WAITING ON YOU, clear the badge.

Mechanism: a native Claude Code hook only. Stop is the first choice; Notification only if Stop cannot see the message. Proposed shape: on every main-session Stop, read the hook input once; if the final message starts with "WAITING ON YOU", ring once and set the badge; otherwise clear the badge. Because every Stop sets or clears, no state is needed to remember the badge. Optionally clear the badge on UserPromptSubmit as well.

Requirements:
1. No daemon, no poller, no timer, no background process left running after the hook returns.
2. No stored state: writes no file, no de-dupe stamp, no cache, no log. (The existing Notification hook script keeps de-dupe stamps under TMPDIR; this hook must not.)
3. Reads only the hook input it is given (stdin JSON). If that input does not contain the final message text, stop and tell me before reading anything else (see question 1).
4. Prints nothing sensitive: no message text, paths, tool names or session IDs in the badge, bell, stdout or stderr. Badge text is fixed, for example "WAITING".
5. Fails open: always exits 0, never prints a decision to stdout (a Stop hook's JSON output can make the session continue), bounded short timeout, never blocks or delays the turn, never alters the transcript.
6. Runs only on the owner's Claude Code sessions, main session only (not SubagentStop), at the narrowest settings scope that achieves that. Tell me which scope you propose and why.
7. Minimum scope: one hook entry and one small script; no other permission, sandbox, network or deny-list change.
8. Hooks live in protected .claude/** (or the user-level settings). Apply it through the reviewed route: a PR with the settings validator passing, Code Reviewer and Security Reviewer on the exact head, and my merge. Do not apply it directly.

Acceptance tests (show evidence for each, labelled Verified, Proxy or Unavailable):
A. A turn whose final message starts with "WAITING ON YOU" rings exactly once and sets the badge.
B. Turns ending RUNNING, DONE or BLOCKED do not ring, and clear the badge.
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

## What is not known

These are open questions for TOOLING, not assumptions of this proposal:

- Whether the Stop hook receives the final message text or only a transcript path.
- Whether the sandbox lets a hook write to the terminal, and whether the bell or the badge reaches the right iTerm2 tab.
- Whether the Notification hook carries enough to recognise `WAITING ON YOU`.
- Which settings scope limits the hook to the owner's own sessions.

If question 1 or 2 has no workable answer, the hook cannot meet these requirements, and the `STILL WAITING ON YOU` line (rule 8) remains the only signal.
