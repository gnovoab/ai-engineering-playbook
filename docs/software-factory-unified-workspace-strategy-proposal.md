# Unified Collaborative Workspace and Stakeholder Experience: strategy and incremental delivery proposal

**Status:** proposal for stakeholder review (2026-12-20). Assessment and proposal only. Board issues: [#233](https://github.com/gnovoab/ai-task-board/issues/233) (accountable: architect), [#232](https://github.com/gnovoab/ai-task-board/issues/232) (accountable: delivery-manager), [#179](https://github.com/gnovoab/ai-task-board/issues/179). **No implementation, expenditure, credential, permission, egress or authority change is authorised or performed by this document.** Every effort figure is **Proxy**; every claim about a tool that was not exercised is labelled **Unverified**.

**Stakeholder decisions recorded 2026-12-20 (section 13):** D1 to D3 approved in principle, subject to existing governance and integration dependencies; **P1 schema changes (labels, sub-issues, views) are deferred pending separate approval of this proposal (13a-2)**; D4 Orca not adopted, no trial, retained as a desk-assessment candidate; D5 autonomous response is an essential target, session-boundary pickup is interim only; D6 no additional expenditure; D7 approved; D8 initial notification budget with urgent exceptions; D9 board credential option B in principle (least privilege, Security Review, no spend); D10 approved (desk assessment, Product QA integration subject to governance and Security Review). These decisions do not authorise implementation of any phase by themselves; each phase still follows its own gates.

**Authoring workstream:** native Claude workstream (communication and stakeholder-experience scope handed over from 2026-12-20 14:30Z per #232/#233 handover comments). OpenCode continues the approved delivery plan; this proposal creates no cross-runtime messaging and does not touch OpenCode-owned work.

**Specialist input:** Product Manager (market and platform evaluation), Architect (design options), Product Designer (UX), Security Reviewer (read-only advisory, not a SHA-bound verdict), Delivery Manager (reconciliation and phasing). Positions are consolidated below; conflicts are resolved explicitly in section 6.

## 1. Executive summary

- **Purpose (owner clarification, 2026-12-20):** the Software Factory receives business requirements, understands them, autonomously coordinates and synchronises specialised agents, and delivers independently verified engineering outcomes with minimal human intervention. The owner defines WHAT and WHY; the factory decides HOW, WHO and WHEN. Operational visibility exists so agents understand responsibilities, dependencies, decisions and delivery state. Human-facing visualisation is a separate capability and never a prerequisite for core completion. This proposal uses three classes, defined in 9c: **CORE**, **HUMAN-BOUNDARY** (mandatory owner-authority points) and **EXTENSION** (optional human-facing views).
- **The inbox is the entry point, not a substitute.** The complete stakeholder experience is the requirement: persistent channels, threaded conversations, planned-activity visibility and the expandable project > feature > agent hierarchy, alongside the four-category inbox. The inbox shows what needs you first; it never replaces or defers any of the others, and each of them has a named delivery phase below. (Earlier drafts called the inbox "the product"; the stakeholder corrected this.)
- **No stock tool delivers the whole requirement (desk review; Unverified, no tool was exercised).** Every candidate either depends on a live runtime session, copies private board data out of GitHub, or needs custom glue. GitHub already holds the durable, runtime-independent record and already covers threads, decisions, evidence links, mobile notifications and continuity.
- **Recommended path (A, then B; C and D deferred):**
  1. **P0 conventions** using existing authority: one GitHub thread per request, class line on top-level messages, a coordinator inbox sweep at session start and natural boundaries.
  2. **P1 GitHub-native structure (deferred: not started until this proposal is separately approved, see 13a-2):** sub-issues for project > feature > task, `comm:*` and `channel:*` labels, saved Projects views, Task Coordinator maintained Communication Centre counts.
  3. **P2 read-only Control Centre Inbox and Work-tree pages** (ADR-0009 compatible), only after M1-A acceptance and owner scope approval. This is the first custom surface worth building.
  4. **Autonomous response (target, per D5):** replies must be acted on without you starting sessions, prompting agents or relaying messages. Boundary pickup is the interim capability only. Reaching the target needs an always-on trigger plus model capacity within the no-expenditure constraint; section 9a assesses the zero-spend routes and states what is not yet known.
- **Not recommended now:** Slack, Zulip, Mattermost, Discord as a record or reply path; Orca as the stakeholder layer; any new tracker. Orca is not adopted and no trial is run; it stays a desk-assessment candidate (section 5, D4).
- **Core, human boundary and extension (9c):** agent-facing operational visibility is a core record contract accepted without a UI; human views (GitHub, Control Centre, later chat or Jira mappings) are read-only presentation over the same GitHub records and never a dependency of the core.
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
| **D. Orca ADE (MIT, desktop, worktrees, orchestration, mobile companion, bots)** (retained as a desk-assessment candidate per D4) | Developer-side parallel agent cockpit and notifications for local sessions | Durable independence from sessions (state is local; cloud queues about a day, vendor documentation, Unverified), stakeholder hierarchy, four-category inbox | Free / moderate (fast-moving third-party app) | Platform Operator install, owner approval, Security Review | **Not adopted; no trial (D4).** Desk assessment only (section 5) |
| **E. Native runtime features** (Claude Code Remote Control and Channels, OpenCode web UI) | Owner-side access to a live session | Runtime-session independence, cross-provider continuity, hierarchy | Included in subscriptions | Existing | **Use as owner convenience, not as the communication layer** |
| **F. Other trackers (Linear etc.)** | None new | Would be a competing tracker | n/a | Prohibited | **Reject** |
| **G. Developer-side workspace tools as a class** (Vibe Kanban, Emdash Classic, Orca, Paradev, Conductor, Delta, Calyx, cmux, Claude Squad, amux) | Developer-facing parallel execution and supervision | Per the owner's summary of an independent external assessment (second-hand here, Unverified): Business Owner management, external session attachment, agent hierarchy, stakeholder decision management, capability-level delivery visibility, autonomous session continuity | Free or paid varies (Unverified) | Would add a competing orchestration or state layer | **Not adopted** (owner direction 2026-12-20); no further per-tool investigation |

Custom development is justified only for P2 (a presentation layer over GitHub data) and, if the owner chooses, P3.

## 5. Orca ADE position

Orca (github.com/stablyai/orca, orca.dev) is an MIT-licensed desktop agent development environment that runs Claude Code, OpenCode, Codex and others in parallel git worktrees, with an orchestration layer, a mobile companion and bots that take jobs from Slack, Linear and GitHub. It is a **developer-side session cockpit**, which is the per-session view the stakeholder wants to leave behind, and it cannot serve as the durable record.

Security Review (advisory) finds it **not acceptable now**: it launches agent CLIs with its own settings and could sidestep `.claude/settings.json`, the sandbox flags and the Bash guard hook; it stores integration credentials; its bots route through a third-party cloud (Orca Cloud account; queued requests held up to about a day; vendor documentation, Unverified); its multi-agent orchestration bypasses `project-coordinator` exclusive dispatch; and the mobile relay is a third-party control path. Market review rated it "pilot, developer-side only".

**Resolution (D4, decided):** Orca is not adopted, no trial is initiated and nothing is installed. It is **retained as an assessment candidate**: a desk assessment (public documentation, source and licence review only, no execution) continues until there is sufficient evidence about whether existing solutions can meet the requirements more economically than custom development. The assessment questions are: can Orca Bots or its orchestration layer deliver autonomous response to a stakeholder message at zero cost without routing private board text through a third-party cloud; can it present a project > feature > agent view independent of local sessions; and can it be constrained to the canonical settings, sandbox and `project-coordinator` exclusive dispatch. Current evidence says no to all three (state is local; Slack, Linear and GitHub bots route through Orca Cloud; orchestration bypasses exclusive dispatch), which is why it is not recommended. The candidate is re-scored when the section 9a evidence is in. Orca facts here come from vendor docs and third-party reviews and are **Unverified** until exercised, and no exercise is authorised.

## 6. Specialist conflicts and how they are resolved

| Topic | Positions | Resolution |
| --- | --- | --- |
| Discussions | Market: pilot. Architect: do not use, cannot join Projects. | Not used; revisit only if issue threads fail the mobile trial (D3). |
| Orca | Market: pilot. Security: not acceptable now. Delivery: defer. Architect: optional observer only. | Not adopted; no trial (D4). Desk assessment only. |
| Chat tools | Delivery/Architect: defer. Security: outbound-only acceptable with conditions. | Defer; record the condition set (link-only, post-only bot token, IDs and states only). |
| Reply to agent | Architect: smallest step is a GitHub Actions workflow on `issue_comment`. Security: inbound reply to action not acceptable now; minimum safe pattern defined. | Separate decision D5, blocked pending ADR and Security Review; pattern below is mandatory. |

**Minimum safe pattern for any reply-triggered agent action (Security):** allow-list by immutable owner identity (GitHub author association OWNER, comment not edited after read); message content is data, never executed; the agent restates parsed intent and the owner confirms on an authenticated surface bound to the restatement; dispatch only through `project-coordinator` under existing role scopes; no merge, push to `main`, credential, permission, settings or deploy action ever triggered from a reply; every trigger audited on GitHub.

## 7. Target experience (UX position)

- **Navigation:** Inbox (default), Work (tree), Channels. Persistent header with freshness stamp and link to the source of truth.
- **Inbox:** four fixed sections always present (ACTION REQUIRED red, DECISION REQUIRED yellow, DELIVERED green, INFORMATION white), counts exclude resolved and superseded items, filters never hide a section, an all-clear state reads "No owner action required", a source outage reads `Unavailable` and never a zero.
- **J0 return after an absence (stakeholder feedback, 2026-12-20; highest-priority journey):** after being away the owner must understand the factory's operational state and what needs attention without reading conversation history. Required first view, in this order: (1) one state word per runtime and workstream: WORKING, IDLE, BLOCKED or AWAITING DECISION; (2) what completed since the owner's last instruction or last visit; (3) active work and pending assignments; (4) ACTION REQUIRED and DECISION REQUIRED items, each with its link; (5) information-only updates, explicitly marked "no response needed"; (6) a plain answer to "can I leave this unattended?" with the reason. Every figure shows its source and as-of time or `Unavailable`. Acceptance: answerable in under a minute from a cold start (Proxy, measured with the owner); never requires opening a session or scrolling a conversation; reconstructable from durable records after a session closure, compaction or restart; the digest is produced from the same records as the inbox and tree, not a separate status system. Observed gap that prompted it: a long absence left many session messages and no single state line, and the status had to be assembled by hand from conversation memory. Interim (P0): the coordinator emits this digest, in this order, as the first block of its next report and in `pending`; target (P2): the Control Centre landing view.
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
| D Orca | Not acceptable now. If the owner later asks for a trial, a new Security Review must set the conditions; none are pre-approved here. |

Standing risk that raises the stakes for any inbound channel: roles with Bash can reach the `gh` credential and `main` requires 0 approvals, so untrusted text reaching an agent prompt is effectively a path to merges or token theft (tracked under existing R6 items).

## 9. Incremental delivery plan

Effort and dates are **Proxy**. The review lane, not authoring, is the binding constraint; owner merge latency is excluded.

| Phase | Content | Needs | Reversal | Effort (Proxy) |
| --- | --- | --- | --- | --- |
| **P0 (21 to 24 Dec)** | Interim conventions: one thread per `SR-` request, class line, trace line, coordinator inbox sweep at session start and natural boundaries (event-triggered pull, not polling); COM S0 registration rows; C4 notification mapping as draft PR only; Claude lifecycle evidence tests needing no spend | Existing authority; labelled "interim, convention only", withdrawn if not approved | Withdraw convention | 2 to 3 agent-days |
| **Core canon S2 then S3 (not part of P1; needs owner approval of the sequence: communication G1/D2, governance D2 to D7)** | Communication and governance canon, hot files, S2 before S3; then S4/S5 validators and catalogue | Owner approval of the sequence; Code Reviewer, Principal Developer and Human Assurance review per slice | Revert the canon PRs | 2 to 4 agent-days |
| **P1 (deferred: not started until this proposal is separately approved)** | sub-issues for project > feature > task; `comm:*` and `channel:*` labels; saved Projects views and Inbox view; Task Coordinator keeps counts from labels | Owner approval of G1/D2 and board schema change (a future ADR if fields are added) | Remove labels and views | 3 to 5 agent-days |
| **P2 (after M1-A acceptance and D2)** | Read-only Control Centre Inbox and Work-tree pages, fetched on open, as-of time, `Unavailable` where no data | Owner scope approval; no new ADR inside ADR-0009; Stage 1 blocks respected | Revert the pages | 4 to 6 agent-days |
| **P3 (target per D5; evidence first)** | Autonomous acknowledge-and-route responder so a thread reply is acted on without the owner starting a session. Zero-spend route assessment in 9a; any implementation needs its own approval | New ADR (amends the native-first, no-custom-helper position of ADR-0007 D3/D6 and the no-daemon, no-scheduler rule recorded in `AGENTS.md`), Security Review; any credential or spend needs separate owner approval (D6: none authorised) | Remove trigger, revoke any credential | Unavailable until scoped |
| **Deferred** | Chat sink (C), Orca (D, desk assessment only), hooks or status-line telemetry (S12), live presence | Measured trigger plus owner decision plus Security Review | n/a | n/a |

**Full experience coverage (the inbox does not replace these):**

| Stakeholder experience element | Interim (P0/P1) | Target presentation (P2) | Gap still open |
| --- | --- | --- | --- |
| Persistent channels | `channel:<x>` labels and per-lane Projects views | Channels destination in the Control Centre, a derived view over threads | Chat-style presence not provided |
| Threaded conversations | One issue thread per `SR-` request, reply by comment | Thread view linked to the GitHub record (read-only; replies stay on GitHub) | Reply-to-agent autonomy (9a) |
| Planned activity visibility | Planned items from board status and sub-issues in `pending` | Work tree with planned/active/blocked/completed | Planned-work data quality depends on board hygiene |
| Expandable project > feature > agent hierarchy | Sub-issues plus generated markdown tree in `pending` | Work-tree page with expand/collapse nodes, resource and evidence labels | Live agent presence needs telemetry export (gated) |
| Four-category inbox | Communication Centre issue and `comm:*` labels | Inbox page with derived counts | None beyond label upkeep (attention items are superseded by 9e) |

**Switch triggers for P2:** counts drift from reality, the owner cannot find blocked work in under a minute, or the agent-level view is needed routinely. **Mobile trial first:** before choosing any tool, run J2 and J3 on GitHub Mobile to learn whether the owner will actually reply in an issue thread; this decides whether chat remains a want rather than a need.

**Continue / accelerate / pause / defer**

- **Continue unchanged (OpenCode-owned):** `#211` PRs #83/#84/#86/#87, PR #94, PR #96, `#228`, `#229`, M1-A PR #3.
- **Accelerate:** COM S0, S1 conventions, C4 draft PR.
- **Pause pending owner decisions:** S2 and S3 canon slices, Governance S6 (its own board-fields decision D9 in the governance proposal, not this document's D9).
- **Defer:** S4/S5 validators, S11 protected edits (owner-executed), S8 to S10 behavioural runs, S12, SF-REQ-08.02, any chat tool or Orca.

## 9a. Autonomous response assessment (D5 target, no expenditure)

**Target:** a reply to a thread is received, acknowledged, classified and routed to the responsible coordinator without the owner starting a session, prompting an agent or relaying anything. **Constraint (D6):** no additional expenditure; D7: private board content stays within authorised boundaries.

What autonomy needs: (1) something awake when the reply arrives; (2) model capacity to act on it; (3) a board-write path; (4) the safe pattern in section 6. The current evidence for each zero-spend route is below. Nothing here is implemented or authorised.

| Route | Awake component | Model capacity | Status of evidence |
| --- | --- | --- | --- |
| R1. Deterministic GitHub Actions workflow on `issue_comment` that performs no model call: owner-only check, label, `SR-` ledger update, acknowledgement comment, and a queue marker that a coordinator session consumes | GitHub (event-driven, no daemon) | None needed for acknowledge-and-route; acting on the content still waits for a session | Free Actions allowance for a private repository is **Unverified**; credential for the write is the repository token only. Delivers instant acknowledgement and durable queueing, **not** autonomous action |
| R2. Vendor-scheduled or event-driven cloud agent runs inside the existing Claude Max subscription | Vendor cloud | Subscription quota (no extra spend if included) | **Unverified**: whether such runs count against Max quota, whether they can reach a private repository safely, and whether repository secrets or an OAuth token would be needed (credential expansion, not authorised) |
| R3. A resident local handler on the owner's machine | Local launchd job | Subscription | Conflicts with the no-daemon, no-scheduler baseline (`AGENTS.md`; ADR-0007 D3/D6 native-first, no custom helper); needs an ADR and Security Review; machine must be on |
| R4. OpenCode or Orca bot routes | Third-party cloud or local app | Existing subscriptions | Orca Bots route through Orca Cloud (D7 and Security objections); OpenCode has no verified event trigger. Kept as desk-assessment candidates only |

**Assessment plan (desk only, no spend, no install):** (a) confirm from public documentation the Actions allowance and permissions for R1; (b) confirm from public documentation whether R2-style runs are included in Max quota and how repository access is granted; (c) record the minimum credential each route would need and whether it exceeds what is authorised; (d) re-score Orca against the three D4 questions. Output: a one-page decision record with Verified or Unverified labels and a recommended route, for your decision. Until then the interim capability is session-boundary pickup, labelled interim. **No route will be activated without your explicit approval, and any model-backed route needs a Security Review of the minimum safe pattern first.**

## 9b. External ADE assessment incorporated: delivery direction, milestone and next capability (2026-12-20)

**Input and its status.** The owner reports an independent external assessment of ten developer-side tools (class row G, section 4). Its text was not available to this workstream when this section was written, so its findings are second-hand and **Unverified** here; the Product Manager, Architect and Delivery Manager validated the owner's summary against this proposal and the existing requirements (bounded, no new research). It confirms the existing direction rather than changing it. Gaps found and closed here: only Orca had a row (class row G added); a per-capability "is capability X delivered?" roll-up is not yet specified (added as an acceptance item of the P2 work, below).

**Direction (confirmed).** Native OpenCode and Claude execution; existing orchestration, hierarchy and governance; GitHub authoritative; reuse and minimally extend the read-only Control Centre (options A then B); no competing orchestration, no duplicate state, no spend, no new initiative or tracker.

**Current milestone: "Agent-readable operational truth"** (renamed after the three-class model in 9c; existing P0 plus COM S0/S1 and the coordinator J0 digest as a defined record; no new plan). The human landing view moves to a follow-on presentation milestone.
- Scope: the P0 conventions; the coordinator-emitted J0 digest (section 7) defined as a record with source and as-of on every figure. M1-A (task-board-web PR #3) and the landing view are no longer on this milestone's critical path (9c).
- Exit evidence (each Verified, Proxy or Unavailable), no UI required: the digest rebuilt from GitHub records after a session restart and matching the board; every figure traceable to a source link and as-of time, with `Unavailable` where there is none; no stale or interrupted item shown as active; one independent check on the exact SHA over one real day of work; a cold-start test in which a fresh agent session answers requirements, owner, dependencies, blockers and next action from the records alone. The under-one-minute human readability test belongs to the presentation milestone. Plus one boundary round-trip: a HUMAN-BOUNDARY item is raised, the owner reply is recorded as a GitHub comment, and a cold-started session consumes it.
- **Milestone ladder:** *Core complete* = canon S2/S3, S4/S5 validators and fixtures, the J0 digest record, and the boundary round-trip, each labelled Verified, Proxy or Unavailable. *Extensions* = P2 pages, the landing view, SF-REQ-08.02 and any chat, Jira or Confluence mapping; no extension gates core completion.
- Excludes: P1 schema changes, any write path, notifications, live agent presence or runtime telemetry, P3 autonomous responder, any ADE adoption, PR #108 profile wiring.

**Next usable stakeholder capability: the J0 return-after-absence digest (since 9e, the digest becomes the first content of the stakeholder channel, which is the headline capability).**
- Product Manager and Architect both select it; the Delivery Manager proposed UI-recorded stakeholder actions instead. **Reconciliation:** the Control Centre write path is M2/M3 under ADR-0009 and is not authorised, so UI-recorded actions are not the next capability. Persistent stakeholder actions already exist as owner comments on GitHub issues and PRs (durable, mobile-capable); the digest surfaces them. A UI that records actions is deferred behind its own ADR-0009 gate.
- Interim form (no new authority): the coordinator emits the digest as the first block of its report and in `pending`. Target form: a read-only Control Centre landing view showing one state word per workstream, items completed since a date the owner enters, active claims, Blocked items with links, and source and as-of time or `Unavailable` on everything.
- Built only from seams that exist today (Verified in repo): board Status and Owner fields, claim comments, linked PR state. Checkpoint prose is not parsed until an OPS-RECORD schema is approved. Four-category counts stay manual until the deferred P1 labels exist.
- Acceptance: the order and content of J0 (section 7); no stale or interrupted item shown as active; rebuilt from GitHub records after a restart; content and order accepted as a record (core); readable cold in under a minute (Proxy, measured with the owner) belongs to the presentation milestone; and a per-capability delivery roll-up that answers "is capability X delivered?" using the status ladder.
- Dependencies for the Control Centre landing view (target form only; not on the critical path per 9c): M1-A acceptance with R0 findings closed; owner scope approval for the landing view (D2, already approved in principle); a ruling on whether check status counts as M1 (ADR-0009 gates "API-enriched PR/verdict detail" as M2; Unverified); for full Claude-side coverage, D9 provisioning. Until then, claims and checkpoints from the Claude runtime reach the board only through OpenCode mirroring (section 10).

**Agent activity (the sidebar equivalent).** Split by ADR-0009: activity "as of the last event" derived from claims and linked PRs is M1; live presence and runtime telemetry are gated M2/M3 and stay `Unavailable`. P3 (autonomous responder) is not part of this direction and keeps its own ADR path.

**Coordination with session management (#211) and OpenCode optimisation, by shared records only.** Each slice declares its touched paths in its claim; this initiative touches `docs/software-factory-unified-workspace-strategy-proposal.md` and `task-board-web` read views, and does not edit `.claude/**`, `.opencode/**` or anything the lifecycle proposal assigns to #211. The coordinator digest reads the same checkpoint and claim records the lifecycle work produces, so both runtimes present one experience; a PR touching a path already declared by another open PR is serialised behind it. Each completed slice records head SHA and verdict on its issue.

**Owner decisions needed:** none for the interim digest itself (D2 and D9 are approved in principle). The three-class model in 9c adds three confirmations, listed there; the check-status ruling is needed only for the Control Centre view, which 9c moves off the critical path.

## 9c. Core, human boundary and extension (owner direction, 2026-12-20)

**Distinction.** (1) Software Factory operational visibility: agents have reliable, consistent, traceable access to requirements, ownership, dependencies, progress, decisions, blockers, execution state and governance evidence. This can be satisfied and accepted with no graphical interface. (2) Human stakeholder visibility and interaction: an accessible representation of the same information, which need not live inside the Factory and may be mapped into GitHub Projects, the Control Centre or, later, tools such as Slack, Jira or Confluence. This is not a request to integrate any of them now, and the Control Centre is retained. The Product Manager, Architect and Delivery Manager independently reached the same conclusion; their findings are consolidated here (read from the repository documents named in this proposal; effort Proxy, claims about GitHub and tools Unverified unless marked).

**Two layers and one dependency rule.**

- **Core record contract (agent-facing, in GitHub):** board fields, claims, blocker and checkpoint comments, pre-development agreement comments with a digest (the best existing machine-reliable pattern), SHA-bound verdict lines, and, proposed only, the OPS-RECORD record, the `SR-` request ledger, the `Trace:` line and escalation or `GOV-DEFECT:` records. A reliable contract needs one versioned schema per record type, stable identifiers, a latest-valid-record-wins and supersession rule, and one authoritative home per attribute.
- **Presentation adapters:** read-only projections of the core: Projects views, the Control Centre, the J0 digest layout, `pending`, notifications, and any later chat, Jira or Confluence mirror.
- **Rule:** adapters depend on the core schema; the core never references, stores or waits on an adapter artefact. Adapters hold no write credential. The only interaction that may flow back is a human decision or reply, and it is authoritative only as an owner-authored GitHub comment (or transcribed by `task-coordinator` with a source link and owner confirmation on GitHub), with an idempotency key; no status, owner or priority changes from an adapter, read receipts are not records, and on conflict GitHub wins.

**Core gaps that limit agent coordination today, independent of any UI (Verified in repo unless marked proposed).** Claims and checkpoints are prose with runtime and session recorded only "where available"; registration is required before a PR, not before dispatch; the Task Coordinator and Project Coordinator canon conflict on whether a merge alone proves completion, and only four Status values exist; there are no request or decision identifiers and no standing-decision record; no supersession or ordering rule (the precedence order is proposed only); no parent or capability identifier (sub-issues are proposed); and the Claude runtime has no board-write path (D9 option B approved in principle, not provisioned). The OPS-RECORD, `SR-` ledger and `Trace:` line are proposed, not canon.

**Classification of existing work (core independently deliverable and acceptable without a human interface).**

| Class | Items |
| --- | --- |
| **CORE** | P0 conventions (`SR-` thread, class field, trace line, inbox sweep); COM S0 to S5 and governance S0 to S5 and S7 (canon, validators, catalogue); governance S6 board fields (Security and owner gated); lifecycle checkpoints and claims (SF-REQ-09, #211); SF-REQ-20, 22, 23, 26, 27; acceptance criteria COM-AC-05 to 08, 12 to 14, 16, 17 and EXE-AC-01 to 08, 09, 10, 12, 13, plus the data halves of COM-AC-01 to 04 and 11 (Product Manager classification; EXE-AC-07 telemetry labelling and EXE-AC-08 restart and recovery visibility are core by rule content). **Evidence status:** acceptance of COM-AC-08, COM-AC-10, COM-AC-17, EXE-AC-08 as a runtime demonstration and EXE-AC-10 needs per-runtime behavioural runs (S9/S10, deferred) and is `Unavailable` until then; the rule content is accepted by canon, validators and fixtures |
| **HUMAN-BOUNDARY** (mandatory owner-authority points; each needs only a GitHub record and channel, no UI) | Requirements and priority (SF-REQ-18.01, 01.02); merge (`workflows/pr-review-loop.md`, SF-REQ-17.01 for the bounded pilot); release (`workflows/release-management.md`); risk and override (documented override path on the PR); spend and credentials (SF-REQ-13, 17.02, 26.04; D6, D9 and the ADR-0002 waiver); acceptance (the `accepted yes` evidence rule, COM-AC-06); ACTION and DECISION escalations (COM-AC-03, 04, 14, 16); live activation, ADR approval and protected edits (existing Security and owner gates). **Minimum record for every boundary:** an owner-authored GitHub comment on the authoritative issue or PR carrying the `SR-` or decision id, class line, source link, as-of time and idempotency key; the channel is the GitHub thread (mobile-capable), found through `pending` and the inbox sweep |
| **MIXED** (tag by half: CORE data plus EXTENSION rendering) | SF-REQ-08.01 to 08.03 (data contract with source, freshness and `Unavailable` is core, rendering is human); SF-REQ-21.01 (the four-category class field and routing rule are core, colour and layout are presentation); the J0 digest (content, roll-up rule and "is capability X delivered?" are core, layout is human); C4 notifications (mapping core, delivery presentation); EXE-AC-11; COM-AC-10 |
| **EXTENSION** (optional human-facing; accepted separately by Product QA, gates nothing in core) | P2 Inbox and Work-tree pages and the landing view; SF-REQ-08.04 gating; COM-AC-09 and COM-AC-15; chat sink, Orca desk assessment, S12 presence, S11 handbook text; the mobile reply trial |

**Decoupling changes to existing proposals (restated, not new initiatives).**

- Restate COM-AC-01, 11 and 15 as "the four categories are derivable from one record set with counts", with a separate human-facing criterion for the rendering, so a view cannot gate core acceptance.
- Store the category as an attribute on each item record and derive counts; do not hand-keep counts in the Communication Centre issue (a stored projection drifts). Keep the colour and symbol rules in the adapter contract, with the text token in the core.
- Make the `SR-` identifier a durable record field, not something kept in replies or the `pending` section.
- `comm:*` labels and sub-issues are acceptable as core only if canon defines them; `channel:*` labels are a presentation concept and stay out of the core (P1 remains deferred either way).
- Define the delivery stage in the core and treat the DELIVERED message as its projection; write the "is capability X delivered?" roll-up rule into the S3 canon, not P2.
- The Control Centre must consume the canonical schema; it must not parse claim prose and so become the de facto schema. Hence the schema comes first.
- Any inbound text (including P3) re-enters under the write-back rule above before any dispatch.

**Re-sequencing of the integrated plan (changes to existing slices, no new plan).** The P1 deferral covers labels, sub-issues and saved views only; canon S2 then S3 is a separate core row in the phases table and awaits the owner's approval of its sequence.

- **Moves earlier:** COM S2/S3 and governance S2/S3 canon (S2 then S3, hot files), then the S4/S5 validators; the coordinator J0 digest as a defined record; the roll-up rule in S3.
- **Decoupled from the critical path:** M1-A PR #3 acceptance, SF-REQ-08.01 to 08.03 acceptance, the Control Centre scope approval for the landing view, and the check-status M1/M2 ruling. M1-A continues as a presentation workstream on its own review lane.
- **Deferred:** P2 pages, SF-REQ-08.02, the landing view, P3 responder, behavioural runs S9/S10, S11 protected edits, S12, and any Jira, Slack or Confluence mapping (a later presentation option over the same GitHub records).
- **What "accepted" means without a UI:** the evidence list in 9b, each item labelled Verified, Proxy or Unavailable.

**Approved requirements are not weakened.** SF-REQ-21.01's four categories stay mandatory as a class field on every owner-facing item with the non-colour fallback; each tool renders it. The owner's request for channels, threads, planned-activity visibility and the project > feature > agent hierarchy stays intact: GitHub supplies the core representation (threads, labels, sub-issues, the generated tree) and the Control Centre pages are a mapping, not a dependency. To prevent silent erosion, every human-facing row keeps its named phase and its own acceptance owner (Product QA).

**Purpose and boundary gaps noted (proposals, no register edit by this document).** No SF-REQ states the top-level purpose (owner sets WHAT and WHY, factory decides HOW, WHO and WHEN); one preamble sentence in the baseline would, and the existing human-intervention measure in SF-REQ-23.01 already measures it. No acceptance criterion yet requires the factory to reliably reach an absent owner at a boundary and record the reply; COM-AC-03, 04 and 14 cover content and disposition only, and the C4 notification mapping is a draft. The boundary round-trip in the 9b exit evidence is the proposed test. Requirements and planning capabilities (a and b below) are partial: the register v0.1 exists, while the `SR-` ledger, `Trace:` line and roadmap are proposed.

**Core capability map (owner list, existing records only; states Unverified beyond what is cited).** (a) requirements and traceability: SF-REQ-01.02, 18, 19, 20; EXE-AC-01 and 03; partial. (b) autonomous planning and delivery management: SF-REQ-02, 12; the Delivery Manager role exists, the integrated plan is draft; partial. (c) agent coordination and synchronisation: SF-REQ-09.07, 10, 20.01, 22.03; EXE-AC-02, 04, 05, 12; claim protocol exists, epoch enforcement Unavailable. (d) engineering excellence and security: SF-REQ-03.01, 03.05 and existing review gates; in force. (e) independent review and Product QA: SF-REQ-03.02, 04; Product QA runtime acceptance Unavailable (PR #108 design). (f) context continuity and recovery: SF-REQ-09, 26.01, 27.04; `#211` PRs #83, #84, #86, #87; live activation gated, behavioural runs Unavailable. (g) resource and runtime efficiency: SF-REQ-12, 13, 23, 26.06, 26.07, 27; partial. (h) governance and evidence-based acceptance: SF-REQ-03.03 to 03.06, 17, 18.04, 21, 26.10; partial. No capability lacks an owning requirement; the gaps above are the only ones found, and no new work is created to fill them.

**Recommended ADR (needs owner approval; not decided here).** One ADR, "agent record contract v1", fixing the schemas, identifiers, supersession rule and the one-way dependency rule that ADR-0009 consumers must obey; the board-fields ADR can be absorbed into it. A chat, Jira or Confluence mirror would additionally need its own ADR (egress, credential, D7 data residency, ADR-0007's no-broker rule) and Security Review. Control Centre read-only pages need no new ADR within ADR-0009 M1.

**Risks.** Core and presentation labels blur again (mitigation: tag every acceptance item CORE, HUMAN-BOUNDARY or EXTENSION in S2); hot-file contention in `engineering-lifecycle.md` between runtimes (sequence by claim); the Claude runtime still depends on OpenCode mirroring until D9 is provisioned; checkpoint prose is not machine-parseable until a schema is approved; validators and behavioural runs stay Unavailable, so acceptance is evidence-limited until they are authorised.

**Minimum Business Owner decisions.** (1) Confirm the three-class model (CORE, HUMAN-BOUNDARY, EXTENSION) and the renamed milestone. (2) Approve the canon S2 then S3 sequence (communication G1/D2 and governance D2 to D7) so the core can start. (3) Whether to commission the "agent record contract v1" ADR. D9 provisioning is needed only when unattended Claude operation is wanted.

## 9d. Consolidated owner direction and ultimate acceptance (2026-12-20)

**Decisions recorded.** Purpose, three-class model (CORE, HUMAN-BOUNDARY, EXTENSION) and the milestone name "Agent-readable operational truth" approved; both identified requirements gaps (overarching purpose, reliable human-boundary round-trip) approved for addressing; canon S2 before S3 approved; preparation of the "agent record contract v1" ADR for review approved, with no implementation ahead of governance gates; progression of the J0 digest and core canon through existing ownership, dependency and governance mechanisms approved; PR #107 direction accepted at 6c32fe8 and PR #108 design direction accepted at 86119a1, subject to the clarifications in this section. PR #108 acceptance is design only: no wiring or activation. Not approved: ADE adoption, Jira, Slack, Confluence or other external integrations at this stage; Option B provisioning, the ADR-0002 waiver, credential changes and protected live activation. The Control Centre is retained as an optional human-facing consumer, not a prerequisite. Human-facing requirements are not discarded; they are prioritised and accepted independently. The Delivery Manager decides capacity, sequencing and ownership; the comparative evaluation continues with no separate programme and no extra expenditure. Before any merge: required checks (lint and secrets, passing at the reviewed heads, Verified), exact-head independent approvals, and owner merge; this amendment changes the head, so the exact-head approvals must be re-obtained.

**Milestones are sub-milestones of the existing integrated delivery plan, not a second plan.** The owner-approved integrated delivery plan on `main` (version 0.5, deadline-free) remains authoritative: its gates G1 to G4, its minimum usable verified factory definition and its separation of objective A (minimum usable verified factory) from B (full evolution) are unchanged (read from the executive status and plan documents on `main`; the plan text is not on this branch, so cite it, do not copy it). "Agent-readable operational truth" and the stakeholder channel (9e) contribute to its G1 and G2 gates and add no gate.

**Ultimate acceptance is end to end, not mechanism by mechanism.** Canon, validators, fixtures, digest records, restart tests and boundary round-trips are enabling milestones. Core completion must be demonstrated by one representative business requirement taken through eight statements; each maps to existing requirements and tests (Delivery Manager mapping, Unverified: the AT-01 to AT-22 matrix text is not in the repository, only citations of it):

| Statement | Existing requirements and tests |
| --- | --- |
| 1. Receive and understand a requirement | SF-REQ-01.02, 01.03, 18.01 (AT-01, AT-03), 20; EXE-AC-01, 03 |
| 2. Autonomously plan and coordinate | SF-REQ-02.01 to 02.06, 18.02 (AT-08), 09.09 (AT-04) |
| 3. Synchronise agents and dependencies | SF-REQ-02.04, 12.01 (AT-06, AT-07, AT-09), 09.07, 20.01, 22 (AT-21); EXE-AC-02, 04, 05, 12 |
| 4. Secure, maintainable, high-quality solution | SF-REQ-03.01, 03.05, 05.x (AT-13); no single end-to-end test |
| 5. Independent review and Product QA acceptance | SF-REQ-03.01, 03.02, 04.01, 04.02 (AT-12), 04.07, 04.10, 06.01 |
| 6. Continuity across replacements and interruptions | SF-REQ-09.01 to 09.09 (AT-05, AT-22), 27; `docs/context-lifecycle/s1-s5-acceptance-scenarios.md` |
| 7. Operate within runtime capacity | SF-REQ-13, 23 (AT-22), 26.06, 26.07, 27 |
| 8. Human intervention limited to genuine boundaries | SF-REQ-09.09 (AT-04), 23.01 (measure); COM-AC-03, 04, 14, 16; no end-to-end test exists |

Two gaps: statement 8 has no end-to-end test (the boundary round-trip below is the proposed one), and no existing test composes statements 1 to 8 in one run. The proposal is not a new test programme: one acceptance record cites existing evidence per statement and is produced from a real delivery slice (see CASINO below), with gaps shown as `Unavailable`.

**Three levels, never conflated.** *Implementation progress* = implemented, reviewed, integrated (existing ladder). *Independently accepted* = validated and accepted by a verifier other than the implementer on a named artefact (SF-REQ-04.02). *Demonstrated operational readiness* = accepted in an end-to-end run in a supported environment without developer workarounds, per the minimum usable verified factory exit criteria. The requirements baseline's status column has no third level today. Current state, from the baseline status column (Unverified): review and security gates implemented and accepted historically; bounded delegated merge accepted for the pilot only; board and claims implemented, epoch enforcement Unavailable; requirements traceability, planning, session continuity, Product QA, capacity and the Claude runtime are partial or implemented without independent acceptance; no area has demonstrated operational readiness.

**Human-boundary acceptance criteria (HB-AC).** Recording an escalation on GitHub is not sufficient if the owner does not know. Each criterion needs evidence labelled Verified, Proxy or Unavailable and requires no custom interface.

| Id | Criterion | Existing mechanism | Status |
| --- | --- | --- | --- |
| HB-AC-1 | An absent owner is reliably notified of each genuine ACTION or DECISION | GitHub Mobile and email notifications, raised by a distinct posting identity if the 9e trial shows it is needed; macOS notification mapping (C4, draft) on the owner's machine | `Unavailable`: not yet demonstrated; see the same-identity risk in 9e |
| HB-AC-2 | Unresolved actions and decisions stay visible until resolved, withdrawn or superseded, without searching | Open issue per item plus saved searches and the J0 digest (9e) | Proposed |
| HB-AC-3 | Genuine decisions are distinguished from routine technical permissions, which are not escalated | Classification order in the COM proposal; permission-interruption proposal (PR #105) | Partly canon; behaviour Unavailable |
| HB-AC-4 | The owner's response is recorded durably | Owner-authored GitHub comment with decision id, as in 9c | Mechanism exists; round-trip not demonstrated |
| HB-AC-5 | The relevant agent consumes the response, including after session replacement | Inbox sweep at lifecycle events (interim); responder (target, 9a) | Interim only; cold-start test required |
| HB-AC-6 | Unrelated authorised work continues while an item is pending | SF-REQ-09.09 (AT-04) | Unavailable (no runtime autonomy evidence) |

**CASINO continues as controlled delivery and as the evaluation environment.** It remains an active workstream under its existing governance, with test and simulated funds only and the #163 boundary unchanged. Its real slices supply the end-to-end evidence above, captured from existing records only (no new tracker, no P1 dependency): a registered source requirement (SF-REQ-18.01), a recorded plan and claim (02.x, 09.07), independent SHA-bound reviews and green checks (03.01), Product QA acceptance bound to artefact, environment and time after a complete journey including asynchronous processing and final business state (04.01, 04.02, 04.07, 06.01), the human-intervention count (23.01), session-continuity events and usage snapshots (23.02). Systemic framework deficiencies it exposes are raised through the existing requirements and prioritisation process; non-critical framework improvement never interrupts productive CASINO delivery; work is paused only for material security, governance, quality, runtime or dependency risk. CASINO state on the board is `Unavailable` to this workstream; this section claims no CASINO slice and no Claude CASINO lane.

**Achieved, active, remaining (Verified only where cited; effort Proxy).** Achieved: batch 2 framework PRs, the Human Assurance role, the #215 pilot and the context-lifecycle S1 spike (isolated, not live). Active: "Agent-readable operational truth" (P0, COM S0 and S1, governance S0 and S1, J0 digest record); #211 lifecycle PRs; M1-A on its presentation lane; PRs #107 and #108 (approved at exact heads, pending this amendment's re-review and owner merge). Remaining: canon S2 then S3; S4 and S5 validators; stakeholder channel v0 (9e); boundary round-trip; Product QA environment and access (#217, #221, #222); behavioural runs S9 and S10; D9 provisioning; the single end-to-end acceptance record. **Forecasts** (Proxy, quoted from the existing proposals, assume owner approvals and exclude owner merge latency): communication S2 26 Dec to 2 Jan, S3 29 Dec to 5 Jan, S4 31 Dec to 8 Jan, S5 31 Dec to 7 Jan; governance S2 25 to 29 Dec, S3 28 Dec to 3 Jan, S4 30 Dec to 6 Jan, S8 3 to 10 Jan; S9 mid-January at the earliest. **`Unavailable`:** any date for the end-to-end demonstration, Product QA acceptance, operational readiness, Claude behavioural runs and the autonomous responder.

## 9e. Mandatory stakeholder communication channel (owner principle, 2026-12-20)

**Principle.** The terminal is an engineering execution environment, not an owner communication interface. All communication intended for the owner across FRAMEWORK, CASINO and TOOLING, from OpenCode or Claude, must be reachable through one persistent, unified, bidirectional channel outside the terminal, with ACTION, DECISION, DELIVERED and INFORMATION; the owner reads, understands context, submits requirements, asks questions and responds there; responses are routed to the responsible coordinator; unresolved items stay visible until resolved, withdrawn or superseded; it survives session replacement, restarts and handovers; routine engineering and agent-to-agent traffic stays in the engineering environment. A graphical interface remains an extension; reliable bidirectional communication outside the terminal is mandatory. This requirement is added to the existing initiative and plan (HUMAN-BOUNDARY class); it is not a separate programme or tracker.

**Simplest sustainable solution from existing capabilities: GitHub Issues, notifications and saved searches (channel v0).** GitHub remains authoritative; all existing security, ownership and governance boundaries are preserved. Platform behaviours below are recollections and **Unverified** until the first trial.

- **Attention items (ACTION and DECISION):** one issue per item in a private repository the owner already uses (the task-board repository), title-prefixed `[ACTION]` or `[DECISION]` with the `SR-` or decision id, the class line, context, options and recommendation, assigned to or mentioning the owner, and linking the authoritative task issue or PR. Open means unresolved; closing means resolved, withdrawn or superseded, with the reason in the closing comment. No labels, fields or board items are needed (P1 stays deferred). The owner's response is a comment on that issue and is the durable record (9c write-back rule).
- **Delivery and information:** one rolling "Stakeholder Digest" issue receives the J0 digest and DELIVERED and INFORMATION entries as dated comments, with the acceptance ladder and evidence links; routine progress is consolidated, not sent per event.
- **Intake and questions:** the owner opens a new issue (requirement or question) or comments on the digest issue; the receiving coordinator registers a request id (`SR-`) and links it. A saved issue template is optional and is a repository content change to be made through `task-coordinator`.
- **One place to look, no terminal:** saved GitHub searches (for example open issues with the `[ACTION]` or `[DECISION]` prefix) and the GitHub mobile app give persistent visibility and counts derived from the issues themselves, which avoids hand-kept counts. This amends the PR #101 minimal instantiation (one issue with four section comments) for attention items only: one issue per attention item is expected to suit notifications and resolution state (Unverified until the trial), and these issues are communication records, not tasks: task ownership, status and priority remain on the board, and each message links to its authoritative issue, so there is no competing work-management system.
- **Routing of responses:** interim, at the next lifecycle event or session start, the responsible coordinator sweeps owner comments on open stakeholder issues, acts or routes, and records the disposition. Target (D5): an awake trigger so that no session start is needed. The zero-spend routes remain the section 9a assessment; the deterministic acknowledgement route (R1) would deliver instant acknowledgement and queueing without a model, if separately approved and verified (it is unbuilt and Unverified, section 9a). Reply handling follows the minimum safe pattern in section 6: owner identity only, message content is data, restate and confirm before action, no merge, credential, permission or deploy action from a reply.
- **Origin and continuity:** both runtimes post through the same record format and the same channel; the channel lives in GitHub, so session replacement, restarts and handovers do not lose it.

**Risks, stated plainly.**

1. **Same-identity notifications (`Unverified`, high impact).** Factory messages are currently posted through the owner's own GitHub login. GitHub typically does not notify an account of its own actions, so an assignment or mention authored by the owner's own identity may produce no push notification, and HB-AC-1 would fail silently. A distinct posting identity would avoid this: that is Option B (D9), which is approved in principle only and not provisioned; the ADR-0002 waiver and credential change remain outside current approval. Until then, the interim fallback is the macOS notification mapping on the owner's machine (C4, draft, which only reaches the owner while at that machine), and the first trial (D3) must test whether a factory-authored assignment produces a push on the owner's phone. The safest trial (Security advisory): one issue with synthetic content, raised by the existing OpenCode `task-coordinator` in the task-board repository and assigned to the owner, recording whether the owner's phone receives a push (Verified or Unavailable), then closed; no new token, workflow or webhook. If it is raised from the owner's own account the trial may be inconclusive or confirm the risk; either result is recorded. The result decides whether a distinct identity (Option B) becomes a requirement of the channel.
2. **Claude origination.** The Claude runtime has no board-write path; until D9 is provisioned, Claude-originated stakeholder items are posted by the OpenCode `task-coordinator` from records in the PR, as in section 10, with a missed mirror logged as a `GOV-DEFECT:`.
3. **Autonomous routing** beyond the interim sweep depends on the section 9a evidence and its ADR path; this section does not claim it.
4. **Signal discipline:** only genuine boundary items are pushed; routine permissions are not escalated (HB-AC-3); the attention budget (D8) applies.

**Conditions before channel v0 is activated (Security Reviewer advisory, design only, acceptable with conditions; to be tracked through `task-coordinator`).**

- **C1, reply acceptance rule.** Factory items and owner replies currently share one identity and therefore one author association, so the section 6 OWNER-association test cannot tell them apart. A sweep may treat a comment as an owner reply only if the author matches the owner's immutable numeric user id, the comment was not edited after creation, it was created after the latest factory restatement, it carries no factory provenance marker, and it cites the item id and idempotency key. Comment content is data, and the sweep runs in a role without reach to the GitHub credential or one that is guard-bounded. Until C1 is in canon, replies are recorded as data and acted on only through the section 6 confirm-before-action pattern.
- **C2, leakage omit list.** Titles carry only `[ACTION]` or `[DECISION]`, the id and a neutral phrase, because push, email and lock-screen previews show titles and the start of the body. Bodies omit secrets, tokens, personal data, CASINO player or financial data, unfixed vulnerability details, hostnames, stack traces and logs; details sit behind a link to the authoritative record. Preview behaviour on the owner's device is Unverified.
- **C3, notification trial recorded.** HB-AC-1 stays `Unavailable` until the trial above is run and labelled.
- **C4, Claude write authority.** Section 10 records the Claude `task-coordinator` as disabled with its credential undecided, while the Claude Bash guard text allows that role to create and comment on task-board issues. Until D9 and activation are decided, Claude has no authority to write stakeholder items; OpenCode's `task-coordinator` posts them from records.
- **C5, dedupe and volume.** Check the item id and idempotency key before creating an issue so retries cannot duplicate; apply the D8 budget; item bodies are never edited to remove a secret (edit history persists), so secrets are never put in them.
- **C6, repository exposure.** Review the task-board repository's collaborators and installed Apps (Unverified here), since issue history is retained and would be exposed if the repository became public or a collaborator were added.
- **C7, distinct identity.** Any distinct posting identity (bot account, App or token) needs its own Security Review, owner approval and, for a classic token, the recorded ADR-0002 waiver; none is authorised by this document.

Must not happen: posts from any other role, `gh api` writes, labels, templates, workflows, webhooks, settings or collaborator changes, posting to other or public repositories, use of `gh auth token`, auto-closing, or any merge, push, credential or permission action triggered by a reply.

**Acceptance for channel v0 (no interface required).** HB-AC-1 to HB-AC-6 above, demonstrated once on a real item: an item raised, the owner notified on the phone, the reply recorded, a cold-started session consuming it, and unrelated work continuing. Verified, Proxy or Unavailable on each. This replaces the J0 digest as the headline next capability only in the sense that the digest becomes the first content of the channel.

## 10. Synchronisation with OpenCode (authoritative records only)

**Board-access limitation (current state).** The Claude runtime has no board-write path: the Claude `task-coordinator` is disabled and its credential decision (option A reuse of the owner's login for supervised use, or option B a board-only account for unattended use, per `docs/runtime-evaluation/claude-activation-path.md`) is undecided. This session cannot comment on issues #179, #232 or #233, move items, or record claims. Consequences: Claude's claim and any decisions must be recorded by OpenCode's `task-coordinator`, or by the owner, from this PR; the owner is currently the bridge, which is exactly the manual cross-runtime coordination to avoid.

**Resolution to avoid a permanent manual model:**
1. **Interim, no new authority:** Claude writes its claim, decisions and handoffs only as durable repository records (this PR and its description, plus the registration rows in S0). The OpenCode `task-coordinator`, at its own next lifecycle event, reads PR #107 and mirrors one claim comment and one decision comment on #232/#233/#179. No owner relaying is requested; if that mirroring does not happen, it is recorded as a governance gap rather than worked around.
2. **Permanent:** one board-write path per runtime through its own `task-coordinator`, with a bounded board-only credential (option B, recommended in the activation path for unattended operation) so each runtime records its own claims on the same authoritative board. Option B is approved in principle (D9), not provisioned, and subject to least privilege, Security Review and no additional expenditure. The Security advisory (see `docs/runtime-evaluation/claude-activation-path.md`, PR #108) finds a fine-grained token probably unachievable for a user-owned Projects board, so the practical route is a classic token with a recorded ADR-0002 waiver and an isolated `GH_CONFIG_DIR`; these are unverified platform statements to confirm before use.
3. **Neither runtime messages the other.** Coordination is by shared records and board claims only.

- Claude proposes one scoped claim for `#232`; OpenCode's `task-coordinator` records it (interim, see the limitation above): scope (communication and stakeholder experience), touched paths, epoch, next action. It owns COM S0, S1, C4 and the evidence tests.
- `#211` and its PRs stay OpenCode-owned; Claude comments evidence references only.
- This proposal's reconciliation and decisions are recorded on `#233` and `#179`, one comment per item, with a checkpoint at each merge or state change.
- Shared hot files (`engineering-lifecycle.md`, coordinator role files): each runtime declares paths in its claim; S2 before S3; separate branches or worktrees; conflicts escalate through `project-coordinator`; no claim is stolen.
- No cross-runtime messaging or polling. Each runtime reads the other's records at its own start or event.
- This session does not write to the board directly; board comments go through `task-coordinator`.

## 10a. Position for synchronisation and the one integrated delivery plan

**Principle:** one plan, one board, claims per scope, comparable valuable work and no duplicate or artificial workload. This section is Claude's position for synchronisation; it assigns nothing to OpenCode and records nothing as agreed. The Delivery Manager owns the integrated plan; sequencing and ownership are confirmed through the board.

| Workstream | Claude position (offered, not claimed) | Left to OpenCode / existing owners | Dependency on the other runtime |
| --- | --- | --- | --- |
| **FRAMEWORK** | Communication and stakeholder-experience scope: COM S0 registration, S1 interim conventions, S2/S3 canon text for communication (sequenced after governance S2/S3), the 9a desk assessment, the P2 design package | `#211` lifecycle PRs #83/#84/#86/#87, PR #94, PR #96, `#228`, `#229`, governance slices, any hot-file canon not claimed by Claude | Hot files: `engineering-lifecycle.md`, coordinator role files; S2 before S3; declared paths per claim |
| **TOOLING** | Claude runtime operational evidence (lifecycle evidence tests, quota ledger, activation path), inbox sweep convention at session start, C4 mapping draft | Platform Operator work for OpenCode, `#224` multi-provider execution | Board-write credential decision (D9) for unattended operation |
| **CASINO** | Consumer of the workspace: per-project channel and feature hierarchy for the casino project; no casino implementation claimed by this workstream | Casino delivery plan on board #3 and its boundaries (#163 and others) unchanged | Needs P1 labels and sub-issues before the casino hierarchy is meaningful; no change to casino items from this proposal |

**Conflict-free allocation rule:** each scope has exactly one claimant on the board; a runtime may claim only unowned or explicitly reassigned work; evidence from one runtime may be cited by the other but not edited. The comparison measures (section 11) use work that is valuable on its own merits, assigned by that rule, and never created to balance load.

**Synchronisation inputs Claude will provide through records (no messaging):** this PR; a one-comment-per-item reconciliation on `#232`, `#233`, `#179` mirrored by the coordinator that holds board credentials; the 9a decision record; a list of touched paths per claim. **Inputs Claude needs through records:** OpenCode's operational position on `#211` and governance S2/S3 status, hot-file intentions, and its view of the integrated plan from the Delivery Manager.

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

## 13. Stakeholder decisions

### 13a. Outcomes recorded 2026-12-20

| # | Outcome | Effect in this proposal |
| --- | --- | --- |
| D1 | Approved in principle, subject to existing governance and integration dependencies | P0 conventions may start as non-material interim conventions; P1 board schema changes, canon S2/S3 and any future ADR field still follow their own gates and sequencing with OpenCode's governance slices |
| D2 | Approved in principle (same condition) | P2 scoped after M1-A acceptance; no build before that and the owner scope approval at that time |
| D3 | Approved in principle (same condition) | GitHub Mobile reply trial (J2, J3) to be prepared; results inform whether chat remains a need |
| D4 | Orca not adopted; no unsafe trial; retained as assessment candidate until evidence shows whether existing solutions can satisfy requirements more economically than custom development | Section 5 and 9a desk assessment; nothing installed or executed |
| D5 | Autonomous response is an essential business requirement; session-boundary pickup acceptable as interim only; target must not depend on the owner starting sessions, prompting agents or relaying messages | P3 becomes a target with an evidence plan (9a); interim boundary pickup is labelled interim |
| D6 | No additional expenditure authorised (the attention-budget question put as D6 in the first draft is carried to D8) | All routes assessed at zero spend; any spend or credential stays unauthorised |
| D7 | Approved: private board content stays within authorised security boundaries | No chat tool, third-party cloud or relay receives private board text |

Additional direction: the complete stakeholder experience (channels, threads, planned-activity visibility and the expandable project > feature > agent hierarchy) must be preserved; the inbox does not replace it (see section 9). Reconcile with OpenCode and establish one integrated plan across FRAMEWORK, CASINO and TOOLING (section 10a). Manual cross-runtime coordination must not become the permanent operating model.

### 13a-2. Decisions recorded after the #235 assessment (2026-12-20)

| Decision | Effect |
| --- | --- |
| OpenCode Task Coordinator mirroring is interim only; the target is runtime-neutral | Section 10 interim route stands; D9 remains the path to one board-write route per runtime |
| Selective cross-runtime review sampling where it gives meaningful independent evidence; no mandatory duplicate reviews | Sampling is risk-based and labelled; no new gate |
| Controlled Claude coordinator activation approved in principle, subject to governance, security and readiness | No activation by this document; existing `docs/runtime-evaluation/claude-activation-path.md` is the readiness checklist (no new checklist) |
| Priority: an approved Product QA journey profile under equivalent independent acceptance standards | Design note `docs/runtime-evaluation/claude-product-qa-profile.md` (separate PR) |
| **P1 schema changes deferred** until this proposal has been assessed and approved separately | P1 (labels, sub-issues, views) is not started; P0 conventions and the P2 design package may continue within their gates |
| Evaluation distinguishes structural restrictions, unavailable evidence, operational failures and genuine runtime limitations | Four-way outcome classification; readiness and reconciliation stay proportionate and are not a workstream of their own |

### 13b. Decisions D8 to D10 (recorded 2026-12-20)

| # | Decision | Outcome and conditions |
| --- | --- | --- |
| D8 | Attention budget | Approved as an **initial** notification budget (push only new or materially changed ACTION or DECISION; about three pushes a day), **with exceptions for urgent matters**. To be reviewed against observed experience. |
| D9 | Board-write path for the Claude runtime | **Option B approved in principle** (board-only account with the bounded, time-limited token described in `docs/runtime-evaluation/claude-activation-path.md`), subject to least-privilege access, Security Review and no additional expenditure. Not provisioned; OpenCode mirroring stays interim. |
| D10 | Desk assessment of autonomy routes (9a) | **Approved**: public documentation only, no install, no spend, one-page decision record. Product QA integration also approved subject to governance and Security Review before activation (PR #108). |

Standing direction: the owner is not to become the permanent coordinator or approval bottleneck. Independently valuable authorised work proceeds while dependencies resolve; only decisions that need Business Owner authority are escalated.

### 13c. Original decision requests (first draft, for traceability; outcomes in 13a)

> Numbering note: D6 and D7 here are the first-draft requests (attention budget, chat data residency). Their recorded outcomes are in 13a, where D6 is no expenditure and the attention budget moved to D8.

| # | Decision | Why the framework cannot decide | Recommendation |
| --- | --- | --- | --- |
| D1 | Approve P0 interim conventions now and P1 labels, sub-issues and views (board schema change; extends G1/D2 from PR #101) | Board schema and canon scope are owner-reserved | Approve |
| D2 | Authorise the P2 read-only Control Centre Inbox and Work-tree slice after M1-A acceptance | Scope expansion of the Control Centre is owner-reserved (ADR-0009) | Approve in principle, gated on M1-A |
| D3 | Run a short GitHub Mobile reply trial (J2, J3) before choosing any chat tool | Experience preference is yours | Approve |
| D4 | Orca: no trial (default) or an isolated, time-boxed developer-side trial (first draft; no trial conditions are pre-approved, see 13a) | New software and Security Review | No trial now |
| D5 | Is an agent-triggering reply essential, or is a durable reply acted on at the next boundary acceptable for the evaluation month? If essential, authorise scoping of P3 (ADR, Security Review, credential) | Credential, spend and autonomy change | Accept boundary pickup now; scope P3 separately |
| D6 | Confirm the attention budget (push only new or materially changed ACTION/DECISION; about three pushes a day suggested) | Interruption tolerance is yours | Confirm |
| D7 | Chat tools: confirm that no private board text goes to a third party; if wanted later, outbound link-only sink | Data residency | Confirm no |

Not authorised by this document: any of the above until decided, plus spend, credential expansion, new egress hosts, hooks, status-line changes, webhook receivers or the blocked Stage 1 preview-access items.

## 14. Governance gaps found

- **Board-access limitation:** this session and the Claude runtime cannot write to the board (Task Coordinator credential undecided, D9). Until resolved, records route through PR #107 and OpenCode's `task-coordinator`; the permanent model is one board-write path per runtime, not owner relaying.
- **Autonomy gap:** the D5 target (autonomous response) has no verified zero-spend route; 9a records the evidence plan and the unverified points.
- The board claim for this workstream (scoped comment on `#232`) must be recorded by `task-coordinator`; this session cannot write it.
- COM-AC and EXE-AC remain Unavailable; nothing here changes the 31 December claim boundary.
- Protected edits (`AGENTS.md`, `agents/**`) for later canon slices are owner-executed.
- `main` requires 0 approvals and Bash roles can reach the `gh` credential; any inbound channel inherits that risk until R6 is closed.

## 15. Verification and handover

Sources: board issues #179, #232, #233 (bodies and handover comments), ADR-0004/0009, `docs/software-factory-communication-execution-visibility-proposal.md`, `docs/software-factory-requirements-baseline.md`, specialist reports in this session, and the vendor and third-party pages reviewed on 2026-12-20 (orca.dev, github.com/stablyai/orca, zulip.com/plans, mattermost.com press release, Slack pricing summaries, OpenCode web docs, Claude Code Remote Control and Channels write-ups). Specialist reports are advisory and not SHA-bound verdicts. After a decision on D1 to D10, the Delivery Manager updates the plan and `task-coordinator` records outcomes on `#233` and `#232`.
