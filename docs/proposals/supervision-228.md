# Supervision and recovery under #228: GitHub allowance and resumption

Design proposal, 2026-12-24. Nothing built, activated or posted. No GitHub calls were made.
Extends gnovoab/ai-task-board#228 and #211; no new requirement or tracker item is needed.

## 1. Problem and recommendation

One GitHub user serves every session. Its GraphQL allowance ran out today, blocking board reads, comments and reviews, and no idle coordinator could restart itself.

**The likely main cause is how the board is read.** By estimate, `board-tab.sh` alone, left open, uses 97% or more of the hourly allowance.

1. **Now, no code:** close the BOARD tab, or run `board.py` on demand. Stop full-board reads for single-item questions.
2. **Next, small change:** replace the two board reads in `board.py` with one pinned, narrow, read-only query. Estimated reduction is at least 25 times.
3. **When exhausted:** record the block with its reset time, continue work that does not need GitHub, and never retry in a loop.
4. **Resumption:** pilot a single wake-up at the recorded reset time, inside a session the owner already has open. This needs owner authorisation (section 5). Manual resume stays the fallback.

## 2. Verified and assumed

**Verified locally**

| Fact | Source |
| --- | --- |
| `board.py` makes 6 `gh` calls per run: 2 board reads, 2 PR lists, 2 run lists | `scripts/board.py`, `collect()` |
| `board-tab.sh` repeats that every 300 s and does not slow down after a rate-limit error | `scripts/board-tab.sh` |
| The dashboard prototype calls the same `collect()`, so each regeneration costs one full `board.py` run | scratchpad `dashboard/dashboard.py` |
| Installed `gh` 2.108.0 asks for `fieldValues(first: 100)` on each item, with nested `labels`, `reviewers`, `pullRequests` and `users`, 10 each | strings in the installed binary |
| Board #4 had 170 items: 43 Done, 127 other. The full read is 593 KB of JSON | saved read, 2026-12-24 |
| `gh project item-list` has a `--query` filter | local `--help` |
| `board.py` has an unused slot for one pinned GraphQL query (`PINNED_GRAPHQL = None`) | `scripts/board.py` |
| Claude Code 2.1.358 contains one-shot and recurring scheduled prompts. Session-only jobs vanish on exit and fire only when the session is idle | strings in the installed binary; not exercised |
| The Claude `project-coordinator` shim lists only `Agent`, `Read`, `Grep`, `Glob`, `Bash`, so it has no scheduling tool | `.claude/agents/project-coordinator.md` |
| Claude is approved for supervised use only; unattended use requires a separate credential (Option B) | `docs/runtime-evaluation/claude-activation-path.md` |

**Assumed, to be checked when the allowance returns**

- The limit is 5,000 GraphQL points per user per hour, and REST has its own allowance. This is from memory of GitHub's documentation.
- Query cost is the number of connection requests divided by 100, minimum 1. How GitHub counts the four nested lists is unknown, hence the ranges below.
- Board #3 needs at least 2 pages. The dashboard links 331 distinct issues, which leaves at least 161 outside board #4 if all are board items.
- Reading `rate_limit` over REST costs nothing.

**Unknown:** today's reset time, actual use per consumer, whether the BOARD tab was running, and OpenCode's own consumption, including its PR sidebar.

## 3. (a) Lower consumption

### Estimated cost

| Operation | GraphQL points | Basis |
| --- | --- | --- |
| One board page (up to 100 items) | 101 to 401 | (1 + 100 + 10,000 to 40,000) / 100 |
| Full read of board #4 | 202 to 802 | 2 pages |
| Both boards, once | 404 to 1,604 or more | at least 4 pages |
| **BOARD tab, per hour** | **4,848 to 19,248 or more** | 12 refreshes; board reads only |
| One dashboard regeneration | Same as one `board.py` run | shares `collect()` |
| Open PR list with comments and checks, per repository | About 4; possibly more | reaction counts not costed |
| `gh run list` | 0 GraphQL | REST, assumed |
| Status line PR check | About 1 per call, up to 30 an hour per session | 120 s cache |
| Single issue view, comment or field edit | About 1 to 2 each | separate write-rate limits unknown |
| Specialist reviews and OpenCode sessions | Unknown | not instrumented |

On these figures the tab alone would exhaust a full allowance in roughly 15 to 60 minutes.

### Changes, in order

| # | Change | Effect | Needs |
| --- | --- | --- | --- |
| A1 | Close the BOARD tab; run on demand | Removes the largest estimated consumer | Nothing |
| A2 | Task Coordinator reads one issue and its project item instead of the whole board. Full reads only for `pending` or reconciliation, once per briefing, with the result passed on | From 202-802 to about 1-2 per item | Procedure wording in the role file |
| A3 | Pinned query in `board.py`: named fields only (`Status`, `Owner`, `Priority`, `Project`, linked PRs), labels and issue reference | About 2 to 4 per page, so 8 to 16 for both boards | Code change, tests, Security and Code review |
| A4 | One collection feeds both views: the dashboard refresh saves the data and BOARD renders it | Avoids paying twice | Same PR lane as the dashboard |
| A5 | If the tab loop is kept, refresh every 900 s, matching the existing 15-minute stale rule, and stop on `rate-limited` | One third of the refreshes | One-line change plus stop condition |

`--query "-status:Done"` is not enough: board #4 would still have 127 items and need 2 pages.

A3 must keep the read-only allowlist: one constant argument list, no caller-supplied query text, no mutation. The current check also requires a match in `ALLOWED_SHAPES`, so the pinned query must be added there. Truncated results must still show as PARTIAL.

A3 to A5 touch files in the dashboard and BOARD lane (#152). Hand them to that lane's owner; do not open a competing change.

**Budget rule:** before a full board read, check the remaining allowance once. If it is below the cost of that read plus a reserve for comments and review verdicts, skip the read and show the last copy with its age. Set the reserve after measuring.

## 4. (b) Degradation and blocked state

| Dependency state | Behaviour |
| --- | --- |
| GraphQL low | Skip dashboard and full-board reads; keep the rest for claims, verdicts and comments |
| GraphQL exhausted | Stop GraphQL calls until reset. Views show the last copy with its age and "rate-limited", never zero |
| GitHub unreachable or REST also exhausted | Local work only |
| Reset time unknown | Say "unknown" and use manual resume; do not guess |

**What continues:** local implementation and tests, design, local-diff review, and evidence preparation on work already claimed.
**What waits:** new claims, board transitions, posted verdicts, and anything needing current PR head or check state. A review done offline stays provisional until its SHA is confirmed as the current head.

**Blocked record.** Use the existing checkpoint fields (SF-REQ-09.01, 09.05) plus:

- Affected item and the exact GitHub step that is waiting
- Reason: `GitHub GraphQL allowance exhausted`, and the time observed
- Resumption condition: `allowance reset at <UTC time>`, or `unknown`
- Next action, its owner, and a stable key to prevent duplicates

The board cannot be written during the outage. Until it can, each coordinator keeps the record in its own session or handoff evidence, marked **pending and not authoritative**. After reset, the Task Coordinator re-reads the item, checks for the key, posts once and verifies. A short allowance pause is not a genuine blocker for unrelated items, so do not mark them Blocked.

**On resume:** one allowance check, then reconcile claims, PR heads and pending records, then post, then pull work. Never replay queued writes blindly.

**REST during exhaustion.** Comments and PR reads may still work through GitHub's separately metered REST interface with the same login. Choosing it as the normal route for some operations is ordinary design. Switching to it *because* GraphQL is exhausted could be read as bypassing the limit, so this design does not do so without the owner's confirmation.

## 5. (c) Resumption options

| Option | Covers | Owner must authorise | Assessment |
| --- | --- | --- | --- |
| R0. Manual resume | Everything, when the owner acts | Nothing; current rule | Keep as fallback |
| **R1. One wake-up at reset, in an open session** | Idle session, terminal open, machine awake | Items 1 to 4 below | **Recommended as a pilot** |
| R2. Durable or cloud schedules in the runtime | Possibly a closed session | Unattended operation, plus the separate credential it requires; cloud use may add cost and access | Not now: conflicts with no new credentials |
| R3. Operating-system scheduler or external supervisor | Closed terminal, restart | Reversal of the #228 decision rejecting it (option C, D-2) | Rejected |
| R4. One runtime wakes the other | Either runtime | Reversal of SF-REQ-11.07 and 22.04 | Rejected |

### How R1 works

1. The coordinator hits the limit, writes the pending record and continues other eligible work.
2. Only if nothing else is eligible, it sets **one** wake-up shortly after the recorded reset.
3. On waking, it checks the allowance once. If available, it reconciles and continues. If not, it records that and falls back to R0. It does not set another wake-up.

Each runtime does this only for itself, using its own native feature:

- **Claude:** two candidates. A one-shot scheduled prompt requires adding the tool to the coordinator shim. A background command that waits and then exits needs no new tool, because the harness describes re-invoking the session on exit, but it is background execution and is not authorised today. The scheduled prompt is preferred because it can be listed and cancelled.
- **OpenCode:** no native wake-up is evidenced in this repository. Its own Platform Operator must establish this. Until then it uses R0.

**Limits:** R1 does not survive a closed terminal, a restart or a sleeping machine, and uses a little model allowance per wake-up. It reduces idle time; it is not unattended recovery.

### Owner decision needed for R1

1. Allow one wake-up per exhaustion event, as an exception to "resume manually after reset" (SF-REQ-27.04) and to the manual-resume row for coordinators in the Operational Recovery matrix.
2. Confirm that a wake-up in a session the owner opened counts as supervised use under Option A, even if the owner is away from the screen.
3. Allow the Claude shim change through normal review.
4. Allow a bounded pilot before the #228 activation gate (D-5), with permanent activation still decided there.

If declined, R0 continues. Sections 3 and 4 do not depend on this decision.

## 6. Delivery order and acceptance

| Slice | Owner | Acceptance |
| --- | --- | --- |
| S0. Close the tab and adopt single-item reads | Coordinators | No full-board read for a single-item question |
| S1. Measure after reset: allowance before and after one board read, one PR list and one issue view | Platform Operator, each for its own runtime | Estimates above replaced with measured values; other sessions quiet or noted |
| S2. Pinned query and shared collection | #152 lane owner; Security and Code review | Same results as the current reader on fixtures; measured cost recorded; rate-limited and truncated cases tested |
| S3. Degradation and pending-record wording | Coordinator and Task Coordinator role files, normal PR | Simulated exhaustion: no retries, no duplicate comments, unrelated work continues |
| S4. R1 pilot, only if authorised | Platform Operator per runtime | One wake-up fires once, resumes correctly and stops when still limited |

S1 comes before S2 is accepted, not before it is started. Simulate exhaustion with fixtures; do not burn the live allowance.

**Rollback:** S2 reverts to the current reader; S4 cancels the scheduled prompt and reverts the shim.

## 7. Risks and open questions

- Other consumers may matter as much as the board reads. S1 settles this.
- All sessions share one allowance and nothing reserves it, so the budget rule is cooperative.
- Several sessions waking at the same reset could spike use. Offset them and read narrowly.
- `docs/software-factory-requirements-baseline.md` has two rows that would need amending if R1 is approved: 09.05 and 27.04.
