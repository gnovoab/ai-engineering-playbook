# P0 #211 Activation Package — Durable Operational Context Lifecycle

**Status:** Decision-ready contingent on the prerequisites below; **not activation-ready today**.
No live plugin/config/service activation, model change, infrastructure or expenditure is
included. This package extends existing #211 work and does not create a new initiative.

## Current position

- Implementation deliverables accepted but not integrated: PR #83 (durable checkpoint
  contract, 24/24 tests, validators pass) and PR #84 (durable checkpoint documentation and
  sanitized FRAMEWORK compaction incident evidence). **#83 must merge before #84.**
- Existing #70–#76 isolated controller/spike/test evidence is on main; R1, R2, R3 and R5
  behavioural blockers remain unimplemented beyond isolated fixtures.
- Confirmed 2026-12-19 FRAMEWORK automatic-compaction failure remains the mandatory
  regression scenario: stale/contradictory compaction summary omitted recent management
  instructions, owner instructions were retained, and no routine intervention-free
  recovery exists yet.
- FRAMEWORK delivery is preserved; no interruption, duplicate dispatch, rotation or
  service action is part of this package.

## Shortest compliant path to the requested capabilities

Order is acyclic: **C0 → R2 → R1a → R1b → R3**, with **R5 parallel** after C0/R4.

| Requested capability | Why it cannot operate today (exact gate) | Shortest compliant slice(s) |
| --- | --- | --- |
| Automatic durable checkpoint creation during real delivery | Only pure validation/serialisation contract (#83) exists; no automatic writer/trigger, no callers supplying authoritative owner-instruction/assignment/result/PR state. | C0 checkpoint/event/ownership contracts; R3 top-level composition with a checkpoint-writer port bound to existing authoritative evidence (no new store); live activation approval + effective-runtime validation. |
| Checkpoint preservation before compaction | No integration of durable checkpoint creation with the native pre-compaction/compaction lifecycle; existing compaction slice is isolated handler prototype only. | C0 checkpoint contract; R2 identity; R3 compaction composition invoking durable checkpoint capture before compaction, fail-closed if checkpoint unavailable; live activation approval + effective-runtime validation. |
| Automatic operational re-grounding after compaction | No event-gated post-compaction trigger or re-grounding composition; only manual TOOLING re-grounding after the confirmed incident. | C0 event/result contracts; R1b event gate (dedup-before-trust, namespaced state, authoritative queries); R3 top-level composition to validate and deliver the durable checkpoint to the same coordinator session using native prompt mechanics; effective-runtime validation + Product QA actual-lifecycle demonstration. |
| Active assignment and child-result reconciliation | Existing reconciliation code is in-process synthetic fixtures only; no live authoritative adapter, no persistence/ownership transition application. | C0 ports; R2 exact session identity/attachment; R1a authoritative state/lease checks and fail-closed reconciliation exceptions; R3 composition; effective-runtime validation. |
| Safe ownership preservation and duplicate execution prevention | R1a ownership/fencing and R1b dedup-before-trust/forged-event gates are fixtures only; no cross-process lock; untrusted events never read/write trusted dedup is not yet composed. | C0 contracts; R2 exact identity; R1a rotation gate; R1b event gate; R3 top-level composition; Security Reviewer approval and denied-operation/effective-runtime tests. |
| Recovery without routine Platform Operator or owner intervention | Not demonstrated. R2 native CLI/TUI attachment and `time.archived`/model/required-identity probes are partly unverified; no automatic attach/recovery path has effective-runtime evidence; Product QA has not observed a real delivery-lifecycle recovery. | R2 probes and fail-closed CLI/attach path; R1/R3 automatic recovery composition; isolated effective-runtime validation; rollback test; Product QA independent actual-delivery demonstration; owner activation approval. |

## Remaining activation gates (precise blockers today)

1. **Integration gates:** PR #83 and #84 independent review and human merge (#83 first);
   new C0/R2/R1a/R1b/R3/R5 slices need the same normal review, integrated candidate and
   main-CI evidence. #83/#84 alone do not prove live behaviour.
2. **Behavioural remediation:** C0 contracts; R2 exact-ID/native probes; R1a ownership
   gate; R1b dedup-before-trust event gate; R3 truthful containment/archive-failure/
   bounded logging/composition; R5 spike sanitisation/replay. No live activation while
   these remain fixture-only.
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
the actual paid OpenCode plan as **OpenCode Go Plus** (owner-confirmed; no plan-tier field
is exposed by the local quota meter; official list price USD 40/month at reconciliation
date). The legacy Level 1/`budget.json` “OpenCode Go (~$10–12/mo)” labels remain separate
mode/budget presets, not the actual subscription ledger designation. Meter values and reset
dates remain quota observations and are not subscription expiry confirmation or billing
proof.
