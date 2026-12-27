# Skill: Frontend Testing & Quality Gates

**Owners:** Frontend Developer (unit/component tests & gate compliance), QA Engineer (test strategy, Playwright E2E & axe checks), DevOps / CI-CD (CI wiring & artifact publishing), Code Reviewer (suppression review)

## Purpose

Define deterministic frontend testing standards, mandatory auth/security negative tests, QA-owned live-browser accessibility checks, and a single non-bypassable `npm run check` gate shared identically by local development and CI.

## When to Use

- Bootstrapping frontend tooling, scripts, coverage rules, or CI workflows.
- Implementing any frontend feature, bug fix, or auth/state change.
- Diagnosing a failing `npm run check`, Vitest coverage gap, or Playwright E2E/axe failure.

## Standards

### 1. Unified Local & CI Gate (`npm run check`)

- **Single entry point:** `npm run check` runs `api:check`, `format:check`, `lint` (`--max-warnings=0`), `typecheck` (`tsc --noEmit`), `test:coverage`, and `build` in sequence.
- **Local/CI parity:** CI invokes `npm run check` directly with zero skipped steps or weakened flags so local green predicts CI green.

### 2. Linting & Formatting

- **ESLint rulesets:** Enforce `typescript-eslint` (type-aware where feasible), `eslint-plugin-react-hooks`, `eslint-plugin-jsx-a11y`, and `no-restricted-globals` forbidding raw `fetch` outside `src/api/`. Treat warnings as errors (`--max-warnings=0`).
- **Prettier:** Enforce formatting via `npm run format:check`. Formatting is automated and never debated in code review.

### 3. Unit & Component Tests (Vitest + React Testing Library)

- **Accessible queries first:** Query elements by user-facing semantics (`getByRole`, `getByLabelText`, `getByText`). Never select by CSS classes or fragile DOM hierarchy; use `data-testid` only when no accessible role exists.
- **Real user interactions:** Drive inputs, clicks, and keyboard navigation with `@testing-library/user-event` rather than low-level `fireEvent`.
- **Boundary mocking:** Intercept HTTP requests at the network boundary (MSW or typed `src/api/` client boundary) instead of mocking internal hooks or component state.
- **Deterministic waits:** Never use `waitForTimeout` or fixed sleeps. Await observable DOM changes (`findBy*`, `waitFor`) and control timers/clocks explicitly when testing debounces or countdowns.

### 4. Coverage Thresholds & Gate-Weakening Ban

- **Minimum thresholds:** Enforce at least `80%` lines, statements, functions, and branches in Vitest coverage configuration.
- **Non-vacuous verification:** Derive coverage scope mechanically from production source roots (or an equivalent measured include configuration), verify every configured coverage target resolves to real source files, thresholds are nonzero, and coverage verification fails the gate on violation. A green run with zero matched files or excluded feature files is a gate failure, not a pass. Cover real app wiring/providers/router and store behavior where that wiring is under test rather than hand-built substitutes.
- **Strict exclusion scope:** Only entry bootstrap (`src/main.tsx`), test setup files, and generated OpenAPI type files may be excluded from coverage. Never exclude UI components, hooks, state, or business logic. Every exclusion must be explicit in configuration, have a short justification, and be reviewed by the Code Reviewer when changed.
- **No gate weakening:** Unapproved `eslint-disable`, `@ts-ignore`, `@ts-expect-error`, `it.skip` / `test.skip`, lowered coverage thresholds, or weakened assertions are prohibited. Narrowly scoped suppressions (`eslint-disable`, `@ts-ignore`, `@ts-expect-error`, justified exclusions limited to the documented scope) need an inline justification comment and Code Reviewer approval; skipped or disabled tests, lowered thresholds, and weakened assertions require the documented non-security exception record per `## Quality standard` in `workflows/engineering-lifecycle.md` (no exception waives security-relevant gates/tests, required checks, SHA-bound review, or owner-only merge, and existing security holds remain).

### 5. Mandatory Negative Auth & Security Tests

Every frontend with authentication must include automated unit/integration tests proving:

- **Zero Web Storage leakage:** `localStorage` and `sessionStorage` contain no access tokens, refresh tokens, or credentials across login, silent refresh, and error paths.
- **Single-flight `401` refresh:** Concurrent `401` responses trigger exactly one refresh request, replay queued callers once on success, and terminate without infinite loops on refresh failure.
- **Logout & revocation wipe:** Explicit logout and terminal revocation responses immediately clear in-memory tokens, purge cached server state, and redirect unauthenticated users cleanly.

### 6. QA-Owned Live-Browser E2E & Accessibility (`qa-engineer`)

- **Separate from fast gate:** Configured existing required checks (including Playwright E2E and `@axe-core/playwright` scans where required) remain mandatory and run in a dedicated E2E stage outside fast `npm run check`; never remove or weaken them. Scenario-driven browser-test scoping—including whether per-slice E2E/axe runs are required—follows `## Quality standard` in `workflows/engineering-lifecycle.md`: per-slice scenario/verification-method scoping is the CASINO trial rule, and other projects follow `### Other projects during the trial` (per-slice Playwright E2E and axe checks for frontend slices). Axe WCAG 2.2 AA checks for UI changes remain required.
- **Zero serious/critical violations:** Every tested route and modal state must report zero `serious` or `critical` axe violations.
- **Automation is not conformance:** An accessibility claim also needs the manual keyboard and screen-reader procedure in [accessibility](../design/accessibility.md), and states what was not checked.
- **Deterministic locators & CI artifacts:** Use Playwright auto-waiting semantic locators (`getByRole`, `getByLabel`), forbid `waitForTimeout`, and upload failure traces, screenshots, and axe reports as CI artifacts.

### 7. Deterministic CI Discipline

- Do not blindly re-run CI to bypass deterministic test, lint, typecheck, or build failures. Reproduce locally, root-cause the defect or flake, and fix it before re-pushing.

## Steps

1. **Configure scripts** in `package.json` so `npm run check` chains `api:check`, `format:check`, `lint`, `typecheck`, `test:coverage`, and `build`.
2. **Write component & hook tests** using Vitest, RTL accessible queries, `userEvent`, and MSW boundary handlers covering happy, empty, validation, and `ProblemDetail` error paths.
3. **Add negative auth tests** verifying zero Web Storage token writes, single-flight `401` refresh, and logout/revocation state clearing.
4. **Run `npm run check`** locally and resolve every warning, type error, and coverage gap without suppressions.
5. **Coordinate with `qa-engineer`** to add or update Playwright journeys and `@axe-core/playwright` scans for the slice.

## Common Failure Modes

- Querying by `.class-name` or `container.querySelector`, coupling tests to styling instead of accessibility.
- Adding `waitForTimeout(500)` to mask async race conditions, creating flaky CI pipelines.
- Mocking internal React hooks instead of the HTTP boundary, allowing broken `src/api/` contracts to pass tests.
- Excluding feature files from coverage or adding `eslint-disable` comments to make `npm run check` pass.

## Definition of Done

- [ ] `npm run check` (`api:check`, `format:check`, `lint --max-warnings=0`, `typecheck`, `test:coverage`, `build`) runs identically locally and in CI and passes cleanly.
- [ ] ESLint enforces `typescript-eslint`, `react-hooks`, `jsx-a11y`, and `no-restricted-globals` for `fetch` outside `src/api/`.
- [ ] Vitest + RTL tests use accessible queries, `userEvent`, boundary mocking, and zero `waitForTimeout`.
- [ ] Coverage meets `>= 80%` across lines, statements, functions, and branches with no UI/business logic excluded, explicit justified exclusions only, mechanically verifiable non-vacuous scope, and no unapproved suppressions.
- [ ] Negative auth/security tests cover zero Web Storage token persistence, single-flight `401` refresh, and logout/revocation state wipe.
- [ ] Configured required checks remain green; where required by the Quality standard (CASINO trial scenario/verification method) or `### Other projects during the trial` (per-slice frontend checks), QA-owned Playwright E2E + `@axe-core/playwright` suite passes with zero `serious`/`critical` WCAG 2.2 AA violations for UI changes and uploads failure artifacts in CI.
