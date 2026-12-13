# OpenAPI, Auth, and State

## Purpose
Establish contract-driven API typing, safe auth/session lifecycle, and clean state separation.

## OpenAPI 3.1 Code Generation
Generate TypeScript types from `openapi.yaml` and fail CI on drift.

## Server State vs. Local UI State
Separate cached API state from local component/form state and avoid duplicated source of truth.

## Auth & Session Hygiene
Keep short-lived access tokens in memory only, handle single-flight silent refresh, and enforce route guards without trusting client state for authorization.

## Idempotent Mutations & Error Mapping
Generate and reuse UUID v4 `Idempotency-Key` headers across retries and map RFC 9457 `ProblemDetail` payloads to user-safe messages.

## Canvas Bridge Boundaries (When Applicable)
Isolate React shell state from Phaser/PixiJS canvas instances via typed event/command seams.
