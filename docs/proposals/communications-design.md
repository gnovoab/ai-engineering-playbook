# Categorised Stakeholder Communication: design (proposal; nothing built, nothing posted to GitHub)

As of 2026-12-24. Implements existing SF-REQ-21.01 (four categories) and 21.02, with SF-REQ-08.03 (freshness, Unavailable).
Reuses strategy proposal section 9e (channel v0), the COM proposal (`docs/software-factory-communication-execution-visibility-proposal.md`, COM-AC-*),
and #233 (capability approved as core), #223 (dashboard, increment 2), #238 (interim inbox). No new requirement ids, tracker, labels, fields, notifications or AI polling.

## Outcome
The owner sees, on the dashboard, what needs them, which decisions are open and what was delivered, without opening a session.
Success measure (Proxy): every open ask in a sample of owner-facing session messages has exactly one record, and the page agrees with GitHub.

Out of scope: push/phone notification (HB-AC-1 stays Unavailable), replying from the page, automated routing of replies, the request ledger (`SR-`), live workforce, objective links.

## 1. Categories (SF-REQ-21.01, unchanged)
| Category | Use | Record | Dashboard | Response |
|---|---|---|---|---|
| ACTION REQUIRED | Only the owner can do it | one issue | Needs you | required |
| DECISION REQUIRED | Owner choice among options | one issue | Needs you and Outstanding decisions | required |
| DELIVERED | Outcome, with its acceptance stage | comment on the digest | Messages | none |
| INFORMATION | Optional to read | comment on the digest | Messages | none |

`docs/owner-message-standard.md` governs session messages and explicitly not issue comments; it is unchanged. Rule added here: a `WAITING ON YOU` message has a matching ACTION or DECISION record and links it. Routine progress gets no record.

## 2. Record convention (ordinary issue text, repository `gnovoab/ai-task-board`)

### ACTION and DECISION: one issue each (9e)
Title: `[DECISION] #457 <neutral phrase>` or `[ACTION] #<task> <neutral phrase>`. `#<task>` is the authoritative item the ask is about.

Body:
```text
DECISION REQUIRED (◆). Your answer is needed.
Summary: <one plain-English sentence>
About: <link to the authoritative issue or PR>
Options: 1) ... 2) ...
Recommendation: <choice and reason>
If no answer: <what waits; impact>
```
An ACTION replaces the options and recommendation lines with `Do:`, `Where:` and `Why only you:`. Its class line is `ACTION REQUIRED (▲). Your action is needed.` (COM-AC-03, 04).

### DELIVERED and INFORMATION: one comment each on #238
```text
DELIVERED (●). No owner action required.
Summary: <one sentence, naming the next missing stage>
Stage: implemented | reviewed | integrated | validated | accepted
Evidence: <link>
```
INFORMATION uses `■` and omits `Stage`. `accepted` requires an acceptance evidence link (COM-AC-06).

#238 is reused as the 9e "Stakeholder Digest". No second digest issue is created. Its hand-kept counts and body lists stop being maintained.

### Content rules
9e condition C2 applies: no secrets, personal data, player or financial data, unfixed vulnerability detail, hostnames or logs. Plain English in Summary; SHAs and CI detail stay behind the link.

## 3. Lifecycle
| State | Recorded by | Page shows |
|---|---|---|
| Sent | issue open, no state line | in Needs you |
| Answered | comment `comm-state: answered - <what was understood>` | leaves Needs you; listed as "Answered, being acted on" |
| Superseded | comment `comm-state: superseded-by #N`, then close | removed from open lists and counts |
| Resolved / withdrawn | comment `comm-state: resolved` or `withdrawn - <reason>`, then close | removed from open lists and counts |

- The last `comm-state:` line wins. Comments are append-only. No auto-expiry (COM-AC-14, 16).
- The owner replies in ordinary words; no syntax is asked of them.
- A reply alone does not change the state. Factory and owner share one GitHub identity (9e C1), so the coordinator restates the answer, confirms where required, then records `answered`. No reply triggers a merge, credential, permission or deploy action.
- Closed with no state line is shown as "Closed, outcome not recorded", never as answered.
- A conflicting new instruction pauses work; it does not supersede the record by itself.

## 4. Who writes
| Step | Who |
|---|---|
| Drafts the text | the coordinator that owns the ask (specialists return it to their coordinator) |
| Creates issues, adds comments, closes | Task Coordinator of that runtime; no other role (9e) |
| Sweeps replies | responsible coordinator at its next lifecycle event or session start; no polling |
| Answers | the owner |

Before creating, check for an open record with the same category and `#<task>` (C5). Records are communication only; status, owner and priority stay on the board, and they are not added to Projects #3/#4.

9e C4 (2026-12-20) gives Claude no authority to write stakeholder items. Confirm whether this still holds. If it does, only OpenCode's Task Coordinator writes, from durable records.

## 5. Dashboard feed (deterministic)
- One new allowlisted read: `gh issue list --repo gnovoab/ai-task-board --state all --limit <n> --json number,title,state,body,url,updatedAt,comments`. This is #223 increment 2. It needs tests and Security review; `board.py` currently permits neither this shape nor this repository. Comment completeness on long threads (#238) is unverified and must be tested.
- Needs you: open ACTION and DECISION records not answered, plus the existing release, review and Owner=human entries. An entry whose issue or PR equals a record's `About:` link is shown once, as the record.
- Outstanding decisions: open, unanswered `[DECISION]` records only. Replace the title and date guess (`looks_like_decision`) for this count. Label it "recorded decisions"; older "Decision:" or "PROPOSAL:" issues are not inferred.
- Messages: the latest digest comments that start with a class line, newest first, with date. Other comments are ignored.
- Records that do not match the convention appear as "Unreadable record" with a link; nothing is guessed. All remote text is escaped; links only to `https://github.com/`.
- A failed or truncated read shows Not available and keeps counts unknown, never zero. A GraphQL rate-limit refusal occurred on this account during this analysis (2026-12-24), so this path must be tested.
- Every category shows as word plus symbol; colour is additional (COM-AC-01, 09).

## 6. Acceptance criteria
- AC1 Given a conforming open DECISION record, when the page is regenerated, then it appears once in Needs you and in Outstanding decisions, with summary, recommendation and link.
- AC2 Given an open ACTION record, then it appears in Needs you and not in Outstanding decisions.
- AC3 Given an owner reply with no `comm-state` line, then the item stays in Needs you.
- AC4 Given `comm-state: answered`, then it leaves Needs you and counts, and is listed as being acted on.
- AC5 Given a superseded, resolved or withdrawn record, then it is in no open list or count; the replacement appears once.
- AC6 Given a closed record without a state line, then it shows "outcome not recorded".
- AC7 Given a board item and a record about the same issue, then one entry is shown.
- AC8 Given a DELIVERED entry at `integrated`, then the page does not present it as accepted; `accepted` without an evidence link shows as unverified.
- AC9 Given the issue read fails or is truncated, then the three sections show Not available, not "nothing needs you".
- AC10 Given a refresh, then it makes no AI or model call and writes nothing to GitHub.
- AC11 Given hostile markup in a title, body or comment, then it renders as text.
- AC12 Given no terminal or session, when the owner opens the page, then they can name what needs them and reach each record (rendered check by an independent verifier, then owner acceptance; 21.02).

## 7. Slices
| Slice | Content | Priority | Owner agent | Depends on |
|---|---|---|---|---|
| A | Convention text in `workflows/engineering-lifecycle.md` (COM proposal's "Owner communication classes"), one definition | P1 | business-analyst | owner approval |
| B | Create records for currently open asks, including live items in #238 (re-verify each first; do not copy stale ones) | P1 | task-coordinator | A approved |
| C | Read shape, parser and three page sections, tests AC1-AC11 | P1 | backend-developer, security-reviewer | A; dashboard committed; PR #152 |
| D | Rendered verification (AC12) | P1 | product-qa | C |

B gives value before C: the records are usable in GitHub directly. Register status against SF-REQ-21.01 in the pending baseline change; no new row.

## 8. Needs owner approval
1. The convention in section 2 and lifecycle in section 3, entering canon (merge of slice A).
2. Reusing #238 as the digest and ending its hand-kept counts.
3. If 9e C4 still holds and Claude should write records directly: that authority change. Otherwise nothing is needed.

Not requested: labels, fields, board views, notifications, a separate bot identity, spend. The new read shape goes through normal Security review and owner merge.

## Limits and open points
- Pull only. The owner is not alerted; they see items when they open the page.
- Freshness is the last generation time; the page does not update itself.
- A missing record is invisible to the page. Slice B and the `WAITING ON YOU` rule reduce this but do not enforce it.
- Product Manager, Delivery Manager and Product Designer were not consulted for this design. The `comm-state:` line should be agreed with the supersedes marker proposed on #233, so there is one marker style.
