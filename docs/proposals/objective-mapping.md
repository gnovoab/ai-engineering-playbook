# Business objectives: reconciliation with existing records (2026-12-24, prototype analysis)

Sources: requirements baseline on origin/main; `docs/outcome-driven-requirements.md`; `gnovoab/ai-task-board` (#N below).
Objective wording source: owner approval comment on #223. IDs BO-1..BO-6 are proposed labels for this analysis only.
Board links are this analysis's reading of titles, bodies and selected comments, not links recorded on GitHub.
The baseline says it is still Draft awaiting owner approval; rows mix Approved and Draft.

## Mapping

| Objective | SF-REQ (baseline) | Board items | Gaps (no SF-REQ or no item found) | Acceptance evidence |
|---|---|---|---|---|
| BO-1 Secure, autonomous, reliable, commercially sustainable Factory | 03, 07, 09, 10, 13, 14, 15, 17, 26, 29 | #179, #221, #228, #365, #458 | No single item or epic for the whole objective. 14.04 date was withdrawn (#179) but the row is preserved | None recorded end-to-end |
| BO-2 Independent delivery, minimal owner intervention | 02, 09.09, 10, 12, 27.02, 29.01-29.05 | #365 (P0-P7: #366-#373), #458, #211, #173, #179 | Owner-action measure (29.04) has a requirement; no recorded data found | None recorded |
| BO-3 Engineering quality, security, independent acceptance | 03, 04 (incl. 04.10, 04.12), 05.04, 05.05, 16, 17 | #217, #209, #444, #480, #421, #257, #458 | No accepted-outcome record found on the items scanned | None recorded (#209, #444 open; merges and reviews are not acceptance) |
| BO-4 Playable simulated-money CASINO (accounts, wallet, SLOTS, FOOTBALL) | 04.01, 04.04, 04.06, 04.11 | Epics #462, #31, #104, #441; stories #461, #464-#477, #481; enablers #463, #458, #199; QA/feedback #209, #210, #444 | No SF-REQ row for the product's functions (criteria are AC-*/REQ-FB-* in online-casino specs; keep them there). Whole-demonstrator (cross-product) acceptance item not found; #444 covers Football only. #482-#484 parents not checked | None recorded. #462 comment says online-casino PR 171 is not Product QA accepted; #115 comment says PR 91 merged, not accepted |
| BO-5 Sustainable resources, runtime independence, operational recovery | 07.05, 09, 11, 13, 22, 23, 26, 27 | #211, #220, #225, #226, #228, #235 | Backup/restore (07.05): no dedicated item identified. "Runtime independence" should be read with 11.09 (one primary runtime) and 26.03 (provider independence) | None recorded; 07.05 is Unavailable in baseline |
| BO-6 Stakeholder visibility | 08 (incl. 08.03), 18.02, 19, 20, 21, 29.04 | #223, #233, #348, #238, #414 | See below | None recorded; #223 design is not yet rendered or accepted |

No objective has end-to-end acceptance: the owner-approved #233 baseline (comments 8037319446, 8037909597) says no capability has yet been independently accepted end-to-end.

### BO-6: requirements the owner named
| Named requirement | Where it is today | Gap |
|---|---|---|
| Request Portfolio | Approved as core in principle, four stories (#233 comment 8037909597) | No SF-REQ row on main (suggested: likely SF-REQ-30; verify). Stories have no own items found |
| Workforce Visibility | Approved core in same comment; partial: #223, #348, #414 | No SF-REQ row; 20.02 covers Owner field only |
| Delivery Governance | `docs/software-factory-governance-visibility-proposal.md` (DG-AC-01..10, OV-AC-*) | Proposal; no SF-REQ row |
| Categorised Communication | SF-REQ-21.01; `docs/software-factory-communication-execution-visibility-proposal.md` (COM-AC-*, EXE-AC-*) | SF-REQ-25 reserved, not on main |

Register these through the one pending baseline change (#223 comments note it waits on PR #146). Do not create a second register.

## Lightest way to link work to an objective (needs owner OK for the text; no new labels or fields)

1. Record, once per objective, its **root issues** (the epics or top items in the table) next to the objective text. Choose one primary objective per root.
2. Work below a root inherits the objective through **native sub-issues** (already permitted by the outcome-driven standard). Task Coordinator adds the links; no new issues.
3. Current state (checked): #104 has 15 native sub-issues (e.g. #115). #31, #441, #462, #463, #179, #233 have 0; their stories are linked by text only (e.g. #464 "Parent epic: #462"). So the backfill is needed, starting with #462, #31, #441. #463 is an enabler group: map it to BO-4.
4. Anything without a parent chain to a listed root shows "Not linked to an objective". Never infer from title, repo or board.
5. Collector: needs a parent/sub-issue read shape (fits #223 increment 2, with tests and Security review). Whether `gh project item-list` JSON exposes parent links is not verified.

Alternatives not recommended: six new "objective" parent issues (new records, and epics would gain an extra level); Project field, labels or milestones (need owner approval).

## Canonical home for the objective text

A short "Business objectives" section in `docs/software-factory-requirements-baseline.md`: BO-1..BO-6, owner wording verbatim, source link to the #223 approval, related SF-REQ ids, root issue numbers. Version-controlled, owner-merged, existing register. The dashboard reads it; other documents and issues link to it rather than copy it. Do not use #348 (navigation only, unreviewed edits) or a dashboard config file.

## Open points
- Owner: confirm the BO-4 boundary includes hosted UAT or local only (current direction on #209/#444 is local-first).
- Owner: confirm the BO ids and primary-root choices (mainly #458, which serves BO-1, BO-2 and BO-3; suggested primary BO-2).
- Limitations: not all 486 issues were read; acceptance search covered only the items named above and their latest or matching comments; PR #146 content not inspected.
