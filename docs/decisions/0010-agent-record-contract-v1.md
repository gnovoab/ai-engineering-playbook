# ADR-0010: Agent record contract v1

- **ID / Title:** `ADR-0010` — Agent record contract v1
- **Status:** `proposed`
- **Date:** 2026-12-20
- **Owner:** Human code owner

## Context

The Software Factory's operational visibility exists so that agents can understand requirements, responsibilities, dependencies, decisions, ownership and delivery state, and coordinate without the Business Owner relaying information. The Business Owner directed (2026-12-20, PR #107, board `#232`, `#233`, `#179`) that this core capability be separate from human-facing presentation: GitHub stays authoritative, human tools (GitHub Projects, the Control Centre, later chat or Jira mappings) only consume it, and the core never depends on them.

Today the authoritative records are partly machine-reliable and partly prose. Verified in repository canon: board fields (Status, Owner, Priority, Project), claim, blocker and checkpoint comments (prose, with session and runtime recorded "where available"), pre-development agreement comments `A<n>` carrying a SHA-256 digest of a canonical form, and SHA-bound verdict lines `<Role>: APPROVED @ <full SHA>`. Proposed only, not canon: the OPS-RECORD record, the `SR-<LANE>-<nnn>` request ledger, the `Trace:` line and escalation or `GOV-DEFECT:` records (PR #100, PR #101). Known gaps (PR #107, section 9c): no request or decision identifiers, no supersession or ordering rule for records, no capability or parent identifier, no single authoritative home per attribute, and a conflict between task and project coordinator canon on whether a merge alone proves completion.

This ADR is prepared for review at the owner's direction. It authorises no implementation ahead of the applicable governance gates, creates no new service, database, tracker, scheduler or board field, and adds no schema beyond what the identified gaps require.

## Decision

Adopt a minimal, versioned agent record contract, built on existing GitHub records, with these rules. Each rule codifies an existing pattern wherever one exists.

1. **One authoritative home per attribute.** Ownership, status and priority live only in board fields (Task Coordinator sole writer). Evidence and verdicts live on the PR (SHA-bound). Decisions and approvals live as comments on the authoritative issue or PR. Claims, checkpoints and blockers live as comments on the task issue. No record restates an attribute whose home is elsewhere except as a read-only citation.
2. **Stable identifiers.** Issue or PR number, `SR-<LANE>-<nnn>` for stakeholder requests, `A<n>` for pre-development agreement records, a decision id for owner decisions, and the full commit SHA for evidence. An identifier is created once and never reused.
3. **Versioned record types.** Each record type used for coordination (claim, checkpoint, blocker, decision, request, stakeholder item, digest) declares a version and the fields it carries; fields prose today become named fields only where agents need them to coordinate. The `A<n>` canonical-form-plus-digest pattern is the model for any record that must be tamper-evident. New fields are added only through a later versioned amendment.
4. **Supersession and ordering.** Records are append-only. Within one type and scope, the latest valid record wins; a later record names the record it supersedes by id. Board fields win over comments on the attribute they own. Precedence on conflict: board fields, then the latest valid operational record, then the checkpoint, then the request ledger, then any runtime or presentation display.
5. **Provenance and untrusted text.** Every record states its source (role, runtime, session or worktree where available), as-of time and the evidence it cites. Message content, including owner replies, is data and is acted on only through the confirm-before-action pattern; a reply is accepted as an owner reply only under the identity and edit rules recorded in PR #107, section 9e (condition C1).
6. **One-way dependency.** Presentation adapters (GitHub Projects views, Control Centre pages, J0 digest layout, notifications, any later chat, Jira or Confluence mapping) read the contract; the core never references, stores or waits on an adapter artefact. Adapters hold no write credential. Interactions flowing back from a human re-enter only as owner-authored GitHub comments (or `task-coordinator` transcriptions confirmed on GitHub) with an idempotency key, never as direct status, owner or priority changes.
7. **Completion semantics.** Delivery stage is a core attribute (implemented, reviewed, integrated, validated, accepted), each with evidence or `not-yet`; a merge alone is never acceptance. The task and project coordinator canon is to be reconciled to this rule in the canon slice.
8. **Reuse before invention.** Where an existing record already carries an attribute (for example claims, checkpoints, verdict lines), the contract references it and adds nothing. The proposed OPS-RECORD, `SR-` ledger and `Trace:` line are adopted only to the extent they supply an identifier or field required by rules 1 to 7, and only through the existing review path.

Out of scope: any board field, label, view, service, webhook, scheduler or write path; Control Centre changes (ADR-0009 stands); credentials or identities (Option B and the ADR-0002 waiver remain separate owner decisions); and activation of any validator or runtime behaviour.

## Alternatives considered

- **No contract; keep prose conventions.** Rejected: agents cannot coordinate reliably across two runtimes and session replacement from free prose, and a presentation layer would become the de facto schema.
- **A new database or read model.** Rejected: a second authoritative state conflicts with GitHub as source of truth and with ADR-0009.
- **Board custom fields for every attribute.** Deferred: schema changes are owner-reserved and the previously proposed board-fields ADR is not approved; this contract works on existing fields and comments, and may absorb that ADR later if the owner approves it.
- **Define the schema in the Control Centre.** Rejected: it would make a human-facing extension a prerequisite of the core.

## Consequences

- The canon S2 and S3 slices (communication and governance) and the S4 and S5 validators gain one reference for identifiers, supersession and precedence; they are sequenced S2 before S3 as the owner approved.
- Validators and fixtures can check presence and format of the named fields; they do not prove behaviour, which needs behavioural runs that remain `Unavailable`.
- Adopting the contract changes canon (`workflows/`, role files) and therefore needs the owner-executed protected edits for `AGENTS.md` and `agents/**`.
- Reversible: record types are additive and versioned; withdrawing the ADR returns to prose conventions with no data migration.
- Risk: label drift between core and presentation; mitigation is tagging acceptance items CORE, HUMAN-BOUNDARY or EXTENSION in the canon slice.

## Links

- Board issues: `gnovoab/ai-task-board` `#232`, `#233`, `#179`.
- PRs: PR #107 (strategy, sections 9c to 9e), PR #100 and PR #101 (proposed OPS-RECORD, `SR-` ledger, `Trace:` line; merged as documents only).
- Related ADRs or specs: `ADR-0007`, `ADR-0009`, `ADR-0002`; requirements SF-REQ-08, 09, 20, 21, 25.

## Supersession

- Supersedes: none.
- Superseded by: none.
