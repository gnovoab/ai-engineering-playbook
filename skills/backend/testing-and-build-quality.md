# Skill: Testing and Build Quality

**Owners:** Backend Developer; QA Engineer (test strategy)

## Purpose

Give fast, trustworthy feedback from tests, the build, CI and a developer's own machine.

## When to Use

- Writing tests, changing the build or CI checks, or improving local setup.

## Standards

### Tests

What must be proven, and in what order, is set by `## Quality standard`, including `### Other projects during the trial`, in [engineering-lifecycle](../../workflows/engineering-lifecycle.md). This skill does not change it.

- Choose the cheapest level that can fail for the real reason: unit for rules, component or slice for one layer, integration for databases, brokers and other real boundaries, contract for agreements between services.
- For a defect, follow the [bug-fixing workflow](../../workflows/bug-fixing.md).
- Assert behaviour and business outcomes, not implementation. Use doubles at boundaries you do not own; use a real instance for behaviour that depends on it, such as locking or SQL.
- Deterministic and independent: no sleeps, shared mutable fixtures, real clock or live third party.
- Cover negative paths, concurrency, retries, timeouts and partial failure where they apply. A concurrency test must fail when the protection is removed.
- Coverage shows what ran, not what was checked; use mutation testing on important logic. Never lower a gate to pass.

### Build engineering

- One documented command builds and checks from a clean checkout.
- Reproducible: pinned toolchain through a wrapper, locked or pinned dependency versions, dependency checksum verification and digest-pinned build images where supported, no dependence on developer-machine state.
- Know why each dependency and version is there; resolve conflicts explicitly. In multi-module builds keep dependencies pointing one way.
- Use incremental, parallel and cached builds only while results stay correct; measure before tuning.
- Publish artifacts once, identify them by version and commit, verify checksums or signatures and promote the same artifact.
- Upgrade in small steps; remediate vulnerable dependencies with the Security Reviewer.
- Other ecosystems: use the standard package manager with its lock file and the same rules.

### Gradle

Gates and configuration: [gradle-static-analysis](gradle-static-analysis.md).

### Maven

Use the wrapper; manage versions in one place (`dependencyManagement` or an imported BOM); pin plugin versions; bind checks to the lifecycle so that `./mvnw verify` runs them; inspect conflicts with `./mvnw dependency:tree`. Maven has no built-in dependency lock file: fix versions and avoid ranges and snapshots in releases.

### Backend CI

- CI runs the same commands as developers: compile, format and lint, static analysis, tests, coverage, dependency and secret scanning, artifact verification.
- Fast checks first; avoid runs that cannot change the result. Required checks are not skipped.
- For a failed job: read the first real error, reproduce with the same command and versions, and fix the cause. A rerun that passes does not explain a flaky test.
- Pipeline infrastructure belongs to DevOps.

### Developer ergonomics

- A new developer can run the service from the written instructions alone.
- Local dependencies start reproducibly (for example Compose or Testcontainers) with synthetic data; emulate external services.
- Errors and build failures say what to do. Remove flakiness and repeated manual work. Do not buy speed by weakening quality or security.

Spring specifics: [spring-boot-testing](spring-boot-testing.md).

## Steps

1. List the behaviours and risks of the change and the level that tests each.
2. Write the tests, run the documented command from a clean state.
3. Check the same command passes in CI.

## Common Failure Modes

- Mocking the thing whose behaviour is in question.
- Retrying or disabling a flaky test.

## Definition of Done

- [ ] Behaviour is proven as the Quality standard requires; a refactor keeps the tests passing before and after.
- [ ] Clean-checkout build and CI use the same command and pass.
- [ ] Anything not run is reported as not run.
