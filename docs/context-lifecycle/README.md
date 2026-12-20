# Context Lifecycle Safety — Isolated Implementation Evidence

Durable repository home for the owner-approved smallest viable context-lifecycle
implementation, acceptance scenarios, E4 event validation, and permission-hardening
validation support for issue #196 (and #203 support).

## Status and boundary

- **Implemented in isolation with disclosed limitations (not final merge approval):**
  bounded compaction prototype, failed-compaction containment fixture, prompt
  idempotency helper, checkpoint delivery helper, in-process ownership/reconciliation
  plan fixtures, lost-response helper, exact-ID resolver fixture, control/rollback
  plan fixtures, and E4 event-gate fixture. These are isolated code and injected-fake
  tests, not live runtime, native attachment, or effective-rollback verification.
  Remaining activation blockers R1–R6 are tracked in
  [gnovoab/ai-task-board#211](https://github.com/gnovoab/ai-task-board/issues/211).
- **Not activated:** live plugin enablement, persistent shared-runtime/global
  configuration, service reload/restart, and operational rollout remain separately
  gated explicit owner approvals coordinated through the Platform Operator
  (`TOOLING`) for persistent runtime/config/permission changes. No daemon, polling
  service, generic orchestrator, provider migration, credential expansion, or broker
  was introduced.
- **Implementation slices and merge order:** isolated controller/plugin/tests,
  launcher/spike, evidence/docs and durable-checkpoint contract slices are delivered
  as coherent PR slices linked to #196/#211, each based on `origin/main` and each
  within the documented size budget. Code slices #70–#74 must merge before docs slices
  #75/#76; code slice #83 must merge before docs slice #84, which references its
  module path. The docs PRs do not deliver the `scripts/context-lifecycle/` paths they
  reference, so unmerged main must not be read as containing those files until the
  corresponding code slices land.
- **Evidence/CI scope:** tests use synthetic IDs and injected fakes/fixtures; CI
  executes the context-lifecycle suite from PR #74's root workflow step. Full
  24-test evidence (20 existing + 4 durable-checkpoint tests across six files) is
  valid only after code slices #70–#74 and #83 merge; standalone #74 runs only its
  launcher test. No live activation or operational-readiness claim.
- **No board mutation** occurred from this work; board state remains with
  `task-coordinator`.

## Artifact index

| Artifact | Delivering slice | Purpose |
| --- | --- | --- |
| `scripts/context-lifecycle/controller/compaction.mjs`, `plugin/`, `tests/compaction.test.mjs` | #70 | Bounded compaction result, failed-compaction containment, isolated plugin prototype, deterministic tests. |
| `scripts/context-lifecycle/controller/checkpoint.mjs`, `tests/checkpoint.test.mjs` | #71 | Checkpoint delivery/message-ID/conflict helpers with injected-fake-transport fixtures; no live native transport test. |
| `scripts/context-lifecycle/controller/reconciliation.mjs`, `tests/reconciliation.test.mjs` | #72 | In-process ownership ledger and reconciliation plan fixtures (synthetic 46-child IDs/background metadata; not live recovery/continuity verification). |
| `scripts/context-lifecycle/controller/events.mjs`, `controller/rollback.mjs`, `tests/events-rollback.test.mjs` | #73 | Event-gate fixture, external-event gap, control classification, non-destructive rollback plan (not effective disablement/execution). |
| `scripts/context-lifecycle/contracts/core.mjs`, `tests/contracts.test.mjs` | #87 (tracking #211) | C0 pure shared contracts: typed result variants, exact session-identity comparison, event trust/dedup namespaces, gate decisions with `grantsAuthority:false`, rotation allow/stop shapes; fixture tests only, no live activation. |
| `scripts/context-lifecycle/launcher/resolve-session.mjs` | #74 | Partial read-only exact-ID resolver fixture (no title-only lookup; does not verify native attachment, `time.archived`, model, or required checks). |
| `scripts/context-lifecycle/tests/launcher.test.mjs` | #74 | Deterministic P0-4 partial resolver fixture test; root CI test/syntax step also delivered by #74. |
| `scripts/context-lifecycle/spike/spike-plugin.js` | #74 | Sanitized reproducible S1 isolated spike plugin preserved from the temporary spike. |
| `scripts/context-lifecycle/spike/README.md` | #74 | Isolated spike method, evidence boundaries, and sanitisation notes. |
| `docs/context-lifecycle/s1-s5-acceptance-scenarios.md` | #76 | Durable S1–S5/P0/E4 acceptance scenarios including CASINO and FRAMEWORK incidents. |
| `docs/context-lifecycle/e4-native-event-validation.md` | #76 | Smallest native event-driven mechanism, verified external-event gap, and coordinator procedure. |
| `docs/context-lifecycle/permission-hardening-validation.md` | #76 | Read-only/isolated #203 validation plan, inspected-base facts, bypass analysis, rollback/verification. |
| `docs/context-lifecycle/evidence/` | #75 | Sanitized durable evidence records (no credentials, raw prompt excerpts, personal filesystem paths, or raw provider errors; compaction summary output retention is documented in the incident record). |
| `scripts/context-lifecycle/controller/durable-checkpoint.mjs`, `tests/durable-checkpoint.test.mjs` | #211 | Durable operational checkpoint validation/serialisation and mandatory FRAMEWORK compaction-failure regression fixture; pure contract, no live activation. |
| `docs/context-lifecycle/durable-operational-checkpoint.md` | #211 | Durable checkpoint contract, separate compaction-factor attribution evaluation and acceptance limits. |
| `docs/context-lifecycle/evidence/framework-compaction-incident-2026-12-19.json` | #211 | Durable sanitized FRAMEWORK compaction incident evidence, missing requirements, contradictory state, incomplete dispatch and capacity snapshot. |

## Verified vs procedural controls

| Control | Classification | Evidence / limitation |
| --- | --- | --- |
| Bounded compaction summary with no provider call | Technically enforced in isolated plugin | Native `compaction` hook proven in OpenCode 2.6.4; returns bounded summary. |
| Failed-compaction event observation and archive attempt | Isolated plugin fixture; live activation gated | Public event stream observed in S1; default `observe` performs no mutation; `contain` calls fake-adapter archive once. Observe/archive-state truthfulness, archive failure handling, resource bounds/logging unverified (R3 #211). |
| Prompt idempotency and cross-session conflict stop | Native behavior verified in S1 spike; delivery helper fixture | Stable message-ID replay/409 proven in S1; helper tests use injected fake transport, not live native conflict. |
| Event-ID deduplication and native event allowlist | Isolated gate fixture only | Fixture dedups by event ID and rejects unknown/external types; no fail-closed gate composition or dedup-before-trust ordering (R1 #211). |
| Exact session-ID resolution | Partial fixture only (R2 #211) | Validates exact `ses_...` ID/title/agent/directory and optional archived boolean; refuses title-only; auto-attach disabled. Does not verify `time.archived`, model, required checks, native attachment, CLI options/timeout. |
| Proactive threshold checkpoint trigger / safe rotation | Procedural; not implemented/claimed | No safe automatic threshold rotation demonstrated; rotation gate remains coordinator procedure. |
| Context-aware dispatch and bounded callback consolidation | Procedural | Workflow-level bounds; no complete proactive dispatch enforcement or safe veto claimed. |
| Durable checkpoint authoring and ownership rotation gate | Pure checkpoint contract/fixture; rotation procedural and live activation gated | Durable operational checkpoint validation, serialisation and caller-supplied coverage checks added for #211; persistence remains in existing authoritative evidence and no live controller/storage/rotation activation is claimed. |
| Background worker continuity | Incident evidence + reconciliation-plan fixture only | FRAMEWORK detach incident records server-side continuation; fixture only suppresses checkpoint redelivery when metadata says delivered; no controlled live continuity test. |
| External approval/PR/CI/deployment event authority | Procedural; unsupported natively | No authenticated native OpenCode source without approved MCP/push integration; fixture ignores external claims; events never grant scope/permissions. |
| Rollback execution and effective-runtime verification | Plan fixture only | `buildRollbackPlan` declares non-destructive steps; effective plugin disablement/rollback execution/verification not tested; requires separate approved change. |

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
- **Remaining activation blockers #211 (deferred, not fixed here):**
  - R1 ownership/pending-approval/active-child/authoritative-state verification,
    fail-closed event gate, reconciliation exception handling, dedup-before-trust,
    gate-plugin composition.
  - R2 native `time.archived`/model/required-identity checks, CLI options/timeouts,
    full P0-4 attachment verification.
  - R3 containment state truthfulness, observe/archive-failure semantics, resource
    bounds/logging.
  - R4 CI/test-evidence honesty: root workflow step added in #74; full suite evidence
    only after #70–#74 merge.
  - R5 spike sanitisation/`SPIKE_LOG` validation, deterministic replay, synthetic-ID
    and newline encoding hardening; stored evidence is sanitized manually, spike
    plugin input handling remains unhardened and replay was not rerun here.
  - R6 merge/admin metadata/carry-over accuracy; this pass corrects slice metadata
    without changing merge authority.

## Rollback and activation approvals

Rollback plan fixture (`buildRollbackPlan`): declares disable-plugin/config
(separate approved change), preserve-session IDs, and manual native recovery steps.
It does **not** execute effective disablement or rollback verification; those
require separately approved operational changes.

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

- Fixture/helper tests (delivered by code slices #70–#74 and #83, which must merge
  before their docs slices #75/#76 and #84; 24 tests total after all slices): run
  `node --test scripts/context-lifecycle/tests/*.test.mjs`. Names state proof scope:
  bounded compaction fixture, containment fake adapter, checkpoint fake transport,
  in-process ownership/reconciliation plan fixtures, event-gate fixture, rollback
  plan fixture, partial exact-ID resolver fixture, and durable operational checkpoint
  validation/coverage/mandatory compaction regression fixture. No live
  activation/runtime assurance is claimed.
- Each code slice records its exact test/validator/Markdown-lint results in its own
  PR Decision/Evidence Card; spike evidence is recorded in
  `docs/context-lifecycle/evidence/` and remains historical/sanitized, not rerun
  replay verification.
