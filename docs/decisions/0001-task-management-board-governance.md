# ADR-0001: Task-management board model, ownership and lifecycle governance

- **ID / Title:** `ADR-0001` — Task-management board model, ownership and lifecycle governance
- **Status:** `superseded`
- **Date:** 2026-12-17
- **Owner:** Human code owner

## Context

The approved task-management baseline found drift between documented per-project boards and the live two-board GitHub Projects setup. It also found mutable task state and ownership duplicated in issue bodies, unenforced status and completion invariants, unclear dependencies/blockers, stale `Owner` options, and no defined non-completion closure path. GitHub Projects must remain authoritative and `task-coordinator` must remain its sole operator.

## Decision

- **Source of truth and roles:** GitHub Projects in `gnovoab/ai-task-board` is authoritative for live task state, ownership, priority, project and completion. `task-coordinator` is the sole board operator; `project-coordinator` remains the parent-only human entry point; one-level delegation, SHA-bound PR verdicts, ADR decisions and human merge/release/decision authority remain unchanged.
- **Canonical boards:** Board `#3` "Software Engineering Projects" is the single board for work under `projects/`; its single-select `Project` field is authoritative for project classification. Board `#4` "workspace tasks" is the workspace board; workspace identity comes from board membership, with `Project` optional. Do not create per-project boards or merge the two boards.
- **Project labels:** Stop adding `project:*` labels to new items; they remain only for ordinary GitHub search. Existing conflicting labels (25 open mismatches in the baseline evidence) are legacy and are cleaned only under a separate owner-approved cleanup plan after a dry-run baseline. Do not infer historical `Project` values from known-stale labels; use verifiable issue-body, PR and repository evidence, and leave ambiguous historical closed items explicitly `unclassified`.
- **Board fields:** Retain `Status` (`Todo`, `In Progress`, `Blocked`, `Done`), `Owner`, `Priority` (`P0`, `P1`, `P2`) and board `#3` `Project`; add no new custom fields. Do not add a custom `Status` option for `NOT_PLANNED`. The approved `Owner` option list is the active roster excluding `project-coordinator` for task ownership (keeping `task-coordinator` for meta tasks) plus `human` and `unassigned`, with stale `build-chronicler` removed and `product-designer`/`ai-cost-optimizer` added; the exact approved list must be recorded in the Stage 1A governance audit artifact and manifest. Actual board field changes await separate Stage 1A authorisation and batch approval.
- **Issue-body ownership:** The GitHub Projects `Owner` field is the sole authoritative source for actual task ownership; an issue body's requested specialist capability is not an assignment. Issue bodies use the durable structure: Context; Scope; Requested specialist capability where useful; Acceptance criteria; Dependencies and blockers as durable context; Links to specifications, ADRs and related issues where available. Do not put mutable `**Status:**`, `**Priority:**` or `**Immediate Owner:**` lines, or an assigned `Owner` field, in issue bodies. Existing open/active body state lines are cleaned only in separately authorised Stage 1A cleanup; closed historical bodies remain baseline and are cleaned only on touch.
- **Blockers and completion:** A live blocker is `Status = Blocked` plus a blocker-link comment; issue-body dependency text is durable history, not live status. Completed work is closed as completed, has board `Status = Done`, records completion evidence before closure, and is included in completed-work reporting. A non-completion closure requires human-owner approval, uses GitHub `stateReason = NOT_PLANNED` with an owner-approved disposition comment, is never counted as completed, and is excluded from active and completed operational views and completion metrics; its previous board `Status` may remain historical context. GitHub Projects closure-to-`Status` behaviour must be verified before any required transition is specified; do not assume closing an issue updates project `Status`.
- **Concurrency and board safety:** Keep one active `project-coordinator` session per project (and one per workspace). Board `#3` may serve concurrent project sessions because `task-coordinator` is the sole writer, but item-level mutation control is a cooperative claim protocol, not an atomic lock: `task-coordinator` must re-read authoritative state before mutation, record dispatch/claim comments with session/worktree identity where required, record `Owner`/`Status` transitions, and stop/escalate conflicting or stale claims to the human owner rather than silently overwriting. For Stage 1A, only one active board-mutating coordinator may operate across the affected workspace at any given time; parallel read-only investigations remain permitted, and all board mutations must be delegated to `task-coordinator`. Do not claim that the cooperative mechanism provides atomic locking; if this restriction cannot be reliably enforced operationally, report it as a Stage 1A readiness blocker. Bulk hygiene/backfill runs only with other board activity paused, a fresh pre-change snapshot (including original issue bodies archived read-only and hashes), an accepted per-issue dry-run manifest, and separate explicit code-owner approval for each mutation batch.
- **Stage approval boundaries:** Task-management evolution stages 0, 1A, 1B, 2 and 3 are separate, explicitly authorised assignments. Proposal approval authorises no implementation or board mutation. Stage 1A snapshot/governance-audit/manifest work does not authorise cleanup; each cleanup batch needs separate approval. Stage 1B waits for Stage 1A acceptance; Stage 2 waits for Stage 1B acceptance; Stage 3 waits for Stage 2 acceptance with measurements. Stage 1A acceptance requires accepted snapshot/governance audit/manifest and either all authorised cleanup batches completed with outcomes recorded and post-batch audit passed, or cleanup batches explicitly recorded as deferred/unapproved.

## Alternatives considered

- Per-project boards (the old documented model): rejected because they duplicate fields/views and fragment the single board operator.
- One merged board with a `workspace` Project option: deferred; it adds historical migration risk without functional benefit while the two-board model works.
- Keeping `project:*` labels authoritative or dual-writing labels and `Project`: rejected because 25 open mismatches already prove drift.
- New custom fields such as `Blocked by`, `Review state` or `Spec link`: rejected as duplicate bookkeeping; links/comments and existing fields cover the need.
- Allowing GitHub auto-close or closing without evidence: rejected; any closing-keyword auto-close requires explicit owner acceptance and `task-coordinator` reconciliation rules.

## Consequences

- Canonical agent and workflow documentation now uses one two-board, `Project`-authoritative model and one ownership source (the Projects `Owner` field).
- Existing board drift is not repaired by this ADR: open `Done` issues, blocker text, missing historical `Project` values, mutable body lines, legacy labels, Owner options and views remain for separately authorised Stage 1A work; no board cleanup or mutation occurs in Stage 0.
- The baseline review, evidence and unresolved owner decisions remain recorded in the approved Task Management Evolution proposal (D1–D13 and Appendix A). Separate owner decisions still required include legacy label cleanup, dispositions for any not-planned items, Stage 1A cleanup batches, view/workflow configuration, polling measurement, and optional Stage 3 API enrichment.

## Links

- Board issue and PR: [gnovoab/ai-task-board#136](https://github.com/gnovoab/ai-task-board/issues/136), [PR #49](https://github.com/gnovoab/ai-engineering-playbook/pull/49).
- Related ADRs or specs: `ADR-0002`; approved Task Management Evolution proposal baseline (human code-owner approval, 2026-12-17; not committed to this repository by Stage 0).

## Supersession

- Supersedes: none.
- Superseded by: ADR-0003.
