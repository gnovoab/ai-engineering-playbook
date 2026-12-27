# Software Factory Operating Guide

The primary entry point for people and AI agents using the Software Factory. Last updated: 27 December 2026.

**Boards:** the **BACKLOG** (what you decide on) and **KANBAN** (how it is being built) boards in the Software Factory Jira space. Their addresses are not included here.

> **Where things stand:** requirements work operates, under supervision. A supervised [delivery path for one small requirement](workflows/software-factory.md#minimum-delivery-path) is defined but **not yet demonstrated**; work starts only when you authorise a requirement by name. Coordinator selection and automatic delivery are **not implemented**. **GitHub remains the authoritative record** until the Business Owner approves moving to Jira.

This guide explains. The rules are in the [operating instructions](workflows/software-factory.md), which hold the detail. Neither overrides mandatory governance controls, permissions or role boundaries; report a material inconsistency rather than silently overriding it.

## 1. Operating principles

- The Business Owner defines **what** and **why**.
- The Software Factory determines **how**, **who** and **when**.
- The Business Owner keeps strategic priorities, material decisions and approvals. Silence is not approval.
- Ask the owner as little as possible: group questions, recommend an answer, never ask twice.
- Whoever builds something does not accept it. Finish work before starting more.

## 2. BACKLOG and KANBAN

The **BACKLOG** holds independently deliverable **work packages**: an Epic with its User Stories, or a standalone User Story when the need is simple. The **KANBAN** holds **User Stories** being executed. Technical tasks appear on neither.

```text
BACKLOG  Candidate → Selected → Refinement → Ready → In delivery ──────────────→ Done
KANBAN                                       Ready → In Progress → Acceptance → Awaiting Merge → Done
```

- One coordinator owns the **complete work package**: decomposition, delegation, dependencies, sequencing, work-in-progress, delivery and acceptance.
- **Selecting an Epic does not start all its stories.** The coordinator decides which become eligible, respecting readiness, dependencies and limits.
- Cancelled items are kept. On the BACKLOG they appear in the Done column; on the KANBAN they do not appear.
- Blocked and Needs Owner are flags on an item, not stages.

### BACKLOG stages

| Stage | Purpose | Accountable | Entry | Exit | Business Owner |
| --- | --- | --- | --- | --- | --- |
| Candidate | Record the need | REQUIREMENTS | Request captured in your words, checked for duplicates | Taken up as next work | Submit it |
| Selected | Queue for refinement | REQUIREMENTS | Chosen as next, within the admission limit | A Refinement place is free | Set priority |
| Refinement | Make it buildable | REQUIREMENTS, with the independent reviewer | Scope and value proposed | Definition of Ready met | Answer questions; approve scope and value |
| Ready | Fit to be delivered | Owning coordinator | Review passed and your approval record entered | Delivery authorised and started | Enter the approval record; authorise delivery |
| In delivery | Build and prove it | Owning coordinator | First story started | Definition of Done met | Only material decisions, merge and acceptance |
| Done | Outcome accepted | Business Owner | You merged or accepted exactly what was verified | None | Accept; judge the value |

### KANBAN stages

| Stage | What happens | Moves on when |
| --- | --- | --- |
| Ready | Story is eligible, waiting for a slot | The coordinator starts it |
| In Progress | Design, build and test | Work and checks are complete |
| Acceptance | Independent check of the exact version | Evidence passes |
| Awaiting Merge | Waiting for the owner | The owner merges or accepts |
| Done | Accepted | None |

### Two levels of limits

| Level | What it controls | Limits |
| --- | --- | --- |
| Work package (BACKLOG) | Admission and ownership | 4 admitted and unfinished, 2 in Refinement, 2 Ready, 1 In Progress, 1 in Acceptance |
| User Story (KANBAN) | Engineering execution | 2 Ready, 1 In Progress, 1 in Acceptance |

Both apply. Blocked work counts. Coordinators check both before moving an item.

## 3. Roles

| Role | Responsible for | Must not | Today |
| --- | --- | --- | --- |
| **Business Owner** | What and why, priorities, approvals, spending, security, merge, acceptance | Need to relay messages or manage sessions | Active |
| **Requirements team** (REQUIREMENTS) | Capture, challenge, refine, keep work Ready | Design, build, or approve for the owner | Working. Extra specialists not yet built |
| **Delivery Lead** (project coordinator) | One per project: plans, starts specialists, tracks and reports through final acceptance | Implement, assess, approve or merge; use a shell, edit files or write the board | In Claude Code it can start specialists under supervision; not yet demonstrated |
| **Delivery specialists** | Architecture, engineering, testing, DevOps | Widen scope or permissions | Available in Claude Code under supervision; **not demonstrated** |
| **Independent assessors** | Code Reviewer, Principal Developer, QA Engineer and Security Reviewer assess the exact version of every change | Draft or fix what they assess | Requirements reviewer proven; delivery assessments not yet demonstrated |

## 4. How to interact

**Open one coordinator session.** In Claude Code, `cd <repository>` and run `claude`: it starts the Delivery Lead with no launcher (the first launch asks you to trust the folder). A maintenance session overrides that default with `claude --agent claude`. Or use the OpenCode coordinator. Give one requirement to one of them, not both.

**Submit** in a single message:

```text
@requirements New requirement: <title>. As the Business Owner, I want … so that …
```

### Worked example (illustrative, not a real item)

| Step | What happens | Your part | Works today |
| --- | --- | --- | --- |
| 1 | You ask: "I want a monthly summary of what the Factory cost, so that I can control spending." | Send it | Yes |
| 2 | Captured, checked for duplicates, shown on the BACKLOG | None | Yes |
| 3 | Value, scope, exclusions, risks and questions come back | **Answer and approve scope** | Yes |
| 4 | Stories and pass/fail criteria written; independent review | None, unless it cannot pass | Yes |
| 5 | Requirement becomes Ready | **Enter your approval record in Jira** | Partly: not yet completed for any item |
| 6 | You authorise delivery | **Say so explicitly** | Not in use |
| 7 | A coordinator takes the whole package and starts stories one by one | None | **No** |
| 8 | Built, checked independently, presented with evidence | **Merge or accept** | **No** |
| 9 | Value recorded as achieved, not achieved or unknown | Judge it | **No** |

You are needed outside these points only for spending, security, permissions, priority changes, or a question the Factory cannot settle from earlier decisions.

## 5. Governance boundaries

Four separate decisions. None implies the next.

| Decision | Means | Who | Does **not** mean |
| --- | --- | --- | --- |
| **Requirements readiness** | Clear, testable, independently reviewed, approval recorded | Reviewer and owner | Anyone may start it |
| **Coordinator selection** | One coordinator owns the package | Coordinator, within approved priority and limits | Delivery is authorised |
| **Delivery authorisation** | Engineering may begin | Business Owner only | The result is accepted |
| **Final acceptance** | This exact version is accepted | Business Owner only | The value was achieved |

**Ready does not authorise delivery.** A refused action is final: never look for another route. Never put credentials, secrets or restricted information in records.

## 6. Implemented and not implemented

As of 27 December 2026. "Working" means demonstrated on the owner's machine.

| Capability | State |
| --- | --- |
| Capture, refinement and independent requirements review | Working on OpenCode; accepted for supervised use on Claude Code |
| Jira connection with limited rights | Working; independent acceptance of the whole integration is outstanding |
| BACKLOG view of work packages | Accepted by the owner, with limitations: no standalone story or non-FRAMEWORK package has been shown |
| KANBAN view of stories | Set up; empty, not yet used |
| Coordinator selection and ownership | **Not implemented** |
| Delivery, delivery reviews, automatic start | **Not implemented** |
| Jira as the official record | **Not approved** |

## Where the records are

- Requirements and their state: the BACKLOG, and until migration the GitHub boards.
- Rules, Definition of Ready and Definition of Done: [operating instructions](workflows/software-factory.md).
- Longer background and history: [earlier handbook](docs/human/README.md).

**For AI agents:** read the [operating instructions](workflows/software-factory.md) before acting. This guide grants no permission.

**Keeping it current:** change this page when a capability is demonstrated or the owner changes the model. Link to records; do not copy them.
