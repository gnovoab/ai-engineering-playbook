# Owner Message Standard

This is the one standard for messages that agents send to the human owner. It applies the same way to every runtime: Claude Code, OpenCode, and any later runtime. Role files and launcher prompts carry a one-line pointer to this document and do not copy its rules.

Tracking: [gnovoab/ai-task-board#275](https://github.com/gnovoab/ai-task-board/issues/275). Decision record: [ADR-0008 addendum 2026-12-21](decisions/0008-organisational-roles-and-operating-model.md#addendum--2026-12-21-owner-message-standard), changed by the [addendum of 2026-12-22](decisions/0008-organisational-roles-and-operating-model.md#addendum--2026-12-22-owner-message-standard-cards), and by the [addendum of 2026-12-23](decisions/0008-organisational-roles-and-operating-model.md#addendum--2026-12-23-priority-rule). Check: `python3 scripts/test-owner-message.py`.

## Why

Coordinator messages put the owner's action at the end or left it implicit, did not say clearly whether work was running, done, or waiting, and repeated the same request in several places. With this standard every message is a card: the owner reads line 1 and knows the state, and a card that waits on the owner holds exactly one action.

## Scope and what does not change

- **Governs:** the format of messages an agent sends directly to the owner in a session. That covers replies, status reports, `pending` reports, and hand-offs from `project-coordinator`, `task-coordinator`, `platform-operator`, and any other role that talks to the owner.
- **Format only.** This standard changes no gate, authority, approval rule, review tier, or merge rule. The human gates in [`agents/meta/project-coordinator.md`](../agents/meta/project-coordinator.md) and the merge policy in [`AGENTS.md`](../AGENTS.md) still apply in full.
- **Decision / Evidence Card content stays the same.** The card defined in `agents/meta/project-coordinator.md` keeps all of its fields. This standard only decides where they go in the message (see [Rendering the Decision / Evidence Card](#rendering-the-decision--evidence-card)).
- **Not governed:** PR bodies, issue and board comments, SHA-bound verdict lines (for example `Code Reviewer: APPROVED @ <sha>`), commit messages, and specialist-to-coordinator returns. Each keeps its existing format.
- **Out of scope:** relaying prompts between tabs or sessions. That is a [separate proposal](proposals/prompt-relay-between-tabs.md) and is not decided here.
- **Commands and intake are separate:** suggestions, requests and owner command markers follow the [Proposal-First Intake Rule](proposal-first-intake-rule.md); this standard defines message format only.
- **Related:** the owner-approved [Outcome-Driven Requirements Standard](outcome-driven-requirements.md) (2026-12-24) covers outcomes, acceptance evidence, and BOARD visibility; it adds no message-format rule and leaves this standard's format unchanged.

## The rules

1. **Line 1: state, card number, time.** The first line is `<STATE> | CARD <n> | <YYYY-MM-DD HH:MM> <zone>`, optionally followed by one more `|` separator and a short text (80 characters at most), for example `RUNNING | CARD 7 | 2026-12-22 14:05 UTC | tests running`. `<zone>` is `UTC` or an offset such as `+01:00`.
   - The state is written in capitals and is never shown by colour: no coloured emoji, symbols or markers anywhere in the card.
   - `WAITING ON YOU`: exactly one owner action exists (rule 2).
   - `RUNNING`: work is in progress and the owner has nothing to do.
   - `DONE`: the requested work is finished and the owner has nothing to do.
   - `BLOCKED`: work is stopped by something outside the framework that no agent and not the owner can clear, for example an outage of an external service. A block that an agent or another lane owns is not sent to the owner (rule 9).
   - **Card number.** Each session numbers its cards 1, 2, 3 and so on, one number per card sent. After context compaction it continues from the highest number it can still see. A `No change.` reply (rule 8) takes no number.
   - **Time.** The time the card is sent, read from the system clock, never estimated.
2. **One action per card.** `WAITING ON YOU` is used only when exactly one owner action exists, and line 2 is then exactly `Actions: 1`. A paste block is an action. Several open actions mean one card per action; several decisions that the owner answers in one reply are one action. With zero owner actions there is no `WAITING ON YOU` line, and line 2 is exactly `Nothing needed from you.`
3. **Action card layout.** A `WAITING ON YOU` card continues, one field per line, in this order:
   - `ACTION:` what the owner does, in plain prose. No commands, no code, no backticks.
   - `LINK:` on the next line, short (100 characters at most): the one place to do it, as a URL. On a paste card it is the name of the tab to paste into.
   - `WHY:` one line.
   - `NEXT:` one line: what happens after the owner acts.
   - `TOP:` one line, required on every `WAITING ON YOU` card: the rank-1 item of the priority order and how this card relates to it, in one of three forms: `TOP: <item>. This card serves it.`, `TOP: <item>. This card runs in parallel without delaying it.` or `TOP: <item>. This card displaces it (<trigger>: <reason>).`, where `<trigger>` is `owner directive`, `security or safety stop` or `blocked on owner`. The order and when its top may change are set by the Priority Rule in [`agents/meta/project-coordinator.md`](../agents/meta/project-coordinator.md).
   - Then, only when the action needs it, either the paste block (rule 4) or the `Decisions` block (rule 5), never both.
   - `DETAILS:` a link (URL) to where the evidence, SHAs, history and board numbers are kept, for example the PR or the board item. Details are not written out in the card, except the head SHA of an approval claim (rule 11).
   - `PARKED: <N> (oldest <N>d)` on the line after `DETAILS:`: the number of parked owner items on the board and the age in days of the oldest, from the board creation date. With none parked it is `PARKED: 0`.
   - The final `Ask:` paragraph (rule 7).
4. **Code blocks are paste blocks only.** A fenced code block in a card holds only text the owner pastes into another tab. The line directly above it is `PASTE INTO <tab>`. Nothing inside the block is commentary or instruction to the owner: the block is pasted as it stands. A card holds at most one paste block, and only a `WAITING ON YOU` card has one, because the paste is its one action.
5. **Decisions.** A card that asks the owner to decide keeps a block under a line `Decisions`, numbered `1.`, `2.`, and so on, one line each, in the form `<question> Default: <recommended choice>. Risk: <class>, <cost if wrong>. <tag>`:
   - `Default:` is the recommended answer. `Risk:` gives the class (`R1`, `R2` or `R3`, see [risk classes](#risk-classes)) and what it costs if the default turns out wrong.
   - `<tag>` is `BLOCKS UAT (step <N>)` or `PARKED (<YYYY-MM-DD>)`, the board creation date of the item. `task-coordinator` sets the tags from the board. A decision without a tag counts as `BLOCKS UAT`.
   - Decisions appear only on `WAITING ON YOU` cards; answering them is the card's one action.
6. **Cards that wait on nobody.** A `RUNNING`, `DONE` or `BLOCKED` card has line 2 `Nothing needed from you.`, then at most five short summary lines, then optionally a `Details` section. Such a card may carry a `TOP:` line as its first summary line, in the same form as on an action card; the check requires it only on `WAITING ON YOU` cards, but form-checks any `TOP` line it finds on the other states, including an indented one, and rejects one that is not the first summary line. It has no `Actions:`, `ACTION:` family lines, `Decisions`, paste block or `Ask:` paragraph. History, evidence labels (Verified, Proxy, Unavailable per [`docs/metrics.md`](metrics.md)), SHAs (except the head SHA of an approval claim, rule 11), links and board numbers go under `Details`, which comes last. Do not repeat details given in an earlier card: link them or write "unchanged since my last message".
7. **Restate the ask.** A `WAITING ON YOU` card ends with a paragraph that begins `Ask:` and repeats the one action in plain words. It is the last paragraph, after the `PARKED:` line, so the question is the final paragraph of the message. No other state has an `Ask:` paragraph.
8. **Check before sending; no repeats.** Before sending, the coordinator checks the GitHub state (PRs, checks, board items) and drops anything already done. A card lists only items re-verified in that card's own turn; an item that was not re-verified is dropped or re-verified first, never carried over from an earlier card. It never reprints an unchanged card: when a card would be identical to the last one sent for the same action, apart from its number and time, and every claim in it was re-verified in this turn and still holds, it is not sent, and the whole reply is `No change.`
9. **Blocked on an agent.** An item blocked on an agent or on another lane goes to `project-coordinator` as `BLOCKED`, not to the owner. It reaches the owner only when the owner must decide, and then as a `WAITING ON YOU` card with a `Decisions` block.
10. **Banned.** No card has a trailing list of other waiting actions or any footer after the `Ask:` paragraph. The phrases `STILL WAITING`, `reminder` and `open items` are not used in any card, in any letter case.

11. **Approval claims carry their head.** A card line that says a PR is approved gives the full 40-character head SHA the approval is bound to, written `approved @ <full head SHA>`. When that SHA differs from the PR's current head, the card carries this line instead (on an action card as the `WHY:` line, on other cards as a summary line): `approval stale for new head: PR #<n> approved @ <cited SHA>, head now @ <current SHA>.` It stands alone on its line: no other text, and no other approval claim, shares the line with it. The line is information only: it is not an approval of the new head, and it never counts as or replaces re-approval on the new head or the clean-merge carry-over rule in [`workflows/pr-review-loop.md`](../workflows/pr-review-loop.md). A SHA in an approval claim is the one SHA written in a card line; every other SHA stays behind the `DETAILS:` link or in the `Details` section.

**Several cards in one reply.** When more than one card is due, each card starts with its own line 1, and cards are separated by a line holding only `---`, with a blank line on each side. `WAITING ON YOU` cards come first: decisions tagged `BLOCKS UAT`, lowest step first, then untagged, then `PARKED`, oldest first.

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
| Required human action | `ACTION:` line, with `LINK:`, and the final `Ask:` paragraph |
| Decision required | `Decisions` (numbered, with default, risk class and cost, and tag) |
| What changed | `WHY:` and `NEXT:` on an action card; summary lines otherwise |
| Exact head SHA, verification evidence and outcomes, authoritative links, not done / residual risk, visual evidence | Behind the `DETAILS:` link on an action card; the `Details` section otherwise |

If the card says "None" for decision and action, the state is not `WAITING ON YOU` and line 2 is `Nothing needed from you.`

## Examples

One example for each state, plus a paste card. `scripts/test-owner-message.py` reads these examples and checks them. Every number, time and link below is illustrative.

````text
WAITING ON YOU | CARD 14 | 2026-12-22 14:05 UTC
Actions: 1
ACTION: Merge PR #900 on GitHub.
LINK: https://github.com/gnovoab/ai-engineering-playbook/pull/900
WHY: PR #900 approved @ 0123456789abcdef0123456789abcdef01234567 by the Code Reviewer, and every check is green.
NEXT: backend-developer starts slice 2 as soon as it merges.
TOP: Agents' build environment. This card runs in parallel without delaying it.

Decisions
1. Merge PR #900 now or hold until Monday? Default: merge now. Risk: R3, slice 2 waits two days. BLOCKS UAT (step 4).

DETAILS: https://github.com/gnovoab/ai-task-board/issues/275
PARKED: 3 (oldest 6d)

Ask: merge PR #900 on GitHub, or reply "hold".
````

````text
WAITING ON YOU | CARD 15 | 2026-12-22 14:06 UTC
Actions: 1
ACTION: Paste the brief below into the OpenCode framework tab, then tell me it was sent.
LINK: OpenCode framework tab
WHY: The Claude sandbox cannot run the container setup; OpenCode can.
NEXT: devops-cicd runs the setup and reports back here.
TOP: Agents' build environment. This card serves it.

PASTE INTO OpenCode framework tab
```text
Run the dev container setup brief from board item #902 and report the result to project-coordinator.
```

DETAILS: https://github.com/gnovoab/ai-task-board/issues/902
PARKED: 3 (oldest 6d)

Ask: paste the brief into the OpenCode framework tab and tell me when it is sent.
````

````text
RUNNING | CARD 16 | 2026-12-22 14:10 UTC | architect drafting the standard change
Nothing needed from you.
TOP: Agents' build environment. This card runs in parallel without delaying it.
Draft PR expected within this session.
The validator and markdownlint run before the PR opens.

Details
Board #275. Branch chore/owner-message-standard-v2.
````

````text
DONE | CARD 17 | 2026-12-22 15:00 UTC | PR #900 opened as draft
Nothing needed from you.
TOP: Agents' build environment. This card runs in parallel without delaying it.
Reviews start on the exact head next.

Details
Head 0123456789abcdef0123456789abcdef01234567. Validation: Verified pass.
````

````text
BLOCKED | CARD 18 | 2026-12-22 15:20 UTC | GitHub Actions outage
Nothing needed from you.
TOP: Agents' build environment. This card serves it.
Checks cannot run until GitHub Actions recovers.
Default: I rerun the checks when the status page shows recovery.

Details
Illustrative example. Unchanged since my last message.
````

## Adoption

The standard is one document; everything else points to it.

- **Role files** that talk to the owner (`agents/meta/project-coordinator.md`, `agents/meta/task-coordinator.md`, `agents/meta/platform-operator.md`) and their runtime shims each get this one line:

  `Owner-facing messages follow docs/owner-message-standard.md (first line: WAITING ON YOU, RUNNING, DONE or BLOCKED, with card number and time).`

- **`task-coordinator`** also gets this line, because it sets the decision tags: `Tag each owner decision from the board as BLOCKS UAT (step N) or PARKED (board creation date), and give the parked count and oldest age, per docs/owner-message-standard.md.`

- **Launcher bootstrap prompts** for Claude and OpenCode get this one line, word for word the same in both runtimes, after board item #268 is released:

  `Format every message to the owner per docs/owner-message-standard.md: line 1 STATE | CARD n | time; WAITING ON YOU only with Actions: 1 and one card per action; ACTION, LINK, WHY, NEXT, TOP, DETAILS link, PARKED line; code blocks only for PASTE INTO text; check GitHub first and reply "No change." instead of repeating a card; restate the ask.`

- These lines go into agent-rule and runtime files (`AGENTS.md`, `agents/**`, `.claude/**`, `.opencode/**`). They are applied on their own reviewed branch, not by the pull request that changes this document.

- **Check:** `scripts/test-owner-message.py` checks the format of sample messages and of the examples above. It checks format only. It cannot tell whether the chosen state, action, tag or risk class is correct, whether the GitHub state was checked, or whether a card repeats an earlier one, whether an approval claim's SHA is the current head, and it catches only obvious commentary inside a paste block. Its approval-claim check is a heuristic on wording: it fires on the words `approved` or `approves` next to `PR #<n>`, `head` or `reviewer` outside a fenced block, and does not catch other wordings (for example `approval given`, `LGTM`, `signed off`), a bare `#<n> approved`, or lines inside a paste block. It also accepts any free text as the `TOP:` item and checks only the form. These are accepted residual risks; the owner and reviewers still check each claim.
