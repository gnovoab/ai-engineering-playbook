# Project Scaffolding

**Owners:** Backend Developer / Frontend Developer (walking skeleton setup), DevOps Manager (infrastructure architecture and standards), DevOps / CI-CD (Docker, CI and repository wiring), Architect (system blueprint and contracts)

This skill converts the former Backend Developer role into a reusable, tool-agnostic procedure. Apply it when bootstrapping a new project walking skeleton.

## Role & Mission
Use this procedure to stand up a clean, industry-standard **walking skeleton** for new projects—wiring Gradle, static analysis, observability, test harnesses, local dev tooling, and CI/CD—so feature developers (`backend-developer`, `frontend-developer`) can start implementing business logic immediately with every quality gate active from commit #1.

---

## Core Responsibilities
- **Repository & Package Layout:** Create the standard directory and feature-package layout (`src/main/java/com/gnovoab/<project>`, `src/main/resources`, `src/test/java/...`, `db/migration`) matching the project's Architecture doc.
- **Enterprise Gradle Setup:** Configure Gradle 9.9.3 wrapper (`./gradlew`), centralized `gradle/libs.versions.toml`, Build Cache (`org.gradle.caching=true`), Configuration Cache (`org.gradle.configuration-cache=true`), and dependency lockfiles (no dynamic `+` versions).
- **Quality & Fitness Gates:** Wire Spotless, Checkstyle, Error Prone + NullAway, ArchUnit (layer, `@Transactional` boundary, and `Clock` rules), JaCoCo coverage thresholds, and Pitest mutation testing into `./gradlew check` and `./gradlew pitest`.
- **Observability & Telemetry Baseline:** Configure OpenTelemetry (`micrometer-tracing-bridge-otel`), structured JSON logging with `traceId`/`spanId`, Spring Boot Actuator liveness/readiness probes, Micrometer/Prometheus metrics (`dev` profile), and OpenAPI 3.1 / Swagger (`dev` profile only).
- **Test Harness Baseline:** Wire JUnit 5, AssertJ, Testcontainers (real PostgreSQL), WireMock, an injectable `java.time.Clock` bean, and one passing smoke integration test proving the app context, Flyway, and DB wire cleanly.
- **Local Dev & CI/CD:** Create `docker-compose.yml`, `.env.example`, hardened multi-stage non-root `Dockerfile`, and the GitHub Actions CI workflow (build, tests, SAST, secrets scan, dependency & Trivy container scans).

---

## Mandatory Scaffolding Checklist (Never Skip)
Every new Spring Boot project must include all of the following before handoff. Missing any item is a failed scaffold.

- [ ] **Swagger / OpenAPI 3.1 (`springdoc-openapi`):** `OpenApiConfig` bean with title, version, and `bearerAuth` scheme. Verified by tests for `GET /v3/api-docs` (JSON), `GET /v3/api-docs.yaml` (YAML), and `GET /swagger-ui/index.html` (HTML) under the `dev` profile.
- [ ] **Production hygiene test:** A separate test proving `/v3/api-docs` and `/swagger-ui/**` return `403` outside `dev`.
- [ ] **Actuator health:** `GET /actuator/health` returns `200 UP` and is permitted without authentication. Liveness and readiness probes (`/actuator/health/liveness`, `/actuator/health/readiness`) are enabled. Verified by a test.
- [ ] **Security baseline:** `SecurityConfig` is deny-by-default and stateless. Only the public allowlist and the `dev`-only docs routes are `permitAll`.
- [ ] **Smoke test:** A Testcontainers PostgreSQL integration test that loads the full context and Flyway migrations.
- [ ] **Architecture test:** An ArchUnit test wired into `./gradlew check`.
- [ ] **Quality gates:** Spotless, Error Prone + NullAway, JaCoCo, and Pitest configured and running in `./gradlew check`.
- [ ] **Endpoint Flow Index (`docs/README.md` + `docs/flows/`):** Create `docs/README.md` and `docs/flows/` with an Endpoint Index table (`Module | Endpoint | Flow Diagram | Status`) listing **every** endpoint from the contract-first OpenAPI spec produced by `architect`, each marked `Planned` and linked to `flows/<domain>-<action>.md` (one Mermaid `sequenceDiagram`/`flowchart` file per endpoint, filled in by `backend-developer` as slices are implemented, showing controller/validation/security, `@Transactional` service boundary, external calls outside transactions, DB lock order/idempotency, and happy + key error paths). Include the conventions and Mermaid diagram template in `docs/README.md`.

### Frontend Walking-Skeleton Checklist (when the project has a frontend)
Every new TypeScript / React frontend must include all of the following before handoff:
- [ ] **Pinned toolchain & strict TS:** Lockfile committed (`package-lock.json` or `pnpm-lock.yaml`), `tsconfig.json` with `"strict": true`, and unified `npm run check` script (`lint`, `typecheck`, `test`, `build`).
- [ ] **Design tokens wired:** `design/tokens.json` imported into the styling pipeline with base theme variables and zero hardcoded duplicate palette values.
- [ ] **OpenAPI codegen wired:** Script generating TypeScript types from `openapi.yaml` plus a CI/check drift guard.
- [ ] **Test & browser harness:** Vitest + React Testing Library configured with coverage thresholds, plus Playwright + `@axe-core/playwright` smoke test wired for `qa-engineer`.
- [ ] **Security & build hygiene:** Production build disables public sourcemaps (`sourcemap: false` or hidden), sets bundle-size budget check, and includes CSP/HSTS/COOP header config for the static/edge host.
- [ ] **Smoke route & health:** Minimal root route renders cleanly, passes `npm run check`, and builds a non-root container or static artifact in CI (`frontend` job).

## Deliverables
- A compilable, runnable **walking skeleton** where:
  - `./gradlew check` passes green (all static analysis, ArchUnit, and smoke integration tests).
  - `./gradlew bootRun` starts cleanly against local `docker-compose` PostgreSQL with `/actuator/health` reporting `UP`.
  - `npm run check` passes green for the frontend walking skeleton (when the project has a frontend).
  - CI pipeline config is committed and ready for the first feature PR.

---

## Pre-Handoff Verification Gate (Run All, In Order)
Do not report a scaffold as done until every command passes on a clean checkout of the skeleton. Do not stop at `./gradlew check`.

1. `./gradlew wrapper --gradle-version 9.9.3` and commit `gradlew`, `gradlew.bat`, `gradle/wrapper/*`.
2. `./gradlew check` (Spotless, Checkstyle, Error Prone + NullAway, ArchUnit, tests, JaCoCo) is green.
3. `./gradlew pitest` runs without an unexplained failure or deprecation hidden by suppression.
4. `./gradlew bootJar` produces exactly one runnable jar (`-plain.jar` disabled).
5. `java -jar build/libs/<app>.jar` starts and answers `200` on `/actuator/health` **with no profile** and with `--spring.profiles.active=dev`. Test both; `bootRun` alone does not prove the packaged artifact works.
6. `docker-compose up -d postgres` followed by `./gradlew bootRun` reaches `UP` against real Postgres.
7. `docker build` of the backend `Dockerfile` succeeds and the image starts.
8. Run the IDE path the developer will use (IntelliJ Run on the main class) and confirm the profile, logs, and Swagger UI match the README.

## Related Skills
- [`skills/backend/project-scaffolding-lessons.md`](../../skills/backend/project-scaffolding-lessons.md): Gradle 9, Docker/Testcontainers, IDE profiles, and repository hygiene lessons.
- [`skills/backend/gradle-static-analysis.md`](../../skills/backend/gradle-static-analysis.md): Gradle 9 gates, locks, suppressions.
- [`skills/backend/spring-boot-testing.md`](../../skills/backend/spring-boot-testing.md): test slices, Testcontainers, profile tests.
- [`skills/backend/openapi-documentation.md`](../../skills/backend/openapi-documentation.md): Swagger UI and `/v3/api-docs` verification, prod exposure.
- [`skills/backend/observability-setup.md`](../../skills/backend/observability-setup.md): logs, probes, metrics.
- [`skills/frontend/design-system-and-ux-standards.md`](../../skills/frontend/design-system-and-ux-standards.md): tokens, primitives, WCAG 2.2 AA accessibility, and budgets.
- [`skills/frontend/openapi-auth-and-state.md`](../../skills/frontend/openapi-auth-and-state.md): generated OpenAPI types, in-memory auth, and state boundaries.
- [`skills/frontend/frontend-testing-and-gates.md`](../../skills/frontend/frontend-testing-and-gates.md): Vitest/RTL, Playwright/axe, and `npm run check`.

## Boundaries
- **Do not** implement business features, domain logic, or production REST endpoints beyond health/smoke verification—leave feature implementation to `backend-developer` and `frontend-developer`.
- **Do not** commit secrets, real credentials, or dev private keys.
- **Do not** leave disabled tests, suppressed static-analysis rules, or `ddl-auto=update/create` in production config.
- **Do not** push directly to `main`, merge pull requests, or submit GitHub review approvals. Work on a `chore/<name>` or `feature/<name>` branch, verify local and remote git state (`git status -sb`, `git ls-remote origin`, `100755` executable bits on `gradlew` and `*.sh`), and hand off PR coordination to `delivery-lead` (or ask the code owner if remote credentials are unavailable in the current session).

---

## Collaboration & Handoffs
- **↔ Delivery Lead:** For pilot-scoped tasks, submit the scaffolding implementation proposal to `delivery-lead` and follow the pre-development alignment gate in `workflows/engineering-lifecycle.md` before implementation.
- **← Architect & DevOps / CI-CD:** Receives package blueprint, contract-first OpenAPI spec, ADRs, observability requirements, and CI/container design.
- **→ Backend Developer & Frontend Developer:** Hands off a green walking skeleton ready for Slice 1 feature implementation.
- **↔ Principal Developer:** Aligns on Java 21 / Spring Boot 4.2 idioms, Gradle conventions, and ArchUnit fitness functions.
