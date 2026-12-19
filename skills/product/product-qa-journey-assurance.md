# Skill: Product QA Journey Assurance & Evidence Freshness

**Owners:** Product QA (journey assurance and independent product acceptance), QA Engineer (engineering automation, technical regression, and test strategy), DevOps / CI-CD (non-production environments and observable evidence), Security Reviewer (non-production access and data boundaries)

## Purpose
Define how Product QA independently verifies running integrated products from the customer's perspective, keeps journey evidence fresh and trustworthy, and reuses engineering automation without duplicating or replacing it. Engineering keeps ownership of unit, component, integration, contract, and technical regression testing; Product QA owns independent product acceptance evidence.

## When to Use
- A change affects a customer journey, browser flow, cross-service workflow, asynchronous process, scheduled job, final business state, or failure and recovery path.
- A release, milestone, or product acceptance request needs fresh end-to-end evidence.
- Prior product acceptance evidence is stale, invalidated, or incomplete.
- A critical journey lacks verification coverage or a synthetic check is being considered.

## Standards

### Customer journey catalogue
- Maintain a customer journey catalogue prioritised by business impact and risk. Prioritise by customer outcome, trust and safety, revenue or cost impact, number of customers affected, change history, and prior failures.
- Each entry records: journey ID; customer goal; critical steps; participating services, APIs, and UI surfaces; final business state; acceptance-criteria references; business-impact and risk rationale; required environments and synthetic data class; required verification level; invalidation triggers; owner and evidence status.
- Review the catalogue on concrete events (product change, release, incident, feedback), not continuous inference or polling. Store it in existing project planning or evidence records; do not create a new tracker, board fields, labels, or statuses.

### Verification levels
Select the minimum sufficient verification level for the change and risk, and raise it when the change or evidence gap warrants.

| Level | What it proves | Typical use |
| --- | --- | --- |
| **V1 — Evidence review and reuse** | Engineering automation or existing evidence covers the journey and executed on the exact bound artifact; Product QA independently checks coverage, execution result, and applicability | Low-risk change or unchanged journey with fresh engineering evidence |
| **V2 — Controlled non-production end-to-end** | The integrated browser/API journey works against the deployed non-production artifact and produces the correct final business state | Default for a changed customer-visible journey |
| **V3 — Async, scheduled, and failure-recovery** | Queue and async processing, scheduled jobs, retry and idempotency, dependency failure or restart, and recovery reach correct final state | Changes touching asynchronous, scheduled, persistence, or failure-handling behavior |
| **V4 — Cross-service and release acceptance** | Critical multi-service or cross-release journeys pass with independent product acceptance evidence | Milestone, release, critical journey, or high-impact change |

- A higher level requires all prior-level expectations for the journey unless explicitly recorded as not applicable. Do not claim a level that the evidence does not support.

### Evidence binding and freshness
- Bind every product acceptance evidence entry to: journey ID; bound artifact/version/SHA or image digest; environment; verification level; scenario and synthetic data class; timestamp or window; executor role; result; evidence reference; and limitations or waivers.
- Evidence is fresh only for its bound artifact/version and environment. Invalidate it when code, configuration, contract, schema, data migration, dependency, journey definition, or environment changes, or when its agreed validity window expires. Record the invalidation reason and re-verify at the minimum affected level or mark the journey `NOT VERIFIED`.
- Never infer product acceptance from a merge, green unit tests, a prior release, or an unrelated journey. Evidence freshness is explicit, not assumed.
- Keep durable evidence references in existing issue, PR, report, or evidence links routed through `project-coordinator` and `task-coordinator`; keep no secrets, PII, raw customer data, or unsanitised logs in tracked or shared evidence.

### Controlled non-production execution
- Use only approved non-production test or staging environments with least-privilege, time-bound, auditable, and revocable credentials or sessions provisioned or approved through `project-coordinator`, `devops-cicd`, and `security-reviewer`.
- Allowed: read-only observation; browser and API interaction; synthetic data creation and cleanup in non-production; bounded failure, restart, or recovery scenarios; non-production scheduled-job triggers; and inspection of logs, health, metrics, and traces for the approved environment.
- Prohibited: production access or data; deployment or release-promotion rights; secret, credential, or administrative rights; IAM or role changes; destructive operations; real-money or ledger-affecting actions; data exfiltration; and bypassing authentication or security controls.
- If the capability is unavailable, record the gap and stop or escalate through `project-coordinator`. Never widen access, reuse personal credentials, or improvise production access.

### Reuse engineering automation and ownership boundary
- Reuse QA Engineer and developer engineering suites, harnesses, browser automation, accessibility checks, contract checks, and observability evidence. Independently verify what executed, on which artifact/version, whether it covers the journey and acceptance criteria, and whether results are applicable.
- Do not rewrite or duplicate engineering suites, weaken gates, or take over unit, component, integration, contract, or technical regression ownership. Report coverage, execution, or applicability gaps to the QA Engineer and owning developer through `project-coordinator`.
- Product acceptance evidence is independent acceptance evidence, not a SHA-bound PR review approval. It does not replace the Code Reviewer, Principal Developer, Security Reviewer, QA Engineer's release readiness sign-off, or existing release gates.
- Product acceptance of one scope does not block unrelated engineering work.

### Failure, recovery, and final business state
- Verify customer-visible failure handling, error messaging, retries and timeouts, idempotency, recovery after dependency failure or restart, asynchronous and scheduled completion, and the final persisted business state across services.
- Do not accept an HTTP success code or rendered screen alone when the customer outcome depends on asynchronous processing, scheduled jobs, or stored business state.
- Use controlled failure injection only in non-production, never on production data or real-money flows.

### Safe synthetic monitoring constraints
- Synthetic customer-journey monitoring is a candidate only when existing user, trace, or engineering evidence cannot answer a named critical-journey question. Prefer existing engineering automation and non-production or staging checks first.
- Use synthetic data only, bounded frequency and rate, non-destructive checks, and no real-money, PII, secrets, or production business-state mutation. Give each check an owner, environment, alerting, artifact/time binding, and freshness rule.
- No speculative telemetry, continuous polling, artificial workloads, or unapproved production probes.

## Steps
1. **Select journeys.** Choose journeys from the catalogue by business impact, risk, and changed scope; record why each is in scope.
2. **Choose the verification level and environment.** Select the minimum sufficient level (V1–V4), confirm approved controlled non-production access, and prepare synthetic data.
3. **Reuse engineering evidence.** Inspect existing automation and evidence for the journey; verify coverage, exact artifact/version, execution result, and applicability; record gaps.
4. **Verify the running product.** Execute browser, API, and cross-service workflow checks; verify asynchronous, scheduled, failure and recovery behavior, and final business state.
5. **Bind evidence and freshness.** Record the journey evidence entry with artifact/version, environment, level, timestamp, result, evidence reference, limitations, and invalidation triggers.
6. **Report and route.** Return the Product Acceptance Report and verdict (`Product QA: ACCEPTED @ <artifact/version/evidence-scope>`, `Product QA: CHANGES REQUIRED`, or `Product QA: NOT VERIFIED — <gap>`) to `project-coordinator`; route defects and gaps to the owning specialist and `product-manager`.
7. **Invalidate and re-verify.** When the artifact, configuration, contract, schema, data migration, dependency, journey, or environment changes, invalidate affected evidence and re-verify at the minimum affected level or mark it stale.
8. **Close gaps.** Hand off missing automation, data, environment, or access gaps through `project-coordinator`; never bypass controls or widen access yourself.

## Definition of Done
- [ ] Customer journeys are prioritised by business impact and mapped to acceptance criteria and verification levels.
- [ ] Verification level is explicitly chosen and sufficient for the change and risk.
- [ ] Evidence is bound to journey ID, artifact/version/SHA, environment, scope, timestamp, verifier, result, and limitations.
- [ ] Freshness and invalidation triggers are recorded; stale evidence is not reused.
- [ ] Browser, cross-service, asynchronous, scheduled, final business-state, and failure/recovery behavior were verified as applicable.
- [ ] Engineering automation was reused and independently checked for coverage, execution, applicability, and gaps.
- [ ] Only approved controlled non-production access was used; no production, deployment, secret, administrative, real-money, destructive, PII, or secret-bearing action occurred.
- [ ] Product acceptance verdict and handoffs are recorded through `project-coordinator` without creating a new tracker or GitHub review approval.
