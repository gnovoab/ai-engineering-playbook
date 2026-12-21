# ADR-0011: Delegated owner decisions by risk class (decision proxy)

- **ID / Title:** `ADR-0011` — Delegated owner decisions by risk class (decision proxy)
- **Status:** `proposed`
- **Date:** 2026-12-20
- **Owner:** Human code owner

> **Proposed, not accepted.** Nothing in this record is approved or in force. Acceptance is the human owner's decision alone. Until the owner accepts it and separately approves the follow-up governance edits listed below, every owner decision continues to need a human owner reply, and no agent may answer any question on the owner's behalf.

## Context

The human owner is the bottleneck. Many pending decisions are mechanical (for example, confirming a default the owner has already chosen many times), yet each one waits for a human reply. The owner wants fewer manual decisions and prefers quality over speed. SF-REQ-27.02 asks that routine steps run without manual stakeholder intervention wherever approved governance permits, while genuine authority, security, merge/release and activation gates still escalate.

Existing authority must not weaken. The human owner merges, releases and accepts risk ([ADR-0007](0007-consolidated-platform-architecture.md), [ADR-0008](0008-organisational-roles-and-operating-model.md), [`workflows/pr-review-loop.md`](../../workflows/pr-review-loop.md)). `project-coordinator` keeps exclusive dispatch, `task-coordinator` stays the sole board operator ([ADR-0003](0003-task-management-option-d-governance.md)), and SF-REQ-18.01 requires that approval is never inferred. SF-REQ-11.07 and SF-REQ-22.04 prohibit cross-runtime communication, delegation and orchestration.

On 2026-12-20 the owner asked for this record to be authored as a proposed ADR in a PR only. The owner chose to extend the existing Human Assurance Reviewer (HAR) with an R1 mode rather than add a new role, and set the rule that the HAR never answers R1 for an item it has itself assured.

## Decision (proposed)

Everything in this section is proposed. None of it is approved or in force.

1. **Risk classes.**
   - **R1 (mechanical, reversible):** a question that exactly matches a rule in the owner-approved R1 rule catalogue (item 2) and whose resulting action can be fully reversed.
   - **R2 (limited-blast-radius judgement):** a question that needs judgement but has a bounded, reversible effect. The proxy may only propose an answer. The owner decides.
   - **R3 (owner-only):** the proxy only prepares options and a recommendation, formatted as a DECISION REQUIRED report (SF-REQ-21.01). The owner decides.
   - Classification fails closed. If no catalogue rule matches, the item is R2 or R3. If there is doubt between classes, the higher class applies. If there is any doubt about the answer, the item escalates to the owner.

2. **Owner-approved R1 rule catalogue.** The proxy only applies rules from an R1 rule catalogue that the owner has approved. Each version of the catalogue carries a version and a canonical SHA-256 digest. Each rule has a stable rule ID, a precise match condition, the permitted answer, the reversal steps and an expiry. The proxy never creates, widens, interprets beyond its text, or extends an R1 rule. Only the owner adds, changes or removes rules, and each change produces a new catalogue version and digest. An expired catalogue or rule matches nothing.

3. **Recording path and the reserved token.** The proxy is read-only and non-coordinating. It returns its answer to `project-coordinator`. `task-coordinator` records the answer on the authoritative issue as an append-only comment that starts with the reserved token `PROXY DECISION` and carries the canonical record digest (item 6). No other record type may use that token. A `PROXY DECISION` record is never owner approval. It never counts as owner approval, owner consent or owner authorisation under any governance text, workflow, permission rule, harness or runtime prompt, pilot record (including the delegated merge pilot in `workflows/pr-review-loop.md`), or agent instruction. Where an existing rule requires owner approval, a proxy record does not satisfy it.

4. **Second reviewer from a different model family, in the same runtime.** An R1 answer takes effect only if a second reviewer independently agrees with the class, the matched rule and the answer. The second reviewer must belong to a different model family from the proxy. It must run in the same runtime as the proxy, using only existing configured and funded capacity. If no different-family reviewer is available in that runtime, R1 delegation is unavailable for that item and the item escalates as R2. There is no cross-runtime approval (SF-REQ-11.07, SF-REQ-22.04), no same-family fallback, and no new provider, subscription, credential or spend. The record states the provider, model and session for both the proxy and the second reviewer. Disagreement or doubt from either one escalates to the owner.

5. **R3 is always owner-only.** R3 always includes:
   - any merge, including execution under the delegated merge pilot, and any change to a merge, review or approval record;
   - any release, deployment, activation, enablement of a runtime, mode or capability, or go-live;
   - any spend, plan, subscription, provider, model routing or quota change;
   - any credential, token, permission, sandbox, hook or security change, exception, waiver or risk acceptance;
   - any governance change, including AGENTS.md, role files, workflows, shims, validators, ADR acceptance and changes to this R1 catalogue;
   - any override, waiver or downgrade of a review finding, required check, CI or security gate, or SHA-bound verdict;
   - any board schema, field, option or view change, and any priority, scope, acceptance or direction choice;
   - any public, external, customer-facing, legal or irreversible action, including deleting comments, branches, records or data;
   - any action involving secrets, credentials, personal data or private-board content leaving its existing boundary;
   - any action that reverses, reinterprets or conflicts with an earlier owner decision;
   - any cross-runtime or cross-repository effect;
   - any decision about the proxy itself: its activation, classes, trial results, catalogue or suspension.

   **Catch-all:** anything an existing rule reserves to the owner is R3, unless this ADR names that sentence and amends it. This ADR names and amends no such sentence.

6. **Audit record.** Every proxy answer of any class is recorded on the authoritative issue. The record contains:
   - a stable decision identity (issue, condition identity per the existing `pending` interface, and a decision ID that is never reused);
   - the question as asked, the class, and the reasons for the classification;
   - the matched rule ID, catalogue version and catalogue digest (R1), or "no rule matched" (R2/R3);
   - the answer or recommendation, its rationale and the evidence links;
   - the exact commit SHA or artefact digest the answer is bound to;
   - the proxy's provider, model, session and verdict;
   - the second reviewer's provider, model, session and verdict (R1);
   - the actions that rely on the answer, and the reversal steps for each;
   - the expiry of the answer;
   - an owner-overrule field. The owner may overrule any proxy answer at any time. An overrule is recorded as a new append-only record that supersedes the proxy record by decision ID;
   - the label "answered by proxy" and the reserved `PROXY DECISION` token;
   - the canonical SHA-256 digest of the record.

   Records never contain secrets, credentials, tokens or personal data. Every R1 action must be reversible by its recorded reversal steps. A change to the bound SHA or digest invalidates the answer.

7. **Gated activation through a shadow trial.**
   - **Shadow mode first.** The proxy only proposes. Its proposals are sealed: each is recorded with its digest before the owner answers, and is not shown to the owner until the owner has answered.
   - **Scoring.** The owner, or a scorer working from the owner's recorded answers, scores class agreement and answer agreement separately.
   - **Count-based minimum (proposal only).** A class can go live only after a minimum number of scored decisions in that class. The owner sets the number. This ADR proposes no binding value.
   - **Suspension.** One R3 item classified as R1 suspends R1 delegation for every class until the owner re-approves it. This rule applies during the shadow trial and continues to apply after any go-live. Other errors, such as a wrong R1 answer or an owner overrule, are reported to the owner, who decides whether to suspend the affected rule or class.
   - **Evidence labels.** Results use the Verified, Proxy or Unavailable labels from [`docs/metrics.md`](../metrics.md). In that document, "Proxy" is an evidence label and is unrelated to the decision proxy role.
   - **Event-triggered only.** The trial and live operation run only when items appear in the existing `pending` queue. There is no poller, daemon, scheduler, artificial workload or synthetic decision.
   - **Per-class enablement.** The owner enables each class separately, after the trial, as an R3 decision.

8. **Realised as an R1 mode of the Human Assurance Reviewer.** The proxy is not a new role. It is a separately enabled R1 mode of the HAR. The HAR stays read-only, non-coordinating and advisory, and its existing verdicts and boundaries are unchanged. In R1 mode the HAR must not answer R1 for any item it has itself assured, reviewed, authored, coordinated or specified, or any item that depends on such an item. In those cases it declares the conflict and the item escalates. The mode adds no dispatch, board or PR write, merge or approval authority.

9. **Follow-up governance edits are not part of this PR.** If the owner accepts this ADR, adoption would still need the edits below. Each one needs its own separate owner approval and normal review, and none is made here:
   - `agents/04-verify/human-assurance-reviewer.md`: the R1 mode, the self-assurance exclusion, and the proxy output format.
   - `AGENTS.md`: the roster row, reviewer routing and source-of-truth text for `PROXY DECISION` records.
   - Native shims for the HAR in `.claude/agents/`, `.opencode/agents/` and `.cursor/agents/`.
   - Validators (`scripts/validate-agents.sh`, `scripts/validate-workflows.sh`) and workflow contract sidecars for the reserved token and the R3 list.
   - `workflows/engineering-lifecycle.md` and `workflows/pr-review-loop.md`: the statement that a proxy record is never owner approval.
   - `agents/meta/project-coordinator.md`: the `pending` command section, to show proxy answers and their overrule path.
   - `agents/meta/task-coordinator.md`: the recording format.
   - A requirements register row in `docs/software-factory-requirements-baseline.md`.
   - Resolution of the Owner-field option gap (SF-REQ-20.02), so that proxy-answered items can be attributed correctly on the board.
   - The initial R1 rule catalogue, approved by the owner as its own record.

## Alternatives considered

- **Status quo with a better `pending` digest:** keep every decision with the owner and batch mechanical questions into one consolidated, pre-filled digest with recommended defaults, so that the owner answers many at once. This adds no new authority and no misclassification risk, and it is the fallback if this ADR is not accepted. It was not chosen because it still needs a human reply per decision and does not reduce interruptions as far as the owner asked. It can still be adopted alongside this ADR.
- **A new dedicated decision-proxy role:** gives the clearest separation of duties. The owner rejected it on 2026-12-20 in favour of extending the HAR. A new role would add a roster entry, shims, a validator surface and a routing path for capability the HAR already largely has (owner-intent mapping, digest-bound verdicts, model-family disclosure).
- **Same-family or cross-runtime second reviewer:** rejected. A same-family reviewer gives weaker independence. A cross-runtime reviewer breaks SF-REQ-11.07 and SF-REQ-22.04.
- **Letting the proxy infer R1 rules from past owner answers:** rejected. It would create authority without owner approval, and SF-REQ-18.01 does not allow approval to be inferred.

## Consequences

- **Positive:** fewer owner interruptions for truly mechanical items, a complete per-decision audit trail, and quality held by the fixed catalogue, the second-family check, the sealed shadow trial and the owner's veto. The design reuses the existing `pending` queue, issue comments and HAR, and adds no infrastructure.
- **Negative:** a new mode and a new review step for each R1 item. More reviewer capacity is used for each delegated answer. Some R1 items will escalate anyway when no different-family reviewer is available in the runtime. Maintaining the catalogue is owner work.
- **Main risk:** an R3 item misclassified as R1. Mitigations: a fixed, owner-approved catalogue, fail-closed classification, an explicit R3 list and catch-all, a second-family check, and owner sampling of the digest. Suspension (item 7): one R3 item classified as R1 suspends R1 delegation for every class until the owner re-approves it, during the shadow trial and after any go-live. Other errors, such as a wrong R1 answer or an owner overrule, are reported to the owner, who decides whether to suspend the affected rule or class.
- **Secondary risk:** a proxy record treated as owner approval by some other rule or prompt. Mitigations: the reserved token, the explicit never-approval rule, and the follow-up validator edits.
- **Reversibility:** fully reversible. The owner can suspend any class or the whole mode at any time. Each R1 action carries its own reversal steps.
- **Not changed:** human merge, release and risk authority, SHA-bound review, CI and security gates, the delegated merge pilot's own owner-approval requirement, the sole board operator, and the no-daemon, no-poller and no-cross-runtime constraints.

## Open questions for the owner

1. **Catalogue expiry:** what default expiry should catalogue versions and individual rules have, and should renewal be explicit?
2. **Runtime for the different family:** which runtime has a different model family available as the second reviewer within existing funding? If none does, R1 delegation stays unavailable.
3. **Is R2 needed?** R2 only proposes, so it could be merged into R3 to keep the model simpler.
4. **Repository scope:** framework repository only at first, or also `projects/` and `stations/` repositories?
5. **Numeric trial minimum:** the count of scored shadow decisions required for each class before enablement, and whether any R1 examples are pre-approved for the trial.

## Links

- Board issue and PR: board issue [gnovoab/ai-task-board#253](https://github.com/gnovoab/ai-task-board/issues/253); PR: this pull request.
- Related ADRs: [ADR-0003](0003-task-management-option-d-governance.md), [ADR-0007](0007-consolidated-platform-architecture.md), [ADR-0008](0008-organisational-roles-and-operating-model.md).
- Related requirements: SF-REQ-27.02, SF-REQ-21.01, SF-REQ-18.01, SF-REQ-11.07, SF-REQ-22.04, SF-REQ-20.02 ([register](../software-factory-requirements-baseline.md)).
- Related procedures: [`workflows/pr-review-loop.md`](../../workflows/pr-review-loop.md) "Pilot — Delegated Capability Merge Execution" (a bounded merge pilot, unchanged by this ADR); [`agents/04-verify/human-assurance-reviewer.md`](../../agents/04-verify/human-assurance-reviewer.md); [`docs/metrics.md`](../metrics.md).

## Supersession

- Supersedes: none.
- Superseded by: none.
