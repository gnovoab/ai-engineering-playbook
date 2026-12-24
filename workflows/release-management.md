# Release Management Workflow

## Purpose
Ship tested, secure, documented, and reversible releases on a predictable cadence, with explicit sign-offs from each responsible agent.

## Trigger
A scheduled release window, or a set of accepted changes ready to ship.

## Participants
- **DevOps / CI-CD:** Owns the release pipeline, versioning, artifacts, and deployment.
- **QA Engineer:** Owns release readiness and regression sign-off.
- **Security Reviewer:** Owns the security sign-off and vulnerability status.
- **Code Reviewer:** Confirms all included changes were reviewed.
- **Architect:** Confirms no unapproved architectural or contract-breaking changes are included.
- **API Designer:** Confirms API changes are backward compatible or versioned, with deprecation notices in place.
- **Business Analyst:** Confirms included features meet acceptance criteria and writes release notes for stakeholders.
- **Product Manager:** Provides release opportunity, outcome, and human product-experience evaluation criteria; non-coordinating, with human release authority.
- **Product QA:** Provides independent product acceptance evidence; controlled non-production execution only; never replaces QA Engineer regression or Security/Code review.
- **Delivery Manager:** Integrates delivery readiness, dependencies, handover, and end-to-end outcome verification; non-coordinating, without dispatch or board writes.
- **Backend Developer / Frontend Developer:** Resolve blockers and provide change summaries.

## Release Types
- **Scheduled release:** Planned cadence with a full readiness review.
- **Hotfix:** Urgent fix for a Sev 1 or Sev 2 defect. Uses an expedited path with the same gates but a shortened review window.

## Stages

### 1. Scope Freeze (Business Analyst, DevOps / CI-CD)
- Freeze the list of included features and fixes.
- Confirm each item has accepted acceptance criteria or a fixed bug report.
- Name the UAT candidate: one frozen SHA (see `## Quality standard` in `workflows/engineering-lifecycle.md`).
- **Gate:** Scope frozen. Items not ready are moved to the next release.

### 2. Change Review (Architect, API Designer, Code Reviewer)
- Architect confirms no unapproved architecture changes.
- API Designer confirms API compatibility, versioning, and deprecation status.
- Code Reviewer confirms all changes are reviewed and merged.
- **Gate:** No unapproved breaking changes. All changes reviewed.

### 3. Quality Verification (QA Engineer)
- Run applicable tests per the Quality standard / scenario verification methods (mandatory security tests and required checks intact).
- Confirm JaCoCo thresholds and that no tests are skipped, disabled, or flaky; any non-security quality exception requires the documented non-security exception record in `## Quality standard` of `workflows/engineering-lifecycle.md` (security-relevant tests/gates, required checks, SHA-bound review, and owner-only merge are never waived), and other projects follow `### Other projects during the trial` there.
- Verify the OpenAPI 3.1 spec matches the implementation for all changed endpoints.
- Product QA validates the candidate per `## Quality standard` in `workflows/engineering-lifecycle.md`; story or capability acceptance also needs attributable current evidence and recorded Product Manager confirmation that acceptance criteria are covered.
- **Gate:** Regression passes. Required acceptance evidence is complete, or a documented non-security exception per the Quality standard applies (security-relevant evidence or gates are never waived and existing security holds remain). No open Sev 1 or Sev 2 defects. Sign-off recorded.

### 4. Security Sign-Off (Security Reviewer)
- Confirm no unresolved Critical or High findings.
- Confirm dependency and container CVE scans pass.
- Confirm secrets scanning passes and no secrets are present in the artifact or config.
- **Gate:** Security sign-off recorded. Any waiver is documented with an owner and an expiry date.

### 5. Build & Package (DevOps / CI-CD)
- Tag the release with semantic versioning (`MAJOR.MINOR.PATCH`).
- Build the artifact once through the pipeline, including the Gradle quality gate (`./gradlew check`).
- Generate the SBOM and publish the immutable artifact or image.
- **Gate:** Artifact built, tagged, and signed off by the pipeline. Quality gate green.

### 6. Release Notes & Documentation (Business Analyst, API Designer)
- Business Analyst writes human-readable release notes covering features, fixes, and known issues.
- API Designer publishes the versioned OpenAPI 3.1 spec and any deprecation notices.
- **Gate:** Release notes and API docs approved.

### 7. Staged Deployment (DevOps / CI-CD, QA Engineer)
- Confirm operational readiness and integrated handover with Delivery Manager and DevOps / CI-CD before production promotion: runbook, observability and alerts, rollback path, and readiness evidence.
- Promote the same artifact through staging, then production, changing only configuration.
- Use rolling, blue/green, or canary rollout with automated health checks.
- QA Engineer runs smoke tests after each environment deployment. Product QA uses only controlled non-production access and never receives production access, deployment, secret, or administrative rights.
- **Gate:** Smoke tests pass in each environment. Health probes stay green.

### 8. Post-Release Monitoring (DevOps / CI-CD, QA Engineer)
- Monitor error rates, latency, saturation, and business metrics for the agreed observation window.
- Verify outcomes against acceptance criteria, Product Manager success and human product-experience criteria, and Delivery Manager end-to-end outcome verification.
- If a threshold breaches, execute the rollback plan.
- **Gate:** Observation window passes. Release marked complete.

### 9. Rollback (DevOps / CI-CD, if needed)
- Revert to the previous known-good artifact.
- Confirm database migrations are backward compatible, or follow the documented rollback procedure.
- Notify stakeholders and open a bug-fixing workflow for the root cause.

## Release Definition of Done

- **Engineering completion** (merged, checks, SHA-bound reviews) is not release acceptance.
- **Acceptance DoD:** current independent evidence is bound to artifact/SHA, environment, data, timestamp, and verifier per acceptance criterion; product capabilities use Product QA evidence plus recorded Product Manager confirmation of AC coverage where applicable, technical/security/operational outcomes use relevant independent specialist assurance, and batched execution stays attributable to each capability. Missing or unavailable independent verification is recorded as `awaiting` or `NOT VERIFIED`; do not lower the standard. Acceptance evidence does not create an implicit merge gate.
- **Release/operational DoD:** applicable release readiness, handover, monitoring, rollback, and post-release outcome verification are recorded through existing release/issue/PR evidence. Release and rollback decisions remain release-level unless a story or risk requires earlier verification. Material change invalidates only affected acceptance evidence; unaffected scope continues; existing exceptions and security holds remain. Canonical definitions: `docs/outcome-driven-requirements.md` and `## Quality standard` in `workflows/engineering-lifecycle.md`.

## Coverage, Return Paths, Autonomy and Recovery

- Entry/trigger: scheduled release window or a set of changes ready to ship; environment, QA Engineer, Security Reviewer, and DevOps participation is risk-based but required for release sign-off.
- Progression and return paths: missing critical evidence blocks release until resolved or a documented non-security exception applies (security-relevant evidence/gates are never waived); failed quality/security verification returns to the owning author/QA; rollback or incident opens the bug-fixing path with post-incident follow-up; scope-conflict or genuine blockers escalate through `project-coordinator` and existing human gates.
- Autonomy and recovery: agents determine the next permitted action from the work item, workflow, and recorded evidence without routine owner intervention; after interruption, context loss, or runtime handover, resume from the latest durable checkpoint and authoritative release/issue/PR evidence per `agents/meta/project-coordinator.md` and `agents/meta/task-coordinator.md` without duplicate tags, artifacts, claims, or repeated valid verification.

## Handoff Summary
| From | To | Artifact |
| --- | --- | --- |
| Business Analyst | DevOps / CI-CD | Frozen scope list |
| Architect, API Designer | DevOps / CI-CD | Change review approval |
| QA Engineer | Security Reviewer, DevOps / CI-CD | Regression sign-off |
| Product QA | Delivery Manager, Product Manager | Independent product acceptance evidence and freshness status |
| Security Reviewer | DevOps / CI-CD | Security sign-off |
| DevOps / CI-CD | QA Engineer | Release candidate artifact |
| Delivery Manager | DevOps / CI-CD, Business Analyst | Integrated delivery readiness, handover, and outcome verification |
| Business Analyst, API Designer | Stakeholders | Release notes and published API spec |
| DevOps / CI-CD | All | Deployment and monitoring record |

## Exit Criteria
- All stage gates signed off.
- Artifact promoted without rebuild.
- Smoke tests and monitoring confirm a healthy release.
- Release notes and API documentation published.
- Any waivers and known issues recorded with owners.
