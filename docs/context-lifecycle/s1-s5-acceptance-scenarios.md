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
  `scripts/context-lifecycle/spike/spike-plugin.js`; sanitized historical summary is
  at `docs/context-lifecycle/evidence/s1-capability-spike-2026-12-19.json`
  (manual sanitisation; `SPIKE_LOG`/newline/synthetic-ID handling unhardened,
  deterministic replay not rerun here — R5 #211).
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
  pending synthetic result), consistent with server-side background continuity
  (incident evidence only; no controlled live continuity test) and no service restart.
- Native session picker filtered by exact session ID restored the single correct
  session to the existing window/tab without creating a new session or duplicating
  windows. After attachment, the existing devops synthetic result was consumed
  exactly once; the parent updated state without resending authorisation or
  duplicating the task-coordinator child.

## Acceptance scenarios to implement and pass

Mapping to deterministic tests in `scripts/context-lifecycle/tests/`. Scope labels
below distinguish fixture/helper tests, incident-evidence-only history, planned/
unavailable checks, and partial coverage; R1–R6 activation blockers remain in #211
and `docs/context-lifecycle/README.md`.

- **P0-1 WebSocket timeout / client detach:** drop client event stream; assert
  shared service PID/version unchanged, session row/outcome/history intact, child
  jobs remain server-side, and no replacement session is created. (Native/procedural
  incident evidence; no live test performed in isolated suite.)
- **P0-2 Lost response / duplicate retry:** fixture helper retries same message ID
  once after injected transport failure and stops on injected conflict; not a live
  native 409/lost-response test. Acceptance against native admission remains
  unimplemented (Unavailable).
- **P0-3 Background worker continuity:** fixture only — reconciliation plan
  suppresses checkpoint redelivery when metadata is already marked delivered; no
  live background continuation test. FRAMEWORK detach incident is incident evidence
  only (synthetic result consumed once), not a controlled test.
- **P0-4 Exact-session reattachment:** **Partial (R2 #211)** — resolver fixture
  validates exact session ID/title/agent/workspace and optional archived boolean and
  refuses title-only/mismatch. Native picker attachment, `time.archived`, model,
  required identity checks, CLI options/timeout, and no-model-call attachment remain
  unverified; FRAMEWORK restore is incident evidence only.
- **P0-5 Interrupted recovery reconciliation:** fixture plan with synthetic 46 child
  IDs returns verify-successor/deliver-checkpoint/archive-session actions and
  archives/verifies once in plan; no live crashed-transition reconciliation or actual
  46-child recovery executed. Ambiguous candidates/active predecessor produce a
  stop plan only.
- **S5-1 Failed-compaction containment:** S1 spike proved bounded compaction hook
  skips provider call; containment fixture uses fake adapter (contain calls archive
  once, observe no mutation). Failure truthfulness, observe/archive-failure semantics,
  resource bounds/logging unverified (R3 #211); live activation gated. Incidents:
  CASINO template failure and FRAMEWORK output-token-limit failures (sanitized
  incident evidence `docs/context-lifecycle/evidence/incident-recovery-2026-12-19.json`).
- **S5-2 Proactive threshold/checkpoint:** **Gap:** proactive threshold trigger,
  safe threshold rotation, and cross-process ownership are not implemented/claimed;
  only in-process ownership ledger and checkpoint-delivery helper fixtures exist.
- **S5-3 Specialist evidence preservation:** fixture uses synthetic 46 child IDs in
  plan evidence; CASINO 46-child/4-preview preservation is sanitized incident
  evidence only, not an assertion of live recovery execution. Durable specialist
  preservation contract remains procedural.
- **S5-4 Context-aware dispatch/callback limits:** **Gap:** not safely demonstrated;
  procedural bounds only; no complete proactive dispatch enforcement claimed.
- **S5-5 Rollback/containment:** rollback plan fixture declares non-destructive
  steps and session IDs; effective plugin disablement, rollback execution, and
  effective-runtime verification are not tested (R3 #211; separate approval needed).
- **CASINO compaction-template successor recovery scenario:** sanitized incident
  evidence records predecessor template failure, 46 preserved children (4 preview),
  canonical successor, durable checkpoint, exclusive ownership, no rerun. Fixture
  tests cover plan/containment helpers only; no end-to-end automated replay verified.
- **FRAMEWORK detachment scenario:** sanitized incident evidence records detach/
  exact-ID restore, one-time synthetic-result consumption, no duplicate child; tests
  cover partial resolver fixture (#74) and plan fixture (#72), not controlled
  end-to-end live detachment/reattachment.
- **FRAMEWORK output-token-limit recovery scenario:** sanitized incident evidence
  records two failed auto-compaction attempts, no summary applied/retained, 39
  preserved specialist results not rerun, canonical successor/checkpoint, no restart;
  containment/ownership tests are fixtures only.
- **E4-1 Event activation safety:** **Partial/fixture (R1 #211)** — event-gate
  fixture dedups by event ID, calls injected `authoritative.reconcile`, contains
  handler failure, and never grants authority. Authoritative queries, owner/pending/
  approval/active-child checks, fail-closed gate composition, dedup-before-trust
  ordering, reconcile exception handling, and live activation remain unimplemented/
  unverified.
- **E4-2 External events gap:** classification fixture ignores external event types;
  authenticated external human approval/PR/CI/deployment/dependency/Product QA
  ingestion remains unimplemented without approved integration.
