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
- **Coverage & mutation testing (mechanical, non-vacuous scope):** Derive JaCoCo verification and Pitest target scope mechanically from production source packages (for example each module's production source root and all subpackages, or an equivalent measured include rule) rather than a brittle hand-maintained package list. Set nonzero line and branch thresholds (for example 85% line and 80% branch as a project default) on the derived scope. Make exclusions explicit and justified (generated code, bootstrap/main class, configuration-only boilerplate); exclusions must never hide production business logic. Verify the scope is non-vacuous: every configured coverage/mutation target resolves to real production classes, thresholds are nonzero, JaCoCo verification fails the gate on violation, and Pitest (`./gradlew pitest`) reports actual mutations. `failWhenNoMutations.set(false)` is allowed only as a documented temporary skeleton setting and must be removed once targeted packages contain code.
- **Gate changes are reviewed:** Any change to quality-gate configuration, thresholds, exclusions, or mechanical scope requires a PR justification and the gate-integrity review in `workflows/pr-review-loop.md`; it must not weaken or vacate the gate (see `## Quality standard` in `workflows/engineering-lifecycle.md`).
- **Suppressions are exceptions:** Any `@SuppressWarnings` for Error Prone or NullAway requires a justification comment and Code Reviewer approval.

## Steps
1. **Apply plugins** in `build.gradle`: `com.diffplug.spotless`, `net.ltgt.errorprone`, `net.ltgt.nullaway`, `jacoco`, and `info.solidsoft.pitest`.
2. **Configure Spotless** with `palantirJavaFormat()`, `removeUnusedImports()`, `trimTrailingWhitespace()`, and `endWithNewline()`.
3. **Configure Error Prone + NullAway:** Add `error_prone_core` and `nullaway` to the `errorprone` configuration, set `nullaway.annotatedPackages`, and enable `nullaway { error() }` in `JavaCompile`.
4. **Add ArchUnit tests** (`com.tngtech.archunit:archunit`) under `src/test/` to enforce architecture and dependency rules.
5. **Configure JaCoCo:** Generate XML/HTML reports after `test`, derive verification scope mechanically from production source roots/packages, set nonzero line and branch thresholds, and wire `jacocoTestCoverageVerification` into `check`.
6. **Configure Pitest:** Target production source scope mechanically, exclude only justified bootstrap/main/generated classes, keep `failWhenNoMutations.set(false)` only as a documented temporary skeleton setting, and run `./gradlew pitest` in CI or before release.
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
- [ ] Coverage/mutation scope is mechanically derived from production sources, non-vacuous, and contains no unjustified exclusions (targets exist, thresholds nonzero, Pitest no-mutation exception only temporary).
- [ ] Any quality-gate configuration, threshold, exclusion, or scope change has a PR justification and gate-integrity review.
- [ ] CI runs `./gradlew check` and publishes coverage and mutation reports.
