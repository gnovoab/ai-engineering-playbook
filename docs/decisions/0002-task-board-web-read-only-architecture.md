# ADR-0002: Read-only task-board-web visibility architecture and security posture

- **ID / Title:** `ADR-0002` — Read-only task-board-web visibility architecture and security posture
- **Status:** `accepted`
- **Date:** 2026-12-17
- **Owner:** Human code owner

## Context

`task-board-web` is a Vercel-hosted React/Vite/TypeScript viewer with a serverless GitHub GraphQL function. The baseline has no local database or write path, but has correctness and operational gaps: failing tests, `Done`/missing-`Project` normalization issues, 60-second polling per tab, no retry/caching/rate-limit strategy, and unverified deployment protection and security headers. The webapp must remain derived visibility rather than a competing source of truth.

## Decision

- **Read-only by default:** `task-board-web` reads GitHub Projects/issues and presents derived views; it has no write path and introduces no write-back or bidirectional synchronisation, no persistent local database/read model, no webhook receiver and no scheduled snapshot. All board mutations stay with `task-coordinator` through GitHub CLI/API under existing human gates. Revisit a local read model or other synchronisation mechanism only on a measured trigger recorded in the approved proposal.
- **Direct read-through:** The existing Vercel serverless function reads both canonical boards on demand and normalizes deterministic response data with explicit freshness/health information. No new services, databases or dependencies are introduced by this decision. Implementation work remains in separately authorised stages: webapp correctness, tests, stale/error handling, security verification and deployment gate in Stage 1B; operational views, polling, resilience and dashboard in Stage 2; traceability and optional automation in Stage 3.
- **Polling and freshness constraints (implementation Stage 2):** Polling acceptance is behaviour-first and cost-aware: no periodic polling while the tab is hidden; no duplicate requests from focus/visibility events; no overlapping requests; automatic in-flight requests coalesced; manual Refresh always works and bypasses HTTP cache (if clicked during an automatic request it waits for that request to settle, then issues one `cache: "no-store"` network request before reporting complete); freshness/stale indicators accurately reflect the last successful fetch; request volume and error rates are measured before and after the change against a pre-change baseline from minimal non-PII structured logging. The initial visible-tab interval is 5 minutes, not a permanent architectural requirement; evaluate 10–15 minutes from measured results and do not optimise request count solely at the expense of useful freshness. Optional browser-private HTTP caching is limited to `200` responses (never errors) with manual/focus cache bypass; no shared/server cache is introduced.
- **Security and token posture:** Keep `GITHUB_TOKEN` server-side only (never `VITE_`-prefixed or sent to the browser) and treat token scope as least-privilege: prefer a fine-grained read-only token for `gnovoab/ai-task-board` after verifying user-owned Projects v2 support; if classic PAT is required, record a formal security waiver on the board with human owner and expiry date before switchover. No credentials or secrets are placed in browser bundles or logs. Stage 3 defaults to deep-link-only traceability with no token-scope expansion; optional API-enriched PR/verdict detail requires explicit owner approval to expand the read-only token scope to named project repositories plus security review before implementation.
- **Access and headers:** There is no in-app authentication; Vercel Deployment Protection on Production and Preview is the access control and must be verified in Stage 1B with unauthenticated requests returning 401/403/redirect with no board HTML/JSON, recorded as evidence. Assess and configure appropriate security headers based on the deployed application's actual requirements and hosting configuration; validate CSP, HSTS, COOP and other applicable headers through automated assertions where appropriate; CSP must be compatible with the application's actual resources and deployment; HSTS configuration must reflect the production domain and subdomain arrangements; any limitation or exception requires documented code-owner approval. `index.html` keeps `noindex`.
- **Reviewer trigger:** This proposal/ADR documentation work does not trigger `security-reviewer`; implementation PRs touching `projects/task-board-web/api/*`, `vercel.json`, token/env configuration, deployment-protection settings, or any write-back/auth flow still invoke the advisory SHA-bound `security-reviewer` verdict per `workflows/engineering-lifecycle.md` and `AGENTS.md` unless the code owner records an explicit governance waiver. Any write-back or new auth/token flow requires broader security review before implementation.

## Alternatives considered

- Write-back or bidirectional sync: rejected; duplicates `task-coordinator` authority, conflicts and audit paths and requires a new auth flow.
- Persistent local database/read model or scheduled snapshot: deferred; adds storage, scheduling, reconciliation and stale-data operations not justified at the current 133-item read-only scale.
- GitHub webhooks plus receiver: rejected for now; adds a public endpoint, verification, replay and durable state for no required real-time gain.
- Shared server/edge response cache: not recommended now; protected-response caching couples access control, while browser-private optional caching is simpler.
- GitHub native Projects views only (retiring the webapp): rejected as insufficient for cross-board dashboard, metadata-gap, stale/health and traceability visibility; native views remain complementary.

## Consequences

- The webapp remains simple, read-only and derived; GitHub Projects and `task-coordinator` remain the single task-control plane.
- Existing correctness, test, security-verification and deployment-gate work is not done by Stage 0; it requires separate Stage 1B authorisation after Stage 1A acceptance.
- Unresolved owner decisions and implementation checks remain recorded in the approved baseline (including D1–D13 and Appendix A): fine-grained PAT/project access verification, deployment protection verification, header assessment, GraphQL point cost/production volume measurement, optional cache TTL, optional Stage 3 API enrichment/token scope, and any workflow enablement.

## Links

- Board issue and PR: not yet linked — Stage 0 is a local documentation authorisation that does not permit creating or mutating GitHub issues or PRs; record links after separate authorisation.
- Related ADRs or specs: `ADR-0001`; approved Task Management Evolution proposal baseline (human code-owner approval, 2026-12-17; not committed to this repository by Stage 0).

## Supersession

- Supersedes: none.
- Superseded by: none.
