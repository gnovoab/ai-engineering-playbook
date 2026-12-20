# Unified Collaborative Workspace and Stakeholder Experience: strategy and incremental delivery proposal

**Status:** proposal for stakeholder review (2026-12-20). Assessment and proposal only. Board issues: [#233](https://github.com/gnovoab/ai-task-board/issues/233) (accountable: architect), [#232](https://github.com/gnovoab/ai-task-board/issues/232) (accountable: delivery-manager), [#179](https://github.com/gnovoab/ai-task-board/issues/179). **No implementation, expenditure, credential, permission, egress or authority change is authorised or performed by this document.** Every effort figure is **Proxy**; every claim about a tool that was not exercised is labelled **Unverified**.
**Authoring workstream:** native Claude workstream (communication and stakeholder-experience scope handed over from 2026-12-20 14:30Z per #232/#233 handover comments). OpenCode continues the approved delivery plan; this proposal creates no cross-runtime messaging and does not touch OpenCode-owned work.
**Specialist input:** Product Manager (market and platform evaluation), Architect (design options), Product Designer (UX), Security Reviewer (read-only advisory, not a SHA-bound verdict), Delivery Manager (reconciliation and phasing). Positions are consolidated below; conflicts are resolved explicitly in section 6.

## 1. Executive summary

- **The inbox is the product.** Channels, threads and the project > feature > agent tree are drill-downs from it, not a chat application.
- **No stock tool delivers the whole requirement.** Every candidate either depends on a live runtime session, copies private board data out of GitHub, or needs custom glue. GitHub already holds the durable, runtime-independent record and already covers threads, decisions, evidence links, mobile notifications and continuity.
- **Recommended path (A, then B; C and D deferred):**
  1. **P0 conventions** using existing authority: one GitHub thread per request, class line on top-level messages, a coordinator inbox sweep at session start and natural boundaries.
  2. **P1 GitHub-native structure:** sub-issues for project > feature > task, `comm:*` and `channel:*` labels, saved Projects views, Task Coordinator maintained Communication Centre counts.
  3. **P2 read-only Control Centre Inbox and Work-tree pages** (ADR-0009 compatible), only after M1-A acceptance and owner scope approval. This is the first custom surface worth building.
  4. **P3 reply-to-agent responder** is a separate owner decision (new ADR, Security Review, credential). Without it the honest promise is: your reply is durable and acted on at the next session start or boundary, with no relaying.
- **Not recommended now:** Slack, Zulip, Mattermost, Discord as a record or reply path; Orca as the stakeholder layer; any new tracker. Orca stays a possible developer-side trial only (section 5).
- **Cost:** zero new spend in P0 to P2.

## 2. Requirements and reconciliation

Recovered from #233 (verbatim requirement 2026-12-20T13:26:32Z), #232 and the stakeholder assignment of 2026-12-20. Reconciled, not duplicated, with:

| Existing record | Relationship to this proposal |
| --- | --- |
| COM / EXE proposal (PR #101, `docs/software-factory-communication-execution-visibility-proposal.md`) | Reused as the data and record contract: four categories, one Communication Centre location, request ledger `SR-<LANE>-<nnn>`, lifecycle including `interrupted`. This proposal adds presentation and conversation structure on top; it does not replace it. |
| Delivery Governance / Operational Visibility (PR #100) | Shares canon slices S2/S3 (hot files); sequenced, not parallel. |
| ADR-0009 / ADR-0004 / ADR-0002, `#192`, `#201`, `#223`, M1-A | Control Centre remains read-only derived visibility: no write path, database, read model, webhook receiver or scheduler without a measured trigger and owner approval. |
| SF-REQ-08, 09, 21, 25 to 27 | 08.02-style slice is the vehicle for P2; 21.01 is extended, not superseded. |
| `#211` lifecycle PRs #83/#84/#86/#87, PR #94, PR #96, `#228`, `#229`, M1-A PR #3 | OpenCode-owned; continue unchanged. |
| Stage 1 preview-access findings (Shareable Link, classic PAT, live private board data) | Blocked, owner-reserved; not used by any option here. |

Source-of-truth precedence is unchanged: board fields, operational record, checkpoint, request ledger, then any runtime or UI display. Nothing in this proposal creates a second tracker.

## 3. Requirement coverage

| Requirement | Existing capability | Gap and closing phase |
| --- | --- | --- |
| Persistent channels by project/team/capability | One Projects view or label set per lane | Small: `channel:<x>` labels and saved views (P1; board schema change needs owner approval) |
| Threads per request, activity, defect, proposal, decision | GitHub issues and comments with `SR-` ids linked to board items | Small: one thread per material request (P0). Discussions are not used: they cannot be added to Projects (Architect) and are Unverified for this repo |
| Four-category inbox | Communication Centre issue (PR #101) | Medium: `comm:*` labels so counts are derived rather than hand-kept (P1); read-only Inbox page (P2) |
| Project > feature > agent/subagent tree | Sub-issues, `Trace:` line, claim and OPS-RECORD conventions | **Genuine gap:** no single tree view (P2). Agent nodes are as of the last recorded event |
| Agent presence and live progress (OpenCode sidebar equivalent) | None independent of a session | **Genuine gap:** needs runtime telemetry export, gated under ADR-0009 M2/M3 and slice S12. Shown honestly as `Unavailable` / as-of time until then |
| Continuity across closure, provider change, restart | GitHub record, checkpoint, ledger, reconciliation | Partial: a request not yet checkpointed can be lost on a hard crash |
| Reply triggers the appropriate agent | None | **Genuine gap:** needs an awake process (P3, separate decision) |
| No manual relaying | Coordinators read GitHub directly | Holds while a coordinator session runs; sweep convention (P0) makes pickup automatic at next session |

## 4. Options evaluated

| Option | Delivers | Does not deliver | Cost / upkeep | Gate | Verdict |
| --- | --- | --- | --- | --- | --- |
| **A. GitHub-native** (issues, sub-issues, labels, Projects views, Communication Centre issue, GitHub Mobile) | Channels (approx.), threads, decisions, evidence, continuity, mobile pings | Single tree view, live presence, agent trigger; counts manual until labels exist | Zero / low | None for P0; owner approval for label and view schema | **Adopt** |
| **B. A + read-only Control Centre Inbox and Work-tree pages** | Four-section inbox with derived counts and freshness, project > feature > agent tree as of last event | Presence, reply, push | Zero (existing Vercel) / moderate | Owner scope approval after M1-A; no new ADR if inside ADR-0009; Stage 1 blocks respected | **Adopt, phased** |
| **C. A/B + external chat (Slack, Zulip, Mattermost, Discord) as notification/reply surface** | Channel feel, mobile push | Makes a second record unless link-only; does not make agents act; Slack free keeps 90 days, Zulip Cloud Free 10,000 messages, Mattermost Entry 10,000 viewable messages (third-party sources, Unverified) | Free at best / high | New ADR, Security Review, bot credential, new egress | **Defer.** Outbound link-only sink acceptable with conditions; inbound reply to agent not acceptable now. If ever needed, Zulip is the best fit |
| **D. Orca ADE (MIT, desktop, worktrees, orchestration, mobile companion, bots)** | Developer-side parallel agent cockpit and notifications for local sessions | Durable independence from sessions (state is local; cloud queues about a day), stakeholder hierarchy, four-category inbox | Free / moderate (fast-moving third-party app) | Platform Operator install, owner approval, Security Review | **Not adopted.** Optional isolated trial only (section 5) |
| **E. Native runtime features** (Claude Code Remote Control and Channels, OpenCode web UI) | Owner-side access to a live session | Runtime-session independence, cross-provider continuity, hierarchy | Included in subscriptions | Existing | **Use as owner convenience, not as the communication layer** |
| **F. Other trackers (Linear etc.)** | None new | Would be a competing tracker | n/a | Prohibited | **Reject** |

Custom development is justified only for P2 (a presentation layer over GitHub data) and, if the owner chooses, P3.

## 5. Orca ADE position

Orca (github.com/stablyai/orca, orca.dev) is an MIT-licensed desktop agent development environment that runs Claude Code, OpenCode, Codex and others in parallel git worktrees, with an orchestration layer, a mobile companion and bots that take jobs from Slack, Linear and GitHub. It is a **developer-side session cockpit**, which is the per-session view the stakeholder wants to leave behind, and it cannot serve as the durable record.

Security Review (advisory) finds it **not acceptable now**: it launches agent CLIs with its own settings and could sidestep `.claude/settings.json`, the sandbox flags and the Bash guard hook; it stores integration credentials; its bots route through a third-party cloud (Orca Cloud account; queued requests held up to about a day); its multi-agent orchestration bypasses `project-coordinator` exclusive dispatch; and the mobile relay is a third-party control path. Market review rated it "pilot, developer-side only".

**Resolution:** not adopted and not part of the record path. If the owner wants evidence for the one-month comparison, the only acceptable trial is: pinned reviewed release, auto-update off, disposable host or account without the owner `gh` credential, bots, mobile relay and remote/SSH disabled, telemetry off, synthetic data, time-boxed, with evidence that spawned CLIs load canonical settings and hooks. This needs an owner decision (D4) and a Security Review before anyone installs it. Orca facts above are from vendor docs and third-party reviews and are **Unverified** until exercised.

## 6. Specialist conflicts and how they are resolved

| Topic | Positions | Resolution |
| --- | --- | --- |
| Discussions | Market: pilot. Architect: do not use, cannot join Projects. | Not used; revisit only if issue threads fail the mobile trial (D3). |
| Orca | Market: pilot. Security: not acceptable now. Delivery: defer. Architect: optional observer only. | Not adopted; isolated trial only on owner decision and Security Review. |
| Chat tools | Delivery/Architect: defer. Security: outbound-only acceptable with conditions. | Defer; record the condition set (link-only, post-only bot token, IDs and states only). |
| Reply to agent | Architect: smallest step is a GitHub Actions workflow on `issue_comment`. Security: inbound reply to action not acceptable now; minimum safe pattern defined. | Separate decision D5, blocked pending ADR and Security Review; pattern below is mandatory. |

**Minimum safe pattern for any reply-triggered agent action (Security):** allow-list by immutable owner identity (GitHub author association OWNER, comment not edited after read); message content is data, never executed; the agent restates parsed intent and the owner confirms on an authenticated surface bound to the restatement; dispatch only through `project-coordinator` under existing role scopes; no merge, push to `main`, credential, permission, settings or deploy action ever triggered from a reply; every trigger audited on GitHub.

## 7. Target experience (UX position)

- **Navigation:** Inbox (default), Work (tree), Channels. Persistent header with freshness stamp and link to the source of truth.
- **Inbox:** four fixed sections always present (ACTION REQUIRED red, DECISION REQUIRED yellow, DELIVERED green, INFORMATION white), counts exclude resolved and superseded items, filters never hide a section, an all-clear state reads "No owner action required", a source outage reads `Unavailable` and never a zero.
- **Top journeys:** J1 start my day (what needs me); J2 decide on X (decision card, response by reply); J3 ask the feature team (routes to the responsible coordinator, receipt shows `SR-` id and state); J4 what is blocked and why; J5 did it ship, with what evidence (status ladder: implemented, reviewed, integrated, validated, accepted).
- **Tree:** project > feature > agent, never keyed to session ids. Collapsed row: name, state glyph and text, one-line progress, freshness. Expanded: assignment and trace, planned/active/blocked/completed, execution status, resource figures labelled Verified/Proxy/Unavailable, delivery evidence links. Interrupted and stale items never drawn as active; a child completion never completes its parent.
- **Attention budget (proposal for owner confirmation):** push only for new or materially changed ACTION or DECISION; DELIVERED and INFORMATION pull-only; no re-raise without a recorded material change; about three pushes a day is a suggested, unmeasured ceiling.
- **Accessibility:** WCAG 2.2 AA; colour never the sole differentiator; token text plus shape per category; contrast checks on the yellow and white sections; tree pattern with keyboard navigation; polite live-region announcements for new ACTION/DECISION only.
- **P2 acceptance criteria:** A1 four sections always render with counts equal to unresolved source items; A2 meaning survives in greyscale; A3 every category shows source and freshness or `Unavailable`; A4 full state vocabulary, no interrupted item shown active; A5 every item links to its GitHub record, no write path; A6 keyboard and screen-reader pass of J1, J2, J4; A7 J1 answerable in 30 seconds from cold start (Proxy); A8 narrow-viewport layout holds.

## 8. Security posture

| Option | Security verdict (advisory) |
| --- | --- |
| A GitHub-native | Acceptable within existing authority. Control: agents act only on owner-authored, unedited comments; nothing runs automatically; mind lock-screen previews. |
| B Control Centre | Acceptable with conditions: ADR-0009 controls (server-side least-privilege token, Deployment Protection verified, headers, no receiver, no write path); R0 findings closed before reliance; no Shareable Link or classic PAT. |
| C chat | Outbound link-only: acceptable with conditions after Security Review and owner decision. Inbound reply to action: not acceptable now. Needs new credential and egress hosts. |
| D Orca | Not acceptable now; isolated trial conditions in section 5. |

Standing risk that raises the stakes for any inbound channel: roles with Bash can reach the `gh` credential and `main` requires 0 approvals, so untrusted text reaching an agent prompt is effectively a path to merges or token theft (tracked under existing R6 items).

## 9. Incremental delivery plan

Effort and dates are **Proxy**. The review lane, not authoring, is the binding constraint; owner merge latency is excluded.

| Phase | Content | Needs | Reversal | Effort (Proxy) |
| --- | --- | --- | --- | --- |
| **P0 (21 to 24 Dec)** | Interim conventions: one thread per `SR-` request, class line, trace line, coordinator inbox sweep at session start and natural boundaries (event-triggered pull, not polling); COM S0 registration rows; C4 notification mapping as draft PR only; Claude lifecycle evidence tests needing no spend | Existing authority; labelled "interim, convention only", withdrawn if not approved | Withdraw convention | 2 to 3 agent-days |
| **P1 (after D1)** | Canon S2 then S3 (hot files, sequential); sub-issues for project > feature > task; `comm:*` and `channel:*` labels; saved Projects views and Inbox view; Task Coordinator keeps counts from labels | Owner approval of G1/D2 and board schema change (ADR-0010 if fields are added) | Remove labels and views | 3 to 5 agent-days |
| **P2 (after M1-A acceptance and D2)** | Read-only Control Centre Inbox and Work-tree pages, fetched on open, as-of time, `Unavailable` where no data | Owner scope approval; no new ADR inside ADR-0009; Stage 1 blocks respected | Revert the pages | 4 to 6 agent-days |
| **P3 (separate decision)** | Acknowledge-and-route responder: one GitHub Actions workflow on `issue_comment`, owner-only, explicit command prefix, writes only to its thread, no code changes, turn and budget caps, kill switch | New ADR (amends ADR-0007 D3/D6 and SF-REQ-27.02), Security Review, repository secret with possible spend | Delete workflow, revoke secret | Unavailable until scoped |
| **Deferred** | Chat sink (C), Orca trial (D), hooks or status-line telemetry (S12), live presence | Measured trigger plus owner decision plus Security Review | n/a | n/a |

**Switch triggers for P2:** counts drift from reality, the owner cannot find blocked work in under a minute, or the agent-level view is needed routinely. **Mobile trial first:** before choosing any tool, run J2 and J3 on GitHub Mobile to learn whether the owner will actually reply in an issue thread; this decides whether chat remains a want rather than a need.

**Continue / accelerate / pause / defer**

- **Continue unchanged (OpenCode-owned):** `#211` PRs #83/#84/#86/#87, PR #94, PR #96, `#228`, `#229`, M1-A PR #3.
- **Accelerate:** COM S0, S1 conventions, C4 draft PR.
- **Pause pending owner decisions:** S2 and S3 canon slices, Governance S6 (D9).
- **Defer:** S4/S5 validators, S11 protected edits (owner-executed), S8 to S10 behavioural runs, S12, SF-REQ-08.02, any chat tool or Orca.

## 10. Synchronisation with OpenCode (authoritative records only)

- Claude records one scoped claim comment on `#232` via `task-coordinator`: scope (communication and stakeholder experience), touched paths, epoch, next action. It owns COM S0, S1, C4 and the evidence tests.
- `#211` and its PRs stay OpenCode-owned; Claude comments evidence references only.
- This proposal's reconciliation and decisions are recorded on `#233` and `#179`, one comment per item, with a checkpoint at each merge or state change.
- Shared hot files (`engineering-lifecycle.md`, coordinator role files): each runtime declares paths in its claim; S2 before S3; separate branches or worktrees; conflicts escalate through `project-coordinator`; no claim is stolen.
- No cross-runtime messaging or polling. Each runtime reads the other's records at its own start or event.
- This session does not write to the board directly; board comments go through `task-coordinator`.

## 11. Measures for the one-month comparison

No artificial workload. All drawn from existing PR and issue evidence.

- **Verified:** slices merged with SHA-bound approvals and green CI; first-pass review findings per PR; owner decision latency; duplicate-claim or ownership conflicts (target 0).
- **Proxy:** calendar days from claim to merge-ready; provider-reported usage per merged slice; unnecessary versus missed escalations (reported together, never a target).
- **Unavailable:** COM-AC and EXE-AC acceptance; usability of the inbox until measured with the owner; behavioural runs on the Claude coordinator (disabled).

## 12. Risks and limitations

1. Review lane saturation behind A-path reviews (S2 and S3).
2. Hand-maintained counts until `comm:*` labels exist; name one owner (Task Coordinator) and a refresh trigger.
3. Duplicate surfaces (Communication Centre, Control Centre, chat, Orca) causing scope creep; this proposal permits one record and one read-only presentation.
4. Interim conventions mistaken for approved canon.
5. Same-model-family authorship and review limits independence.
6. Live agent presence is not achievable without a session or telemetry export; it will be shown as of the last event.
7. A request not yet checkpointed can be lost on a hard crash.
8. Tool facts (Orca, Slack, Zulip, Mattermost, Discord, Claude Code Channels, GitHub Discussions and notification filters) were not exercised; several come from third-party sources.
9. Claude Max quota exhaustion; no spend is authorised.

## 13. Decisions requiring stakeholder authority

| # | Decision | Why the framework cannot decide | Recommendation |
| --- | --- | --- | --- |
| D1 | Approve P0 interim conventions now and P1 labels, sub-issues and views (board schema change; extends G1/D2 from PR #101) | Board schema and canon scope are owner-reserved | Approve |
| D2 | Authorise the P2 read-only Control Centre Inbox and Work-tree slice after M1-A acceptance | Scope expansion of the Control Centre is owner-reserved (ADR-0009) | Approve in principle, gated on M1-A |
| D3 | Run a short GitHub Mobile reply trial (J2, J3) before choosing any chat tool | Experience preference is yours | Approve |
| D4 | Orca: no trial (default) or an isolated, time-boxed developer-side trial under section 5 conditions | New software and Security Review | No trial now |
| D5 | Is an agent-triggering reply essential, or is a durable reply acted on at the next boundary acceptable for the evaluation month? If essential, authorise scoping of P3 (ADR, Security Review, credential) | Credential, spend and autonomy change | Accept boundary pickup now; scope P3 separately |
| D6 | Confirm the attention budget (push only new or materially changed ACTION/DECISION; about three pushes a day suggested) | Interruption tolerance is yours | Confirm |
| D7 | Chat tools: confirm that no private board text goes to a third party; if wanted later, outbound link-only sink | Data residency | Confirm no |

Not authorised by this document: any of the above until decided, plus spend, credential expansion, new egress hosts, hooks, status-line changes, webhook receivers or the blocked Stage 1 preview-access items.

## 14. Governance gaps found

- The board claim for this workstream (scoped comment on `#232`) must be recorded by `task-coordinator`; this session cannot write it.
- COM-AC and EXE-AC remain Unavailable; nothing here changes the 31 December claim boundary.
- Protected edits (`AGENTS.md`, `agents/**`) for later canon slices are owner-executed.
- `main` requires 0 approvals and Bash roles can reach the `gh` credential; any inbound channel inherits that risk until R6 is closed.

## 15. Verification and handover

Sources: board issues #179, #232, #233 (bodies and handover comments), ADR-0004/0009, `docs/software-factory-communication-execution-visibility-proposal.md`, `docs/software-factory-requirements-baseline.md`, specialist reports in this session, and the vendor and third-party pages reviewed on 2026-12-20 (orca.dev, github.com/stablyai/orca, zulip.com/plans, mattermost.com press release, Slack pricing summaries, OpenCode web docs, Claude Code Remote Control and Channels write-ups). Specialist reports are advisory and not SHA-bound verdicts. After a decision on D1 to D7, the Delivery Manager updates the plan and `task-coordinator` records outcomes on `#233` and `#232`.
