# Feature Development Workflow

## Purpose
Take a new capability from business need to production, with each specialist agent contributing at a defined stage and every stage ending in an explicit handoff gate.

## Trigger
A new feature request, user story, or business initiative.

## Participants
- **Business Analyst:** Owns requirements, SDD/ODD plan, and acceptance criteria.
- **Architect:** Owns design, boundaries, NFRs, and ADRs.
- **API Designer:** Owns the OpenAPI 3.1 contract (when the feature exposes or changes an API).
- **Backend Developer:** Implements backend changes.
- **Frontend Developer:** Implements UI changes (when applicable).
- **Security Reviewer:** Reviews trust boundaries, auth, and data handling.
- **QA Engineer:** Owns the test strategy and verification.
- **Code Reviewer:** Reviews each change before merge.
- **DevOps / CI-CD:** Keeps pipelines, environments, and deployment ready.

## Stages

### 1. Requirements (Business Analyst)
- Write the requirements document and human-readable solution overview.
- Produce the SDD or ODD development plan with Given-When-Then acceptance criteria.
- Flag compliance and PII requirements to the Security Reviewer.
- **Gate:** Requirements reviewed. Open questions resolved or explicitly accepted as assumptions.

### 2. Design (Architect, API Designer, Security Reviewer)
- Architect defines boundaries, NFRs, resilience policy, and ADRs for significant decisions.
- API Designer drafts the OpenAPI 3.1 contract, including naming, error model, rate limits, and auth.
- Security Reviewer performs threat modeling on new trust boundaries and sensitive data.
- **Gate:** Design approved. Contract agreed. Threat model notes recorded.

### 3. Test Planning (QA Engineer)
- Map acceptance criteria to unit, integration, resilience, and contract tests.
- Define edge cases and negative security tests with the Security Reviewer.
- **Gate:** Test matrix agreed before implementation starts.

### 4. Implementation (Backend Developer, Frontend Developer)
- Implement in small, reviewable slices, one story or SDD increment at a time.
- Write unit and integration tests alongside the code.
- Add OpenAPI 3.1 annotations and verify the Swagger endpoint (see the OpenAPI Documentation skill).
- Run `./gradlew check` locally before each handoff.
- **Gate:** Slice passes `./gradlew check`, and the contract matches the approved spec.

### 5. Review (Code Reviewer, Security Reviewer)
- Code Reviewer checks correctness, architecture alignment, and quality gates. Findings are labeled Blocker, Suggestion, or Nit.
- Security Reviewer reviews auth, input validation, secrets, and telemetry for security-sensitive changes.
- Author addresses all Blockers and Critical or High security findings before merge.
- **Gate:** Approved by Code Reviewer. No open Critical or High security findings.

### 6. Verification (QA Engineer)
- Run the full suite and confirm acceptance criteria are met.
- Confirm JaCoCo thresholds and that no tests are skipped or flaky.
- Verify end-to-end behavior against the acceptance criteria, including negative and resilience scenarios.
- **Gate:** Acceptance criteria verified. Sign-off recorded.

### 7. Delivery (DevOps / CI-CD)
- Confirm the pipeline runs the full quality gate and produces an immutable artifact.
- Deploy through the environment chain with health checks and a tested rollback path.
- Confirm logs, metrics, and traces appear for the new feature (see the Observability Setup skill).
- **Gate:** Feature live, monitored, and documented.

### 8. Acceptance (Business Analyst)
- Confirm the outcome against the ODD success metrics or SDD acceptance criteria.
- Update the requirements and plan with the final state and any follow-up items.

## Handoff Summary
| From | To | Artifact |
| --- | --- | --- |
| Business Analyst | Architect, API Designer | Requirements document and SDD/ODD plan |
| Architect | Backend Developer, API Designer | Design, ADRs, module boundaries, NFRs |
| API Designer | Backend Developer, Frontend Developer | Approved OpenAPI 3.1 contract |
| QA Engineer | Backend Developer | Test matrix |
| Backend Developer | Code Reviewer, QA Engineer | Pull request with passing `./gradlew check` |
| Code Reviewer | Backend Developer | Review result (Approve or Request Changes) |
| QA Engineer | DevOps / CI-CD | Verification sign-off |
| DevOps / CI-CD | Business Analyst | Deployment record and monitoring confirmation |

## Exit Criteria
- Acceptance criteria verified.
- All quality gates pass with no suppressed findings.
- Security review has no open Critical or High findings.
- Documentation and OpenAPI spec are current.
- Feature is deployed, monitored, and accepted.
