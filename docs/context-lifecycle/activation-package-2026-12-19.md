# P0 #211 Activation Package — Durable Operational Context Lifecycle

**Status:** Decision-ready contingent on the prerequisites below; **not activation-ready today**.
No live plugin/config/service activation, model change, infrastructure or expenditure is
included. This package extends existing #211 work and does not create a new initiative.

## Current position

- Implementation deliverables delivered, awaiting independent review and human merge:
  PR #83 (durable operational checkpoint contract
  `scripts/context-lifecycle/controller/durable-checkpoint.mjs`), PR #84 (durable
  checkpoint documentation and sanitized FRAMEWORK compaction incident evidence), and
  open PR #87 (C0 pure shared contracts `scripts/context-lifecycle/contracts/core.mjs`).
  Test/validator counts are branch-specific evidence bound to each PR card at its
  reviewed head (`node --test` 24/24 reported at PR #83 head `071889b`; 25/25 reported at
  PR #87 head `32745ee`), not a property of this docs slice; the requirements register
  records open PRs #83–#87 evidence as not yet accepted
  (`docs/software-factory-requirements-baseline.md:406`). **#83 must merge before #84.**
- Existing #70–#76 isolated controller/spike/test evidence is on main. **All #211 R1–R6
  activation blockers remain open** (mapping below); R1, R2, R3 and R5 behavioural work
  remains unimplemented beyond isolated fixtures, and R4/R6 are evidence/metadata gates
  not closed by this package.
- Confirmed 2026-12-19 FRAMEWORK automatic-compaction failure remains the mandatory
  regression scenario: stale/contradictory compaction summary omitted recent management
  instructions, owner instructions were retained, and no routine intervention-free
  recovery exists yet.
- FRAMEWORK delivery is preserved; no interruption, duplicate dispatch, rotation or
  service action is part of this package.

## #211 activation-blocker mapping (all remain open)

R1–R6 remain open activation blockers until evidenced; none is closed or dispositioned
by this package. R1 is split into ownership/fencing (R1a) and the event gate (R1b).

| Blocker | Scope | Current status |
| --- | --- | --- |
| R1a ownership/fencing and rotation gate | Pending-approval/active-child/authoritative-state and lease checks, fail-closed reconciliation exception handling, ownership rotation gate. | Fixtures only; needs R2 identity and R3 composition. |
| R1b event gate | Dedup-before-trust ordering, untrusted events never read/write trusted dedup state, namespaced state, authoritative queries, gate-plugin composition. | Fixtures only. |
| R2 exact-ID/native probes | Native `time.archived`/model/required-identity checks, CLI options/timeouts/abort, full P0-4 exact-ID attachment and reconnect probes. | Partly unverified assumptions; resolver is a partial fixture. |
| R3 containment/composition | Containment state truthfulness, observe/archive-failure semantics, resource bounds/logging, top-level composition of C0 contracts and R1a/R1b/R2 ports in one importing layer. | Isolated plugin prototype and fixtures only. |
| R4 CI/test-evidence honesty | Root workflow test step added in #74; full-suite evidence only after #70–#74 merge; PR evidence bound to reviewed head, never static or cross-branch counts. | Open process gate; applies to every slice. |
| R5 spike sanitisation/replay | Spike sanitisation/`SPIKE_LOG` validation, deterministic replay, synthetic-ID/newline encoding hardening; stored evidence sanitized manually; replay not rerun. | Open; spike plugin input handling unhardened. |
| R6 metadata/carry-over accuracy | Merge/admin metadata and carry-over accuracy, PR decision/evidence cards and branch metadata. | Open; this package fixes its own references without changing merge authority. |

## Shortest compliant path to the requested capabilities

Order is acyclic: **C0 → R2 → R1a → R1b → R3**, with **R5 parallel** after C0; R4
CI/test-evidence honesty and R6 metadata/carry-over accuracy apply to every slice. C0 is
the open pure shared-contract slice (`scripts/context-lifecycle/contracts/core.mjs`,
PR #87); the durable checkpoint contract is PR #83, not part of C0.

| Requested capability | Why it cannot operate today (exact gate) | Shortest compliant slice(s) |
| --- | --- | --- |
| Automatic durable checkpoint creation during real delivery | Only durable checkpoint validation/serialisation contract (PR #83, `scripts/context-lifecycle/controller/durable-checkpoint.mjs`) exists; no automatic writer/trigger, no callers supplying authoritative owner-instruction/assignment/result/PR state. | Existing durable checkpoint contract (PR #83), C0 pure shared contracts (PR #87), and R3 top-level composition with a checkpoint-writer port bound to existing authoritative evidence (no new store); live activation approval + effective-runtime validation. |
| Checkpoint preservation before compaction | No integration of durable checkpoint creation with the native pre-compaction/compaction lifecycle; existing compaction slice is isolated handler prototype only. | C0 pure contracts (PR #87) and #83 durable checkpoint contract (C0 adds no checkpoint contract); R2 identity; R3 compaction composition invoking durable checkpoint capture before compaction, fail-closed if checkpoint unavailable; live activation approval + effective-runtime validation. |
| Automatic operational re-grounding after compaction | No event-gated post-compaction trigger or re-grounding composition; only manual TOOLING re-grounding after the confirmed incident. | C0 pure shared event/result contracts; R1b event gate (dedup-before-trust, namespaced state, authoritative queries); R3 top-level composition to validate and deliver the durable checkpoint to the same coordinator session using native prompt mechanics; effective-runtime validation + Product QA actual-lifecycle demonstration. |
| Active assignment and child-result reconciliation | Existing reconciliation code is in-process synthetic fixtures only; no live authoritative adapter, no persistence/ownership transition application. | C0 ports; R2 exact session identity/attachment; R1a authoritative state/lease checks and fail-closed reconciliation exceptions; R3 composition; effective-runtime validation. |
| Safe ownership preservation and duplicate execution prevention | R1a ownership/fencing and R1b dedup-before-trust/forged-event gates are fixtures only; no cross-process lock; untrusted events never read/write trusted dedup is not yet composed. | C0 contracts; R2 exact identity; R1a rotation gate; R1b event gate; R3 top-level composition; Security Reviewer approval and denied-operation/effective-runtime tests. |
| Recovery without routine Platform Operator or owner intervention | Not demonstrated. R2 native CLI/TUI attachment and `time.archived`/model/required-identity probes are partly unverified; no automatic attach/recovery path has effective-runtime evidence; Product QA has not observed a real delivery-lifecycle recovery. | R2 probes and fail-closed CLI/attach path; R1/R3 automatic recovery composition; isolated effective-runtime validation; rollback test; Product QA independent actual-delivery demonstration; owner activation approval. |

## Remaining activation gates (precise blockers today)

1. **Integration gates:** PR #83, #84 and #87 independent review and human merge
   (#83 first); new C0/R2/R1a/R1b/R3/R5 slices need the same normal review, integrated
   candidate and main-CI evidence. #83/#84/#87 alone do not prove live behaviour.
2. **Behavioural remediation (#211 R1–R6, all open):** C0 pure contracts; R2
   exact-ID/native probes; R1a ownership/rotation gate; R1b dedup-before-trust event
   gate; R3 truthful containment/archive-failure/bounded logging/composition; R4
   CI/test-evidence honesty; R5 spike sanitisation/replay; R6 metadata/carry-over
   accuracy. No live activation while any of these remain fixture-only or unevidenced;
   none is closed by this package.
3. **Security and review:** fresh independent SHA-bound reviews; **Security Reviewer
   approval** for any live-capability change; Principal Developer review where high-risk/CI
   paths apply.
4. **Effective-runtime and rollback readiness:** no effective-runtime validation of
   automatic checkpoint creation, pre-compaction preservation, post-compaction recovery,
   child reconciliation or denied operations; rollback is still plan/fixture only, with
   no verified disablement execution.
5. **Product QA actual demonstration:** required separately from synthetic contract tests;
   not yet performed.
6. **Owner activation decision:** explicit owner approval for persistent runtime/config/
   plugin activation, target path/profile, backup and active-session non-interruption plan;
   no approval exists today.

## Effective-runtime validation and rollback plan (prioritised)

1. **Isolated validation environment first:** temporary HOME/config/DB/workspace/port and
   isolated plugin path (as in the S1 spike), shared runtime untouched. Validate in observe
   mode, then controlled contain mode only after Security approval.
2. **Scenario matrix:** fresh checkpoint written from authoritative state; compaction
   preserves it; re-grounding delivers the exact same retained state to the same session;
   stale/contradictory summary excluded; active child result reconciliation; duplicate/
   forged event and stale-owner stop with zero mutation; missing/unavailable authoritative
   state and reconcile exception fail closed; bounded retention/no secret logging.
3. **Rollback readiness:** before activation, verify isolated disablement of the plugin,
   restoration of backed-up configuration, unchanged session identities/history, no
   pending work loss, denied-operation verification, and evidence recording. No force
   reset, history rewrite, service restart without approval, or new storage.
4. **Activation sequencing:** merge remediations → effective-runtime validation evidence
   green → rollback evidence green → Security approval → Product QA actual-lifecycle
   demonstration → explicit owner activation decision. Until then, no operational
   readiness or live-activation claim.

## Product QA independent actual-delivery acceptance

Product QA must independently observe and bind evidence from an actual delivery lifecycle
event on the OpenCode runtime (not a synthetic fixture): durable checkpoint content
present before compaction including approved requirements, retained owner instructions,
active assignments, specialist results, PR state, dependencies and next actions; compaction
event identity here; same-session re-grounding after compaction using preserved state;
reconciled child results and no duplicate dispatch/ownership change; no routine Platform
Operator or owner intervention; rollback/disablement verified if exercised; and quota/
recovery overhead recorded separately from subscription meters. Evidence must be
sanitised and stored in the existing authoritative evidence location.

## Runtime economics ledger reconciliation

The AI subscription ledger in [`docs/metrics.md`](../metrics.md) is corrected to identify
the actual paid OpenCode plan as **OpenCode Go Plus** (owner-confirmed plan designation;
no plan-tier field is exposed by the local quota meter; reported list price USD 40/month
at the 2026-12-19 reconciliation, owner-reported and not verified billing evidence). The
legacy Level 1/`budget.json` “OpenCode Go (~$10–12/mo)” labels remain separate
mode/budget presets, not the actual subscription ledger designation. Meter values and reset
dates remain quota observations and are not subscription expiry confirmation or billing
proof.
