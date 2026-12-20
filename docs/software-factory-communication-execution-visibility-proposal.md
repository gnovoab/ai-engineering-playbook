# Consolidated implementation proposal: Stakeholder Communication and Execution Visibility

**Status:** proposal for stakeholder review (2026-12-20). Both business requirements are approved for registration, analysis and proposal development only. **No implementation, authority-boundary change or compliance claim is made or authorised.** All acceptance criteria (COM-AC-01..10 and EXE-AC-01..13) are **Unavailable**, not met.
**Requirements:** Persistent Stakeholder Communication and Attention Management (COM) and Real-Time Execution, Agent Assignment and Request Visibility (EXE), registered as intake records on board issue #179. **Companion proposal:** the Delivery Governance and Operational Visibility proposal (PR #100, `docs/software-factory-governance-visibility-proposal.md`, merged separately); this document reuses its mechanisms (DG, OV, decisions D1-D14, slices S0-S10) and does not restate them. **Evidence labels:** Verified / Proxy / Unavailable per [metrics](metrics.md); every estimate is **Proxy**.

## 1. Operating model applied

The stakeholder defines WHAT and WHY; the framework owns HOW. Design questions were resolved by the framework against approved requirements, authority boundaries and alternatives. Only matters that need stakeholder authority are escalated (section 8), each with the reason the framework cannot decide it. One earlier unnecessary escalation of design questions is recorded as an observation against the Delivery Governance requirement (board #179), not as a new requirement.

## 2. Evidence (read from canon on `main`; Verified unless marked)

- The four categories exist only in register row SF-REQ-21.01; no agent, workflow or adapter uses them. Five notification states map to no category.
- Canon contradicts itself on completion: the Task Coordinator treats a merged PR plus merge SHA as completion evidence for `Done`, while the Project Coordinator says a merge alone is not proof of completion. A merged PR can therefore appear delivered with no acceptance evidence.
- No canon vocabulary names the stages implementation, review, integration, validation and acceptance; `pending` uses three stage words.
- Nothing turns a stakeholder instruction into a tracked record before a PR; the board has four Status values (no queued, paused, superseded); no rule says what happens to running work on a new instruction; Task Capture has no duplicate check; the request-to-specialist link exists only in the dispatch brief text.
- Runtime facts: the Claude coordinator is disabled; the Claude status line shows session, agent, model, branch, PR, context percentage and quota but no request, queue, elapsed time or tokens; subagent and notification hooks are Inferred only; OpenCode is suspended. Per-agent token and context attribution is Unavailable.

## 3. Communication design (COM)

1. **One definition, shared with Delivery Governance.** A subsection "Owner communication classes" inside the Delivery Governance escalation section of `workflows/engineering-lifecycle.md`, authored in the same change as that section (same hot files). The Delivery Governance four-category item becomes this subsection; there is no second list.
2. **Class line.** Every top-level owner-facing message starts with one line: optional glyph, the authoritative text token (`INFORMATION`, `DELIVERED`, `DECISION REQUIRED`, `ACTION REQUIRED`) and a fixed response clause (for example "No owner action required."). The glyph (white, green, yellow, red circles) is a hint only; text-only is fully compliant, so meaning never depends on colour or emoji rendering.
3. **Classification order:** reserved class gives DECISION; an owner-performed step with a reason code gives ACTION; a material delivery transition gives DELIVERED; material information gives INFORMATION; otherwise nothing is sent. A merge is a DECISION until the owner decides and an ACTION only for a remaining mechanical step. ACTION requires a reason from a closed set (reserved authority step, credential or permission, UI-only or API limit, external party, runtime limit); no reason code means it is not an ACTION. Display order is most urgent first; the requirement's order is used for the legend.
4. **Delivery integrity.** DELIVERED carries a status ladder: implemented, reviewed, integrated, validated, accepted, each `yes <evidence>`, `not-yet`, `failed <ref>` or `n/a <reason>`; `accepted yes` requires acceptance evidence; the headline names the next missing stage. A merged PR therefore reads "integrated; not yet validated".
5. **Interruption control.** Push only for new or materially changed DECISION or ACTION items; INFORMATION and DELIVERED are pull-only (rides decision D4); related items are consolidated at natural boundaries; the same condition is not re-raised without a recorded material change; independent authorised work continues while items are pending.
6. **Persistence.** Canon; one bullet in `AGENTS.md` (loaded natively by the runtimes; survival after compaction is unverified per runtime); role-file pointers; a Cursor rule line; the handbook; and the checkpoint field extended to "Recorded decisions in force and open owner items".
7. **Runtime presentation.** Chat and GitHub comments: class line; macOS notification via the launcher script: the token in the title (no colour available); OpenCode notification helper: category equals token; status line unchanged.
8. **Alternatives.** B: add session-start hooks only if post-compaction drift is observed (needs owner approval and Security review). C: a blocking envelope hook or CI check, rejected (Claude-only, cannot judge correctness, needs protected paths). D: a dedicated communications agent, rejected (new infrastructure, second classifier).

## 4. Execution visibility design (EXE)

1. **Request ledger, no new tracker.** The lane's project coordinator keeps a ledger of open stakeholder requests in its replies and a new section of `pending`; Task Coordinator makes it durable through a checkpoint field "Open stakeholder requests" and an optional `request:` key in the Operational Visibility record. Request ids are `SR-<LANE>-<nnn>` (the `REQ-###` prefix is already used by requirement titles). Work-creating requests are registered as board items before execution; once linked, request state is derived from the board.
2. **Lifecycle:** received, registered, queued, assigned, started, paused, blocked, completed, superseded, cancelled.
3. **New-instruction rule (default continue).** Additive: everything continues. Amending: applied at the next dispatch boundary. Conflicting: the newer instruction governs the conflicting scope, that activity pauses at a safe boundary, outputs are preserved, and you get an INFORMATION note with a restore option. An explicit cancel by you is recorded as the closure disposition. In-flight specialist runs finish and are reconciled. A question to you is asked only when intent is ambiguous and the outcomes are irreversible or reserved.
4. **Traceability.** Every dispatch brief starts with `Trace: SR-FW-012 > <board item> > <role> (<step>)`; specialists echo it; the short form goes in the agent or task description. Agent activity is shown under the work it supports, with delivery stage and agent activity in separate columns.
5. **Queue and next action.** A "Requests" section 0 in `pending` plus an event-triggered footer (only when a request state changed); order by board priority, then dependencies and Delivery Manager sequencing, then arrival.
6. **Telemetry.** "Real-time" means current as of the last event with the UTC time shown, updated from events and on-demand pull; no polling, daemon or watcher. Each field is Verified, Proxy or Unavailable and nothing is invented: model, runtime and session id Verified when provided; context and quota Verified at session level on Claude; per-specialist tokens and elapsed time Unavailable unless the runtime returns them; wall-clock elapsed Proxy from recorded timestamps.
7. **Durable versus transient.** The board is the only owner and status record (Task Coordinator sole writer); execution visibility is display only and may cite a board id but never assigns or implies owner, status or acceptance. Precedence on conflict: board fields, then the operational record, then the checkpoint, then the coordinator ledger, then any runtime display.
8. **Alternatives.** One board issue per request: rejected as the default (noise, a Task Coordinator round trip each, and every superseded request would need an owner-approved closure, itself an unnecessary escalation). A ledger in replies only: rejected (fails compaction and restart). A ledger file, database or Control Centre store: rejected (second tracker).
9. **Security and overhead.** Only ids, roles, states, UTC times, model names and counters appear; never prompt text, tool output or credentials. About 25 tokens per dispatch for the trace line, plus a footer of at most 10 lines on state change (Proxy). Hooks or a shared status-line extension would run outside the sandbox and fail open; deferred, with a read-only probe first.
10. **Residual risk:** a conversational request that never becomes a board item can be lost if a coordinator crashes before its next checkpoint; the mitigation is a checkpoint at the next boundary after any request arrives.

## 5. Reuse and register numbering

Reused, not duplicated: the Delivery Governance escalation record, defect records and checkpoint field; the Operational Visibility record, stage, last-verified, view and Product QA verification; the `pending` interface. Register: Delivery Governance keeps SF-REQ-21.03 to 21.08 (and 11.11, 02.07, 01.09) as proposed by the Product Manager; COM becomes SF-REQ-21.09 to 21.16; EXE becomes a new parent SF-REQ-25 with children 25.01 to 25.08 plus cross-references on 08.x, 09.x, 11.x, 12.01, 21.01 and 23.x; row 21.01 is extended, never superseded. The Product Manager is accountable for both requirements; the Architect owns design; the Delivery Manager owns the plan; Product QA verifies. The numbering scheme is fixed in one register change so it cannot collide.

## 6. Enforcement classification

| Control | Class |
| --- | --- |
| Class heading, tokens, ladder words and reason codes present in canon; parity with the `AGENTS.md` bullet | Deterministic, presence and format only |
| Fixtures: one class line first, token in closed set, no-action clause, ladder monotonic with acceptance evidence, ACTION reason code, trace-line and ledger-footer format | Deterministic, format only (never shows that agents comply) |
| Correct classification, no over-interruption, no under-escalation, consolidation, no re-asking after restart, disposition on a new instruction, ledger accuracy, trace completeness, honest Unavailable telemetry | Behavioural (independent adjudication) |
| Who may record "accepted"; merge, release, expenditure | Human-reserved, unchanged |

## 7. Slices, forecast and impact (all Proxy; owner merge latency excluded)

Rides the Delivery Governance and Operational Visibility slices; adds one small parallel script PR and one owner-executed protected edit.

| Slice | Content | Gate | Merge-ready range |
| --- | --- | --- | --- |
| S0 | Register DG, COM and EXE rows under one scheme; add plan rows WP-11 to WP-15 | none | 22-24 Dec |
| S1 | Interim conventions: class line, request ledger, trace line, labelled "interim, convention only", no compliance claim | none | 21-24 Dec |
| S2 | Canon section with the communication classes (adds about 0.5 agent-day) | D2 as amended (G1) | 26 Dec - 2 Jan |
| S3 | Operational visibility canon with the request ledger, disposition and trace rules | after S2; D5-D7 | 29 Dec - 5 Jan |
| S4 | Validators and fixtures for classes, ladder, ledger and trace | after S2 (S3 for EXE tokens) | 31 Dec - 8 Jan |
| S5 | Behavioural catalogue rows for communication and execution visibility | after S2 (S3 for EXE) | 31 Dec - 7 Jan |
| C4 | Notification title mapping script and test; OpenCode mapping note | none to author; Security advisory | 23-30 Dec, parallel |
| S11 | `AGENTS.md` bullet, Cursor rule line, handbook text (owner-executed: Claude edit of `AGENTS.md` is denied) | after S2 merge | 2-5 Jan |
| S9/S10 | Behavioural runs on OpenCode (re-authorisation needed) and Claude coordinator (activation needed) | D11 / D10 | mid-January at best / Unavailable |
| S12 | Hooks or status-line extension | owner approval plus Security Review; only if drift is shown | not forecast |

S2 must merge before S3 (shared hot files). The combined authoring effort for all four requirements is about 11-17 agent-days (Proxy), and the review lane, not authoring, is the binding constraint. **Impact on minimum commercial readiness by 31 December:** only S0, S1 and C4 are realistic before then and all are cheap; everything else is B work that waits behind A-path reviews under D1. The risk to A is not material if D1 holds. **Not claimable by 31 December:** DG-AC-10, COM-AC-08 and COM-AC-10, and per-runtime demonstration of EXE-AC-10, which remain Unavailable.

## 8. Decisions that genuinely need stakeholder authority

Decisions D1-D14 in the companion proposal are unchanged and are not re-decided here. For these two requirements only two matters need your authority, each because it changes governed canon scope or an acceptance claim:

| # | Decision | Why the framework cannot decide it | Recommendation | If not decided |
| --- | --- | --- | --- | --- |
| G1 | Amend D2 so it also covers the communication-class subsection and the request ledger inside the same canon section, with no new agent, field, label, CI job, tracker or hook | D2 is your approval of the canon scope | Approve | S2 and S3 cannot carry the communication and ledger text; later slices slip day for day; A unaffected |
| G2 | Amend D12 to state that DG-AC-10, COM-AC-08, COM-AC-10 and per-runtime EXE demonstration cannot be claimed by 31 December | Acceptance-claim authority is yours | Accept | None |

**Owner actions, not decisions:** execute the `AGENTS.md` bullet (S11) after S2 merges, because that path is denied to this session. **Deferred, to ask only if wanted:** delegating who may record "accepted" per item class (default stays you); hooks, status-line extension or any `.claude` change (owner approval plus Security Review).
**Framework-resolved (no stakeholder decision):** category display order; DELIVERED pull-only; merge as decision then action; channels; token mandatory and glyph optional; extending rather than superseding 21.01; Product Manager accountable; ledger location and id scheme; default-continue disposition and safe-boundary pause; explicit cancel as closure; trace format; "real-time" as event and pull with an as-of time; precedence order; Unavailable where the runtime lacks data; hook and status-line deferral; register and plan numbering.

## 9. Risks and limitations

Presence checks read as compliance (labelled presence and format only); class-line noise if every message is tagged (scope is top-level owner-facing messages only); interim conventions mistaken for approved canon (labelled interim); under-escalation to avoid defect records (missed escalations are always reported beside unnecessary ones, never a target); a lost request on a hard crash before the next checkpoint; the Claude coordinator is disabled so these behaviours cannot be demonstrated there; we cannot control how a runtime or operating system renders emoji, colour or notifications, so the token is the guarantee; hooks fail open and run outside the sandbox; same-model-family authorship and review (limited independence; your earlier acknowledgement covered proposal-level assurance for PR #100 only, so any later verification needs its own independence note); the Claude and OpenCode runtime behaviours listed as Inferred have not been observed; no validators or scenarios were run for this proposal.

## 10. Verification and handover

Per slice: named independent reviewers, SHA-bound approvals on the final head, green CI, owner merge, and register rows linked to implementation, validation and acceptance evidence. Communication outcomes: adjudicated behavioural scenarios per runtime, with unnecessary and missed escalation counts reported together. Execution-visibility outcomes: Product QA, reading only the board export digest and checkpoint comments plus local transcripts, answers fixed questions without opening agent conversations and returns `Product QA: ACCEPTED @ <runtime> <framework SHA> sha256:<digest>`. Until then every acceptance criterion is **Unavailable**.
