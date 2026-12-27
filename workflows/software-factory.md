# Software Factory operating instructions

Runtime-independent instructions for every agent in the new Software Factory, approved by the Business Owner on 25 December 2026. Runtime settings belong under `adapters/` and each tool's native folders; they enforce these instructions and must not redefine them. The primary guide for people and agents is [`SOFTWARE-FACTORY-GUIDE.md`](../SOFTWARE-FACTORY-GUIDE.md).

**Status:** supervised use. No autonomous work pick-up, new credential, permission or spend is authorised. Engineering work on a requirement happens only when the Business Owner authorises that requirement by name, through the [Minimum delivery path](#minimum-delivery-path). Backlog delivery stays paused until the minimum viable Factory is validated on synthetic work.

`AGENTS.md`, `agents/`, `skills/` and the other files in `workflows/` apply. Where one of them conflicts with this document, this document governs and only the conflicting statement is excluded. Where two rules differ and neither clearly governs, follow the stricter one and report the conflict. Previous boards are history.

## Responsibilities

| Role | Responsibility | Must not |
| --- | --- | --- |
| **Business Owner** | What and why, priorities, approvals, delivery authorisation, spending, security and merge decisions | |
| **Coordinator** (Delivery Lead) | The owner's entry point: plans, hands over, tracks and reports | Implement, approve, merge or review its own work |
| **Delivery session** | A supervised session the owner designates to do what the Delivery Lead cannot while its temporary safeguard applies: start specialists, save records, relay verdicts, update the work item | Gain any permission by being designated; build, review, accept, approve, merge or deploy; designate another session |
| **Requirements Analyst** (REQUIREMENTS) | Intake, requirements, acceptance criteria, Definition of Done | Design technically, implement, approve for the owner |
| **Requirements Reviewer** | Fresh, separate readiness review of one package version | Draft, fix or approve |
| **Product Manager** (when needed) | Product direction and priority advice | Replace the owner's priority authority |
| **Architect, Product Designer** (when needed) | Technical design; user experience | Build or accept their own design |
| **Developer** (the build role that fits) | Implement and test | Review or accept own work |
| **Code Reviewer, Security Reviewer, Principal Developer** | Independent verdicts on an exact commit, under [`pr-review-loop.md`](pr-review-loop.md) | Edit what they review |
| **QA Engineer or Product QA** | Check the acceptance criteria on the exact version | Check work they built |

Role details are in `agents/`. This table does not change any runtime permission.

## Minimum delivery path

For one small requirement, under supervision. The quality standard and risk triggers in [`engineering-lifecycle.md`](engineering-lifecycle.md) apply at any size. Each step starts only when the previous one has handed over.

**Designating the delivery session.** The owner does it in their own words, given directly in that session, naming one requirement. It is recorded, cannot be claimed or passed on by an agent, and ends when the requirement closes, the owner withdraws it or the safeguard is lifted.

| Step | Who | Hands over | To | If it fails |
| --- | --- | --- | --- | --- |
| 1. Refine | Requirements Analyst, after the owner approves value and scope | One versioned package: the owner's words, scope, exclusions, pass/fail criteria, Definition of Done, how to verify and undo, affected documentation | Requirements Reviewer | Open questions go to the owner in one batch |
| 2. Readiness | Requirements Reviewer | `PASS` or `CHANGES NEEDED` for that exact version, with the Definition of Ready result | Business Owner | Back to step 1; after three rounds, escalate |
| 3. Authorise | Business Owner | The requirement ID and version, and the words to deliver it | Delivery session | Nothing is built |
| 4. Design, only if needed | Architect or Product Designer | A short design note or contract | Developer | Missing requirement information returns to step 1 |
| 5. Build | Developer | A pull request with its Decision / Evidence Card and check results | Reviewers | |
| 6. Review | Reviewers required by `pr-review-loop.md` | Verdicts naming the head commit | Developer | Fix, then fresh review |
| 7. Verify | QA Engineer or Product QA; for a change with no runtime behaviour, the Code Reviewer | Result of each acceptance criterion on that commit, with limits | Business Owner | Back to step 5 |
| 8. Merge | Business Owner | The merge | Delivery session | |
| 9. Close | Delivery session | Merge commit, value recorded as achieved, not achieved or unknown, follow-ups | Business Owner | |

- **Record.** One private file per requirement, `stations/requirements/delivery/<ID>.md`, outside what REQUIREMENTS may write, holds the designation and authorisation in the owner's words, the current step, verdicts and follow-ups. A new session resumes from it, confirms the authorisation with the owner again and checks verdicts at their source. The public pull request carries only what is safe to publish.
- **Work item.** While no agent role can write the board, the owner or the delivery session records on `gnovoab/ai-task-board` the one item for the authorised requirement, plus the follow-ups and finding dispositions that `pr-review-loop.md` requires. No other board changes are made.
- **Reviewer start.** REQUIREMENTS starts its reviewer. Where the runtime does not allow that, the delivery session starts it, passing only mode, requirement, file, version and round. Where the reviewer cannot write files, its reply is saved word for word and marked as relayed; the session records the package's SHA-256 before the review beside the verdict and checks it afterwards. A mismatch voids the verdict and needs a new round. This check is procedural. This hash replaces the reviewer's copy where it cannot write one, and only the capability and access test steps that need a write tool or reviewer start the runtime does not grant are skipped.
- **Records the analyst cannot write.** Where the runtime gives REQUIREMENTS no write tool, the delivery session saves its text word for word and marks it as relayed.
- **Approval evidence.** An approval recorded by an agent is unverified. The delivery session confirms the authorisation with the owner before any design or build work.

## Invocation and delegation

- The owner addresses the Coordinator or the delivery session. `@requirements` is an explicit request to invoke REQUIREMENTS.
- The Coordinator passes the owner's words unchanged, returns the reply unaltered, and reports that REQUIREMENTS started only after it actually did.
- REQUIREMENTS starts its reviewer (see the reviewer start rule above for runtimes that do not allow it). Whoever starts it passes only mode, requirement, file, version and round: never a summary or argument.
- REQUIREMENTS asks the owner directly where the runtime gives it a direct session; otherwise its questions are batched and relayed unaltered.
- Specialists start when needed and are not kept as permanent sessions. Their activity must be visible to the owner.
- No neutral entry agent, extra orchestration layer, separate requirements terminal or manual handover.

## Permission boundaries

- Each role has only what its responsibility needs. A runtime enforces this where it can; anything else is recorded as procedural.
- REQUIREMENTS reads and writes only its records and cannot write review verdicts. The reviewer writes only verdicts. Neither runs commands or uses the network. REQUIREMENTS' one connected service is the Jira connector below; the reviewer has none.
- The Coordinator is read-only while its temporary safeguard applies.
- Records are private and are kept outside version control, at `stations/requirements/`. Never include credentials, secrets or restricted information.
- Never work around a refusal. Ask the owner for reserved decisions; silence is not approval.

## Intake and refinement

1. **Capture** the owner's exact words and date before anything else.
2. **Check duplicates** against existing requirements and historical evidence; name the requirement and epic.
3. **Challenge and reshape**, then propose business value, scope, exclusions, risks and dependencies.
4. **Wait for the owner's approval** of value and scope. That approval is the only admission step.
5. Write user stories, technical tasks, pass/fail acceptance criteria and Definition of Done.
6. **Independent review** of that exact version. Resolve findings; after three rounds without a pass, escalate.
7. Assess Definition of Ready and record the result.

## Lifecycle and limits

Theme → work package → User Story → Technical Task; **BAU** for maintenance and standalone improvements. A **work package** is a business requirement held as an Epic with User Stories, or as a standalone User Story when the need is simple. A coordinator owns the whole package; selecting an Epic does not start all its stories.
Candidate → Selected → Refinement → Ready → In Progress → Acceptance → Awaiting Merge → Done, or Cancelled. Blocked and Needs Owner are flags.
Work-package limits (admission and ownership): 4 admitted unfinished, 2 in Refinement, 2 Ready, 1 In Progress, 1 in Acceptance. Story execution limits, shown on the KANBAN board, apply separately: 2 Ready, 1 In Progress, 1 in Acceptance.

## Definition of Ready

All must be true:

1. Owner's words, business objective and expected value are recorded.
2. Acceptance criteria are testable, each pass or fail.
3. One epic and accountable role are named, with the hierarchy link.
4. Priority is set; dependencies and blockers are linked; none unmet.
5. Independent review by someone other than the drafter is recorded.
6. Small enough for one work-in-progress slot and one acceptance cycle.
7. Owner questions are closed, or recorded as decisions with options and a recommendation.
8. A named owner approval record covers the work. Readiness is not approval.
9. For owner-facing items, every entity has one plain name and state.
10. How the outcome is independently verified, and how the change is undone, are stated.
11. **Affected human and AI documentation is identified, and its changes are in the story's scope.**

## Definition of Done

All must be true:

1. The outcome is demonstrated on the exact version by an independent checker, with evidence and its limits.
2. Required tests and security checks pass; no open Blocker or Critical; High findings fixed, or accepted by the owner with owner and expiry.
3. The owner merged or explicitly accepted exactly what was verified.
4. The change can be undone, and the undo path is recorded and checked.
5. Decision, approval and acceptance records are linked.
6. Owner-facing results use the agreed names and plain-language states.
7. Value is recorded as achieved, not achieved or unknown.
8. Remaining work is in a visible follow-up item.
9. **The identified human and AI documentation is complete, validated and recorded in its authoritative location.** Superseded instructions are removed or clearly marked.

Agent-reported success and configuration changes are not demonstration.

## Jira

The Jira connector is the only agent route to Jira. **GitHub remains authoritative until the Business Owner approves migration.** Agents write to Jira only when the owner explicitly asks.

| Role | May | May not |
| --- | --- | --- |
| Coordinator | Read and search | Write anything (temporary safeguard) |
| REQUIREMENTS | Create, edit, comment, link; move to Candidate, Selected, Refinement, Ready | Delete, administer, mark Done or Cancelled, write the owner approval record |
| Every other role | Nothing | |

Some limits are procedural rather than enforced by the runtime: follow the table even where a limit is not technically enforced.

- A Requirement is a Jira Epic, a user story a Story, a technical task a Sub-task. The six themes are a field.
- The Business Owner writes the "Owner approval record" in Jira. Jira refuses Ready while it is empty. Agents never write it.
- Agents check WIP limits and "blocked by" links before moving an item.
- Keys are never placed in a chat or a file.
- A refusal is final. Never look for another route to Jira or to the key.

## Recovery and continuity

- Durable records, not chat memory, are the source of truth: the requirements progress, decisions, stories, proposals and review verdicts.
- A new session reads them, states where things stand and resumes; it does not start over or repeat an action without checking whether it happened.
- A verdict applies only to the exact text reviewed. A changed package needs a new review.
- If interrupted or out of allowance, stop, keep the record accurate and tell the owner. Never spend beyond the current subscription.

## Runtimes

| Runtime | Status |
| --- | --- |
| OpenCode 2.6.7 | **First demonstrated runtime** (25 December 2026): default Coordinator, `@requirements`, capture, refinement and reviewer capability tests. See [`adapters/opencode/`](../adapters/opencode/README.md) |
| Claude Code | Accepted 26 December 2026 for supervised requirements work |
| Cursor | Unvalidated |

Each further runtime is a separate story with its own restriction tests.

## Current documentation notes

- Coordinator and REQUIREMENTS instructions for OpenCode are also held in the agent files under `.opencode/agents/`; they have not been updated for the minimum delivery path.
- `AGENTS.md` predates this document; where the two differ, this document governs.
