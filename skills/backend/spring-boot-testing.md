# Skill: Spring Boot Testing (Unit & Integration)

**Owners:** Backend Developer (authoring), QA Engineer (strategy and coverage), DevOps / CI-CD (CI execution)

## Purpose
Write fast, deterministic unit tests and realistic integration tests for Spring Boot services so that every feature and bug fix is verified at the right level. Product QA independently verifies integrated product journeys and reuses these suites without replacing QA Engineer technical test ownership (see [Product QA Journey Assurance](../product/product-qa-journey-assurance.md)).

## When to Use
- Implementing any feature or bug fix.
- Adding a new controller, service, repository, client, or configuration.
- Closing a JaCoCo coverage gap.

## Test Levels
Techniques to choose from, not a required test set for ordinary behaviour. `## Quality standard` in `workflows/engineering-lifecycle.md` decides what must be proven; pick the cheapest level that proves it. Mandatory auth, authorization and abuse-case negative tests, security boundaries, and existing required checks (Spotless, Error Prone, NullAway, ArchUnit, JaCoCo, Pitest, and the rest) remain mandatory and are never weakened.

- **Unit tests:** Pure business logic, mappers, and validators. No Spring context. Use JUnit 5, AssertJ, and Mockito.
- **Slice tests:** Single-layer verification such as `@WebMvcTest` for controllers and `@DataJpaTest` for repositories. Mock collaborators at the slice boundary.
- **Integration tests:** Full wiring with `@SpringBootTest` and real infrastructure via Testcontainers (database, message broker). Use WireMock for external HTTP services.
- **Concurrency integration tests:** Deterministic multi-threaded tests against real PostgreSQL (Testcontainers) using `CountDownLatch`, `ExecutorService`, and test gates (e.g., a controllable compliance port wrapper) to verify parallel bursts, single-winner token rotations, TOCTOU races during external calls, and deadlock-free lock ordering.
- **Contract checks:** Validate responses against the OpenAPI 3.1 spec (see the OpenAPI Documentation skill).

## Standards
- **Deterministic:** No `Thread.sleep`. Use Awaitility for async assertions. Control time with a `Clock` bean.
- **Isolated:** Each test creates its own data. Clean up or use transactional rollback.
- **Naming:** Method names stay technical (`methodUnderTest_scenario_expectedOutcome`). Every test class and every `@Test` method also has a JUnit `@DisplayName` in plain language, so reports explain the behavior without reading the code. `@DisplayName` is not an OpenAPI annotation. Swagger operation names come from `@Operation(summary = "...")`.
- **Structure:** Arrange, Act, Assert, with one behavior per test.
- **Assertions:** Assert observable outcomes (status codes, response bodies, persisted state, emitted events) rather than internal calls.
- **Invariants and fixes:** For acceptance criteria that state an invariant (balance never negative, idempotent replay), add a property-based test alongside example tests (jqwik is an example, not a mandatory dependency). A bug-fix commit that modifies an existing assertion must say why in the commit message, and reviewers flag it.
- **Shared setup:** Reuse Testcontainers through a shared base class, with containers started once per test suite.
- **Test data:** Use builders or fixtures. No production data.
- **Bean overrides:** Use `@MockitoBean` and `@MockitoSpyBean` (`@MockBean` and `@SpyBean` were removed in Spring Boot 4.0). Use `@TestBean` for fakes with real behavior, such as a fixed `Clock`. `@TestBean` replaces the bean without AOP proxies, so `@Transactional` and `@Retryable` do not apply to the override. Test those behaviors separately. A bean override proves only the collaboration contract; it does not prove the real bean wiring, configuration binding, or proxy behavior.
- **Configuration binding and wiring:** Test `@ConfigurationProperties` binding, cross-field validation/invariants, and operating-envelope limits through real application wiring (the application context with real property sources, or `ApplicationContextRunner` for isolated binding failures). Hand-built configuration objects or overrides do not prove binding; do not substitute them where binding or startup wiring is under test.
- **Migration compatibility:** For Flyway schema changes, use Testcontainers PostgreSQL to run the migration chain and verify resulting constraints, backfills, and query behavior. Where existing data can exist, include a seeded prior-version/legacy-schema upgrade test that proves the new migration remains compatible.
- **Lifecycle and boundary tests:** For leases, expiry, state machines, and multi-step lifecycle flows, assert before/at/after transition boundaries deterministically (expiry, renewal, crash/recovery, terminal states) against real persistence where it matters, including rejected invalid transitions. Cover negative boundaries (expired/revoked credentials, missing ownership, out-of-range values, exhausted limits) proportionately to risk.
- **Testcontainers:** Declare each container as `@Bean @ServiceConnection` in a shared `@TestConfiguration(proxyBeanMethods = false)` class. Use `@DynamicPropertySource` only for properties `@ServiceConnection` cannot supply.

## Steps
Apply the steps the chosen level needs.
1. **Identify the behavior** from the acceptance scenarios and contract (Architect).
2. **Write unit tests** for business rules, edge cases, and error paths.
3. **Write slice tests** for controller mapping, validation, and error responses (`ProblemDetail`). Cover a malformed body and a constraint violation, each returning 400 `ProblemDetail` without leaking internal class or parser text.
4. **Write integration tests** for the full request path:
   - Start the application context with Testcontainers.
   - Call the endpoint with `RestTestClient` (`@AutoConfigureRestTestClient`).
   - Verify persistence and outbound calls (WireMock).
   - Exercise real `@ConfigurationProperties` binding and cross-field validation through application wiring, not a hand-built configuration object.
   - For schema changes, run Flyway migrations against Testcontainers PostgreSQL, including a seeded prior-schema upgrade when compatibility matters.
   - Cover lifecycle transitions at before/at/after boundaries and negative boundaries proportionate to risk.
5. **Verify the Swagger endpoint** in an integration test: `/v3/api-docs` returns 200 and contains the new operation.
6. **Cover resilience behavior** (retry, circuit open, timeout) using the Resilience Patterns skill, and the failure walk in [integrity and uncertain outcomes](../architecture/integrity-and-uncertain-outcomes.md) for external calls that change state.
7. **Write concurrency integration tests** for any lock-protected or multi-step flow (e.g., brute-force bursts, concurrent refresh token rotation, self-exclusion racing an external compliance call, and cross-flow lock ordering) using `CountDownLatch` and deterministic gates—never `Thread.sleep`.
8. **Run and measure:** `./gradlew test jacocoTestReport jacocoTestCoverageVerification`. Confirm that coverage meets thresholds with meaningful assertions.

## Troubleshooting
- **Flaky test:** Find the shared state or timing dependency and fix it. Do not add retries to tests or `@Disabled`; the only exception is a documented non-security exception record per `## Quality standard` in `workflows/engineering-lifecycle.md` (a tracked issue alone is not an exception; security tests are never disabled; no exception waives security-relevant gates/tests, required checks, SHA-bound review, or owner-only merge, and existing security holds remain).
- **Slow suite:** Reuse the Spring context and containers. Move pure logic into unit tests.
- **Low coverage on a branch:** Add a test for the branch. Do not exclude it.

## Definition of Done
- [ ] Behavior, edge cases, and error paths are proven per `## Quality standard` in `workflows/engineering-lifecycle.md`.
- [ ] Configuration binding and cross-field validation are tested through real application wiring, not hand-built substitutes or overrides.
- [ ] Schema changes include Flyway migration compatibility tests against Testcontainers where applicable.
- [ ] Lifecycle transitions at before/at/after boundaries and negative boundaries are covered proportionate to risk.
- [ ] Concurrency integration tests verify parallel bursts, single-winner mutations, TOCTOU windows, and lock ordering against real PostgreSQL where applicable.
- [ ] Swagger endpoint test confirms the feature is documented.
- [ ] Every test class and `@Test` method has a `@DisplayName` that states the behavior.
- [ ] No flaky, skipped, or disabled tests remain except under the documented non-security exception record in `## Quality standard` (security tests are never disabled).
- [ ] `./gradlew check` passes with coverage thresholds met.
