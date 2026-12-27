# Skill: API Design

**Owners:** Architect (contract), developers (implementation), Security Reviewer (auth and data exposure), Code Reviewer (consistency), QA Engineer (contract verification)

## Purpose

Produce a contract that consumers can rely on, agreed before implementation.

## When to Use

- A new or changed API, event or webhook that another component or party consumes.

## Standards

- **Contract first.** HTTP APIs use OpenAPI 3.1. Publishing and drift checks: [OpenAPI documentation](openapi-documentation.md).
- **Resources and methods:** nouns for resources, plural collections, standard method and status semantics. Model an action as a sub-resource only when no resource fits.
- **Naming:** paths lowercase `kebab-case` (`/v1/order-items/{orderItemId}`), no trailing slash; parameters and JSON fields `camelCase`; booleans read as questions (`isActive`); HTTP headers `Title-Kebab-Case` (`Idempotency-Key`); timestamps ISO 8601 UTC; enum values and error codes `UPPER_SNAKE_CASE`; `operationId` verb-noun `camelCase`; schema names `PascalCase`.
- **One error format:** problem details as defined by [RFC 9457](https://www.rfc-editor.org/rfc/rfc9457) (checked 27 December 2026), with a stable machine-readable code and field errors, and no internal detail.
- **Bounded results:** collections are paginated with a default and a maximum size; define filtering, sorting and bulk or asynchronous operations where needed, and HTTP caching where it helps.
- **Safe repetition:** every state-changing operation says whether it can be repeated. Where a repeat would cause harm, require an idempotency key for creates and financial operations, and a version precondition (`If-Match` with `ETag`) for updates. State what happens when a key is reused with a different payload or while the first request is running, and how long a key is remembered (longer than the client's retry window, and never forgotten while the operation is unresolved). Keys are scoped to the authenticated caller and operation, and replay and lookup apply the same authorisation as the original request. A failed precondition on a retried update may mean the caller's own update succeeded; storage follows [concurrency](concurrency-and-security-hardening.md).
- **Outcomes a caller can rely on:** state which responses are final, which errors guarantee that nothing took effect, and how a caller looks up an operation by its key, including what "not found" means. An accepted or unresolved operation is reported as such, never as success or failure.
- **Security, deny by default:** each operation declares its scheme and the authorisation rule, including object-level ownership. User-facing: OAuth 2.0 / OpenID Connect, with scopes or roles per operation. Partners: scoped API keys in a header. Service to service: client credentials or mutual TLS, least privilege. Webhooks: signed payloads with timestamped replay protection. Credentials never travel in query strings. Document `401` and `403`.
- **Bounded input and output:** fields are explicitly required or optional and inputs have limits (length, range, item count, payload size); responses return only what the consumer needs, with personal data identified and justified.
- **Rate limits follow risk:** limit what is public, unauthenticated, expensive, abusable (login, sending messages, money) or protecting a scarce dependency. Where limited, document the limit headers and return `429` with `Retry-After`. Externally reachable endpoints are limited unless a recorded reason says otherwise; an internal, bounded endpoint may have none, with the reason recorded.
- **Compatibility:** additive changes by default. A breaking change needs a new version, a migration note and a deprecation period agreed with consumers.

## Steps

1. Take consumer journeys, business rules and data needs from the requirement.
2. Model resources, operations and the errors of each.
3. Decide authorisation, repetition safety, pagination and limits per operation.
4. Write the contract with realistic examples and schema constraints, plus a short endpoint summary (method, path, purpose, statuses, repetition safety, authorisation) and the main trade-offs.
5. Assess compatibility against the current contract.
6. Review with consumers. Do not finalise authorisation or sensitive-data exposure without the Security Reviewer.

## Definition of Done

- [ ] The contract is valid and has examples and constraints.
- [ ] Inputs are bounded, and personal data in responses is justified and reviewed with the Security Reviewer.
- [ ] Errors use one format.
- [ ] Each operation states authorisation, repetition safety and, for collections, bounds; state-changing operations state which responses are final and how an outcome is looked up.
- [ ] Rate limits are set where risk calls for them, or their absence explained.
- [ ] Compatibility impact is stated.
- [ ] The contract exposes no storage schema or framework detail.
