# Cursor CLI Tutorial (`agent`)

This tutorial shows how to use the AI engineering framework from the terminal with Cursor's `agent` command.

> **Note:** Flags and command names can change between CLI versions. Run `agent --help` to confirm the options on your installed version.

## Best Practices
- **Plan before you build.** Get the design or steps first, then implement.
- **One task per session.** Small scope means small, reviewable diffs.
- **Name the role and the file.** For example, "Act as the Architect in `agents/02-design/architect.md`".
- **You run the quality gates.** Run `./gradlew spotlessApply check` after every change. Don't accept "it should work."
- **You commit.** Review `git diff` before every commit.
- **Keep shared rules in `AGENTS.md`.** The CLI reads it from the project root.

## Step 1: Install and Sign In

```bash
curl https://cursor.com/install -fsS | bash
agent login
agent --version
```

## Step 2: Start in the Project

```bash
cd ~/IdeaProjects/ai-engineering
agent
```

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

```bash
./gradlew spotlessApply check
```

Fix any failures, then run the command again until it passes.

## Step 7: Review Before Commit

```
Act as the Code Reviewer in agents/04-verify/code-reviewer.md.
Review my uncommitted changes (git diff). Label findings Blocker, Suggestion, or Nit.
End with Approve, Request Changes, or Comment.
```

## Step 8: Commit

```bash
git diff
git add -p
git commit -m "feat: ..."
```

## Step 9: Headless Use (Optional)

Use print mode for scripts and quick checks:

```bash
agent -p "Act as the Code Reviewer in agents/04-verify/code-reviewer.md. Review git diff."
```

## Exercises

1. Ask the **Architect** for an ADR on one design choice in this repository.
2. Ask the **QA Engineer** to list test gaps in `AiEngineeringApplicationTests`.
3. Ask the **Upgrade Advisor** to check the Spring Boot 4.2 deprecations in `build.gradle`.

## Common Mistakes

| Mistake | Fix |
| --- | --- |
| Asking for a large feature in one prompt | Split it into acceptance criteria, one session each |
| Accepting changes without running `check` | Always run `./gradlew spotlessApply check` |
| Letting the agent suppress warnings | Reject it. Fix the code or get reviewer approval |
| Committing without reading the diff | Run `git diff` first |
| Mixing unrelated changes in one session | Start a new session per task |
