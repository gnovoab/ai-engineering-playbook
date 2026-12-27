# Feature Development Workflow

## Purpose
Take a new capability from business need to production, with each specialist agent contributing at a defined stage and every stage ending in an explicit handoff gate.

## Trigger
A new feature request, user story, or business initiative.

## Participants
- **Business Owner:** Gives final owner acceptance.
- **Idea Validator:** Stress-tests the idea, verifies feasibility/constraints, right-sizes the stack, and produces the Concept Brief.
- **Product Manager:** Owns continuous product direction, capability priorities, customer journeys, and outcome criteria; non-coordinating, with human priority and release authority.
- **Requirements Analyst:** Owns requirements, SDD/ODD plan, and acceptance criteria.
- **Delivery Lead:** Owns integrated delivery planning, dependencies, parallel execution recommendations, handover, and end-to-end outcome verification; board writes and dispatch follow the role file, including its temporary safeguard.
- **Architect:** Owns design, boundaries, NFRs, ADRs and the OpenAPI 3.1 contract (when the feature exposes or changes an API).
- **Product Designer:** Owns `design/ui-spec.md` and `design/tokens.json` (when the feature has a UI).
- **Backend Developer:** Implements backend changes.
- **Frontend Developer:** Implements UI changes (when applicable).
- **Security Reviewer:** Reviews trust boundaries, auth, and data handling.
- **QA Engineer:** Owns the test strategy and verification.
- **Product QA:** Independently verifies customer journeys and product acceptance from the customer perspective; controlled non-production execution only; does not replace QA Engineer technical regression or SHA-bound review.
- **Code Reviewer:** Reviews each change before merge.
- **DevOps / CI-CD:** Keeps pipelines, environments, and deployment ready.

## Stages

### 0. Discovery & Idea Validation (Idea Validator)
- Stress-test the idea interactively, verify technical/ToS/security constraints, and right-size the stack to the problem (simple stack for personal apps; full workspace stack for multi-service platforms).
- Frame high-level phases using **ODD** (each phase ends with a measurable outcome).
- **Gate:** Validated Concept Brief agreed with the user before writing formal requirements.

### 1. Requirements (Requirements Analyst)
- Work **one capability at a time** (vertical refinement) rather than dumping an entire phase in one giant pass.
- Product Manager provides capability direction, journey priorities, and outcome criteria; Requirements Analyst owns detailed requirements and acceptance criteria.
- Write the requirements document and human-readable solution overview.
- Produce the SDD or ODD development plan with acceptance scenarios per `## Quality standard` in `workflows/engineering-lifecycle.md`.
- Confirm the evidence-based Definition of Ready in `docs/outcome-driven-requirements.md` (lightweight for small/low-risk work): each applicable AC maps to an objectively testable scenario; scenarios exist before implementation; fail-first proof belongs BUILD/VERIFY; return specific missing information to BA/PM through `delivery-lead`.
- Flag compliance and PII requirements to the Security Reviewer.
- **Gate:** Requirements reviewed. Open questions resolved or explicitly accepted as assumptions.

### 2. Design (Architect, Product Designer, Frontend Developer, Principal Developer, Security Reviewer, DevOps)
- Architect defines boundaries, NFRs, determinism (e.g., `Clock` injection), lock ordering, resilience policy, and ADRs for significant decisions.
- Architect drafts the OpenAPI 3.1 contract, including naming, error model, rate limits, and auth.
- Product Designer produces `design/ui-spec.md` and `design/tokens.json` from Requirements Analyst journeys and ACs (when the feature has a UI); no routine owner approval is needed, and only material product, scope, cost or risk decisions are escalated.
- Frontend Developer aligns UI routes, state/token storage, component boundaries, and error/loading states against the UI spec and OpenAPI contract (when the feature has a UI).
- DevOps Manager defines local dev environment (e.g., Docker Compose, dev keypairs) and CI pipeline needs; DevOps / CI-CD implements them.
- Security Reviewer performs threat modeling on new trust boundaries and sensitive data.
- Before anything is built on an Architect design, the Principal Developer checks it, with the Security Reviewer where money, identity or personal data are involved; actions with uncertain outcomes always get this check. Other designs are challenged as in step 4 of the minimum delivery path in `workflows/software-factory.md`. No routine owner approval of technical design.
- **Gate:** Backend, UI (`design/ui-spec.md` + `design/tokens.json`), Frontend, and DevOps designs agreed. Contract agreed. Threat model notes recorded. Design check findings resolved.

### 3. Test Planning & Spec Gap Review (QA Engineer → BA / Architect)
- Confirm each scenario's risk and verification method per `## Quality standard` in `workflows/engineering-lifecycle.md`.
- Actively hunt for **spec gaps** (concurrency races, idempotency retention, irreversibility proofs, timing parity, missing NFR ACs) and define negative security tests with the Security Reviewer.
- **Feedback loop:** If QA finds gaps, loop back to Requirements Analyst and Architect to close them in the specs and OpenAPI contract *before* implementation starts.
- **Gate:** Scenarios, risks, and verification methods agreed, all QA-identified spec gaps resolved, and coverage thresholds confirmed before implementation starts.

### 3a. Pre-Development Alignment and BUILD Grooming (pilot-scoped)
For tasks designated as pilot-scoped, the Developer submits an Implementation Agreement to `delivery-lead` after the requirements, Design, and Test Planning gates and before Implementation. Required specialists assess it per the `## Pre-development alignment` section of `workflows/engineering-lifecycle.md`; the gate reuses the approved requirements, acceptance criteria, OpenAPI/UI contracts, threat-model notes, scenarios and verification methods, ADRs, and Implementation Plan by reference and does not re-approve them. Implementation starts only on the recorded alignment gate outcome (Alignment Tier 0 eligibility verification or Alignment Tier 1–3 alignment verdict) or a recorded human-owner exception.

Requirement readiness (Definition of Ready) and implementation readiness (BUILD grooming) are distinct. After DOR, the accountable developer with QA Engineer and applicable specialists recommends relevant specialists and the verification approach; `delivery-lead` classifies and dispatches through existing task classes, alignment tiers, and objective risk triggers (ADR-0006 status unchanged). Record the approach concisely on the existing item or in the same Implementation Agreement; no parallel record, tracker, or approval committee is created and ADR-0006 ceremony is not duplicated. Lightweight low-risk work keeps the lightweight path; grooming never replaces independent review, required checks, security review, or owner-only merge.

### 4. Implementation (Backend Developer, Frontend Developer)
- Apply the minimum effective handoff rule in `workflows/engineering-lifecycle.md`: keep related research, implementation, developer-owned testing, correction, refactoring, and verification preparation in one coherent implementation context; delegate only for competency, independence, permissions, genuine parallelism, resource constraints, or demonstrated quality, preserving existing independent Code Reviewer, Principal Developer, Security Reviewer, QA Engineer, and Product QA responsibilities where triggered or applicable.
- Implement in small, reviewable slices, one story or SDD increment at a time.
- Write tests alongside the code per `## Quality standard` in `workflows/engineering-lifecycle.md`.
- Add OpenAPI 3.1 annotations and verify the Swagger endpoint (see the OpenAPI Documentation skill).
- Run the stack gate (`./gradlew check` for backend; `npm run check` for frontend) locally before each handoff.
- **Gate:** Slice passes the stack gate, and the contract/UI matches the approved spec.

### 5. Assessment (Code Reviewer, Principal Developer, QA Engineer, Security Reviewer)
- Code Reviewer checks correctness, architecture alignment, and quality gates. Findings are labeled Blocker, Suggestion, or Nit.
- Security Reviewer assesses every change, at full depth for auth, input validation, secrets, and telemetry.
- Author addresses all Blockers and Critical or High security findings before merge.
- Backend and frontend slices follow `workflows/slice-delivery.md` and `workflows/pr-review-loop.md`. The Code Reviewer, Principal Developer, QA Engineer and Security Reviewer work side by side, each independently assessing the same final revision of every PR. The merged result is verified in step 6, followed by final owner acceptance.
- **Gate:** All four approvals recorded for the same final head SHA. No open Critical or High security findings.

### 6. Verification (QA Engineer)
- Verify scenarios, including negative and resilience cases, and Product QA acceptance per `## Quality standard` in `workflows/engineering-lifecycle.md`.
- Confirm JaCoCo thresholds (backend), `npm run check` coverage thresholds (frontend), and axe WCAG 2.2 AA accessibility checks for UI changes. Browser tests are used where a scenario's verification method calls for them. No tests are skipped, disabled, or flaky; any non-security quality exception requires the documented non-security exception record in `## Quality standard` of `workflows/engineering-lifecycle.md` (security-relevant tests/gates, required checks, SHA-bound review, and owner-only merge are never waived), and other projects follow `### Other projects during the trial` there.
- Apply the Definition of Done layers in `docs/outcome-driven-requirements.md`: engineering DoD (proven criteria, required reviews/checks, merged) is not acceptance; acceptance DoD requires current independent evidence bound to artifact/SHA, environment, data, timestamp, and verifier comparing each AC, with recorded Product Manager confirmation of AC coverage for product capabilities and relevant specialist assurance for technical/security/operational outcomes; unavailable independent verification is recorded as `awaiting`/`NOT VERIFIED` without lowering the standard; no implicit merge gate.
- **Gate:** Acceptance criteria verified. Sign-off recorded.

### 7. Delivery (DevOps / CI-CD)
- Confirm the pipeline runs the full quality gate and produces an immutable artifact.
- Confirm operational readiness and handover with Delivery Lead and DevOps / CI-CD: runbook, monitoring and alerts, rollback path, and readiness evidence.
- Deploy through the environment chain with health checks and a tested rollback path.
- Confirm logs, metrics, and traces appear for the new feature (see the Observability Setup skill).
- **Gate:** Feature live, monitored, and documented.

### 8. Acceptance (Business Owner)
- The Business Owner gives final owner acceptance, informed by the ODD success metrics or SDD acceptance criteria, Product Manager outcome criteria, Product QA acceptance evidence, operational readiness, and Delivery Lead end-to-end verification.
- Professional verification, operational readiness, owner acceptance and customer acceptance are distinct; see Delivery stages in `workflows/software-factory.md`.
- The Requirements Analyst clarifies requirements, confirms traceability, and updates the requirements and plan with the final state and any follow-up items. This is not final acceptance.
- **Gate:** Business Owner acceptance recorded.

## Coverage, Return Paths, Autonomy and Recovery

- Entry/trigger: a new feature request, user story, or business initiative; light maintenance follows `## Task tracks` in `workflows/engineering-lifecycle.md`.
- Accountable roles participate proportionately to risk: Requirements Analyst owns requirements/DOR; developers own implementation and return specific gaps; QA Engineer/Product QA and triggered specialists verify; Code Reviewer/Principal Developer review; `delivery-lead` dispatches and routes.
- Return paths: incomplete requirements return to Requirements Analyst/Product Manager through `delivery-lead`; failed review returns to the author and requires fresh SHA-bound re-review; failed verification returns `NOT VERIFIED` gaps or defects to the owning specialist; material changes invalidate affected evidence only and trigger targeted re-alignment/re-verification while unaffected work continues; genuine blockers escalate under existing human gates.
- Durable progress and recovery follow `### Workflow coverage, autonomy and recovery` in `workflows/engineering-lifecycle.md`, and `agents/meta/delivery-lead.md`: agents determine the next permitted action from the work item, workflow, and recorded evidence without routine owner intervention; resume after interruption/context loss/runtime handover from the latest durable checkpoint and authoritative issue/PR/branch evidence without repeating valid work or duplicating claims/PRs.

## Handoff Summary
| From | To | Artifact |
| --- | --- | --- |
| Product Manager | Requirements Analyst, Product Designer | Product direction, capability priorities, journeys, and outcome criteria |
| Requirements Analyst | Architect | Requirements document and SDD/ODD plan |
| Delivery Lead | DevOps / CI-CD | Integrated delivery plan, readiness, handover, and outcome verification |
| Architect | Backend Developer | Design, ADRs, module boundaries, NFRs |
| Architect | Backend Developer, Frontend Developer | Approved OpenAPI 3.1 contract |
| Product Designer | Frontend Developer | Completed `design/ui-spec.md` and `design/tokens.json` |
| QA Engineer | Backend Developer | Scenarios with risk and verification method |
| Backend Developer | All four assessors | Pull request with passing `./gradlew check` |
| Frontend Developer | All four assessors | Pull request with passing `npm run check` |
| Assessors | Developer | Assessment results (Approve or Request Changes) |
| QA Engineer | DevOps / CI-CD | Verification sign-off |
| Product QA | Delivery Lead, Product Manager | Independent product acceptance evidence and journey gaps |
| DevOps / CI-CD | Requirements Analyst, Delivery Lead | Deployment record, monitoring confirmation, and handover |
| Delivery Lead | Business Owner, Requirements Analyst | End-to-end outcome verification summary |

## Exit Criteria
- Acceptance criteria verified.
- All quality gates pass with no suppressed findings.
- Security review has no open Critical or High findings.
- Documentation and OpenAPI spec are current.
- Feature is deployed, monitored, and accepted.
