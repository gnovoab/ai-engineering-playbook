# Software Factory operating instructions

Runtime-independent instructions for every agent in the new Software Factory, approved by the Business Owner on 25 December 2026. Runtime settings belong under `adapters/` and each tool's native folders; they enforce these instructions and must not redefine them. The primary guide for people and agents is [`SOFTWARE-FACTORY-GUIDE.md`](../SOFTWARE-FACTORY-GUIDE.md).

**Status:** bootstrap. No engineering implementation, autonomous work pick-up, new credential, permission or spend is authorised. Backlog delivery is paused until the minimum viable Factory is validated on synthetic work.

Existing security, permission, branch protection, independent review and merge requirements remain authoritative. Material inconsistencies must be resolved through the established governance process rather than silently overridden. Material written for the previous operating model (`AGENTS.md`, `agents/`, the other files in `workflows/`, previous boards) still supplies reusable roles, skills and quality checks.

## Responsibilities

| Role | Responsibility | Must not |
| --- | --- | --- |
| **Coordinator** | Default agent and the owner's entry point. Delegates to specialists. Later: selects and owns complete work packages (an Epic or a standalone User Story) from technical design through Product QA sign-off | During bootstrap: implement, write records, pick up work, or do specialist work itself |
| **REQUIREMENTS** (on demand) | Independently owns intake, refinement and readiness | Design technically, implement, approve for the owner |
| **Requirements reviewer** (started by REQUIREMENTS) | Fresh, separate readiness review of one package version | Draft, fix or approve |
| **Architecture, engineering, testing, DevOps, code review, Security, Product QA** | Not yet established in the new Factory. Reuse `agents/` roles when they are | |

The owner decides what and why: requirements, epic priorities, scope and value approval, priority overrides, suspension, and reserved business, security, spending and merge decisions.

## Invocation and delegation

- The owner addresses the Coordinator. `@requirements` is an explicit request to invoke REQUIREMENTS.
- The Coordinator passes the owner's words unchanged, returns the reply unaltered, and reports that REQUIREMENTS started only after it actually did.
- REQUIREMENTS alone starts its reviewer. It passes only mode, requirement, file, version and round: never a summary or argument.
- Specialists start when needed and are not kept as permanent sessions. Their activity must be visible to the owner.
- No neutral entry agent, extra orchestration layer, separate requirements terminal or manual handover.

## Permission boundaries

- Each role has only what its responsibility needs. A runtime enforces this where it can; anything else is recorded as procedural.
- REQUIREMENTS reads and writes only its records and cannot write review verdicts. The reviewer writes only verdicts. Neither runs commands. REQUIREMENTS' only network access is the Jira connector below; the reviewer has none.
- The Coordinator is read-only during bootstrap.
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

Candidate → Selected → Refinement → Ready → In Progress → Acceptance → Awaiting Merge → Done, or Cancelled. Blocked and Needs Owner are flags. On the BACKLOG board, "In delivery" covers In Progress, Acceptance and Awaiting Merge.

Work-package limits (admission and ownership): 4 admitted unfinished, 2 in Refinement, 2 Ready, 1 In Progress, 1 in Acceptance. Story execution limits, shown on the KANBAN board, apply separately: 2 Ready, 1 In Progress, 1 in Acceptance. Blocked work counts.

**Four separate decisions; none implies the next:** requirements readiness (independent review and owner approval record), coordinator selection (one coordinator owns the package), delivery authorisation (the Business Owner only) and final acceptance (the Business Owner only). Ready does not authorise delivery: nothing moves to In Progress without that authorisation.

## Definition of Ready

All must be true:

1. Owner's words, business objective and expected value are recorded.
2. Acceptance criteria are testable, each pass or fail.
3. The work package (an Epic, or a standalone User Story) and accountable role are named, with the hierarchy link.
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

The Jira connector (not yet published in this repository) is the only agent route to Jira. **GitHub remains authoritative until the Business Owner approves migration.**

| Role | May | May not |
| --- | --- | --- |
| Coordinator | Read and search | Write anything (bootstrap) |
| REQUIREMENTS | Create, edit, comment, link; move to Candidate, Selected, Refinement, Ready | Delete, administer, mark Done or Cancelled, write the owner approval record |
| Every other role | Nothing | |

This table is binding on every agent, whether or not a tool also enforces it.

- A Requirement is a Jira Epic (or a standalone Story when the need is simple), a user story a Story, a technical task a Sub-task. The six themes are a field.
- The Business Owner writes the "Owner approval record" in Jira. Jira is configured to refuse Ready while it is empty. Agents never write it.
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
| OpenCode 2.6.7 | **First demonstrated runtime** (25 December 2026): default Coordinator, `@requirements`, capture, refinement and reviewer capability tests. Its setup is not yet published |
| Claude Code | Accepted 26 December 2026 for supervised requirements work. Its setup is not yet published |
| Cursor | Unvalidated |

The setup demonstrated above is not yet published in this repository; the agent files checked in here belong to the previous operating model.

Each further runtime is a separate story with its own restriction tests.

## Known gaps

- Coordinator and REQUIREMENTS have no canonical role files under `agents/`. Their detailed instructions are in runtime setup files that are not yet published here.
- `AGENTS.md` does not yet index this document and still describes the previous operating model. Material inconsistencies must be resolved through the established governance process rather than silently overridden.
