# Owner Message Standard

This is the one standard for messages that agents send to the human owner. It applies the same way to every runtime: Claude Code, OpenCode, and any later runtime. Role files and launcher prompts carry a one-line pointer to this document and do not copy its rules.

Tracking: [gnovoab/ai-task-board#275](https://github.com/gnovoab/ai-task-board/issues/275). Decision record: [ADR-0008 addendum 2026-12-21](decisions/0008-organisational-roles-and-operating-model.md#addendum--2026-12-21-owner-message-standard). Check: `python3 scripts/test-owner-message.py`.

## Why

Coordinator messages put the owner's action at the end or left it implicit, and did not say clearly whether work was running, done, or waiting. With this standard the owner can read the first two lines and know the state and what, if anything, they must do.

## Scope and what does not change

- **Governs:** the format of messages an agent sends directly to the owner in a session. That covers replies, status reports, `pending` reports, and hand-offs from `project-coordinator`, `task-coordinator`, `platform-operator`, and any other role that talks to the owner.
- **Format only.** This standard changes no gate, authority, approval rule, review tier, or merge rule. The human gates in [`agents/meta/project-coordinator.md`](../agents/meta/project-coordinator.md) and the merge policy in [`AGENTS.md`](../AGENTS.md) still apply in full.
- **Decision / Evidence Card content stays the same.** The card defined in `agents/meta/project-coordinator.md` keeps all of its fields. This standard only decides where they go in the message (see [Rendering the Decision / Evidence Card](#rendering-the-decision--evidence-card)).
- **Not governed:** PR bodies, issue and board comments, SHA-bound verdict lines (for example `Code Reviewer: APPROVED @ <sha>`), commit messages, and specialist-to-coordinator returns. Each keeps its existing format.

## The rules

1. **State line first.** The first line is exactly one state in capitals, optionally followed by a colon and short text (80 characters at most):
   - `WAITING ON YOU`: the owner must act before this work can continue. Use it whenever the owner is the one who can unblock the work, even if the work is also blocked.
   - `RUNNING`: work is in progress and the owner has nothing to do.
   - `DONE`: the requested work is finished and the owner has nothing to do.
   - `BLOCKED`: work is stopped only by something the owner cannot clear, for example an external dependency or a failing upstream gate that another lane owns. If the owner can unblock it, the state is `WAITING ON YOU`.
2. **One action, or none.** Line two is one of these:
   - For `WAITING ON YOU`, exactly one line in the form `Action: <what the owner does> | Where: <place, link, or terminal> | Paste: <exact text, or "nothing">`. Put several decisions under one action, for example "reply with your answers to decisions 1-3".
   - For every other state, exactly `Nothing needed from you.`
3. **Five short lines at most** follow: what happened, the recommendation with its reason, and the default that applies if the owner does not answer.
4. **Decisions** (only with `WAITING ON YOU`) go under a line `Decisions`, numbered `1.`, `2.`, and so on. Each one states the question, `Default: <recommended choice>` and `Risk: <class>`, where the class is `R1`, `R2` or `R3` (see [risk classes](#risk-classes) below).
5. **Text for another agent** goes in a block labelled `Paste to: <who>` followed by a fenced code block, one block per recipient. Never mix text for another agent into the owner lines.
6. **Details go last.** History, evidence labels (Verified, Proxy, Unavailable per [`docs/metrics.md`](metrics.md)), SHAs, links, and board numbers go under a line `Details`. Nothing else follows that section except the restated ask. Do not repeat details given in an earlier turn. Link them or write "unchanged since my last message".
7. **Restate the ask.** For `WAITING ON YOU`, the final paragraph begins with `Ask:` and repeats the one action in plain words, so it is visible at the bottom of a long message as well as at the top. `Ask:` applies only to the `WAITING ON YOU` state; messages in any other state have no `Ask:` paragraph.

Order of sections: state line, action or `Nothing needed from you.`, summary (up to five lines), `Decisions`, `Paste to:` blocks, `Details`, final `Ask:` paragraph. Leave out any section that has no content, except the first two lines and, when waiting, the `Ask:` paragraph.

## Risk classes

Each numbered decision carries one of the classes `R1`, `R2` or `R3`, as defined in ADR-0011 (`docs/decisions/0011-delegated-owner-decisions-by-risk-class.md`, [PR #117](https://github.com/gnovoab/ai-engineering-playbook/pull/117)). **ADR-0011 is proposed and not in force.**

| Class | Meaning (summary of ADR-0011, Decision item 1) |
| --- | --- |
| `R1` | Mechanical and reversible: the question exactly matches a rule in the owner-approved R1 rule catalogue, and the resulting action can be fully reversed. |
| `R2` | Limited blast radius: the question needs judgement, but its effect is bounded and reversible. |
| `R3` | Owner-only: the owner decides. ADR-0011 item 5 lists what is always R3, including any merge, release, activation, spend, credential, permission or security change, governance change, gate override, and anything an existing rule reserves to the owner. |

ADR-0011 classifies fail-closed: with no matching catalogue rule the class is `R2` or `R3`, and with doubt between two classes the higher class applies. Use the same rule when labelling a decision here.

- **Format labels only.** In this standard, `R1`, `R2` and `R3` are labels that tell the owner how weighty a decision is. They delegate nothing: every decision in an owner message still needs the owner's answer, whatever its class. They create, remove or change no gate, and no agent may act on a decision because it is labelled `R1`.
- **Follows ADR-0011.** If ADR-0011 is changed before acceptance, or is rejected, the labels and meanings here follow its final text, and this section and `scripts/test-owner-message.py` are updated to match.

## Rendering the Decision / Evidence Card

Each card field goes in one place in the message. Nothing is dropped:

| Card field | Where it goes |
| --- | --- |
| Required human action | `Action:` line and the final `Ask:` paragraph |
| Decision required | `Decisions` (numbered, with default and risk class) |
| What changed | Summary lines |
| Exact head SHA, verification evidence and outcomes, authoritative links, not done / residual risk, visual evidence | `Details` |

If the card says "None" for decision and action, the state is not `WAITING ON YOU` and line two is `Nothing needed from you.`

## Examples

One example for each state. `scripts/test-owner-message.py` reads these examples and checks them.

````text
WAITING ON YOU: merge PR #900
Action: Merge PR #900 | Where: https://github.com/gnovoab/ai-engineering-playbook/pull/900 | Paste: nothing
Code Reviewer approved the exact head; checks are green.
Recommendation: merge now; the next slice stacks on it.
Default if no answer: the PR stays open and the next slice waits.

Decisions
1. Merge PR #900 now or hold until Monday? Default: merge now. Risk: R3.

Paste to: task-coordinator
```text
Move #275 to In Review; link PR #900.
```

Details
Head 0123456789abcdef0123456789abcdef01234567. Checks: Verified green. Board #275.

Ask: merge PR #900 on GitHub; nothing to paste.
````

````text
RUNNING: architect drafting the Owner Message Standard
Nothing needed from you.
Draft PR expected within this session.
The validator and markdownlint run before the PR opens.

Details
Board #275. Branch chore/owner-message-standard.
````

````text
DONE: PR #900 opened as draft
Nothing needed from you.
OpenCode adds the role-file pointers on the same branch next.

Details
Head 0123456789abcdef0123456789abcdef01234567. Validation: Verified pass.
````

````text
BLOCKED: release notes wait for PR #901
Nothing needed from you.
The release notes cannot land until PR #901 merges; another lane owns it.
Default: I resume automatically after #901 merges.

Details
Illustrative example; PR #901 is fictional. Unchanged since my last message.
````

## Adoption

The standard is one document; everything else points to it.

- **Role files** that talk to the owner (`agents/meta/project-coordinator.md`, `agents/meta/task-coordinator.md`, `agents/meta/platform-operator.md`) and their runtime shims each get this one line:

  `Owner-facing messages follow docs/owner-message-standard.md (first line: WAITING ON YOU, RUNNING, DONE or BLOCKED).`

- **Launcher bootstrap prompts** for Claude and OpenCode get this one line, word for word the same in both runtimes, after board item #268 is released:

  `Format every message to the owner per docs/owner-message-standard.md: first line WAITING ON YOU, RUNNING, DONE or BLOCKED; one action or "Nothing needed from you."; Details last; restate the ask.`

- **Check:** `scripts/test-owner-message.py` checks the format of sample messages and of the examples above. It checks format only. It cannot tell whether the chosen state, action, or risk class is correct.
