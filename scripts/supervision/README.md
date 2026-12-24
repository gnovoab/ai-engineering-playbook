# Supervision Contracts (Isolated)

Pure, deterministic decision contracts for **one runtime only** (`opencode` or
`claude`). This slice has no runtime wiring, daemon, polling loop, scheduler,
launcher change, configuration change, network/API call, model call, credential
or permission change, and no new dependency. Runtime activation remains a
separate gated step.

## Files

- `supervisor.mjs` — pure snapshot → decision module. No clock or I/O: callers
  pass `now`, observation timestamps, attempts, capacity/risk inputs, and
  authoritative work items in the snapshot.
- `supervisor-cli.mjs` — JSON-in/JSON-out CLI: reads a snapshot from a file
  argument or stdin and prints the decision. Exit `0` for an evaluated snapshot
  (including a `fail_closed` decision); exit `1` for a read/JSON parse error
  while still printing a `fail_closed` JSON decision.
- `supervisor.test.mjs` — deterministic `node:test` fixtures for all hard rules
  and approved refinements, including CLI smoke tests.
- `README.md` — this contract summary.

## Snapshot input (one runtime)

```json
{
  "runtime": "opencode",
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

- `runtime` must be `opencode` or `claude`; every runtime-tagged identity,
  owner, claim, candidate session or attempt must match it. Mixed or foreign
  runtimes fail closed.
- `coordinator`, `pinnedIdentity` and `observation.session` must carry matching
  `sessionId`, `title`, `agent`, `workspace`; the top-level `runtime` pins the
  runtime. Missing, mismatched or ambiguous identities fail closed.
- `observation.lastUpdated` and `now` are input timestamps. Observation older
  than `OBSERVATION_MAX_AGE_MS` (5 minutes) or from the future fails closed.
- `status` accepts case/spacing variants of `Todo`, `In Progress`, `Blocked`,
  `Done`, `Cancelled`. Priority is `P0`–`P3` (`P0` first).
- Dependencies are resolved only by authoritative input: `{ id, resolved: true }`
  or a string id referencing a work item with `resolved: true`.
- Only a work item needing owner authority is treated as waiting;
  `awaitingOwner`/`ownerGate` or `observation.pendingOwnerDecision` never
  suppress unrelated eligible work. With eligible work available the decision
  prompts the pinned session; the owner gate is escalated only when no eligible
  work can be dispatched.
- `policy.wip` is purely input-driven with no fixed governance cap:
  `queueLimit = max(0, maxConcurrent - inFlight - riskReserve - dependencyPenalty)`.
  Without `policy.wip`, the ready queue contains all eligible items. Blocked
  items are isolated from the ready queue and counted in exclusions.

## Decision output

```json
{
  "version": 1,
  "runtime": "opencode",
  "classification": "idle_eligible",
  "action": "prompt_existing_session",
  "reason": "idle-eligible-work",
  "selectedItem": { "id": "issue-228", "priority": "P0", "status": "todo" },
  "target": { "runtime": "opencode", "sessionId": "ses_...", "title": "FRAMEWORK", "agent": "project-coordinator", "workspace": "/workspace" },
  "conditionId": "cond_...",
  "attemptId": "att_...",
  "dedupeKey": "dedupe_...",
  "attemptNumber": 1,
  "attemptsUsed": 0,
  "maxAttempts": 2,
  "deduplicated": false,
  "failClosed": false,
  "failClosedReasons": [],
  "ownerEscalation": null,
  "nextStep": null,
  "readyQueue": [{ "id": "issue-228", "priority": "P0", "status": "todo" }],
  "exclusions": [{ "id": "issue-001", "priority": "P0", "status": "blocked", "reason": "blocked-isolated" }],
  "evidenceSummary": {
    "idleReason": "idle_eligible",
    "readyWorkAgeMs": 180000,
    "dispatchLatencyMs": 4200,
    "dependencyResumption": false,
    "duplicateOrConflict": false,
    "duplicate": false,
    "conflict": false,
    "retry": { "attemptsUsed": 0, "attemptNumber": 1, "maxAttempts": 2, "atBound": false },
    "readyWork": { "count": 1, "queuedCount": 1, "queueLimit": null },
    "blockedIsolation": { "isolatedBlockedCount": 1 },
    "ownerDecisionPending": false,
    "reconcileFromState": false
  },
  "evaluatedAt": "2026-12-24T12:00:00.000Z"
}
```

Classifications: `active`, `waiting_permission`, `waiting_activity`,
`waiting_owner`, `waiting_capacity`, `waiting_dependency`,
`interrupted_unverified`, `blocked`, `idle_eligible`, `no_eligible_work`,
`unavailable`. Actions: `none`, `prompt_existing_session`, `escalate_owner`,
`fail_closed`.

## Hard rules

1. Exact pinned identity validation; missing/mismatch/ambiguous → fail closed.
2. Unreachable service or missing session → fail closed, no model call.
3. Running/busy session → `active`, no wake.
4. Pending permissions, inbox, active jobs or busy-with-pending → waiting, no
   duplicate prompt.
5. Board/claim status never proves execution: `In Progress` with idle/absent
   session → `interrupted_unverified`, never `active`.
6. Deterministic eligibility: unresolved/resolved state, `P0 < P1 < P2 < P3`,
   stable id tie-break, authoritatively resolved dependencies, blocked and
   awaiting-owner exclusions; a blocked item never blocks unrelated eligible
   items.
7. Idle + eligible + safe → one bounded `prompt_existing_session` targeting the
   pinned existing session; never creates or selects a new session.
8. Same condition/attempt pending, delivered, completed, escalated, stale or
   cancelled → no duplicate action. Only `failed` may retry, up to `MAX_ATTEMPTS`
   (2); exhaustion → fail closed.
9. Conflicting ownership/claim, contradictory or stale observation → fail
   closed.
10. Genuine owner gate → one deduped `escalate_owner` with evidence and options;
    routine progression is silent and is not suppressed by an unrelated gate.
11. Recovery/restart: pinned session persists but live state is unavailable →
    `interrupted_unverified` with `nextStep: reconcile-checkpoint-state`. A
    single bounded resume is allowed only with interruption evidence and an
    authorised checkpoint (`observation.recovery`).
12. Single-runtime boundary: cross-runtime or mixed identity is rejected; no
    output or logic targets another runtime.
13. Pure functions: no clock, I/O or hidden state. Determinism is covered by
    fixtures; callers record returned `conditionId`/`attemptId`/`dedupeKey` in
    `previousAttempts`.

Legitimate inactivity (`no_eligible_work`, `blocked`, `waiting_dependency`,
`waiting_capacity`, `waiting_owner`) is a correct non-failure outcome
(`failClosed: false`).

## Usage and verification

```sh
node scripts/supervision/supervisor-cli.mjs snapshot.json
cat snapshot.json | node scripts/supervision/supervisor-cli.mjs
node --check scripts/supervision/supervisor.mjs
node --check scripts/supervision/supervisor-cli.mjs
node --test scripts/supervision/supervisor.test.mjs
```

No network, runtime session, board, credential or configuration access is used.

## Traceability and next slice

Existing references only: `#228` (SUP-1 / SUPERVISION-2026-12-24), `#211`, `#179`,
`#458`; `SF-REQ-11.06`, `SF-REQ-11.07`, `SF-REQ-22.02`, `SF-REQ-22.03`,
`SF-REQ-22.04`, `SF-REQ-27.05` (per-runtime independence and no mutual
supervision) and `SF-REQ-09.02`/`SF-REQ-09.03` (recovery/checkpoint semantics).
No new requirement IDs are introduced.

Next adapter slice (not started here): a read-only snapshot builder from
existing runtime/board/checkpoint records, attempt-record persistence from
decision outputs, and separately approved runtime wiring/activation. No
telemetry, polling, daemon or cross-runtime bridge is implied.
