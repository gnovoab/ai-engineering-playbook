# ADR-0009: Control Centre read-only evolution and narrow ADR-0004 reconciliation

- **ID / Title:** `ADR-0009` — Control Centre read-only evolution and narrow ADR-0004 reconciliation
- **Status:** `accepted`
- **Date:** 2026-12-19
- **Owner:** Human code owner

## Context

[ADR-0004](0004-suspend-task-board-web-evolution.md) suspended `task-board-web` visibility evolution and deferred optional read-only portfolio aggregation after the accepted Option D reassessment; its historical decision body and rationale are preserved. On 2026-12-19 the human code owner approved the D-VISIBILITY direction on [gnovoab/ai-task-board#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7866701268) to evolve the existing `task-board-web` deployment into a read-only Software Factory Visibility / Control Centre, and the consolidated implementation authorisation on [#179](https://github.com/gnovoab/ai-task-board/issues/179#issuecomment-7868253505) approved R0 foundation remediation plus this narrow ADR-0004 reconciliation, with automatic M1 read-only implementation after R0 acceptance and required merges. The planning package delivered under closed [gnovoab/ai-task-board#186](https://github.com/gnovoab/ai-task-board/issues/186) defined the gated sequence; [gnovoab/ai-task-board#192](https://github.com/gnovoab/ai-task-board/issues/192) tracks delivery.

This reconciliation is narrow. It changes only the `ADR-0004` suspension and deferred-aggregation decisions to the bounded extent needed for the approved direction. It does not rewrite `ADR-0004` history, reopen the Option D reassessment or reopen completed governance; `ADR-0002`'s read-only architecture and security posture remain the baseline for the permitted evolution.

## Decision

- **Narrow partial supersession:** `ADR-0004`'s decisions suspending `task-board-web` evolution and deferring read-only portfolio aggregation are superseded only for the bounded R0 and M1 scope below. All other `ADR-0004` decisions remain in force, including native GitHub Projects as the primary human-facing visibility interface, the `gnovoab/task-board-web` repository disposition protection, the temporary existing-deployment retention decision, the later keep-live versus take-offline human decision, and all deployment retention obligations. `ADR-0004`'s historical decision body is preserved unchanged.
- **Bounded R0 foundation remediation permitted:** `projects/task-board-web` foundation remediation may proceed under #192: tests, test-gated build, Deployment Protection and security-headers verification, server-side token handling/rotation and least privilege, design tokens/accessibility, polling suppression and efficiency, and foundation gaps. No new feature scope, remote hosting provisioning/exposure/expenditure, production activation or security waiver is authorised by this ADR.
- **Bounded M1 read-only Control Centre evolution permitted:** after R0 acceptance and its required merges, M1 read-only GitHub-derived Control Centre implementation may proceed automatically under #192 or a documented next issue, within the read-only bounds and secure non-production configuration recorded below and in `ADR-0002`.
- **Authoritative source and derived-only architecture reaffirmed:** GitHub (`gnovoab/ai-task-board` issues, GitHub Projects boards and linked PRs) remains the single authoritative task source of truth; `task-coordinator` remains the sole board operator. The Control Centre is derived visibility only: no competing writable tracker, no local database or read model, no write path or write-back/bidirectional synchronisation, no webhook receiver, and no scheduled snapshot. Any local read model, cache beyond `ADR-0002`'s browser-private limits, webhook receiver or scheduled snapshot requires a measured trigger and separate explicit human-owner approval.
- **Security and exposure prerequisites reaffirmed:** no in-app authentication or RBAC, no new authentication/token flow, and no read-only token-scope expansion beyond the existing least-privilege server-side token posture in `ADR-0002`. `GITHUB_TOKEN` and any credentials stay server-side only and out of browser bundles and logs; Vercel Deployment Protection on Production and Preview remains the access control and must be verified (unauthenticated requests return 401/403/redirect with no board HTML/JSON); security headers are assessed and configured per `ADR-0002`; no sensitive runtime data, agent telemetry, PII or secrets are exposed in the browser. Missing credentials or upstream GitHub failure degrade to explicit error/stale states without exposing protected data. Existing security and operational retention obligations from `ADR-0004` continue while the deployment remains live.
- **M2/M3 remain separately gated:** token-scope expansion, authentication/RBAC, external exposure or remote hosting/cloud provisioning, sensitive runtime telemetry, optional API-enriched PR/verdict detail, and any other `ADR-0002` Stage 3 or `ADR-0004`-deferred capability remain separately gated. They require a measured trigger, explicit human-owner approval and the applicable security review before implementation, and are not authorised by this ADR or by R0/M1 acceptance.
- **Normal delivery gates apply:** implementation follows existing CI, independent SHA-bound review (including security review triggers), stack gates and human merge authority. This ADR changes no runtime state, deployment configuration, board schema/fields/options/views/labels or project code; it records architecture reconciliation only.

## Alternatives considered

- **Leave the ADR-0004 suspension unchanged:** rejected; it conflicts with the owner-approved D-VISIBILITY direction and would block the authorised R0 foundation remediation and M1 read-only evolution.
- **Fully supersede or rewrite ADR-0004, or reopen Option D/reassessment:** rejected; the other ADR-0004 protections remain valid, native Projects remains primary, and rewriting history would lose decision provenance without benefit.
- **Expand beyond read-only into write-back, local database, RBAC or runtime telemetry now:** rejected; no measured trigger or owner approval, and it would create a competing tracker and new security surface.
- **Silent documentation edit without an ADR:** rejected; the change alters an accepted architectural decision and must be recorded with preserved history.

## Consequences

- `task-board-web` evolution is no longer wholly suspended: bounded R0 foundation remediation and, after R0 acceptance and required merges, M1 read-only Control Centre evolution become permissible within the reaffirmed read-only and security bounds.
- `ADR-0004` remains preserved as a superseded historical record with its non-superseded protections still authoritative; `ADR-0002` remains the read-only architecture and security baseline.
- Native GitHub Projects views remain the primary interface; the Control Centre is complementary derived visibility, not a competing tracker.
- M2/M3 and any remote hosting, exposure, expenditure, production activation, token-scope expansion, RBAC or sensitive runtime telemetry remain separate human decisions.
- Reversible by reverting this ADR and restoring the `ADR-0004` metadata; no data migration or runtime change results from the decision record.

## Links

- Board issue and PR: [gnovoab/ai-task-board#192](https://github.com/gnovoab/ai-task-board/issues/192), [PR #65](https://github.com/gnovoab/ai-engineering-playbook/pull/65).
- Related ADRs or specs: `ADR-0002`, `ADR-0003`, `ADR-0004`, `ADR-0007`; [Task Management Architecture Reassessment](../task-management-architecture-reassessment.md).

## Addendum — 2026-12-23: Owner-started BOARD terminal refresh

- **Decision:** the owner-started, foreground `BOARD` iTerm2 tab (`scripts/board-tab.sh`, clearing the screen and reprinting the existing read-only `scripts/board.py` GitHub-derived view every 15 minutes until interrupted or closed) is an interactive display refresh, not a polling watcher, scheduler, daemon, snapshot, hosted page or read model. It starts no persistent background process, stores no local state or cache, adds no board schema/field/label/view or new GitHub read shape, and makes no AI/model call.
- **Boundaries preserved:** existing security, permission, approval and merge boundaries remain unchanged; `#192` Control Centre suspension/gating and all `ADR-0004`/`ADR-0009` protections remain in force.

## Supersession

- Supersedes: `ADR-0004` (narrow partial supersession: only the suspension of `task-board-web` evolution and deferred aggregation are superseded for the bounded R0/M1 scope; historical decision body preserved and other decisions remain in force).
- Superseded by: none.
