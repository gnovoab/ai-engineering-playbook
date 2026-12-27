# ADR-0015: Change size judged by reviewability, not line count

- **ID / Title:** `ADR-0015` — Change size judged by reviewability, not line count
- **Status:** `accepted` (approved by the Business Owner on 2026-12-27)
- **Date:** 2026-12-27
- **Owner:** Human code owner

## Context

[ADR-0005](0005-governance-prevention-g1-g6.md) G5 kept a default slice budget of about 400 changed production lines and required code-owner approval to exceed it. Any fixed line count is arbitrary: a large mechanical change can be easy to review, while a few lines of concurrency or permission logic can be hard. A limit can also split a coherent change into parts that are harder to assess separately, and it sends routine decisions to the owner on size alone.

What matters is whether an assessor can understand the change and judge it properly. That depends on its coherence, risk, complexity and reviewability.

## Decision

- There is no fixed line limit on a change, and size alone needs no owner approval.
- Changes are sized by coherence, risk, complexity and reviewability. The Code Reviewer requests a split, with the reason; line count alone is not a reason. Any assessor may report that a change cannot be reviewed properly.
- **Superseded in ADR-0005, and nothing else:** the default budget of about 400 changed production lines, the approved ceiling, the code-owner exception authority based on size, and measuring against that budget or ceiling, wherever ADR-0005 states them.
- **Unchanged:** every other ADR-0005 decision, including the rest of G5: production diff size is still measured before pushes and recorded in PR evidence, readiness evidence and the stack gate are still verified before formal review, findings are still consolidated, and every push still needs fresh SHA-bound review. Scope, quality and independent assessment requirements are unchanged, and stacking a branch on an unmerged slice still needs code-owner approval.

The working rule is in [`workflows/slice-delivery.md`](../../workflows/slice-delivery.md).

## Alternatives considered

- **Keep the default budget and owner exception:** rejected; it interrupts the owner for size alone and can split a coherent change artificially.
- **Set a different line limit:** rejected; any fixed number has the same weakness.

## Consequences

- Coherent changes stay whole, and the owner is no longer asked about size alone.
- No number stops an overlarge change. That now depends on the author's sizing, the Code Reviewer's split requests and the assessors' reports; the recorded size keeps it visible.
- Reversible by a later owner-approved governance change.

## Links

- Board issue and PR: [PR #177](https://github.com/gnovoab/ai-engineering-playbook/pull/177); no board issue. The Business Owner authorised this change on 2026-12-27 and waived the board-issue link for its pull request only, as a one-time exception that sets no precedent and waives no other requirement. Recorded on the pull request.
- Related ADRs or specs: `ADR-0005`.

## Supersession

- Supersedes: `ADR-0005` (narrow partial supersession: only the change-size default and the approval based on size; historical decision body preserved and all other decisions remain in force).
- Superseded by: none.
