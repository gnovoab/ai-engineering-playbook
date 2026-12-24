# Software Factory process assessment and improvement requirements (proposal)

**Status:** Proposal for Business Owner consideration. Draft requirements only; nothing here is implemented, activated or dispatched, and no requirement is approved by being written here (SF-REQ-18.01). It adds no instrumentation, spend, tool or tracker.

**Date:** 2026-12-20 · **Author:** Claude workstream (project-coordinating session) · **Scope set by:** Delivery Manager plan (one deliverable, one independent review round, batched fixes) · **Board record:** to be mirrored by the Task Coordinator under `#179` (this runtime has no board-write path).

**Evidence labels:** Verified, Proxy, Unavailable or Unverified as defined in [metrics](metrics.md). PR counts and cycle times below are GitHub timestamps for the repositories named, read on 2026-12-20; they are activity and latency proxies, not accepted outcomes. Efficiency figures are quoted from [`runtime-evaluation/cross-runtime-resource-efficiency-2026-12-20.md`](runtime-evaluation/cross-runtime-resource-efficiency-2026-12-20.md) and were not re-measured. Claude capacity for this work is provisional (10% five-hour, 1% weekly, refresh failed), so the analysis is bounded to evidence already recorded.

## 1. Scope and limits

Included: PR flow and review cost, change mix, burst concentration, session and context efficiency, accepted-outcome yield, known runtime defects (`D-01`, `#225`), and reconciliation to the register. Excluded as not worth the capacity: any CASINO takeover or redesign (OpenCode continues it; only PR metadata is used), new telemetry or benchmarks, per-stage cost attribution, re-opening governance, security or independent-assurance gates (fixed constraints, not candidates), and comparisons that need spend.

Limits: CASINO internals were not inspected beyond PR metadata; OpenCode session data is the recorded aggregate, not re-read; reviewer independence for this document is limited (same model family as the author, disclosed on the PR). Requirements-quality defects, escaped defects, per-stage cost, business-value yield beyond one outcome and cross-runtime comparability are **Unavailable** and are not estimated.

## 2. Evidence summary

| # | Observation | Value | Label |
| --- | --- | --- | --- |
| E1 | FRAMEWORK PRs | 109 total, 97 merged, 10 open, 2 closed; median open-to-merge 0.4 h, p90 6.8 h; 64 merged under 1 h | Verified (GitHub timestamps; latency proxy) |
| E2 | CASINO PRs | 97 total, 92 merged, 4 open, 1 closed; median 0.6 h, p90 5.1 h; median +603 added lines, p90 +3,967 | Verified (GitHub timestamps; size not normalised for generated code) |
| E3 | Change mix | FRAMEWORK titles: 45 docs, 27 chore, 25 feat, 7 fix. CASINO: 42 feat, 23 docs, 15 fix | Verified (title prefixes; a proxy for work type) |
| E4 | Burst | FRAMEWORK created 26 PRs on 2026-12-19 and 24 on 2026-12-20, against 3 to 20 per earlier day | Verified |
| E5 | Sessions and context | 221 OpenCode sessions in the scorecard period, 138 under the FRAMEWORK tree (137 children); cache-read about 33 times input, about 268 times output; 9 compactions | Verified aggregate per source record, not re-measured |
| E6 | Outcome yield | One explicitly accepted period outcome against 43 PRs opened and 34 owner merges in the period | Verified counts; outcome definition is narrow, so read as a measurement-gap signal, not a value verdict |
| E7 | Review churn | Each push voids SHA-bound approvals. PR #107 alone took five approval rounds and two Request Changes verdicts; the recorded Claude observation needed three rounds for one change; PR #82 and `task-board-web` PR #3 had multiple rounds | Verified for #107 (PR comments); Proxy elsewhere; aggregate review time Unavailable |
| E8 | Interruptions | Permission-prompt defect `D-01`; Claude five-hour exhaustion incident `#225`; protected-path restrictions blocked a clean merge of `main` into a PR branch in this session | Verified as events; counts and durations Unavailable (permission responses are not logged) |
| E9 | Overlapping documents | Five proposal documents landed on 2026-12-20 (PRs #100 to #103 and #105) with overlapping scope, plus a roadmap, delivery plan, executive status and baseline | Verified (files and merge records); overlap judgement is the author's |

## 3. What works and should be kept

- **Small slices with fast review.** Median open-to-merge is under an hour in both repositories, and CASINO merged 92 of 97 PRs. Slice delivery and the size and evidence guards in CASINO (`ci(pr-size)`, evidence guards) appear to support this (Proxy; causation not established).
- **SHA-bound independent review finds real defects.** On PR #107 it caught a trial that contradicted an owner decision, a missed deferral, overstated citations and unmarked evidence before any owner merge (Verified, from the PR comments). Keep it; the fix is to reduce avoidable rounds, not rounds that find defects.
- **Evidence labelling and no-spend discipline.** The Verified/Proxy/Unavailable rule prevented unsupported claims throughout; keep it.
- **One authoritative record per attribute.** GitHub as source of truth and Task Coordinator as sole board writer held under two runtimes.

## 4. Simplification and removal candidates

These need owner approval and none is acted on here.

| ID | Candidate | Evidence | Why it is safe to consider | Governance check |
| --- | --- | --- | --- | --- |
| S-1 | Fold overlapping proposal documents into the register and canon after merge, and retire the proposal copies, instead of keeping parallel documents | E9 | Fewer places to reconcile and keep fresh (SF-REQ-24 freshness) | No gate or role is removed; history stays in git |
| S-2 | Replace per-PR manual cross-runtime mirroring with a per-runtime board-write path once credential decisions allow | Board-write gap recorded in PR #107 section 10 | Removes a permanent manual step the owner has already rejected as a standing model | Needs credential and ADR-0002 decisions that remain outside current approval |
| S-3 | Retire legacy cost presets that disagree with the reconciled plan (`.opencode/budget.json` Go preset versus the owner-confirmed Go Plus record) | Efficiency doc recommendation CR6 | Removes a source of wrong cost labels | Label correction only |
| S-4 | Stop opening a PR per proposal fragment; batch related record updates into one PR per capability where review is unaffected | E4, E7, E9 | Cuts review rounds and burst volume | Reviewer routing and SHA binding unchanged |

Not proposed for removal: any independent review tier, required check, security condition, human merge authority or evidence label.

## 5. Proposed requirements

Proposed IDs are placeholders under SF-REQ-16 until the register assigns them. Priorities are recommendations; sequencing and capacity belong to the Delivery Manager.

### IMP-01 Outcome-based delivery measure (High)

- **Problem and evidence:** The factory reports activity (221 sessions, 43 PRs, 34 merges) but accepted outcomes are rarely recorded (one in the period); cost per accepted outcome is Unavailable (E5, E6).
- **Outcome and value:** The owner and agents see throughput as independently accepted outcomes per capability, so effort is not optimised for volume (SF-REQ-12.02).
- **Reconciliation:** Refines SF-REQ-12.02 and SF-REQ-13.03; uses the three-level ladder (implemented, independently accepted, demonstrated) from PR #107 section 9d.
- **Acceptance criteria:** (1) Each capability in the delivery plan carries its current ladder level with linked evidence. (2) A periodic report states accepted outcomes alongside, never replacing, PR and session counts, each labelled. (3) No target is set on PR, turn or ticket volume. (4) Where cost attribution is Unavailable the report says so.

### IMP-02 Reduce avoidable review rounds without reducing review (High)

- **Problem and evidence:** Pushes void exact-head approvals; PR #107 needed five approval rounds, and the Claude observation recorded three rounds for one change (E7).
- **Outcome and value:** Same review quality, fewer rounds and less capacity spent re-reviewing unchanged material.
- **Reconciliation:** Extends SF-REQ-16.02 (retrospectives) and the efficiency recommendation CR7; relies on the existing clean-merge carry-over rule.
- **Acceptance criteria:** (1) Review rounds per PR and the reason for each round (new defect, stale head, requested change) are recorded in the existing PR record for a sample period. (2) A pre-push checklist by the author is documented and shown in use on a sample of PRs. (3) Median rounds per PR and the share of rounds caused by avoidable staleness are reported with baseline and result; the target is set by the Delivery Manager from the baseline. (4) No Blocker, Critical or High finding is waived to reduce rounds.

### IMP-03 Bound coordination fan-out and context amplification (High)

- **Problem and evidence:** The FRAMEWORK tree holds 138 of 221 sessions (137 children), cache-read is about 33 times input, and setup versus delivery cannot be separated (E5).
- **Outcome and value:** Lower capacity use per accepted outcome and less exposure to quota exhaustion (`#225`).
- **Reconciliation:** Implements recommendations CR2 and CR3 under SF-REQ-27.06 and SF-REQ-27.03; no duplicate row.
- **Acceptance criteria:** (1) A written per-scope fan-out and concurrency budget exists and is followed in a sample period. (2) Handoffs link evidence rather than restating it, checked on a sample. (3) Sessions are tagged setup, coordination or delivery in existing records so the split becomes measurable; no new telemetry is built. (4) Result reported as Verified, Proxy or Unavailable.

### IMP-04 Measure and classify human interventions (High)

- **Problem and evidence:** All 34 merges in the period were owner merges; permission-prompt events are not logged; routine and genuine interventions are not separated (E6, E8).
- **Outcome and value:** The owner can see how often they are needed for genuine governance boundaries versus routine permissions, supporting SF-REQ-27.02 and the human-boundary criteria in PR #107 section 9d.
- **Reconciliation:** Supports SF-REQ-27.02 and HB-AC-4; does not change merge authority.
- **Acceptance criteria:** (1) A short taxonomy separates genuine decision, routine permission, defect-driven interruption and owner-reserved action. (2) Interventions in a sample period are classified from existing records. (3) `D-01` recurrence is tracked using existing records. (4) Merge, release and risk authority stay with the human owner.

### IMP-05 Batch protected-path edits (Medium)

- **Problem and evidence:** Edits to `AGENTS.md`, `agents/**` and `.claude/**` and clean merges of `main` into branches are blocked for agent sessions (E8). Each such change currently needs a separate owner-executed step.
- **Outcome and value:** Fewer interruptions while keeping the protection.
- **Reconciliation:** Related to `D-01` and the Product QA profile wiring in PR #108; no protection is relaxed.
- **Acceptance criteria:** (1) Protected-path changes are listed in one reviewed batch with exact diffs and head SHA. (2) The owner executes the batch once per cycle. (3) No agent session gains write access to protected paths.

### IMP-06 Make proposal and register documents converge (Medium)

- **Problem and evidence:** Overlapping proposals and status documents (E9); freshness duties under SF-REQ-24.
- **Outcome and value:** One current statement per capability, fewer documents to read and review.
- **Reconciliation:** Implements simplification candidates S-1 and S-4; consistent with SF-REQ-24.
- **Acceptance criteria:** (1) Each merged proposal states where its content now lives and what is superseded. (2) A reader can find the current requirement, plan and status for a capability in no more than three documents (baseline, plan, status). (3) No decision record is deleted.

### IMP-07 Capture the origin stage of defects (Medium-Low)

- **Problem and evidence:** Requirements and design defects are Unavailable because findings are not tagged by lifecycle stage of origin.
- **Outcome and value:** Later assessments can show where rework starts.
- **Reconciliation:** Extends SF-REQ-16.02 retrospectives; no new tracker.
- **Acceptance criteria:** (1) Review and retrospective records for a sample period carry an origin-stage tag. (2) The proportion tagged is reported. (3) No review step is added.

### Deferred, not recommended now

- **Empirical model-suitability evaluation (CR4):** needs fixed workloads and consumes the capacity this plan protects; defer until capacity is verified.
- **Cross-runtime performance comparison:** stays inside the existing evaluation, with no new programme.
- **Stakeholder channel and agent record contract:** already covered by PR #107 section 9e and ADR-0010; not duplicated here.

## 6. Reconciliation matrix

| Existing row | Relationship | Proposed handling |
| --- | --- | --- |
| SF-REQ-16.01 | Parent: continuous improvement from observed outcomes, no new assessment programme | Add IMP-01 to IMP-07 as sub-rows or amendments; keep the "no new programme" limit |
| SF-REQ-16.02 | Lightweight retrospectives | Carries IMP-02 and IMP-07 |
| SF-REQ-12.02, 02.04 | Measured improvement, parallel execution | IMP-01 refines 12.02; parallel-lane measures stay in 02.04 |
| SF-REQ-27.06 | Resource-efficiency assessment | IMP-03 implements its recommendations; no duplicate |
| SF-REQ-23, 13.03 | Capacity ledgers, accepted-outcome economics | IMP-01 uses them; label rules unchanged |
| SF-REQ-27.02, 09, 21 | Autonomy, continuity, management by exception | IMP-04 supplies the measurement |
| SF-REQ-24 | Documentation freshness | IMP-06 |

## 7. Owner decisions requested

1. Approve, amend or reject IMP-01 to IMP-07, and S-1 to S-4, as register amendments under SF-REQ-16.01 (registration is not authorisation to implement).
2. Confirm the Delivery Manager sets sequencing and capacity, and that nothing starts before capacity is verified.

## 8. Next steps (no implementation until approved)

OpenCode counterparts may validate the CASINO metrics in section 2 from shared records; the Task Coordinator records this under `#179`; the Delivery Manager sequences against existing commitments and the Claude capacity ledger.
