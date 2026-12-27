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

### What to verify and how deep
- `## Quality standard` in `workflows/engineering-lifecycle.md` decides what Product QA must validate, when, how results are recorded, and what blocks a release. This skill covers how. The owner-approved outcome-driven requirements standard in `docs/outcome-driven-requirements.md` governs outcome hierarchy and completion versus accepted outcomes across all projects; the two do not contradict.
- Work from the project's acceptance scenarios, which are the canonical identifiers. A journey is one or more scenarios; the journey view/catalogue maps each journey to scenario IDs. Preserve legacy journey IDs and evidence by recording a legacy journey ID to scenario ID mapping when the catalogue changes; never renumber or reuse IDs.
- Acceptance scope: customer-facing product capabilities are validated for actual integrated behaviour, including failures. Product QA validates all critical journeys changed or not and all changed customer-noticeable behaviour at release; story or capability acceptance requires attributable current evidence plus recorded Product Manager confirmation that its acceptance criteria are covered (missing confirmation is `awaiting`/not accepted). Technical, security and operational capabilities use independent specialist assurance and do not receive artificial Product QA. Batched execution is allowed only when evidence remains attributable to each accepted capability.
- Choose the depth by risk. V1 alone is never enough for a critical journey or for changed behaviour a customer could notice.

| Level | What it proves | Typical use |
| --- | --- | --- |
| **V1 — Evidence review** | Existing evidence covers the scenario and ran on the exact artifact | Unchanged, non-critical journey |
| **V2 — End-to-end** | The journey works on the running integrated app and reaches the correct final business state | Changed journey; a brief look for a cosmetic change |
| **V3 — Async and recovery** | Queues, scheduled jobs, retries, dependency failure and recovery reach the correct final state | Asynchronous, scheduled, persistence, or failure-handling changes |
| **V4 — Release acceptance** | All critical journeys, changed or not, and all changed customer-noticeable behaviour pass on the running UAT candidate | Every release |

### Evidence binding and freshness
- Bind every product acceptance evidence entry to: scenario ID (with any mapped legacy journey ID); bound artifact/version/SHA or image digest; environment; verification level; synthetic data class; timestamp or window; executor role; result; evidence reference; and limitations or waivers.
- Evidence is fresh only for its bound artifact/version and environment. Invalidate it when code, configuration, contract, schema, data migration, dependency, journey or scenario definition, or environment changes, or when its agreed validity window expires. Record the invalidation reason and re-verify at the minimum affected level or mark the scenario `NOT VERIFIED`.
- Never infer product acceptance from a merge, green unit tests, a prior release, or an unrelated journey. Evidence freshness is explicit, not assumed.
- Keep durable evidence references in existing issue, PR, report, or evidence links routed through `delivery-lead`; keep no secrets, PII, raw customer data, or unsanitised logs in tracked or shared evidence.

### Controlled non-production execution
- Use only an isolated, ephemeral, synthetic local environment within existing security boundaries and only after the independent #458 Product QA security review is recorded and approved with scope, constraints, and expiry, or approved non-production test or staging environments with least-privilege, time-bound, auditable, and revocable credentials or sessions provisioned or approved through `delivery-lead`, `devops-cicd`, and `security-reviewer`.
- Allowed: read-only observation; browser and API interaction; synthetic data creation and cleanup in non-production; bounded failure, restart, or recovery scenarios; non-production scheduled-job triggers; and inspection of logs, health, metrics, and traces for the approved environment. Simulated-money transactions only in the isolated ephemeral synthetic local environment above and only after the independent #458 Product QA security review is recorded and approved with scope, constraints, and expiry; otherwise `NOT VERIFIED`. Never in production or against real money or a real ledger.
- Prohibited: production access or data; deployment or release-promotion rights; secret, credential, or administrative rights; IAM or role changes; destructive operations; real-money, real-ledger, or production-credit actions; data exfiltration; and bypassing authentication or security controls.
- If the capability is unavailable, record the gap and stop or escalate through `delivery-lead`; mark the affected result `NOT VERIFIED`. Never widen access, reuse personal credentials, or improvise production access.

### Reuse engineering automation and ownership boundary
- Reuse QA Engineer and developer engineering suites, harnesses, browser automation, accessibility checks, contract checks, and observability evidence. Independently verify what executed, on which artifact/version, whether it covers the scenario(s) and acceptance criteria, and whether results are applicable.
- Do not rewrite or duplicate engineering suites, weaken gates, or take over unit, component, integration, contract, or technical regression ownership. Report coverage, execution, or applicability gaps to the QA Engineer and owning developer through `delivery-lead`.
- Product acceptance evidence is independent acceptance evidence, not a SHA-bound PR review approval, merge gate, or merge authority. It does not replace the Code Reviewer, Principal Developer, Security Reviewer, QA Engineer's release readiness sign-off, or existing release and merge gates.
- Product acceptance of one scope does not block unrelated engineering work; existing review and merge gates are unchanged.

### Failure, recovery, and final business state
- Verify customer-visible failure handling, error messaging, retries and timeouts, idempotency, recovery after dependency failure or restart, asynchronous and scheduled completion, and the final persisted business state across services. Where an outcome cannot be confirmed, the correct state is a visible unresolved one, not a forced success or failure (see [integrity and uncertain outcomes](../architecture/integrity-and-uncertain-outcomes.md)).
- Do not accept an HTTP success code or rendered screen alone when the customer outcome depends on asynchronous processing, scheduled jobs, or stored business state.
- Use controlled failure injection only in non-production, never on production data or real-money flows.

### Safe synthetic monitoring constraints
- Synthetic customer-journey monitoring is a candidate only when existing user, trace, or engineering evidence cannot answer a named critical-journey question. Prefer existing engineering automation and non-production or staging checks first.
- Use synthetic data only, bounded frequency and rate, non-destructive checks, and no real-money, PII, secrets, or production business-state mutation. Give each check an owner, environment, alerting, artifact/time binding, and freshness rule.
- No speculative telemetry, continuous polling, artificial workloads, or unapproved production probes.

## Steps
1. **Select scenarios.** Apply `## Quality standard` scope: for CASINO under the trial, take all critical journeys, changed or not, plus every changed behaviour a customer could notice, derived from the diff (a journey is one or more scenarios; include mapped legacy journey IDs; flag customer-visible changes with no scenario); other projects follow `### Other projects during the trial` (Product QA verifies the running journeys at the applicable level, records why each journey is in scope, and uses fresh release-candidate evidence attributable per capability).
2. **Choose the verification level and environment.** Select the minimum sufficient level (V1–V4) the evidence supports (never claim a level the evidence does not support), confirm approved controlled non-production access (or isolated ephemeral synthetic local environment for simulated money only after the recorded approved #458 Product QA security review with scope, constraints, and expiry), and prepare synthetic data.
3. **Reuse engineering evidence.** Inspect existing automation and evidence for the scenario(s); verify coverage, exact artifact/version, execution result, and applicability; record gaps.
4. **Verify the running product.** Execute browser, API, and cross-service workflow checks as scoped by `## Quality standard`; verify asynchronous, scheduled, failure and recovery behavior, and final business state. For CASINO under the trial, then do the time-boxed exploratory pass and write its note; other projects follow `### Other projects during the trial` (the exploratory pass is not required).
5. **Bind evidence and freshness.** Record the scenario evidence entry (with any mapped legacy journey ID) with artifact/version, environment, level, timestamp, result, evidence reference, limitations, and invalidation triggers.
6. **Report and route.** Return the Product Acceptance Report and verdict (`Product QA: ACCEPTED @ <artifact/version/evidence-scope>`, `Product QA: CHANGES REQUIRED`, or `Product QA: NOT VERIFIED — <gap>`) to `delivery-lead`; route defects and gaps to the owning specialist and `product-manager`. Story or capability acceptance also requires recorded Product Manager confirmation of acceptance criteria coverage.
7. **Invalidate and re-verify.** When the artifact, configuration, contract, schema, data migration, dependency, journey or scenario definition, or environment changes, invalidate affected evidence and mark the affected scenario `NOT VERIFIED` (stale) until re-verified at the minimum affected level.
8. **Close gaps.** Hand off missing automation, data, environment, or access gaps through `delivery-lead`; never bypass controls or widen access yourself.

## Definition of Done
- [ ] Validation meets `## Quality standard` in `workflows/engineering-lifecycle.md`, at a depth that fits the risk.
- [ ] Evidence is bound to scenario ID (with any mapped legacy journey ID), artifact/version/SHA, environment, scope, timestamp, verifier, result, and limitations; legacy journey/evidence IDs are preserved by mapping.
- [ ] Freshness and invalidation triggers are recorded; stale scenarios are marked `NOT VERIFIED` and stale evidence is not reused.
- [ ] Browser, cross-service, asynchronous, scheduled, final business-state, and failure/recovery behavior were verified as applicable.
- [ ] Engineering automation was reused and independently checked for coverage, execution, applicability, and gaps.
- [ ] Only approved controlled non-production access (or the isolated ephemeral synthetic local environment for simulated money only after the independent #458 Product QA security review is recorded and approved with scope, constraints, and expiry; otherwise `NOT VERIFIED`) was used; no production, deployment, secret, administrative, real-money, real-ledger, destructive, PII, or secret-bearing action occurred.
- [ ] Acceptance scope, Product Manager AC confirmation for story/capability acceptance, attributable batched evidence, and independent specialist ownership were preserved; Product QA held no merge authority and existing review/merge gates were unchanged.
- [ ] Product acceptance verdict and handoffs are recorded through `delivery-lead` without creating a new tracker or GitHub review approval.
