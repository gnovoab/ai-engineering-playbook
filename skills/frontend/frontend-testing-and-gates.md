# Frontend Testing and Gates

## Purpose
Define deterministic frontend test standards and the unified `npm run check` quality gate.

## Unified Local & CI Gate (`npm run check`)
Wire `lint`, `typecheck`, `test` (with coverage thresholds), and `build` into a single non-bypassable command.

## Unit & Component Testing (Vitest + RTL)
Write behavior-focused tests using accessible queries (`getByRole`, `getByLabel`) and mocked API boundaries.

## Live-Browser E2E & Accessibility (`qa-engineer` Owned)
Run deterministic Playwright journeys with zero `waitForTimeout` and per-slice `@axe-core/playwright` checks.

## Auth & Security Negative Tests
Verify unauthenticated redirects, expired-token refresh failure, and absence of tokens in Web Storage.

## Gate Hygiene (No Suppressions)
Prohibit unapproved `@ts-ignore`, `eslint-disable`, `it.skip`, weakened assertions, or lowered coverage thresholds.
