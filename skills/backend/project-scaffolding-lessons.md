# Skill: Project Scaffolding Lessons

**Owners:** Project Scaffolder (walking skeleton setup), DevOps / CI-CD (Docker, CI, repository wiring), Backend Developer (IDE & local run paths)

## Purpose
Capture reusable, project-agnostic lessons for standing up a Spring Boot + Gradle walking skeleton so new projects avoid recurring build, container, IDE, and repository pitfalls.

## When to Use
- Bootstrapping a new service walking skeleton under `projects/<project>/`.
- Diagnosing Gradle 9 wrapper, lockfile, Docker, Testcontainers, or IDE profile issues during initial setup.
- Wiring a new project repository's `.gitignore`, executable bits, and GitHub Actions workflow.

## Gradle 9 & Quality-Gate Pitfalls
- **Plugin compatibility:** See [`gradle-static-analysis.md`](./gradle-static-analysis.md) for Gradle 9 plugin versions (Pitest `1.19.0+`, Error Prone `5.x`, `org.gradle.tooling.parallel=true`). Note that Pitest `1.19.0` may still emit an upstream `setVisible` warning; document it rather than suppressing it.
- **Wrapper generation order:** `./gradlew wrapper` requires a configurable build script. If the build fails during configuration, the wrapper task fails too—fix build configuration first, then generate the wrapper.
- **Dependency locking:** Run `./gradlew dependencies --write-locks` to generate `gradle.lockfile` and `settings-gradle.lockfile` (`resolveAndLockAll` is not a task in this setup).
- **Vacuous gates on empty skeletons:**
  - Pitest with no mutation targets fails with `"No mutations found"`. If the skeleton sets `failWhenNoMutations.set(false)` temporarily, add a comment explaining why, call it out in the handoff, and remove it in the first feature slice that adds code to the targeted packages.
  - ArchUnit and JaCoCo thresholds pass vacuously when no classes match their target packages. State this explicitly in the handoff rather than presenting them as enforced.
  - Disabling Error Prone on `compileTestJava` is a suppression: record it, justify it, and have it reviewed. Prefer keeping Error Prone enabled on tests.

## Docker & Testcontainers (macOS)
- **Colima daemon wiring:** Testcontainers requires a reachable Docker daemon. On macOS with Colima, run `colima start`, then export:
  - `DOCKER_HOST="unix://${HOME}/.colima/default/docker.sock"`
  - `TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock`
- **Compose binary:** The `docker compose` plugin may be unavailable on some hosts; check for the `docker-compose` binary and use whichever is installed.
- **Complete Docker build context:** The `Dockerfile` must copy every input needed by Gradle: `gradlew`, `gradle/`, `config/` (for Checkstyle), the dependency lockfiles, and `src/`. Omitting `config/` or the lockfiles breaks the image build.
- **JVM container baseline:** For a hand-written `Dockerfile`, set `-XX:MaxRAMPercentage` to about 70–75 (never a heap equal to the container limit), add `-XX:+ExitOnOutOfMemoryError` with `-XX:+HeapDumpOnOutOfMemoryError`, keep GC logging on (`-Xlog:gc*` with file rotation), and keep the default G1 collector unless a pause-time problem is measured. Buildpack images compute heap sizing themselves. Heap dumps contain secrets and PII: write them to a restricted persistent volume, never a world-readable path or a public artifact.
- **Single runnable jar:** Disable the plain jar (`tasks.named<Jar>("jar") { enabled = false }`) so the container image copies exactly one runnable boot jar.

## Profiles, Logging, IDE & Spring Boot 4
- **IDE Run configuration:** Running the main class from IntelliJ does not activate the `dev` profile by default; it starts with production defaults (Swagger UI returns `403` and logs are ECS JSON). Document this in the backend README and configure the `dev` active profile in the Run configuration.
- **Local colored logs vs. production JSON:** In `application-dev.yml`, set `spring.output.ansi.enabled: always`, `logging.pattern.console`, and `logging.structured.format.console: ""` to disable ECS JSON locally while keeping ECS JSON enabled in production.
- **Spring Boot 4 MockMvc auto-configuration:** Use `org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc` and `spring-boot-starter-webmvc-test`.
- **Keep docs synchronized:** Update the backend README and `docs/` index whenever a run path or endpoint changes.

## Repository & Delivery Hygiene
- **Separate project repository:** The workspace root ignores `projects/*`. Each project under `projects/<project>/` gets its own git repository with a `.gitignore` covering `.idea/`, `build/`, `.gradle/`, `node_modules/`, `.env*`, `*.pem`, `.dev-keys/`, and `*.log`.
- **IntelliJ VCS mapping:** Opening a sub-project can inherit the parent repo's VCS mapping. Verify `<project>/.idea/vcs.xml` maps `$PROJECT_DIR$` (not `$PROJECT_DIR$/../..`) so commits and pushes target the project repo.
- **Executable bits:** Confirm `git ls-files -s` reports `100755` for `gradlew` and any `*.sh` script before pushing; otherwise CI fails with `Permission denied`.
- **CI workflow location:** Place workflows under `.github/workflows/` at the project's git repository root, with `working-directory` paths relative to that root.
- **Branch & merge hygiene:** Never push directly to `main`. Use `chore/<name>` or `feature/<name>`, ensure `main` exists on the remote before opening a PR, verify remote state with `git ls-remote origin` and `git status -sb`, configure branch protection to require the CI job names (`backend`, `frontend`, `security`), and record Code Reviewer and QA Engineer pre-review findings in the PR description.

## Definition of Done
- [ ] All Pre-Handoff Verification Gate steps in `agents/03-build/project-scaffolder.md` pass on a clean checkout.
- [ ] Any temporary skeleton settings (such as Pitest `failWhenNoMutations` or vacuous coverage/ArchUnit gates) are documented in the handoff.
- [ ] `gradlew` and shell scripts have `100755` mode, CI sits at the project repo root, and the backend README documents the IDE `dev` profile setup.
