# Skill: Concurrency, Locking & Security Hardening

**Owners:** Backend Developer (implementation), Principal Developer (audit), Security Reviewer (threat checks), QA Engineer (concurrency verification)

## Purpose
Prevent race conditions, lost updates, TOCTOU bugs, JPA stale-entity traps, database deadlocks, timing side-channels, spoofable proxy headers, and insecure key fallbacks before code reaches PR review.

The technology-neutral rules, and the only method for outcomes the system cannot confirm, are in [integrity and uncertain outcomes](../architecture/integrity-and-uncertain-outcomes.md). This skill gives the product-specific way to apply them.

## When to Use
- Implementing any state-mutating workflow with counters, lockouts, tokens, balances, or compliance checks.
- Writing multi-step flows that call external services outside a database transaction and then commit local state.
- Adding authentication, rate limiting, cryptographic keys, or client-IP resolution.

## Standards

### 1. Database Concurrency & Lock Ordering
- **Reserve before checking (no stale-snapshot counters):** When enforcing attempt limits or lockouts (e.g., brute-force login thresholds), acquire a `PESSIMISTIC_WRITE` (`SELECT ... FOR UPDATE`) lock on the owning row and reserve/increment the attempt *before* executing the slow verification step. Do not read an unlocked snapshot, verify, and update later—parallel bursts will bypass the threshold and suffer lost updates.
- **Reset expired windows under lock:** When a timed lockout (`locked_until`) has expired (`locked_until <= now`), explicitly reset the attempt counter (`0`) and clear `locked_until` inside the locked reservation transaction so the next failure starts a fresh window rather than re-locking immediately.
- **Lock on reset too:** Operations that clear counters or flags (e.g., clearing failed login attempts on success) must acquire the same row lock so they cannot erase a concurrent update.
- **Strict global lock ordering & doc sync:** Define and document a single lock acquisition order across all flows touching the same resources (e.g., `advisory(identity_hash)` → `players` → child tables such as `refresh_tokens` or `wallets`). Every write flow—login, refresh, self-exclusion, wallet mutation—must acquire locks in that exact order to prevent deadlocks. Whenever the global lock order is extended, update lock-order Javadocs across **all** participating repositories and services in the same commit to prevent drift.
- **Re-check invariants at commit (close TOCTOU windows):** Whenever an external call (e.g., GAMSTOP) runs outside `@Transactional`, re-check mutable account invariants (status, active exclusions) under the row lock in the final commit transaction before issuing tokens or mutating state. If the external call had an effect and the re-check then fails, record that effect and compensate; do not drop it.
- **Avoid the JPA first-level cache stale-entity trap:** Never load a JPA entity *before* acquiring the parent row lock if you need its post-lock state. Use a **scalar projection** (e.g., `SELECT rt.playerId FROM RefreshToken rt WHERE rt.tokenHash = :hash`) to find the parent ID, acquire `findByIdForUpdate(parentId)`, and only *then* load the child entity so its state (such as `revokedAt`) is guaranteed fresh.
- **Bound lock waits on PostgreSQL:** Do not rely on `@QueryHint(name = "jakarta.persistence.lock.timeout", ...)` with positive millisecond values on PostgreSQL—it is ignored for `SELECT ... FOR UPDATE` and does not apply to advisory locks. Configure PostgreSQL `lock_timeout` (connection/session or `SET LOCAL lock_timeout`) so both `FOR UPDATE` and `pg_advisory_xact_lock` fail fast uniformly, and map SQLSTATE `55P03` / Spring's `PessimisticLockingFailureException` to HTTP `503 Service Unavailable`.
- **Side effects after commit:** Publish a domain event inside the transaction and run external calls in a `@TransactionalEventListener(phase = AFTER_COMMIT)`. The listener does not run without a transaction unless `fallbackExecution = true`. Writes inside an `AFTER_COMMIT` listener need `@Transactional(propagation = REQUIRES_NEW)`.
- **Durable side effects need an outbox:** `AFTER_COMMIT` listeners are in-memory and lost on a crash between commit and dispatch. Use them only for best-effort effects (cache refresh, notifications). When the side effect must eventually happen, write an outbox row in the same transaction and have a relay deliver it at-least-once. Consumers must be idempotent and must ignore stale events (compare a version or timestamp carried on the event with current state). Late evidence about an operation's outcome is not a stale event: record and assess it.
- **Idempotency and dedup live in PostgreSQL, in the same transaction:** Store the idempotency key or dedup marker with a unique constraint in the same transaction as the business write. When the operation includes an external call, commit the key and the intent before the call. A cache (Redis, Caffeine) may accelerate lookups but is never the system of record. Use `INSERT ... ON CONFLICT DO NOTHING/UPDATE`, not `MERGE`, for concurrent upserts.
- **Prefer one guarded atomic statement over read-modify-write:** For counters, balances, and state transitions use `UPDATE ... SET x = x + :d WHERE id = :id AND <precondition>` and check the affected-row count, instead of load, check, save. Bulk `UPDATE`/`DELETE` touching many rows runs in primary-key-ordered chunks so concurrent jobs lock in the same order.
- **Schema changes on busy tables:** Create indexes with `CREATE INDEX CONCURRENTLY` (it cannot run inside a transaction, so configure the migration tool to run that script non-transactionally).

### 2. Authentication & Security Hardening
- **Session-renewal compliance parity:** Enforce every compliance and exclusion invariant checked at login (e.g., account status, active self-exclusions including alias accounts sharing an `identity_hash`) identically across **all** session-issuing and token-renewal paths (login, refresh-token rotation, etc.).
- **Timing parity across all rejection paths:** Execute the same constant-cost dummy BCrypt comparison on *both* unknown-identifier and locked-account paths so response time cannot distinguish non-existent, wrong-password, and locked accounts.
- **Never trust raw `X-Forwarded-For` in application filters:** Parsing `X-Forwarded-For` directly lets any client spoof an arbitrary IP per request and bypass IP-based rate limits. Key rate limiters on `request.getRemoteAddr()` and delegate proxy header resolution to the servlet container (`server.request.header.forwarded.strategy: web-server` with `server.tomcat.remoteip.internal-proxies` restricted to trusted internal proxy CIDRs).
- **Fail fast on missing cryptographic keys outside `dev`:** Never silently generate ephemeral in-memory signing keys (e.g., RSA JWT keypairs) in production or staging. Require explicit key configuration by default (`allow-ephemeral-keys: false` in `application.yml`), allow ephemeral keys strictly in `application-dev.yml`, and throw an `IllegalStateException` on startup if keys are missing outside `dev`.
- **Injection and database privilege:** Allowlist any client-supplied sort field or identifier before it reaches a query; parameterize everything else, including values read back from the database. Run the application with a least-privilege DB role distinct from the migration role.

## Steps
1. **Map every concurrent write path** touching the same aggregate (e.g., login, refresh, logout, self-exclusion, wallet mutation) and document the global lock order in the Javadoc of every participating repository and transactional service; keep all of them in sync in the same commit when adding a lock tier.
2. **Audit every `@Transactional` boundary:**
   - Ensure no external HTTP/compliance calls run inside `@Transactional`.
   - Ensure any state read *before* an external call is re-verified *under lock* in the commit transaction.
   - Ensure child entities read after a parent lock were not pre-loaded into the JPA persistence context before the lock.
3. **Audit every security boundary:**
   - Verify all session-issuing and token-renewal paths (login, refresh, etc.) enforce the same compliance and shared-identity exclusion checks.
   - Verify timing parity on unknown-account and locked-account auth rejections.
   - Verify client IP comes from `request.getRemoteAddr()` with Tomcat `RemoteIp` restricted to internal proxies.
   - Verify signing keys fail fast on startup when `allow-ephemeral-keys` is `false`.
4. **Write deterministic concurrency tests** (see `skills/backend/spring-boot-testing.md`) against real PostgreSQL Testcontainers using `CountDownLatch` and test gates.

## Definition of Done
- [ ] Counters, lockouts, and single-use tokens are serialized under `PESSIMISTIC_WRITE` row locks with no lost updates.
- [ ] Expired lockout windows reset cleanly under lock before counting new attempts.
- [ ] All flows follow a documented global lock order, and lock-order Javadocs are synced across all participating repositories and services in the same commit.
- [ ] PostgreSQL `lock_timeout` bounds both `SELECT ... FOR UPDATE` and `pg_advisory_xact_lock`, with SQLSTATE `55P03` / `PessimisticLockingFailureException` mapped to `503 Service Unavailable`.
- [ ] Invariants checked before external calls are re-checked under lock before committing tokens or mutations.
- [ ] Login and all token-renewal paths enforce identical compliance and shared-identity exclusion checks.
- [ ] Scalar projections are used before locking when child entity state must be read fresh after the lock.
- [ ] Dummy BCrypt runs on both unknown-account and locked-account login rejections.
- [ ] Rate limiting uses `request.getRemoteAddr()` with trusted internal proxy config (no direct `X-Forwarded-For` parsing).
- [ ] Ephemeral JWT/signing keys are disabled by default and fail fast outside `dev`.
- [ ] Must-happen side effects use an outbox; idempotency keys are persisted in PostgreSQL in the same transaction as the write, or before the call when the operation includes an external one.
- [ ] External calls that change state meet the Definition of Done in [integrity and uncertain outcomes](../architecture/integrity-and-uncertain-outcomes.md).
- [ ] Deterministic concurrency integration tests pass against PostgreSQL.
