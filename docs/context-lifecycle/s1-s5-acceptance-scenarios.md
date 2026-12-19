# S1–S5 / P0 / E4 Acceptance Scenarios (Durable)

All spikes and implementation validations are isolated. No shared runtime config,
plugin, service, active session, board field, or repository checkout was modified
by the isolated work.

Docs-slice dependency: paths under `scripts/context-lifecycle/` referenced below are
delivered by code slices #70–#74; merge #70–#74 before docs slices #75/#76. This
docs-only slice does not add those files, so its references do not claim they exist
on unmerged main.

## S1 capability spike evidence (isolated OpenCode 2.6.4)

- Isolated server used temporary HOME/config/DB/workspace; shared service was not
  restarted or mutated. Spike plugin is preserved at
  `scripts/context-lifecycle/spike/spike-plugin.js`; sanitized evidence is at
  `docs/context-lifecycle/evidence/s1-capability-spike-2026-12-19.json`.
- **Bounded compaction hook proven:** `ctx.session.hook("compaction")` ran for
  compaction; returning a bounded result (`summary`, metadata) skipped the provider
  compaction request and produced a completed compaction record. Session outcome
  remained healthy where no other failure intervened.
- **Event stream proven:** server-side `ctx.event.subscribe` delivered native event
  types including `session.created`, `session.archived`, `session.inbox.enqueued`,
  `session.inbox.delivered`, `session.execution.started/succeeded/failed`, and
  `session.compaction.started/failed/ended`.
- **Prompt idempotency proven:** replaying the same `msg_...` id in the same session
  returned the original item without increasing inbox count; reusing it in another
  session returned HTTP 409 ConflictError.
- **Inbox/successor/fencing proven:** `resume:false` queued one inbox item with zero
  messages; archive update set archived flag idempotently; successor creation
  preserved canonical title/agent/location.
- **Caution observed:** a `/compact` probe on a session with pending input delivered
  that prompt and triggered normal model execution. Recovery/control code must never
  issue compaction as a probe on a pending-input session.
- **Affected path stopped:** `experimental.step` and `tool.execute.before` were not
  proven safe for proactive veto/dispatch denial; the full controller is not claimed
  along that path. Alternative approved: procedural dispatch/callback bounds + proven
  compaction/failure-event containment + exact-ID launcher resolver.

## Actual incident evidence incorporated

### CASINO compaction-template failure and successful successor recovery

- Predecessor CASINO coordinator session failed after two automatic compaction
  failures with error `Compaction summary did not match the required template`
  (separate failed events at 13:49:34Z and 13:52:01Z; outcome failed, last idle
  13:52:42Z). The known-failing compaction was never retried; predecessor was
  archived/fenced with full history preserved read-only.
- A canonical successor `CASINO` session with the same `project-coordinator` agent
  and workspace was created from a durable continuity record and became the sole
  active owner. The predecessor's **all 46 child sessions were preserved**,
  including the 4 completed preview children (Product Manager, Product QA, Delivery
  Manager, Task Coordinator); their final outputs and parent synthetic
  background-result messages were consolidated rather than rerun.
- Acceptance lesson encoded: template/format compaction failure is a containment
  trigger like any other failed compaction; never retry, preserve all child results
  (including 46-child count), use exact checkpoint/ownership reconciliation, and
  avoid duplicate successor/child work.

### FRAMEWORK output-token-limit compaction failure and successor recovery

- Predecessor FRAMEWORK coordinator session failed after two automatic compaction
  attempts each failed with `Compaction summary reached the output token limit`, at
  recorded timestamps `2026-12-19 10:19:56` and `2026-12-19 10:42:42`; outcome
  failed, last idle `2026-12-19 10:48:03`. Inbox and jobs were empty, no pending
  permissions or active children; context usage was 837,862 measured / 1,000,000
  window with compaction trigger 850,000, compactionCount 0 and compacted false. No
  failed summary was retained, no summary was applied, and no persisted assistant
  response existed after `2026-12-19 10:19:30` (historical Packages 0–5 output was
  not found in retained post-failure history). The known-failing compaction was
  never retried; predecessor was archived/fenced with history preserved read-only.
- Recovery used a durable continuity record and a canonical `FRAMEWORK` successor
  with the same `project-coordinator` agent and workspace and exclusive ownership.
  The predecessor's **39 specialist results were preserved read-only** and were not
  rerun; no service restart occurred. The same fields/timestamps are recorded in
  sanitized `docs/context-lifecycle/evidence/incident-recovery-2026-12-19.json`
  (`framework-output-token-limit-compaction-failure`).

### FRAMEWORK client-detachment incident

- After the parent coordinator session ended with outcome succeeded, its TUI window
  had returned to the OpenCode home/default Build view and was not attached to the
  session. Shared service remained healthy; background child sessions continued
  server-side (task-coordinator child still running; devops child completed with a
  pending synthetic result), proving background worker continuity and no need for
  service restart.
- Native session picker filtered by exact session ID restored the single correct
  session to the existing window/tab without creating a new session or duplicating
  windows. After attachment, the existing devops synthetic result was consumed
  exactly once; the parent updated state without resending authorisation or
  duplicating the task-coordinator child.

## Acceptance scenarios to implement and pass

Mapping to deterministic tests in `scripts/context-lifecycle/tests/`:

- **P0-1 WebSocket timeout / client detach:** drop client event stream; assert
  shared service PID/version unchanged, session row/outcome/history intact, child
  jobs remain server-side, and no replacement session is created. (Native/procedural
  incident evidence; no live test performed in isolated suite.)
- **P0-2 Lost response / duplicate retry:** send with fixed message `id`; drop
  response; retry once with same `id`; assert same durable ID and inbox/message
  count unaffected; cross-session reuse rejected 409. Tests: lost-response recovery
  and cross-session conflict stop.
- **P0-3 Background worker continuity:** isolated background child completes after
  clients detach; reattach; assert job state and synthetic result delivered once with
  no duplicate dispatch or re-execution. Test: background continuity preserves
  children and one synthetic result without redelivery. Incident: FRAMEWORK devops
  synthetic result consumed once.
- **P0-4 Exact-session reattachment:** attach using native session picker filtered
  by exact session ID (never title alone); assert session ID/agent/model/workspace/
  visible title match; history/inbox preserved; no model call from attachment. Test:
  `launcher.test.mjs` exact-ID resolver verifies identity and refuses title-only or
  mismatches. Incident: FRAMEWORK detachment restore.
- **P0-5 Interrupted recovery reconciliation:** simulate crash between successor
  creation/checkpoint queue and predecessor archive; reconcile by exact checkpoint/
  message ID, complete archive once, never create second successor, preserve
  evidence. Tests: reconciliation completes each step once and preserves 46 CASINO
  children; ambiguous candidates or active predecessor stop without mutation.
- **S5-1 Failed-compaction containment:** bounded compaction hook returns result
  without provider call; if `session.compaction.failed` occurs, predecessor is
  fenced/archived once, never re-compacted/retried; successor reconciliation
  idempotent. Tests: bounded compaction result, contain mode archive once, observe
  mode no mutation (delivered by #70; merge code slices #70–#74 before docs). Incidents:
  CASINO template failure and FRAMEWORK output-token-limit compaction failures
  (sanitized incident evidence `docs/context-lifecycle/evidence/incident-recovery-2026-12-19.json`).
- **S5-2 Proactive threshold/checkpoint:** at safe threshold create canonical
  successor/title, queue deterministic bounded checkpoint with `resume:false`,
  verify once-only consumption and no duplicate ownership. **Gap:** proactive
  threshold trigger/safe threshold rotation not implemented or claimed; only
  ownership fence/exclusive owner and explicit checkpoint delivery are tested.
- **S5-3 Specialist evidence preservation:** child reports remain readable after
  parent detach/failure/successor; checkpoint references existing evidence; no
  parent-memory dependence. Test: 46 CASINO children preserved in reconciliation;
  incident: 4 completed preview children and all 46 preserved, no rerun. CASINO
  successful recovery scenario explicitly asserts all 46 child results preserved
  and successor sole ownership.
- **S5-4 Context-aware dispatch/callback limits:** validate whether
  `tool.execute.before` can safely reject subagent dispatch under pressure; if not,
  implement workflow-level dispatch bounds only. **Gap:** not safely demonstrated;
  procedural bounds only; no complete proactive dispatch enforcement claimed.
- **S5-5 Rollback/containment:** disable controller/plugin, preserve archived/fenced
  predecessor and successor histories, resume manual native recovery fallback; no
  deletion/rewrite. Test: rollback plan preserves histories without deletion or
  shared-runtime mutation.
- **CASINO compaction-template successor recovery scenario:** predecessor failure
  with template mismatch and 46 children (including 4 completed preview children)
  -> archive once, no retry, canonical successor exact title/agent/workspace, durable
  checkpoint, exclusive ownership, all 46 child results preserved/read-only, no
  duplicate dispatch/rerun. Covered by containment, ownership, reconciliation tests
  plus sanitized incident evidence.
- **FRAMEWORK detachment scenario:** client detach/home default view -> server-side
  sessions/children intact, no restart/replacement; exact-ID picker reattach ->
  identity verified, pending synthetic result consumed exactly once, no duplicate
  authorisation/child. Covered by launcher resolver (#74), background continuity
  tests (#72), and sanitized incident evidence.
- **FRAMEWORK output-token-limit recovery scenario:** two failed auto-compaction
  attempts at the output token limit, no summary applied/retained, 39 preserved
  specialist results not rerun, canonical successor with durable checkpoint, no
  service restart. Covered by sanitized incident evidence
  (`framework-output-token-limit-compaction-failure`) and containment/ownership
  tests (#70/#72).
- **E4-1 Event activation safety:** authenticated signal + deduplication +
  authoritative state reconciliation + exclusive ownership before action; events
  never grant scope/credentials/permissions/approval authority. Test: native event
  gate duplicate/authoritative/owner checks and no authority grant.
- **E4-2 External events gap:** human approval/PR merge/CI/deployment/external
  dependency/Product QA verdict require authoritative external signals; native
  OpenCode events alone cannot ingest them without an approved supported integration.
  Test: external event classification ignored as untrusted source.
