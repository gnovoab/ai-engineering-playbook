# Bug-Fixing Workflow

## Purpose
Resolve defects quickly and safely, with a reproducing test that proves the bug and prevents regression.

## Trigger
A defect report, production incident, or failing check.

## Participants
- **QA Engineer:** Triage, reproduction, and regression verification.
- **Backend Developer / Frontend Developer:** Root-cause analysis and fix.
- **Code Reviewer, Principal Developer, QA Engineer, Security Reviewer:** Each assesses the fix, per `workflows/pr-review-loop.md`.
- **Security Reviewer (triage):** Also involved early when the defect is security-related (auth bypass, data exposure, injection).
- **Architect:** Involved when the root cause is a design flaw.
- **DevOps / CI-CD:** Involved for infrastructure, pipeline, or production incidents.
- **Requirements Analyst:** Involved when the expected behavior is unclear or a requirement is wrong.

## Severity Levels
- **Sev 1 (Critical):** Production outage, data loss, or security breach. Fix immediately with expedited review.
- **Sev 2 (High):** Major feature broken with no workaround. Fix in the current release cycle.
- **Sev 3 (Medium):** Feature degraded with a workaround. Schedule in the next sprint.
- **Sev 4 (Low):** Cosmetic or minor issue. Backlog.

## Stages

### 1. Triage (QA Engineer)
- Confirm the defect, record the environment, version, and steps to reproduce.
- Assign a severity level.
- Route security-related defects to the Security Reviewer before any public discussion.
- **Gate:** Reproducible, severity assigned, owner assigned.

### 2. Reproduce with a Failing Test (QA Engineer, Backend Developer)
- **Repro Loop Gate:** Do not theorize or write fix code until you have a fast, deterministic command that demonstrates the failure. Escalate in order until it reproduces reliably: failing automated test, then HTTP call or `curl`, then trace replay, then a stress loop for flaky failures.
- Write a failing automated test (unit, integration, or API-level) that reproduces the defect.
- Confirm the test fails for the right reason, and prove it per `## Quality standard` in `workflows/engineering-lifecycle.md`.
- **Gate:** Failing regression test committed. No fix code yet.

### 3. Root-Cause Analysis (Backend Developer, Architect if design-related)
- Identify the root cause, not just the symptom.
- For failures spanning multiple components, inspect or log inputs and outputs at each component boundary before proposing a fix so the failing boundary is isolated with evidence rather than guesswork.
- Remove any temporary diagnostic logging before committing the fix.
- Check whether the same flaw exists in other places.
- If the requirement itself is wrong, return to the Requirements Analyst before fixing.
- **Gate:** Root cause documented in the PR description.

### 4. Fix (Backend Developer / Frontend Developer)
- For pilot-scoped tasks, complete the pre-development alignment gate after root-cause analysis and before fix implementation per `workflows/engineering-lifecycle.md`; the failing reproduction test is evidence, not implementation. The bounded emergency/hotfix path in that section applies to Sev 1/Sev 2 without silent bypasses, and existing review/security requirements remain.
- Make the smallest change that fixes the root cause.
- Do not refactor unrelated code in the same change.
- Run `./gradlew check` locally.
- **Gate:** Regression test passes. The full suite passes with no suppressed findings.

### 5. Assessment (Code Reviewer, Principal Developer, QA Engineer, Security Reviewer)
- Code Reviewer confirms the fix addresses the root cause and that the test is meaningful.
- All four assess the fix on the same final head; Security depth is highest for security-related fixes.
- **Gate:** Approved. No open Critical or High security findings.

### 6. Verification (QA Engineer)
- Confirm the fix in a staging-like environment.
- Run regression tests for the affected area.
- Confirm the defect no longer reproduces.
- **Gate:** Verified. Sign-off recorded.

### 7. Release (DevOps / CI-CD)
- Include the fix in the next release, or deploy a hotfix for Sev 1 and Sev 2.
- Confirm monitoring shows the expected behavior after deployment.
- **Gate:** Deployed and monitored.

### 8. Post-Incident Review (QA Engineer, Architect, DevOps / CI-CD)
- For Sev 1 and Sev 2, write a short blameless review: timeline, root cause, detection gap, prevention actions.
- Add prevention actions to the backlog, such as missing tests, alerts, or validation rules.

## Coverage, Return Paths, Autonomy and Recovery

- Entry/trigger: defect report, production incident, or failing check; severity triage routes risk-based participation and the existing Sev 1/Sev 2 emergency path remains unchanged.
- Requirement/readiness: when expected behaviour is unclear or the requirement is wrong, return to Requirements Analyst/Product Manager through `delivery-lead`; apply the Definition of Ready proportionately to item scope and risk (small/low-risk fixes stay lightweight; failing reproduction and root-cause proof belong BUILD/VERIFY, not a DOR precondition).
- Return paths: failed review returns to the author with fresh SHA-bound re-review; failed verification returns `NOT VERIFIED` or a defect to the owning specialist; material change invalidates affected evidence only while unrelated work continues; unresolved blockers escalate under existing human gates.
- Autonomy and recovery: agents determine the next permitted action from the work item, workflow, and recorded evidence without routine owner intervention; after interruption, context loss, or runtime handover, resume from the latest durable checkpoint and authoritative issue/PR/branch evidence per `agents/meta/delivery-lead.md` without duplicate claims, branches, PRs, or repeated valid work.
- Definition of Done layers and acceptance evidence semantics follow `docs/outcome-driven-requirements.md` and `## Quality standard` in `workflows/engineering-lifecycle.md`; merged or Board `Done` is engineering completion, not accepted outcome.

## Handoff Summary
| From | To | Artifact |
| --- | --- | --- |
| QA Engineer | Backend Developer | Triage report and failing regression test |
| Backend Developer | All four assessors | Fix PR with root-cause description |
| Assessors | Backend Developer | Assessment results |
| QA Engineer | DevOps / CI-CD | Verification sign-off |
| DevOps / CI-CD | QA Engineer | Deployment record and monitoring check |

## Exit Criteria
- Regression test exists and passes.
- Root cause is documented and addressed.
- Fix reviewed and merged with all quality gates green.
- Fix verified and deployed.
- Post-incident actions recorded for Sev 1 and Sev 2 defects.
