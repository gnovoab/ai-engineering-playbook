# Skill: OpenAPI, Auth, and State

**Owners:** Frontend Developer (implementation), Architect (OpenAPI 3.1 contract), Principal Developer (auth/concurrency/bridge audit), Security Reviewer (token & CSRF checks)

## Purpose

Enforce contract-first OpenAPI 3.1 typing, secure in-memory authentication with race-free token refresh, idempotent mutation handling, clean server-vs-local state boundaries, and safe imperative canvas bridges.

## When to Use

- Setting up or modifying the API client, generated OpenAPI types, or error mapping in `src/api/`.
- Implementing login, silent token refresh, logout, route guards, or cross-tab session handling.
- Adding state-mutating requests requiring idempotency or integrating an imperative canvas/WebGL engine.

## Standards

### 1. Feature-Based Modular Structure

- Keep network and contract plumbing in `src/api/` (generated types, typed HTTP client, refresh coordinator, `ProblemDetail` mapper).
- Organize domain views, hooks, and feature-specific components under `src/features/<feature>/`.
- Keep reusable, domain-agnostic UI primitives in `src/components/`.

### 2. Contract-First OpenAPI 3.1 Typing & Drift Check

- **Generated types only:** Generate TypeScript types directly from the backend OpenAPI 3.1 spec (e.g., `openapi-typescript`). Hand-written API request/response DTOs are forbidden.
- **Centralized API client:** Route every HTTP call through the typed client in `src/api/`. Ad-hoc `fetch` calls outside `src/api/` are forbidden and enforced via ESLint `no-restricted-globals`.
- **Non-destructive drift check (`api:check`):** Run `npm run api:check` locally and in CI to regenerate types to a temporary location and diff against committed generated files, failing on any drift without mutating the working tree.

### 3. Auth, Refresh Serialization & Session Hygiene

- **In-memory access tokens only:** Hold short-lived access tokens strictly in module/application memory. Storing tokens or credentials in `localStorage` or `sessionStorage` is strictly forbidden.
- **Cookie-backed refresh with CSRF defense:** Store refresh tokens in `HttpOnly; Secure; SameSite=Strict` cookies with server-side rotation. Attach a custom non-simple request header (e.g., `X-Requested-With` or a project-defined client header) on cookie-authenticated refresh and logout calls alongside backend `Origin` checks.
- **Single-flight in-tab `401` coalescing:** When multiple requests fail with `401` concurrently inside one tab, coalesce them onto a single in-flight refresh promise and replay each request at most once with the new access token. Never loop on a second `401`.
- **Cross-tab refresh serialization:** Serialize refresh calls across open tabs using `navigator.locks` (with a safe fallback when unavailable) so parallel tabs do not race a rotating refresh cookie and trigger false reuse-revocation. Broadcast session lifecycle events (`logged-out`, `session-revoked`, `session-updated` metadata only—never raw tokens) over a same-origin `BroadcastChannel`.
- **Immediate logout & revocation wipe:** On explicit logout or server revocation (`401`/`403` terminal auth error), immediately clear the in-memory access token, cancel in-flight requests, clear cached user server state, broadcast the wipe to sibling tabs, and redirect to sign-in.
- **Route guards are UX only:** Never rely on client route guards or cached roles as an authorization boundary; the backend remains the sole authority.

### 4. Idempotent Mutations & RFC 9457 Error Mapping

- **`Idempotency-Key` lifecycle:** For non-idempotent write endpoints (`POST` payments, orders, state transitions), generate a client-side UUID v4 `Idempotency-Key` once per user intent, reuse the exact same key across retries of that intent, and clear/regenerate it only after a response the contract defines as final for that operation. An accepted or in-progress response, a timeout, a cancelled request or a `4xx` about the attempt (such as "already in progress") is not final: keep the key. If the user edits the payload while the outcome is unresolved, do not send it under a new key; show "not yet confirmed" and look up the first operation. A reload loses an in-memory key, so on return check with the backend for unresolved operations before allowing a resubmit. A contract that defines no final responses is a contract defect to raise.
- **Centralized `ProblemDetail` mapping:** Parse RFC 9457 `ProblemDetail` payloads (`type`, `title`, `status`, `detail`, field errors) in `src/api/` into typed UI errors with safe fallback copy. Never surface raw server stack traces or internal exception names.

### 5. Server State vs. Local UI State & Canvas Bridges

- **Clear state ownership:** Store API-backed resources in a dedicated server-state cache (e.g., TanStack Query) keyed by resource parameters and invalidated after mutations. Keep form drafts, modal visibility, and UI filters in local component state with no duplicated source of truth.
- **Thin imperative canvas bridge (when applicable):** Isolate imperative canvas/WebGL runtimes (e.g., Phaser, PixiJS) behind a typed command/event seam (`mount`, `sendCommand`, `onEvent`, `destroy`). Never pass React state setters directly into the render loop, and always tear down listeners, timers, and GPU resources on unmount.

## Steps

1. **Regenerate types** from `openapi.yaml` and run `npm run api:check` to confirm zero drift.
2. **Add typed endpoints** inside `src/api/` using the generated schema types and centralized `ProblemDetail` mapper.
3. **Wire auth & idempotency:** Verify `401` single-flight refresh, cross-tab lock/broadcast coordination, and `Idempotency-Key` reuse on retryable mutations.
4. **Separate state:** Expose server data through feature query/mutation hooks and keep transient UI state local.
5. **Verify boundaries:** Confirm no raw `fetch` or hand-written DTO exists outside `src/api/`, and that canvas bridges clean up deterministically on unmount.

## Common Failure Modes

- Storing access tokens in `localStorage`/`sessionStorage`, exposing them to XSS exfiltration.
- Letting multiple tabs refresh a rotating refresh cookie simultaneously, triggering server-side reuse detection and logging the user out.
- Generating a fresh `Idempotency-Key` inside a retry loop instead of per user intent, or for an edited request while the first is unresolved, causing duplicate writes.
- Broadcasting raw JWTs over `BroadcastChannel` instead of token-free lifecycle signals.
- Duplicating server responses into local `useState`, causing stale UI after mutations.

## Definition of Done

- [ ] All API types are generated from OpenAPI 3.1 (`npm run api:check` passes) with zero hand-written API DTOs.
- [ ] All HTTP calls go through `src/api/` with raw `fetch` blocked outside `src/api/` by ESLint.
- [ ] Access tokens live strictly in memory; cookie refresh uses CSRF header defense, single-flight `401` coalescing, and cross-tab `navigator.locks` + token-free `BroadcastChannel` sync.
- [ ] Logout and server revocation clear in-memory tokens and cached user state across all tabs immediately.
- [ ] Retryable mutations reuse a per-intent UUID v4 `Idempotency-Key` and map RFC 9457 `ProblemDetail` responses centrally.
- [ ] Server state and local UI state are cleanly separated, and any canvas bridge uses a typed seam with deterministic unmount teardown.
