# Skill: Concurrency, Locking & Security Hardening

**Owners:** Backend Developer (implementation), Principal Developer (audit), Security Reviewer (threat checks), QA Engineer (concurrency verification)

## Purpose
Prevent race conditions, lost updates, TOCTOU bugs, JPA stale-entity traps, database deadlocks, timing side-channels, spoofable proxy headers, and insecure key fallbacks before code reaches PR review.

## When to Use
- Implementing any state-mutating workflow with counters, lockouts, tokens, balances, or compliance checks.
- Writing multi-step flows that call external services outside a database transaction and then commit local state.
- Adding authentication, rate limiting, cryptographic keys, or client-IP resolution.

## Standards

### 1. Database Concurrency & Lock Ordering
- **Reserve before checking (no stale-snapshot counters):** When enforcing attempt limits or lockouts (e.g., brute-force login thresholds), acquire a `PESSIMISTIC_WRITE` (`SELECT ... FOR UPDATE`) lock on the owning row and reserve/increment the attempt *before* executing the slow verification step. Do not read an unlocked snapshot, verify, and update later—parallel bursts will bypass the threshold and suffer lost updates.
- **Reset expired windows under lock:** When a timed lockout (`locked_until`) has expired (`locked_until <= now`), explicitly reset the attempt counter (`0`) and clear `locked_until` inside the locked reservation transaction so the next failure starts a fresh window rather than re-locking immediately.
- **Lock on reset too:** Operations that clear counters or flags (e.g., clearing failed login attempts on success) must acquire the same row lock so they cannot erase a concurrent update.
- **Strict global lock ordering:** Define and document a single lock acquisition order across all flows touching the same tables (e.g., `players` first, then `refresh_tokens` or `wallets`). Every write flow—login, refresh, self-exclusion, wallet mutation—must acquire locks in that exact order to prevent deadlocks.
- **Re-check invariants at commit (close TOCTOU windows):** Whenever an external call (e.g., GAMSTOP) runs outside `@Transactional`, re-check mutable account invariants (status, active exclusions) under the row lock in the final commit transaction before issuing tokens or mutating state.
- **Avoid the JPA first-level cache stale-entity trap:** Never load a JPA entity *before* acquiring the parent row lock if you need its post-lock state. Use a **scalar projection** (e.g., `SELECT rt.playerId FROM RefreshToken rt WHERE rt.tokenHash = :hash`) to find the parent ID, acquire `findByIdForUpdate(parentId)`, and only *then* load the child entity so its state (such as `revokedAt`) is guaranteed fresh.
- **Bound lock waits:** Add `@QueryHints(@QueryHint(name = "jakarta.persistence.lock.timeout", value = "<ms>"))` to `PESSIMISTIC_WRITE` lookups, so a contended lock fails instead of parking a thread indefinitely. Support for the hint varies by database; verify it against the target database.
- **Side effects after commit:** Publish a domain event inside the transaction and run external calls in a `@TransactionalEventListener(phase = AFTER_COMMIT)`. The listener does not run without a transaction unless `fallbackExecution = true`. Writes inside an `AFTER_COMMIT` listener need `@Transactional(propagation = REQUIRES_NEW)`.

### 2. Authentication & Security Hardening
- **Timing parity across all rejection paths:** Execute the same constant-cost dummy BCrypt comparison on *both* unknown-identifier and locked-account paths so response time cannot distinguish non-existent, wrong-password, and locked accounts.
- **Never trust raw `X-Forwarded-For` in application filters:** Parsing `X-Forwarded-For` directly lets any client spoof an arbitrary IP per request and bypass IP-based rate limits. Key rate limiters on `request.getRemoteAddr()` and delegate proxy header resolution to the servlet container (`server.request.header.forwarded.strategy: web-server` with `server.tomcat.remoteip.internal-proxies` restricted to trusted internal proxy CIDRs).
- **Fail fast on missing cryptographic keys outside `dev`:** Never silently generate ephemeral in-memory signing keys (e.g., RSA JWT keypairs) in production or staging. Require explicit key configuration by default (`allow-ephemeral-keys: false` in `application.yml`), allow ephemeral keys strictly in `application-dev.yml`, and throw an `IllegalStateException` on startup if keys are missing outside `dev`.

## Steps
1. **Map every concurrent write path** touching the same aggregate (e.g., login, refresh, logout, self-exclusion, wallet mutation) and write down the global lock order in the transactional service Javadoc.
2. **Audit every `@Transactional` boundary:**
   - Ensure no external HTTP/compliance calls run inside `@Transactional`.
   - Ensure any state read *before* an external call is re-verified *under lock* in the commit transaction.
   - Ensure child entities read after a parent lock were not pre-loaded into the JPA persistence context before the lock.
3. **Audit every security boundary:**
   - Verify timing parity on unknown-account and locked-account auth rejections.
   - Verify client IP comes from `request.getRemoteAddr()` with Tomcat `RemoteIp` restricted to internal proxies.
   - Verify signing keys fail fast on startup when `allow-ephemeral-keys` is `false`.
4. **Write deterministic concurrency tests** (see `skills/backend/spring-boot-testing.md`) against real PostgreSQL Testcontainers using `CountDownLatch` and test gates.

## Definition of Done
- [ ] Counters, lockouts, and single-use tokens are serialized under `PESSIMISTIC_WRITE` row locks with no lost updates.
- [ ] Expired lockout windows reset cleanly under lock before counting new attempts.
- [ ] All flows follow a documented global lock order (`players` before child tables).
- [ ] Invariants checked before external calls are re-checked under lock before committing tokens or mutations.
- [ ] Scalar projections are used before locking when child entity state must be read fresh after the lock.
- [ ] Dummy BCrypt runs on both unknown-account and locked-account login rejections.
- [ ] Rate limiting uses `request.getRemoteAddr()` with trusted internal proxy config (no direct `X-Forwarded-For` parsing).
- [ ] Ephemeral JWT/signing keys are disabled by default and fail fast outside `dev`.
- [ ] Deterministic concurrency integration tests pass against PostgreSQL.
