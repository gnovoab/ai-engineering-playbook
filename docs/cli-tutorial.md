# Cursor CLI Tutorial (`agent`)

This tutorial shows how to use the AI engineering framework from the terminal with Cursor's `agent` command.

> **Note:** Flags and command names can change between CLI versions. Run `agent --help` to confirm the options on your installed version.

## Best Practices
- **Plan before you build.** Get the design or steps first, then implement.
- **One task per session.** Small scope means small, reviewable diffs.
- **Name the role and the file.** For example, "Act as the Architect in `agents/02-design/architect.md`".
- **You run the quality gates.** Run `./gradlew spotlessApply check` in `projects/<project>` after every change. Don't accept "it should work."
- **You commit.** Review `git diff` before every commit.
- **Keep shared rules in `AGENTS.md`.** The CLI reads it from the repository root.

## Step 1: Install and Sign In

```bash
curl https://cursor.com/install -fsS | bash
agent login
agent --version
```

## Step 2: Start at the Repository Root

Launch the CLI from the repository root so the `agents/…` and `skills/…` paths in the prompts below resolve:

```bash
cd ~/Development/ai-engineering-playbook
agent
```

Application code lives under `projects/<project>/` (for example `projects/jobber`). Point the agent at that folder when it needs to build, test, or edit project files — keep the framework root free of development work.

## Step 3: Plan (No Code Changes)

```
Act as the Business Analyst in agents/01-discovery/business-analyst.md.
I want to add a "GET /v1/greetings/{name}" endpoint.
Produce a short SDD plan with Given-When-Then acceptance criteria. Do not write code yet.
```

## Step 4: Design the Contract

```
Act as the API Designer in agents/02-design/api-designer.md.
Write the OpenAPI 3.1 contract for the plan above, following the naming and error rules.
```

## Step 5: Implement in Small Steps

```
Act as the Backend Developer in agents/03-build/backend-developer.md.
Implement the first acceptance criterion only, with unit and integration tests.
Follow skills/backend/spring-boot-testing.md.
```

## Step 6: Verify Yourself

Run the gates from inside the project folder, not the framework root:

```bash
cd projects/<project>
./gradlew spotlessApply check
```

Fix any failures, then run the command again until it passes. Run this in a separate terminal so the agent session stays at the repository root — the next steps use root-relative `agents/…` paths.

## Step 7: Review Before Commit

```
Act as the Code Reviewer in agents/04-verify/code-reviewer.md.
Review my uncommitted changes in projects/<project> (git -C projects/<project> diff).
Label findings Blocker, Suggestion, or Nit.
End with Approve, Request Changes, or Comment.
```

## Step 8: Commit

```bash
git diff
git add -p
git commit -m "feat: ..."
```

Project work under `projects/` is gitignored in the framework repository, so these commands only see framework changes. Commit project work in the project's own repository (`git init` inside `projects/<project>`).

## Step 9: Headless Use (Optional)

Use print mode for scripts and quick checks:

```bash
agent -p "Act as the Code Reviewer in agents/04-verify/code-reviewer.md. Review git -C projects/<project> diff."
```

## Exercises

1. Ask the **Architect** for an ADR on one design choice in this repository.
2. Ask the **QA Engineer** to list test gaps in `projects/<project>/src/test/java/`.
3. Ask the **Upgrade Advisor** to check the Spring Boot 4.2 deprecations in `projects/<project>/build.gradle`.

## Common Mistakes

| Mistake | Fix |
| --- | --- |
| Asking for a large feature in one prompt | Split it into acceptance criteria, one session each |
| Accepting changes without running `check` | Always run `./gradlew spotlessApply check` in `projects/<project>` |
| Letting the agent suppress warnings | Reject it. Fix the code or get reviewer approval |
| Committing without reading the diff | Run `git diff` first |
| Mixing unrelated changes in one session | Start a new session per task |
