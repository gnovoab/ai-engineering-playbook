# Context Lifecycle Safety — Isolated Implementation Evidence

Durable repository home for the owner-approved smallest viable context-lifecycle
implementation, acceptance scenarios, E4 event validation, and permission-hardening
validation support for issue #196 (and #203 support).

## Status and boundary

- **Approved and implemented in isolation:** bounded compaction interception,
  failed-compaction event containment, prompt idempotency, durable checkpoint
  continuity, exclusive successor ownership, archive/fencing, interrupted-transition
  reconciliation, lost-response recovery, background-worker continuity verification,
  exact-ID launcher/attachment resolution, deterministic safety tests, rollback
  preparation, and E4 native-event prototype/validation.
- **Not activated:** live plugin enablement, persistent shared-runtime/global
  configuration, service reload/restart, and operational rollout remain separately
  gated explicit owner approvals coordinated through the Platform Operator
  (`TOOLING`) for persistent runtime/config/permission changes. No daemon, polling
  service, generic orchestrator, provider migration, credential expansion, or broker
  was introduced.
- **Implementation slices and merge order:** isolated controller/plugin/tests,
  launcher/spike, and evidence/docs are delivered as coherent PR slices linked to
  #196, each based on `origin/main` and each within the documented size budget.
  Code slices #70–#74 must merge before docs slices #75/#76; the docs PRs do not
  deliver the `scripts/context-lifecycle/` paths they reference, so unmerged main
  must not be read as containing those files until #70–#74 land.
- **No board mutation** occurred from this work; board state remains with
  `task-coordinator`.

## Artifact index

| Artifact | Delivering slice | Purpose |
| --- | --- | --- |
| `scripts/context-lifecycle/controller/compaction.mjs`, `plugin/`, `tests/compaction.test.mjs` | #70 | Bounded compaction result, failed-compaction containment, isolated plugin prototype, deterministic tests. |
| `scripts/context-lifecycle/controller/checkpoint.mjs`, `tests/checkpoint.test.mjs` | #71 | Idempotent checkpoint delivery, lost-response recovery, cross-session conflict stop. |
| `scripts/context-lifecycle/controller/reconciliation.mjs`, `tests/reconciliation.test.mjs` | #72 | Ownership fencing, transition reconciliation, CASINO 46-child/background continuity. |
| `scripts/context-lifecycle/controller/events.mjs`, `controller/rollback.mjs`, `tests/events-rollback.test.mjs` | #73 | Native event gate, external-event gap, control classification, rollback plan. |
| `scripts/context-lifecycle/launcher/resolve-session.mjs` | #74 | Read-only exact-session-ID resolver/attachment identity verification (no title-only lookup, no auto-attach mutation). |
| `scripts/context-lifecycle/tests/launcher.test.mjs` | #74 | Deterministic P0-4 resolver tests. |
| `scripts/context-lifecycle/spike/spike-plugin.js` | #74 | Sanitized reproducible S1 isolated spike plugin preserved from the temporary spike. |
| `scripts/context-lifecycle/spike/README.md` | #74 | Isolated spike method, evidence boundaries, and sanitisation notes. |
| `docs/context-lifecycle/s1-s5-acceptance-scenarios.md` | #76 | Durable S1–S5/P0/E4 acceptance scenarios including CASINO and FRAMEWORK incidents. |
| `docs/context-lifecycle/e4-native-event-validation.md` | #76 | Smallest native event-driven mechanism, verified external-event gap, and coordinator procedure. |
| `docs/context-lifecycle/permission-hardening-validation.md` | #76 | Read-only/isolated #203 validation plan, inspected-base facts, bypass analysis, rollback/verification. |
| `docs/context-lifecycle/evidence/` | #75 | Sanitized durable evidence records (no credentials, prompts, or raw provider errors). |

## Verified vs procedural controls

| Control | Classification | Evidence / limitation |
| --- | --- | --- |
| Bounded compaction summary with no provider call | Technically enforced in isolated plugin | Native `compaction` hook proven in OpenCode 2.6.4; returns bounded summary. |
| Failed-compaction event observation and idempotent archive action | Technically enforced in isolated plugin; live activation gated | Public event stream `session.compaction.failed`; default plugin mode is `observe` (no mutation); explicit `contain` archives once. |
| Prompt idempotency and cross-session conflict stop | Technically enforced natively | Stable message ID replay returns original item; cross-session reuse returns 409 conflict. |
| Event-ID deduplication and native event allowlist | Technically enforced in isolated gate | Deterministic event gate tests; unknown/external sources ignored. |
| Exact session-ID resolution | Technically enforced in read-only resolver | Requires `ses_...` exact ID plus title/agent/directory/archived checks; refuses title-only lookup; auto-attach disabled. |
| Proactive threshold checkpoint trigger / safe rotation | Procedural; not implemented/claimed | No safe automatic threshold rotation demonstrated; rotation gate remains coordinator procedure. |
| Context-aware dispatch and bounded callback consolidation | Procedural | Workflow-level bounds; no complete proactive dispatch enforcement or safe veto claimed. |
| Durable checkpoint authoring and ownership rotation gate | Procedural | Existing authoritative evidence via `task-coordinator`; controller only consumes caller-supplied durable state. |
| Background worker continuity verification and attachment execution | Native behavior verified + procedural operation | Server-side background children/results persist across client detach; manual exact-ID attachment verification required. |
| External approval/PR/CI/deployment event authority | Procedural; unsupported natively | No authenticated native OpenCode source without approved MCP/push integration; events never grant scope/permissions. |
| Rollback execution and effective-runtime verification | Procedural | Prepared non-destructive rollback plan; execution requires separately approved change. |

## Explicit limitations and acceptance criteria / future improvement conditions

- **No live activation in this change.** Acceptance criterion for future activation:
  separate owner approval covering exact plugin/config path, effective-runtime
  verification, backup/rollback, and denied-operation validation; no active-session
  disruption.
- **No complete proactive dispatch enforcement.** Only procedural dispatch/callback
  bounds apply. Future condition: demonstrated safe native veto mechanism with
  tests, independent review, and owner approval.
- **No safe automatic threshold rotation.** Rotation remains coordinator-gated with
  inactive parent/children, no pending input/permissions/approvals, authoritative
  state check, identity certainty, and durable checkpoint. Future condition:
  verified threshold/rotation mechanism with deterministic safety evidence.
- **No cross-process ownership lock or new coordination storage.** Ownership fencing
  is in-process/isolated and procedural in operations. Future condition: approved
  durable coordination substrate if ever required.
- **External events have no native authenticated OpenCode source.** Human approval,
  PR merge, CI, deployment, dependency, and Product QA verdict events require
  authoritative external querying through an approved integration; no broker/daemon/
  polling/credential expansion is introduced. Future condition: approved supported
  integration with authentication, idempotency, dedup, and authoritative state
  reconciliation.
- **Compaction-failure probe caution.** Never issue `/compact` as a probe on a
  session with pending input; a spike observed such a probe delivering pending
  input and triggering model execution.
- **Unsafe hooks not claimed.** `experimental.step` and `tool.execute.before` were
  not proven safe for proactive veto/dispatch denial and are not used by the
  isolated implementation.

## Rollback and activation approvals

Rollback plan (`buildRollbackPlan`): disable the isolated plugin/config reference
(separate approved change), preserve archived/fenced predecessor and successor
histories without deletion/rewrite, and resume manual native recovery using
exact-ID session attachment. No force-push, branch deletion, board mutation,
permission change, or session deletion is part of rollback.

Activation requires explicit owner approval for all of the following, with
persistent runtime/configuration/permission changes coordinated through the
Platform Operator (`TOOLING`) per ADR-0007 runtime-change authority, ADR-0008, and
the coordinator role boundaries:

1. Exact isolated plugin path/options and target workspace/profile; plugin not under
   `.opencode/plugins/` until activation is approved.
2. Persistent shared-runtime/global config change scope, backup, and rollback
   procedure, coordinated through `TOOLING` with explicit owner approval.
3. Service reload/restart authorization and no active-session/CASINO disruption
   plan, coordinated through `TOOLING` with explicit owner approval.
4. Effective-runtime verification and denied-operation/containment validation plan.
5. Operational rollout/rollback authority and monitoring/evidence location.

## Verification evidence

- Deterministic tests (delivered by code slices #70–#74, which must merge before
  these docs slices #75/#76): after those slices land, run
  `node --test scripts/context-lifecycle/tests/*.test.mjs`. They cover bounded
  compaction, containment, idempotency, lost response, conflict, ownership,
  reconciliation with 46 CASINO children, background continuity, controls record,
  rollback, E4 native/external events, and exact-ID resolution. Until then this
  docs-only slice records intended evidence and does not claim the paths exist on
  unmerged main.
- Each code slice records its exact test/validator/Markdown-lint results in its own
  PR Decision/Evidence Card; spike evidence is recorded in
  `docs/context-lifecycle/evidence/`.
