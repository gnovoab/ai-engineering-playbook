# Durable Operational Checkpoints — #211 Runtime Lifecycle

## Purpose and boundary

This slice adds a pure durable-checkpoint contract and regression fixture for
existing P0 #211 runtime-lifecycle work. It builds on the incident-recovery and
compaction evidence already recorded here.

- **No new storage, daemon, polling loop, network call, orchestrator, or provisioning.**
  Callers persist the validated record in existing authoritative evidence (for example
  `docs/context-lifecycle/evidence/` and issue/tracking records) using the canonical
  existing process.
- **No live activation or configuration change.** No plugin enablement, service
  restart, model change, compaction-config change, or session rotation is included.
- The record does **not** replace coordinator ownership, approved board/PR records, or
  independent review/assurance authority. It preserves operational continuity state
  independently of conversation summaries and compaction output.

## Record contract

`scripts/context-lifecycle/controller/durable-checkpoint.mjs` validates, serialises,
parses and coverage-checks a versioned operational checkpoint. Required state includes:

- approved requirements (`approvedRequirements`);
- retained owner instructions with received time, sender, summary and disposition
  (`ownerInstructions`);
- active assignments with agent, title, status and optional exact child session ID
  (`activeAssignments`);
- specialist results with state, summary, completion time and evidence reference
  (`specialistResults`);
- authoritative PR snapshots with repository, PR number, exact head SHA, base, state,
  required checks and observation time (`prState`);
- dependencies and dependency status (`dependencies`);
- next actions, owner and status (`nextActions`);
- evidence references (`evidenceReferences`).

Validation fail closed when required state is absent or malformed. Coverage checks fail
closed only when the caller supplies all three expected-coverage arrays
(`ownerInstructionReferences`, `approvedRequirementIds`, `activeAssignmentIds`) with
non-empty string entries; missing keys, unknown keys or non-array values reject. The
serialised form is deterministic (canonical key order) and is not derived from a
compaction summary. Stale-summary exclusion in the fixture is verified by fixture
construction, not a runtime guarantee.

## Mandatory regression scenario (confirmed FRAMEWORK compaction failure)

On 2026-12-19 at 23:01:47Z, FRAMEWORK session
`ses_d720d1c09ffezbvBm23NcQ2FKH` completed an automatic compaction
(`reason:auto`, summary model `openrouter/nvidia/nemotron-3.5-lightning:free`;
input 1,297,594 tokens, output 4,823 tokens, 8,803-character summary;
`keepID` seq 6877 at 22:43:55Z). The resulting summary contained contradictory stale
PR states and repeated historical records, and contained none of the recent
management/owner requirement terms (`#192`, `AT-01`/`AT-19`, Self-Management,
Product/Delivery Ownership, Consolidated Requirements, Product Manager,
Delivery Manager, `M1-A`). FRAMEWORK had not reached idle since 22:56:11Z; the
last retained owner instruction timeline and incomplete-dispatch evidence are
preserved in `docs/context-lifecycle/evidence/framework-compaction-incident-2026-12-19.json`.

`scripts/context-lifecycle/tests/durable-checkpoint.test.mjs` uses this failure as a
mandatory regression fixture with synthetic IDs: the durable checkpoint retains recent
owner instructions (including seq 6876 and 6913), a Self-Management requirement, other
requirements, active assignments, specialist results, PR state, dependencies and next
actions while the stale compaction summary text is excluded by fixture construction.
Coverage failure is tested as fail-closed for unmet, missing-key, unknown-key and
non-array coverage expectations.

## Separate attribution evaluation

The incident is treated as multi-factor; changing the model alone is not assumed to
resolve it and no model/config change was made.

| Factor | Observation and assessment |
| --- | --- |
| **Compaction model** | The summary used `openrouter/nvidia/nemotron-3.5-lightning:free` (free tier). Likely contributor to low-fidelity summarisation, but not proven sole cause. |
| **Compression ratio** | ~1.30M input tokens compressed to 4,823 output tokens (8,803-character summary); very lossy for a long, instruction-dense session. |
| **Summarisation instructions/format** | Produced stale/contradictory PR statuses and repeated history while omitting recent owner requirements. Any summary-only format remains lossy. |
| **Checkpoint mechanism** | Durable, validated operational state outside the conversation summary preserves current approvals/assignments/results/PR state/dependencies/actions; this is the primary mitigation and is independent of the model. |

## Acceptance status and limits

- Deterministic tests demonstrate checkpoint validation, canonical serialisation,
  caller-supplied coverage failure and synthetic fixture modelling of stale-summary
  exclusion across modelled delivery lifecycle events; they do not prove live runtime
  recovery.
- **Live no-intervention recovery remains unverified and activation-gated** under
  #211 R1–R4/R5 plus separate owner approval, effective-runtime verification, backup
  and rollback. This slice demonstrates the durable-state contract and regression
  scenario only; it does not claim operational readiness or live automatic recovery.
- Durable operational checkpoints are persisted through existing authoritative evidence
  only; no additional persistent datastore or coordination infrastructure is introduced.
