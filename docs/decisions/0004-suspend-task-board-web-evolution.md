# ADR-0004: Suspend task-board-web visibility evolution

- **ID / Title:** `ADR-0004` — Suspend task-board-web visibility evolution
- **Status:** `superseded`
- **Date:** 2026-12-17
- **Owner:** Human code owner

## Context

`ADR-0002` accepted the read-only `task-board-web` architecture, and the existing Vercel deployment remains live. The accepted [Task Management Architecture Reassessment](../task-management-architecture-reassessment.md) concluded that native GitHub Projects views cover the demonstrated visibility needs and that custom webapp development is not currently justified. The code owner accepted Option D with native Projects as the primary human-facing interface and suspended webapp development.

## Decision

- **Primary visibility interface:** Native GitHub Projects is the primary human-facing visibility interface. Suspend Stage 1B and further `task-board-web` development; add no new custom dashboard functionality and no webapp write-back. Remove custom webapp evolution from the active implementation roadmap.
- **Optional future aggregation:** Optional future read-only portfolio aggregation is deferred and may be considered only if justified by demonstrated unmet visibility requirements; it must not duplicate authoritative state or introduce write-back.
- **Existing deployment retained temporarily:** Retain the existing implementation and deployment temporarily unchanged. Do not delete, archive, disable or modify the deployment, webapp code or configuration under this ADR. The eventual keep-live versus take-offline decision remains a later human decision after native visibility is established.
- **Repository disposition protected:** The `gnovoab/task-board-web` repository must not be archived or deleted under this ADR or the current architectural authorization. Any future repository disposition (archival, deletion or transfer) requires a separate explicit human-approved decision. Deployment retirement does not authorize repository archival or deletion.
- **Retention obligations:** While the deployment remains live, existing security and operational obligations remain applicable if retention continues: Deployment Protection verification on Production and Preview (or ensure the deployment is inaccessible), server-side least-privilege token handling and rotation or a formal waiver per the `ADR-0002` security posture, a security-headers assessment if retained, no secrets in the browser or logs, and quarantine or removal of the out-of-band `update-online-casino-projects.cjs` write script only through a separate authorised change. No write-back. This ADR does not rotate tokens, change deployment settings, modify webapp code or execute corrective actions.

## Alternatives considered

- **Continue webapp Stage 1B/2 evolution:** rejected; native Projects covers demonstrated needs and ongoing correctness, security, deployment and polling work adds cost without a demonstrated requirement.
- **Retain and improve the custom webapp:** rejected; this would duplicate native visibility and keep an unverified maintenance and security surface.
- **Immediately retire or take the deployment offline:** deferred to a later human decision after native visibility is established; no deletion, disablement or archival occurs now.
- **Adopt optional portfolio aggregation now:** deferred until a measured visibility gap justifies it.

## Consequences

- Stage 1B and further custom `task-board-web` evolution leave the active roadmap; existing implementation and deployment remain untouched.
- Native GitHub Projects views become the primary visibility path; Stage 2 native visibility work proceeds under its own separate approval and configuration gate.
- The existing deployment retains its applicable security and operational obligations while live; corrective actions are separate authorised changes.
- `ADR-0002` is superseded by this ADR; its historical decision body is preserved.

## Links

- Board issue and PR: [gnovoab/ai-task-board#136](https://github.com/gnovoab/ai-task-board/issues/136), [PR #52](https://github.com/gnovoab/ai-engineering-playbook/pull/52).
- Related ADRs or specs: `ADR-0002`, `ADR-0003`; [Task Management Architecture Reassessment](../task-management-architecture-reassessment.md).

## Supersession

- Supersedes: `ADR-0002`.
- Superseded by: ADR-0009 (narrow partial supersession: suspension of `task-board-web` evolution and deferred aggregation only; historical decision body preserved and remaining decisions remain in force).
