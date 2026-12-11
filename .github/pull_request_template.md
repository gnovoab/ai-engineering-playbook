## Summary
<!-- What changed and why. Link the requirement, ADR, or issue. -->

## Type of Change
- [ ] feat: new capability
- [ ] fix: bug fix (includes a regression test)
- [ ] refactor: no behavior change
- [ ] docs / framework: agents, skills, workflows, AGENTS.md, adapters
- [ ] build / ci: Gradle, pipeline, dependencies

## Agent Pre-Review
<!-- Record each agent's findings. Agents do not approve. Label findings Blocker, Suggestion, or Nit. -->
- [ ] Code Reviewer (`agents/04-verify/code-reviewer.md`): findings recorded below
- [ ] QA Engineer (`agents/04-verify/qa-engineer.md`): tests, coverage, and `@DisplayName` checked
- [ ] Security Reviewer (`agents/04-verify/security-reviewer.md`): needed for dependencies, auth, config, or exposed endpoints
- [ ] API Designer (`agents/02-design/api-designer.md`): needed for API changes; OpenAPI summaries and tags checked

Findings:
<!-- Paste the Blocker, Critical, and High findings and how each was resolved. -->

## Quality Gates
- [ ] `./gradlew spotlessApply check` passes locally
- [ ] No suppressions added (`@SuppressWarnings`, Error Prone or NullAway exclusions) without a justification comment
- [ ] New tests have a `@DisplayName`
- [ ] OpenAPI spec loads at `/v3/api-docs` and Swagger UI loads, if the API changed

## Security
- [ ] No secrets, tokens, or PII in code, config, logs, or test data
- [ ] No new dependency, or the dependency was reviewed for known CVEs

## Human Approval
- [ ] Code owner has read the agent pre-review and made the merge decision (solo repo: no required approval count; `check` must pass)
