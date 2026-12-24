# Supervision Contracts (Isolated, Runtime-Neutral)

Pure, deterministic decision contract for **one runtime only** (`opencode` or
`claude`), shared input schema version `1`, and no runtime wiring. No daemon,
scheduler, polling loop, launcher change, configuration/permission/credential
change, network/API or model call, snapshot writer/reader, or new dependency.

## Files

- `supervisor.mjs` — pure snapshot → decision module. Reuses the existing
  `scripts/context-lifecycle/contracts/core.mjs` identity contract and
  `scripts/context-lifecycle/controller/reconciliation.mjs` ownership ledger.
  No clock or I/O: callers pass `now`, observation timestamps, attempts,
  capacity/risk inputs and authoritative work items in the snapshot.
- `supervisor-cli.mjs` — JSON-in/JSON-out CLI (file argument or stdin). Exit
  `0` for an evaluated snapshot (including `fail_closed`); exit `1` for
  read/JSON parse errors while printing a `fail_closed` JSON decision.
- `supervisor.test.mjs` — deterministic `node:test` fixtures covering every
  hard rule, reconciliation findings and CLI smoke tests.
- `README.md` — contract summary.

## Shared runtime-neutral schema (`schema: 1`)

`decideSupervision(snapshot)` consumes one runtime-neutral snapshot document.
Its input schema is aligned with the shared BOARD snapshot design
(`schema: 1`, `shape`, `read_at` epoch seconds, completeness) so the same
snapshot can supply BOARD work items and runtime observation inputs. This slice
only **consumes** that input; it does not build or read the snapshot file.

```json
{
  "schema": 1,
  "runtime": "opencode",
  "boardSnapshot": {
    "schema": 1,
    "shape": "sha256 of query constants and converter version",
    "read_at": 1798125000,
    "complete": true
  },
  "coordinator": { "runtime": "opencode", "sessionId": "ses_...", "title": "FRAMEWORK", "agent": "project-coordinator", "workspace": "/workspace" },
  "pinnedIdentity": { "runtime": "opencode", "sessionId": "ses_...", "title": "FRAMEWORK", "agent": "project-coordinator", "workspace": "/workspace" },
  "observation": {
    "serviceReachable": true,
    "sessionExists": true,
    "session": { "runtime": "opencode", "sessionId": "ses_...", "title": "FRAMEWORK", "agent": "project-coordinator", "workspace": "/workspace" },
    "running": false,
    "busy": false,
    "outcome": "none",
    "pendingPermissions": 0,
    "inboxCount": 0,
    "activeJobs": 0,
    "lastUpdated": "2026-12-24T11:59:30.000Z",
    "pendingOwnerDecision": false,
    "stateAvailable": true,
    "recovery": { "authorised": true, "interrupted": true, "itemId": "issue-228", "checkpointId": "cp-1" }
  },
  "workItems": [
    {
      "id": "issue-228",
      "priority": "P0",
      "status": "Todo",
      "resolved": false,
      "blocked": false,
      "awaitingOwner": false,
      "dependencies": [{ "id": "issue-211", "resolved": true }],
      "conditions": [],
      "owner": null,
      "claim": null,
      "readySince": "2026-12-24T11:57:00.000Z",
      "dispatchLatencyMs": 4200,
      "dependencyResumed": false,
      "ownerGate": { "id": "gate-1", "question": "Choose path", "evidence": ["issue-228"], "options": ["a", "b"] }
    }
  ],
  "previousAttempts": [
    { "conditionId": "cond_...", "attemptId": "att_...", "dedupeKey": "dedupe_...", "attemptNumber": 1, "status": "pending" }
  ],
  "policy": {
    "blockedIsolation": true,
    "wip": { "maxConcurrent": 3, "inFlight": 1, "riskReserve": 1, "dependencyPenalty": 0 }
  },
  "now": "2026-12-24T12:00:00.000Z"
}
```

- `schema` must equal `1`; `boardSnapshot` is optional. If supplied it must be
  complete, not from the future, and no older than 900 s (`read_at` epoch
  seconds). Incomplete or stale board data fails closed; it is never read as
  zero or unknown work.
- `runtime` must be `opencode` or `claude`; every runtime-tagged identity,
  owner, claim, candidate session or attempt must match it. Mixed or foreign
  runtimes fail closed.
- `coordinator`, `pinnedIdentity` and `observation.session` must carry matching
  `sessionId`, `title`, `agent`, `workspace`; missing, mismatched or ambiguous
  identities fail closed.
- `observation.lastUpdated` and `now` are input timestamps. Observation older
  than `OBSERVATION_MAX_AGE_MS` (5 minutes) or from the future fails closed.
- `status` accepts case/spacing variants of `Todo`, `In Progress`, `Blocked`,
  `Done`, `Cancelled`. Priority is `P0`–`P3` (`P0` first).
- Dependencies resolve only by authoritative input: `{ id, resolved: true }` or
  a string id referencing a work item with `resolved: true`.
- `policy.wip` is purely input-driven with no fixed governance cap:
  `queueLimit = max(0, maxConcurrent - inFlight - riskReserve - dependencyPenalty)`.
  Without `policy.wip`, the ready queue contains all eligible items. Blocked
  items are isolated from the ready queue and listed in exclusions.

## Decision output

Key fields: `classification`, `action`, `reason`, `selectedItem`, `target`
(pinned existing session only), `conditionId`, `attemptId`, `dedupeKey`,
`attemptNumber`, `attemptsUsed`, `maxAttempts`, `deduplicated`, `failClosed`,
`failClosedReasons`, `ownerEscalation`, `nextStep`, `readyQueue`, `exclusions`,
`evidenceSummary`, `evaluatedAt`.

Classifications: `active`, `waiting_permission`, `waiting_activity`,
`waiting_owner`, `waiting_capacity`, `waiting_dependency`,
`interrupted_unverified`, `blocked`, `idle_eligible`, `no_eligible_work`,
`unavailable`. Actions: `none`, `prompt_existing_session`, `escalate_owner`,
`fail_closed`.

`readyQueue` is the ordered eligible list truncated by supplied capacity;
`exclusions` records every remaining item with a reason (`blocked-isolated`,
`awaiting-owner`, `dependency-unresolved:<id>`, `condition-unresolved:<id>`,
`in-progress-interrupted`, `capacity-limit`, `resolved`, `status-*`).
`evidenceSummary` exposes input-derived fields only (no telemetry): idle reason
classification, ready-work age from `readySince`, dispatch-latency input,
dependency-resumption indicator, duplicate/conflict flags, retry/attempt bounds,
ready-work counts, blocked isolation count, interrupted in-progress count,
owner-decision pending, BOARD snapshot read age and reconcile flag.

## Hard rules

1. Exact pinned identity validation; missing/mismatch/ambiguous → fail closed.
2. Unreachable service or missing session → fail closed, no model call.
3. Running/busy session → `active`, no wake. Multiple parallel in-progress
   items are normal and never fail closed while the session is running.
4. Pending permissions, inbox, active jobs or busy-with-pending → waiting, no
   duplicate prompt.
5. Board/claim status never proves execution. Idle with stale/in-progress
   items → `interrupted_unverified`; safe unrelated eligible work is still
   selected and progressed (ownership conflicts and blockers still fail closed
   or exclude), respecting resource/attempt bounds.
6. Deterministic eligibility: resolved state, `P0 < P1 < P2 < P3`, stable id
   tie-break, authoritatively resolved dependencies, blocked and awaiting-owner
   exclusions; a blocked item never blocks unrelated eligible items.
7. Idle + eligible + safe → one bounded `prompt_existing_session` targeting the
   pinned existing session; never creates or selects a new session.
8. Same condition/attempt pending, delivered, completed, escalated, stale or
   cancelled → no duplicate action. Only `failed` may retry, up to `MAX_ATTEMPTS`
   (2); exhaustion → fail closed.
9. Conflicting ownership/claim, contradictory or stale observation, or invalid
   shared schema metadata → fail closed.
10. Genuine owner gate → one deduped `escalate_owner` with evidence and options.
    Owner decisions mark only the item needing owner authority as waiting and
    never suppress unrelated eligible work. Whether an awaiting-owner item
    truly needs owner authority is an instruction/policy concern, not inferred
    here.
11. Recovery/restart: pinned session persists but live state is unavailable →
    `interrupted_unverified` with `nextStep: reconcile-checkpoint-state`. One
    bounded resume is allowed only with interruption evidence and an authorised
    checkpoint (`observation.recovery`). Parallel in-progress items are supported.
12. Single-runtime boundary: cross-runtime or mixed identity is rejected; no
    output or logic targets another runtime. The shared contract stays
    runtime-neutral; SUP-3 stays in the approved plan with thin per-runtime
    adapters, not implemented in this slice.
13. Pure functions: no clock, I/O or hidden state. Callers record returned
    `conditionId`/`attemptId`/`dedupeKey` in `previousAttempts`.

Legitimate inactivity (`no_eligible_work`, `blocked`, `waiting_dependency`,
`waiting_capacity`, `waiting_owner`) is a correct non-failure outcome
(`failClosed: false`).

## Reuse mapping with `scripts/context-lifecycle`

- **Identity:** `verifySessionIdentity` from `contracts/core.mjs` validates
  pinned/coordinator/observed identity (`workspace` maps to lifecycle
  `directory`, `sessionId` to `sessionID`).
- **Ownership:** `ExclusiveOwnershipLedger` from
  `controller/reconciliation.mjs` is instantiated locally per pure evaluation
  to detect conflicting item claims/owners; no durable owner state is written.
- **Rotation/recovery/checkpoints:** `planReconciliation`,
  `validateOperationalCheckpoint` and `IdempotentCheckpointDelivery` remain the
  lifecycle authority for session rotation, checkpoint authoring/validation and
  transport delivery retries. Supervision only classifies and selects, returns
  stable condition/attempt IDs, and does not send messages, deliver checkpoints
  or create successors.
- **Attempt cap:** `MAX_ATTEMPTS = 2` is decision-level duplicate/retry
  prevention; delivery idempotency stays with lifecycle contracts, avoiding a
  second transport retry mechanism.

## Usage and verification

```sh
node scripts/supervision/supervisor-cli.mjs snapshot.json
cat snapshot.json | node scripts/supervision/supervisor-cli.mjs
node --check scripts/supervision/supervisor.mjs
node --check scripts/supervision/supervisor-cli.mjs
node --test scripts/supervision/supervisor.test.mjs
```

No network, runtime session, board, credential or configuration access is used.

## Traceability and boundaries

Existing references only: `#228` (SUP-1 / SUPERVISION-2026-12-24), `#211`, `#179`,
`#458`; existing requirement IDs `SF-REQ-11.06`, `SF-REQ-11.07`,
`SF-REQ-22.02`, `SF-REQ-22.03`, `SF-REQ-22.04`, `SF-REQ-27.05`,
`SF-REQ-09.02`, `SF-REQ-09.03`. No new requirement IDs, telemetry, daemon,
polling, credentials, permissions, spend or runtime activation are introduced.
Software Factory remains multi-runtime. SUP-3 stays in the approved plan and is
sequenced by business value, security readiness, architectural dependencies and
available capacity. The shared core has no runtime-specific dependency; each
runtime uses a thin adapter, and no forced identical implementations are
assumed. SUP-3 is not implemented in this slice. Any future snapshot adapter
consumes the shared BOARD snapshot schema and is a separate approved slice.
