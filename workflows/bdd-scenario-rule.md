# BDD Scenario Rule

Standing owner rule for every project and every runtime. Parts 1 and 2 apply now. **Part 3 is not working yet**; its start condition is below.

## 1. Every scenario has an ID and an automated test

- Each scenario has a stable ID, unique in its repository and never renumbered or reused (for example `BDD-PAY-01`). Use the project's existing ID scheme.
- An automated test carries that exact ID where a text search finds it: `@Tag("BDD-PAY-01")` on a JUnit test, or the ID in the title of a browser or TypeScript test.
- The kind of test depends on what the scenario describes:

| Scenario describes | Required test |
| --- | --- |
| Server behaviour | Integration test (`@IntegrationTest` in Java) |
| Pure calculation | Unit test is enough |
| Screen behaviour | Browser test: a real browser, not a simulated page such as jsdom |

- `@IntegrationTest` is not part of Spring or JUnit. It means the project's own annotation built on `@SpringBootTest`. Where a project has not defined one, use `@SpringBootTest` directly. Real wiring and infrastructure follow `skills/backend/spring-boot-testing.md`.
- A story is not done while any of its scenarios has no test, or has one that is disabled, skipped or failing. A slice may merge with scenarios outstanding if its PR lists them; the story stays open.

## 2. All automated tests run on every pull request

- This includes integration and browser tests. Browser tests may run in their own job, but that job runs on every pull request.
- Skipping tests by changed path, by tag or by manual trigger is a gap against this rule. Record it on the task board; do not report the project as compliant. Changing CI to close a gap is separate, reviewed work.

## 3. Product QA validates independently in UAT

UAT here means the full local app. Once started, Product QA covers:

- **Every release:** critical journeys, changed stories, every money scenario and every self-exclusion scenario.
- **Also:** exploratory testing.
- **Results:** recorded per scenario ID, with the evidence fields in `skills/product/product-qa-journey-assurance.md`. Exploratory findings with no matching scenario are recorded as defects or proposed scenarios.

Only synthetic accounts and play money are used. A scenario not run is reported as `NOT VERIFIED`, never as passed. Product QA results are acceptance evidence, not a merge gate; existing release gates are unchanged.

### Status when written: not started

- The full local app does not exist yet.
- In Claude, the Product QA role can only read and search files, so it cannot run the app.
- In OpenCode, its profile allows browser-test and `curl` commands but denies `docker compose up`. It could test a running app but not start one that way. No such run has been verified.

### Part 3 starts when all of these are true

1. Every service needed by the product's critical journeys runs together locally from merged `main`, started by agents, with synthetic data.
2. Product QA, in the runtime being used, has run one browser journey against that app and recorded the result by scenario ID.
3. The owner has settled whether Product QA may make play-money transactions. Its role file currently prohibits "ledger-affecting actions", which money scenarios need.

Product QA gets execution tools only within existing security boundaries. Any boundary change goes to the owner first. Until part 3 starts, report `Product QA: NOT VERIFIED — <gap>`, and do not present other roles' testing as Product QA validation.
