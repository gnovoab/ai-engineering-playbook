# E4 Native Event-Driven Validation (Isolated)

## Scope and boundary

Documents and prototypes the smallest native-supported event mechanism using
already verified OpenCode 2.6.4 capabilities. No live activation, credential
expansion, persistent configuration change, broker, daemon, polling loop, or
provider migration. The prototype is `NativeEventGate` in the isolated
`scripts/context-lifecycle/controller/events.mjs` code slice linked to #196, with
deterministic fixture tests in the same slice (delivered by #73; merge code slices
from #70–#74 before docs slices #75/#76, as this docs PR does not add those paths).
**Proof scope:** fixture tests dedup by event ID, call an injected `reconcile`,
reject external types, contain handler failure, and never grant authority. They do
not implement authoritative state queries, owner/pending/approval/child checks,
fail-closed gate-plugin composition, dedup-before-trust ordering, or reconcile
exception handling (R1 #211).

## Verified native capabilities

- `ctx.event.subscribe({ types, signal })` runs inside the OpenCode server and
  delivers native public events; the isolated S1 spike observed
  `session.compaction.started`, `session.compaction.failed`, `session.archived`,
  `session.inbox.enqueued`, `session.inbox.delivered`,
  `session.execution.started/succeeded/failed`, and related session events.
- Native session hooks (`compaction`, `context`, `retry`, `prompt`, etc.) are
  in-process interceptors; the `compaction` hook can return a bounded summary result
  and skip the provider call.
- Native prompt admission supports stable message IDs: same-ID replay is idempotent;
  cross-session reuse returns a conflict. This is the transport primitive for
  effective/failure outcomes and checkpoint delivery.
- Archive/fencing and exact session-ID lookup are native HTTP/session operations.
- Events are server-side notifications/reconciliation signals, not an authority
  transport: there is no event-supplied permission, scope, or approval grant.

## Smallest native-supported event mechanism (target contract)

1. Allowlist a small set of native session event types relevant to lifecycle
   containment (`session.compaction.failed`, `session.compaction.started`,
   `session.inbox.enqueued`, `session.inbox.delivered`, `session.archived`,
   `session.execution.failed`, `session.execution.succeeded`).
2. Deduplicate by event ID before any side effect; reject malformed events fail
   closed.
3. Before acting, reconcile against authoritative state (exact session/inbox/
   checkpoint queries) and verify current owner/fence identity. A stale or
   conflicting event is ignored/stopped, not used to auto-steal ownership.
4. Never treat an event as granting scope, permissions, credentials, approval, or
   merge/release authority. Result records always report `grantsAuthority: false`.
5. Bound processing to one action attempt per event; on failure contain/stop and
   record evidence; no retry loop, polling, or broker.
6. When a durable checkpoint must be delivered, use deterministic message ID and
   native idempotency/conflict handling; bounded retry only for idempotent same-ID
   recovery of a lost response.
7. No action without exclusive ownership and no destructive action (no session
   deletion/rewrite); archive/fencing is idempotent.

## Verified gap: external events

The following have **no native authenticated OpenCode event source** without an
approved MCP/push integration:

- human approval/decision events
- PR creation, review, approval, or merge events
- CI check/status completion events
- deployment/release completion events
- external dependency resolution events
- Product QA verdict/acceptance events

Native OpenCode events alone cannot ingest GitHub/CI/deployment/external dependency
state. A plugin must not accept unauthenticated external claims as authority or
trigger scope-permission changes from them. They require authoritative external
state fetched/queried through an existing approved path or a separately approved
supported integration with authentication, deduplication, authoritative state
reconciliation, and failure containment. This validation introduces no broker,
webhook receiver, daemon, polling service, or credential expansion.

## FRAMEWORK / coordinator procedure

1. Treat native session events only as triggers for bounded observation/reconciliation
   in the authorized coordinator/Platform Operator procedure, never as approval.
2. Verify exact session identity, workspace, agent, canonical title, and ownership
   before action; mismatch is a stop condition.
3. For checkpoint/external authority, cite authoritative evidence (issue/PR/CI/SHA
   query via existing approved tools) and deduplicate by condition/checkpoint ID.
4. On failed compaction event: stop issuing work, never retry compaction, preserve
   checkpoint if possible, and follow safe-successor reconciliation only when the
   rotation gate is satisfied; otherwise escalate.
5. Record concise recovery evidence: trigger, event/condition reference, checkpoint,
   prior/successor identities, reconciliation/rollback actions, verification,
   residual risk, next action. No secrets/PII.
6. Do not claim complete proactive dispatch enforcement, safe threshold rotation,
   or live event activation; those remain explicit gaps/separate approvals.

## Evidence

- Deterministic fixture tests (delivered by #73; merge code slices #70–#74 before
  docs): event-gate dedup/injected-reconcile/no-authority fixture; external event
  classification fixture. These are fixture-only proofs, not live event activation
  or full authoritative verification (R1 #211).
- S1 spike evidence: sanitized `docs/context-lifecycle/evidence/s1-capability-spike-2026-12-19.json`.
- Limitations and activation approvals: `docs/context-lifecycle/README.md`.
