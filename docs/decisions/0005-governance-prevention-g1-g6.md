# ADR-0005: Governance prevention controls G1-G6

- **ID / Title:** `ADR-0005` — Governance prevention controls G1-G6
- **Status:** `accepted`
- **Date:** 2026-12-18
- **Owner:** Human code owner

## Context

After avoidable review escapes on the Engine and Sportsbook PRs, the consolidated remediation plan proposed six prevention objectives (G1–G6). The human code owner approved G1–G6 with the refinement that the changes be reconciled against the current canonical framework so existing controls are strengthened rather than duplicated. Existing framework tracking issue #133 (AI Engineering Platform Evolution Phase 1 and Phase 2, V3.1) remains separate and in scope; this decision does not reopen or absorb it. Board issue #141 records the approval, and the changes land as one dedicated governance PR in `gnovoab/ai-engineering-playbook`.

## Decision

- **G1 — Implementation Definition of Done and risk-proportionate traceability:** Require traceability from applicable normative constraints (`REQ-###`/`WI-###`, acceptance-criteria IDs, spec/contract sections, ADR decisions, and security boundaries) to code plus test evidence, proportionate to risk. Reuse existing IDs; do not duplicate specs or require exhaustive prose mapping for trivial changes. `project-coordinator` includes traceability sources in dispatch briefs, verifies readiness evidence before formal review dispatch, returns incomplete work to the author, and permits early advisory review without conferring approval status.
- **G2 — Gate integrity and mechanical non-vacuous coverage/mutation scope:** Derive coverage and mutation scope mechanically from production source roots/packages instead of brittle hand-maintained package lists. Exclusions must be explicit and justified and must not hide production code. Verify checks are non-vacuous (targets resolve to real production sources, thresholds are nonzero, JaCoCo verification fails on violation, Pitest reports actual mutations; `failWhenNoMutations.set(false)` is only a documented temporary skeleton setting). Any quality-gate configuration, threshold, exclusion, or scope change requires a PR justification and Code Reviewer gate-integrity review. Frontend coverage keeps its strict exclusion list and adds non-vacuous verification and explicit exclusion review.
- **G3 — Risk-proportionate wiring and boundary evidence:** Canonical QA and stack testing guidance requires evidence through real application wiring and configuration binding (including cross-field invariants), migration compatibility where schemas change (including representative prior-schema upgrade via Testcontainers), lifecycle transitions at before/at/after boundaries, concurrency, and negative boundaries, all proportionate to risk. Hand-built substitutes do not prove wiring under test, and bean overrides do not prove real bean wiring or configuration binding.
- **G4 — Security abuse-case review and early Security dispatch:** Security-sensitive implementation requires abuse-case consideration (negative boundaries, privilege and ownership checks, bounded I/O and Retry-After clamping, HTTPS/no-redirect handling, strict header grammar, filter error containment, rate/retry limits). `project-coordinator` dispatches `security-reviewer` early alongside Tier 1 where risk triggers justify and skips trivial changes with no security-relevant surface. Early security review is advisory, not approval, and does not guarantee zero later findings. Every unresolved security finding, including Low/Informational, is tracked with an owner and disposition through `task-coordinator`, and related Low/Informational findings are consolidated into coherent follow-up issues.
- **G5 — Size budget, approved ceiling, and consolidated remediation:** Preserve the default slice size budget of about 400 changed production lines and the existing code-owner exception authority for a different approved ceiling. Measure production diff size before pushes and record measured size against budget/ceiling in PR evidence. `project-coordinator` verifies readiness evidence and the stack gate before formal review dispatch. Reviewers consolidate compatible findings into one remediation pass where practical without prohibiting legitimate later findings or corrections; every push still requires fresh SHA-bound re-review.
- **G6 — Focused retrospective and board-first deduplication:** `project-coordinator` dispatches `process-analyst` for a focused retrospective after repeated material escapes, avoidable remediation cycles (for example more than one remediation round on a PR), or significant governance deviations, not for routine single-round reviews. Improvements name an owner, priority, and checkable acceptance criterion. `task-coordinator` searches existing open board issues and links or updates a matching issue before creating follow-up duplicates; `process-analyst` routes board search and filing through `project-coordinator` → `task-coordinator`.
- **Preserved boundaries:** No new agents, orchestration mechanisms, model-routing changes, permissions changes, competing workflows, or new framework layers are introduced; only existing docs, skills, workflows, and agent instructions are strengthened. One-level delegation, parent-only `project-coordinator` ownership, `task-coordinator` sole board authority, human merge and release authority, existing validation and CI, and Platform Evolution tracking scope are preserved. No CI workflow or validation script changes are made by this decision.

## Alternatives considered

- **Add new agents, workflows, or orchestration layers for prevention:** rejected; existing owners and gates already cover these concerns, and parallel structures would duplicate authority and add coordination cost.
- **Rely on reviewer discretion without checkable evidence:** rejected; mechanical scope, readiness evidence, and explicit gate-change review are checkable and repeatable across reviewers.
- **Hard line cap with no code-owner exception:** rejected; preserves the existing ~400-line default and exception authority rather than removing owner judgment for legitimate larger slices.
- **Mandate a second full review or retrospective after every PR:** rejected as overkill; the focused retrospective trigger applies only to repeated escapes, avoidable remediation cycles, or significant governance deviations.
- **Automate enforcement through script or CI changes in this PR:** deferred and out of scope; this governance PR records and applies doc-level controls only, leaving validation and CI behavior unchanged.

## Consequences

- Existing playbook guidance now carries checkable G1–G6 controls without new roles or workflow layers.
- Readiness evidence, real-wiring tests, mechanical non-vacuous gates, security abuse-case tracking, size budgeting, and focused retrospectives become the canonical expectation for implementation and review.
- The controls are documentation- and process-enforced; no validation script or CI workflow semantics change, so behavior depends on coordinator/reviewer adherence until any future separately approved automation.
- The governance change is reversible by a later human-approved governance edit; existing human merge, release, and waiver authority is unchanged.

## Links

- Board issue and PR: [gnovoab/ai-task-board#141](https://github.com/gnovoab/ai-task-board/issues/141), [PR #54](https://github.com/gnovoab/ai-engineering-playbook/pull/54).
- Related ADRs or specs: related framework tracking `gnovoab/ai-task-board#133` (Platform Evolution Phase 1 and Phase 2, scope preserved); none of `ADR-0001`–`ADR-0004` are superseded.

## Supersession

- Supersedes: none.
- Superseded by: [ADR-0015](0015-change-size-by-reviewability.md) (narrow partial supersession: only the change-size default and the approval based on size; historical decision body preserved and all other decisions remain in force).
