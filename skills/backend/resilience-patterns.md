# Skill: Resilience Patterns

**Owners:** Backend Developer (implementation), Architect (policy), QA Engineer (verification)

## Purpose
Protect outbound calls (HTTP, RPC, messaging, databases) from transient failures and cascading outages using timeouts, retries, and, where a remote service can fail persistently, circuit breakers.

## When to Use
- Any new or modified call to an external service, third-party API, or remote dependency.
- Reviewing a feature that adds network I/O.

## Policy Defaults
- **Timeouts:** Every outbound call has explicit connect and read timeouts. No unbounded calls.
- **Retries:** Up to **3 retries** (4 total attempts) with exponential backoff and jitter.
- **Retry scope:** Only transient failures (connection errors, timeouts, `429`, `502`, `503`, `504`), and for a call that changes state only when a repeat is safe. A repeat is safe only when the operation is idempotent by nature, or the downstream's contract guarantees deduplication for the same key and payload within a stated retention period that has not passed. Never retry other `4xx` client errors.
- **Uncertain outcomes:** After a timeout, a lost connection or an error that does not rule out an effect, the outcome of a state-changing call is unresolved until a definitive answer, also when retries are exhausted or the circuit is open. Without the guarantee above, reconcile first (query the downstream by idempotency key or business reference) and do not resend. Finding nothing does not prove that nothing happened: keep it `UNKNOWN` and escalate to a named owner. Never let time turn it into success or failure.
- **Metered or quota-limited APIs:** Budget retries against the provider quota. Honor `Retry-After`, and count retries toward the limit.
- **Circuit breaker:** For remote services and APIs. A database is normally protected by timeouts and bounded pools; record the reason for leaving a breaker out. Open after a sustained failure rate (default: 50% over a sliding window of at least 20 calls). Stay open for a fixed wait period, then allow a limited number of half-open trial calls.
- **Fallback:** Define an explicit fallback (cached value, degraded response, or a clear error) for every circuit-broken call. Never fail silently. For a state-changing call that may already have been sent, the fallback reports "not yet confirmed"; it never reports success or failure and never switches to another provider.
- **Bulkhead:** Bound concurrent calls to a downstream with fixed capacity using `@ConcurrencyLimit(<n>)` (requires `@EnableResilientMethods`). Virtual threads have no pool limit, so this replaces the throttle a thread pool used to provide. Note that `@ConcurrencyLimit` is **per-instance** (not cluster-wide) and **blocks** excess callers by default—size `<n>` per replica and use `ThrottlePolicy.REJECT` when fail-fast rejection is required.
- **Capacity with virtual threads:** `spring.threads.virtual.enabled=true` removes the thread-pool limit, not the real limit (HikariCP defaults to 10 connections and a 30 s `connection-timeout`). Size each `@ConcurrencyLimit` per replica at or below the pool it protects, and prefer fail-fast over queueing. Keep CPU-bound work on a small bounded pool and never pool virtual threads. On Java 21, `synchronized` around blocking I/O and native calls pin the carrier thread (the `synchronized` case was fixed in Java 24), so prefer `ReentrantLock` in our code and check libraries before enabling virtual threads. Avoid pool-starvation deadlocks: a task running on a bounded pool must never block waiting on another task queued to the same pool. Bound fan-out (do not spawn one virtual thread per input item), keep total connections (`pool size × replicas`) within PostgreSQL `max_connections`, and propagate context (MDC, security, tracing) with Spring's `ContextPropagatingTaskDecorator` on the Boot-managed executor (verify the bean wiring for your Boot version). To find pinning, record JFR `jdk.VirtualThreadPinned`.

## Steps
1. **Inventory outbound calls.** List every remote dependency touched by the change, with its criticality, whether it changes state, and the guarantee that makes a repeat safe, if there is one.
2. **Configure timeouts** on the client (e.g., `RestClient` / `WebClient`) and bind them through type-safe `@ConfigurationProperties` records.
3. **Configure retries** with a retry library (e.g., Resilience4j `Retry`): max attempts, backoff with jitter, and a predicate that retries only transient exceptions and status codes.
   - Versions: `@Retryable`, `@ConcurrencyLimit`, `maxRetries` (default 3) and retry-on-any-exception are from the [Spring reference](https://docs.spring.io/spring-framework/reference/core/resilience.html), checked 27 December 2026; Resilience4j 2.4.0 adds Spring Boot 4 support ([releases](https://github.com/resilience4j/resilience4j/releases), same date). Other version-specific statements in this skill are unverified.
   - Spring Framework 7 option: `@Retryable` (import `org.springframework.resilience.annotation.Retryable`) with `@EnableResilientMethods` on a `@Configuration` class. Use `maxRetries = 3` (4 total attempts, matching the policy default), plus `delay`, `multiplier`, `jitter`, `maxDelay`, and always set `includes` (or a `MethodRetryPredicate`) for transient exception types, since `@Retryable` retries all exceptions by default. It does not open circuits, so step 4 still applies.
   - With `@Transactional` on the same method, each retry attempt runs in a new transaction.
   - `@Retryable` also wraps `@Cacheable` (each attempt re-checks the cache), and `@Async` wraps `@Retryable` (all attempts run on the async thread).
4. **Configure the circuit breaker** (e.g., Resilience4j `CircuitBreaker`): sliding window, failure rate threshold, wait duration in open state, and permitted calls in half-open state.
   - Spring Framework 7 resilience annotations include no circuit breaker ([reference](https://docs.spring.io/spring-framework/reference/core/resilience.html), checked 27 December 2026); no native rate limiter is assumed (unverified), and `@ConcurrencyLimit` has no fallback attribute. Keep Resilience4j (or an equivalent) for the circuit breaker and implement fallbacks in the calling service. Prefer a maintained rate-limiter library over a hand-written one.
5. **Apply decorators in a consistent order** (typically: circuit breaker wraps retry, retry wraps the timed call). Document the order in code comments or the design note, configure it explicitly and test it: annotation defaults may apply a different order.
6. **Define the fallback** and make its behavior visible in logs and metrics.
7. **Expose metrics** for retries, circuit state transitions, and rejected calls (see the Observability skill).
8. **Verify with tests** (see the Spring Boot Testing skill):
   - Retry succeeds after transient failures and stops after the configured maximum.
   - Non-retryable `4xx` responses (all but `429`) are not retried.
   - Circuit opens after the threshold, rejects calls while open, and recovers through half-open.
   - Timeouts fire within the configured duration.
   - A state-changing call whose effect happened but whose reply was lost stays unresolved and is not repeated without that guarantee.

## Definition of Done
- [ ] Every outbound call has timeouts and a stated retry policy, which may be no retry; each remote service has a circuit breaker; a database or other pooled dependency has one or a recorded reason for none.
- [ ] Retry scope is limited to transient failures on reads and on calls that are safe to repeat; any other unresolved state-changing call is reconciled or escalated, not resent.
- [ ] Fallback behavior is defined, documented, and tested.
- [ ] Resilience events are exposed as metrics and logged without secrets or PII.
- [ ] Tests cover retry, circuit-open and timeout behaviour, using the verification methods required by `## Quality standard` in `workflows/engineering-lifecycle.md`.
