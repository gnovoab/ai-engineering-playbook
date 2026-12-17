# Decision Records (ADRs)

Framework architecture and governance decisions are recorded here as ADRs. Project-specific ADRs live in their own project repository and are linked by stable ID (for example `ADR-0003`). Use the minimal template at `docs/decisions/0000-template.md`, name new files `NNNN-short-title.md`, and keep one decision per record. Do not create speculative historical ADRs.

## Proportionality

| Decision type | ADR requirement |
| --- | --- |
| Framework governance, permissions, validation, source-of-truth, or model/cost-control changes | Mandatory |
| Cross-cutting, irreversible, contract-breaking, security/trust-boundary, data/schema, dependency, or operational architecture decisions | Mandatory |
| Material trade-off with long-lived consequences | Recommended |
| Docs-only, config-only, formatting, small bug fix, routine refactor, local naming, reversible implementation detail already covered by spec | Unnecessary |

## Scope and precedence

- Framework ADRs live in root `docs/decisions/`. Project-specific ADRs live in project repositories and link to framework ADRs by stable ID.
- ADRs cannot override protected `AGENTS.md` policy, permissions, merge gates, or required reviewer triggers without a human-approved governance change.
- ADRs link to the related board issue and PR; they do not duplicate full board or PR state. The GitHub Projects board remains the source of truth for live task state.
- Status values are `proposed`, `accepted`, or `superseded`. A superseding ADR names the prior ADR it replaces.
