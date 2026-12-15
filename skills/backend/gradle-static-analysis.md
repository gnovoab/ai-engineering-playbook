# Skill: Gradle Static Analysis, Architecture & Coverage

**Owners:** DevOps / CI-CD (pipeline and build setup), Backend Developer (keeping code compliant), Architect (ArchUnit rules), QA Engineer (coverage & mutation thresholds), Code Reviewer (suppression review)

## Purpose
Configure and enforce modern Java quality gates—**Spotless**, **Error Prone + NullAway**, **ArchUnit**, **JaCoCo**, and **Pitest**—through Gradle so `./gradlew check` and `./gradlew pitest` catch formatting, bug, null-safety, architectural, and test-strength issues automatically.

## When to Use
- Bootstrapping a new Gradle project.
- Adding or changing quality rules, architecture tests, coverage thresholds, or suppressions.
- Diagnosing a failing `./gradlew check` or `./gradlew pitest`.

## Standards
- **Single gate:** `./gradlew check` runs Spotless (`spotlessCheck`), Error Prone + NullAway (during `compileJava` / `compileTestJava`), unit/integration/ArchUnit tests, and JaCoCo coverage verification.
- **Auto-formatting:** Run `./gradlew spotlessApply` with the formatter the project pins (`googleJavaFormat()` in the Casino backend; Palantir Java Format is also acceptable). Do not debate formatting in code reviews.
- **Checkstyle:** Enforce correctness, naming, imports, and braces with a project `config/checkstyle/checkstyle.xml`, `maxWarnings = 0`. Formatting stays with Spotless.
- **Dependency locking:** Enable `dependencyLocking { lockAllConfigurations() }`. Regenerate with `./gradlew dependencies --write-locks` after any dependency change. Copy the lockfiles into Docker builds.
- **Compile-time safety:** Error Prone and NullAway run at compile time and fail the build on violations.
- **Architecture as code:** Enforce package, layer, and coding rules (e.g., no field injection, no standard streams) with ArchUnit tests in `src/test/`. Once the Architect's Module & Package Blueprint defines feature modules, add rules for no package cycles between features (`slices().matching(...).should().beFreeOfCycles()`) and no access to another feature's internal packages or repositories.
- **Coverage & mutation testing:** JaCoCo enforces minimum line and branch coverage on business packages (Casino Phase 1: 85% line and 80% branch on `player.*`, `wallet.*`, and `player.compliance.*`); Pitest (`./gradlew pitest`) verifies that tests actually catch real mutations.
- **Suppressions are exceptions:** Any `@SuppressWarnings` for Error Prone or NullAway requires a justification comment and Code Reviewer approval.

## Steps
1. **Apply plugins** in `build.gradle`: `com.diffplug.spotless`, `net.ltgt.errorprone`, `net.ltgt.nullaway`, `jacoco`, and `info.solidsoft.pitest`.
2. **Configure Spotless** with `palantirJavaFormat()`, `removeUnusedImports()`, `trimTrailingWhitespace()`, and `endWithNewline()`.
3. **Configure Error Prone + NullAway:** Add `error_prone_core` and `nullaway` to the `errorprone` configuration, set `nullaway.annotatedPackages`, and enable `nullaway { error() }` in `JavaCompile`.
4. **Add ArchUnit tests** (`com.tngtech.archunit:archunit`) under `src/test/` to enforce architecture and dependency rules.
5. **Configure JaCoCo:** Generate XML/HTML reports after `test` and wire `jacocoTestCoverageVerification` into `check`.
6. **Configure Pitest:** Target application packages, exclude bootstrap/main classes, and run `./gradlew pitest` in CI or before release.
7. **Run locally:** `./gradlew spotlessApply check pitest` and resolve all findings before committing.

## Gradle 9 Compatibility (learned on Casino Phase 1, 11 Dec 2026)
- Pitest Gradle plugin: use `1.19.0` or later. `1.15.0` fails on Gradle 9 with `reporting.baseDir`.
- Error Prone Gradle plugin: use `5.x`. It renames `isEnabled` to `enabled`. `4.x` emits `Configuration.setVisible` deprecations.
- With `org.gradle.parallel=true`, set `org.gradle.tooling.parallel=true`.
- Pitest with zero mutation targets fails with "No mutations found". Use `failWhenNoMutations.set(false)` only as a documented, temporary skeleton setting, and remove it when the targeted packages contain code.
- A reference scaffold and its verification steps live in `agents/03-build/project-scaffolder.md`.

## Definition of Done
- [ ] `./gradlew check` runs Spotless, Error Prone + NullAway, tests (including ArchUnit), and JaCoCo verification, failing on any violation.
- [ ] `./gradlew pitest` runs cleanly and reports mutation strength.
- [ ] Every suppression has a justification comment and reviewer approval.
- [ ] JaCoCo thresholds are met without excluding business logic.
- [ ] CI runs `./gradlew check` and publishes coverage and mutation reports.
