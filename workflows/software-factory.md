# Software Factory operating instructions

Runtime-independent instructions for every agent in the new Software Factory, approved by the Business Owner on 25 December 2026. Runtime settings belong under `adapters/` and each tool's native folders; they enforce these instructions and must not redefine them. The primary guide for people and agents is [`SOFTWARE-FACTORY-GUIDE.md`](../SOFTWARE-FACTORY-GUIDE.md).

**Status:** supervised use. No autonomous work pick-up, new credential, permission or spend is authorised. Engineering work on a requirement happens only when the Business Owner authorises that requirement by name, through the [Minimum delivery path](#minimum-delivery-path). Backlog delivery stays paused. Validation on synthetic work is not a condition for resuming it: controlled real delivery may begin following appropriate readiness checks and the Business Owner's separate explicit authorisation.

Existing security, permission, branch protection, independent review and merge requirements remain authoritative. Professional knowledge, skills, role descriptions and workflows never override mandatory governance controls, permissions or role boundaries. Material inconsistencies must be resolved through the established governance process rather than silently overridden. Where two rules differ, follow the stricter one and report the conflict. `AGENTS.md`, `agents/`, `skills/` and the other files in `workflows/` supply the roles, skills, procedures and quality checks. Previous boards are history.

## Responsibilities

| Role | Responsibility | Must not |
| --- | --- | --- |
| **Business Owner** | What and why, priorities, delivery authorisation, spending, access, risk, security, release, merge and final acceptance decisions | |
| **Delivery Lead** (Coordinator) | The owner's entry point; one per project, accountable through final acceptance: plans, starts specialists, tracks, keeps the ready-to-merge view and reports | Implement, assess, approve or merge; use a shell, edit files or write the board while its temporary safeguard applies |
| **DevOps / CI-CD** (record keeper) | In addition to its own role: writes the Delivery Lead's project record, saves text for roles that cannot write, posts verdicts and lists follow-ups and finding dispositions for the owner, for changes it did not write | Change a verdict or record; post or save for a change it wrote any of |
| **Requirements Analyst** (REQUIREMENTS) | Intake, requirements, acceptance criteria, Definition of Done | Design technically, implement, approve for the owner |
| **Requirements Reviewer** | Fresh, separate readiness review of one package version, within approved scope | Draft, fix or approve |
| **Product Manager** (when needed) | Product direction and priority advice | Replace the owner's priority authority |
| **Architect, DevOps Manager, Product Designer** (when needed) | Technical design; infrastructure design; user experience | Build or accept their own design |
| **Developer** (the build role that fits) | Implement, test, commit and open the pull request | Assess or accept own work |
| **Code Reviewer, Principal Developer, QA Engineer, Security Reviewer** | Each assesses every change on its exact final revision, under [`pr-review-loop.md`](pr-review-loop.md) | Assess their own contribution; edit what they assess |
| **Product QA**, with QA Engineer evidence | Judge whether the merged result is project verified | Verify work they built |
| **DevOps Manager** | Judge whether it is operationally ready | Judge infrastructure they built |
| **Engineering Assurance Lead** | Acceptance, milestone and material-risk assessments only; its report reaches the owner unaltered | Act as a routine or merge gate |

Role details are in `agents/`. This table does not change any runtime permission.

## Ways in

Work enters in one of three ways. All three follow the same delivery path.

- **Customer requirements:** refine what the customer asked for.
- **New product ideas:** test the idea's value and feasibility before refining it.
- **Inherited systems:** first establish current behaviour and risks ([codebase assessment](../skills/architecture/codebase-assessment.md)), then plan change.

## Teams

- A squad is not a management layer. A project has one Delivery Lead, who starts with one squad and adds more only on evidence that they are needed.
- Shared capabilities (for example security, architecture, assurance) are used on demand and have no management authority.

## Delivery stages

These are distinct; reaching one does not imply the next.

| Stage | Means |
| --- | --- |
| Ready to merge | All required assessments and checks are current on the exact final revision |
| Merged | The owner merged it |
| Project verified | The integrated product meets every mandatory acceptance criterion and demonstrably serves the intended business outcome; judged by Product QA with QA Engineer evidence |
| Operationally ready | It can be deployed, watched, rolled back and recovered; judged by the DevOps Manager |
| Owner accepted | The Business Owner accepted the outcome |
| Customer accepted | The customer accepted the outcome |

The Delivery Lead keeps a view of what is ready to merge; the owner merges when convenient.

## Decisions and disagreement

| Decision | Who |
| --- | --- |
| Requirements readiness, within approved scope | Requirements Reviewer |
| Design | Architect, checked by the Principal Developer, with the Security Reviewer where money, identity or personal data are involved; DevOps Manager for operations, challenged by the Architect and the Security Reviewer |
| Merge, release, spending, access, risk, final acceptance | Business Owner |

A design or interface specification needs no routine owner approval; escalate material product, scope, cost or risk decisions. The Architect currently works under independent professional oversight, proportionate to its demonstrated knowledge and competence gaps: before anything is built on its design, the Principal Developer checks it, with the Security Reviewer where money, identity or personal data are involved, and actions with uncertain outcomes always get this check. Technical design needs no routine owner approval.

Settle a disagreement with evidence first, then the accountable discipline, then a fresh independent opinion. A mandatory objection is never outvoted. The owner is asked only about business matters.

## Delivery rules

- Work is admitted by priority, dependencies and capacity, without unauthorised scope expansion.
- Deliver in increments. Work may overlap where that is safe; nothing relies on what is not yet established.
- Agree pass marks before evaluating against them.
- A reduction in oversight must be reversible.
- A serious failure gets corrective action that is then verified.
- Keep each customer's code, information and access separate.

These are rules, not new tools or gates. Existing protections stay until a replacement is approved and verified.

## Minimum delivery path

For one small requirement, under supervision. The quality standard and risk triggers in [`engineering-lifecycle.md`](engineering-lifecycle.md) apply at any size. Each step starts only when what it relies on has been handed over.

**Authorisation.** The Business Owner's authorisation, given to the Delivery Lead in their own words and naming one requirement, is enough; no other session has to be designated. It is recorded, cannot be claimed or passed on by an agent, and ends when the requirement closes, the owner withdraws it or the safeguard is lifted. Being able to start specialists does not widen what may be started: until requirement quality and delivery competence are demonstrated, the owner validates work before the Delivery Lead starts it.

| Step | Who | Hands over | To | If it fails |
| --- | --- | --- | --- | --- |
| 1. Refine | Requirements Analyst, after the owner approves value and scope | One versioned package: the owner's words, scope, exclusions, pass/fail criteria, Definition of Done, how to verify and undo, affected documentation | Requirements Reviewer | Open questions go to the owner in one batch |
| 2. Readiness | Requirements Reviewer | `PASS` or `CHANGES NEEDED` for that exact version, with the Definition of Ready result | Business Owner | Back to step 1; after three rounds, escalate |
| 3. Authorise | Business Owner | The requirement ID and version, and the words to deliver it | Delivery Lead | Nothing is built |
| 4. Design, only if needed | Architect, DevOps Manager or Product Designer | A short design note or contract, challenged before the Developer starts, in proportion to risk: an Architect design as under Decisions above; a DevOps Manager design by the Architect and Security Reviewer; a Product Designer design by the Developer and Product QA | Developer | Missing requirement information returns to step 1; design findings return to the designer |
| 5. Build | Developer | A pull request with its Decision / Evidence Card and check results | Assessors | |
| 6. Assess | Code Reviewer, Principal Developer, QA Engineer, Security Reviewer | Verdicts naming the exact final revision | Delivery Lead (ready to merge) | Fix, then fresh assessment |
| 7. Merge | Business Owner | The merge | Delivery Lead | |
| 8. Verify | Product QA, with QA Engineer evidence | Result of each acceptance criterion and of the intended business outcome on the merged result, with limits | Business Owner | Back to step 5 |
| 9. Accept | Business Owner | Final acceptance | Delivery Lead | Back to step 5 |
| 10. Close | Delivery Lead; the record keeper writes it | Merge commit, value recorded as achieved, not achieved or unknown, follow-ups | Business Owner | |

- **Project record.** One private record per project, owned by the Delivery Lead, so work resumes without conversation memory: one file at `stations/requirements/delivery/<project>.md` with a section per requirement, outside what REQUIREMENTS may write. It holds the authorisation in the owner's words, decisions and who made them, the current step, risks, agreed pass marks, follow-ups, and verdicts and other evidence tied to the exact version. The record keeper only writes it: DevOps / CI-CD; where DevOps / CI-CD wrote any of the change under review, the Backend Developer writes and posts for that change; where both wrote it, another specialist with shell access that did not write it, or the owner. A new session resumes from it, confirms the authorisation with the owner again and checks verdicts at their source. The public pull request carries only what is safe to publish.
- **Work item.** While the Delivery Lead cannot write the board, the owner records on `gnovoab/ai-task-board` the one item for the authorised requirement, plus the follow-ups and finding dispositions that `pr-review-loop.md` requires, which the record keeper lists for the owner. No agent makes board changes.
- **Requirements reviewer start.** REQUIREMENTS starts its reviewer. Where the runtime does not allow that, the Delivery Lead starts it, passing only mode, requirement, file, version and round. Where the reviewer cannot write files, the record keeper saves its reply word for word and marks it as relayed, records the package's SHA-256 before the review beside the verdict and checks it afterwards. A mismatch voids the verdict and needs a new round. This check is procedural. This hash replaces the reviewer's copy where it cannot write one, and only the capability and access test steps that need a write tool or reviewer start the runtime does not grant are skipped.
- **Records the analyst cannot write.** Where the runtime gives REQUIREMENTS no write tool, the record keeper saves its text word for word and marks it as relayed.
- **Approval evidence.** An agent's record of an approval is not proof of it. The Delivery Lead acts only on the owner's own authorisation and confirms it before any design or build work.

## Invocation and delegation

- The owner addresses the Delivery Lead. `@requirements` is an explicit request to invoke REQUIREMENTS.
- The Delivery Lead passes the owner's words unchanged to REQUIREMENTS, returns the reply unaltered, and reports that REQUIREMENTS started only after it actually did.
- The Delivery Lead starts specialists. Implementing specialists commit and open pull requests. Assessors are separate subagents from the author, do not edit, and receive from the Delivery Lead only the exact revision and change references: no summary or argument. Specialists do not start other specialists.
- Whoever starts the requirements reviewer passes only mode, requirement, file, version and round: never a summary or argument.
- REQUIREMENTS asks the owner directly where the runtime gives it a direct session; otherwise its questions are batched and relayed unaltered.
- Specialists start when needed and are not kept as permanent sessions. Their activity must be visible to the owner.
- No neutral entry agent, extra orchestration layer, separate requirements terminal or manual handover.

## Permission boundaries

- Each role has only what its responsibility needs. A runtime enforces this where it can; anything else is recorded as procedural.
- REQUIREMENTS reads and writes only its records and cannot write review verdicts. The requirements reviewer writes only verdicts. Neither runs commands or uses the network. REQUIREMENTS' one connected service is the Jira connector below; the reviewer has none.
- While its temporary safeguard applies, the Delivery Lead has no shell, edits no files and has no board access. It starts specialists where the runtime grants that (Claude Code); OpenCode and Cursor keep the stricter restriction.
- Records are private and are kept outside version control, at `stations/requirements/`. Never include credentials, secrets or restricted information.
- Never work around a refusal. Ask the owner for reserved decisions; silence is not approval.

## Known limits

- The wider delegation is available in Claude Code only, so OpenCode cannot yet run the whole organisation.
- A need for the Platform Operator goes to the owner; the Delivery Lead does not start it.
- The Claude Code QA Engineer agent has edit and shell tools, so its independence as an assessor rests on instruction.
- In Claude Code, Product QA can read evidence but cannot run or observe the product; where its own check is needed the result is `NOT VERIFIED`.
- Agents share one GitHub account, so relayed verdicts are not tamper-proof and author and assessor separation cannot be proven by identity.
- Implementing specialists have shell and edit access, are not covered by the Bash guard and share one GitHub login. Merge and board limits for them are procedural, and use is supervised only.
- The owner still records board items, so the aim that the owner is needed only for merge and business decisions is not yet met.
- The AI Cost Optimizer agent allows editing although its role is propose-only (follow-up).
- The two OpenCode requirements agent files still carry the old precedence wording, which says the repository's standards do not apply to them.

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

1. The outcome is demonstrated on the merged result by an independent checker, with evidence and its limits.
2. Required tests and security checks pass; no open Blocker or Critical; High findings fixed, or accepted by the owner with owner and expiry.
3. The owner merged exactly what was assessed and accepted the verified result.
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

- Durable records, not chat memory, are the source of truth: the project record, requirements progress, decisions, stories, proposals and review verdicts.
- A new session reads them, states where things stand and resumes; it does not start over or repeat an action without checking whether it happened.
- A verdict applies only to the exact text reviewed. A changed package or revision needs a new review.
- If interrupted or out of allowance, stop, keep the record accurate and tell the owner. Never spend beyond the current subscription.

## Runtimes

| Runtime | Status |
| --- | --- |
| OpenCode 2.6.7 | **First demonstrated runtime** (25 December 2026): default Coordinator, `@requirements`, capture, refinement and reviewer capability tests. See [`adapters/opencode/`](../adapters/opencode/README.md) |
| Claude Code | Accepted 26 December 2026 for supervised requirements work. Running `claude` in the repository starts the Delivery Lead; see [`adapters/claude/`](../adapters/claude/README.md) |
| Cursor | Unvalidated |

Each further runtime is a separate story with its own restriction tests.

## Current documentation notes

- Coordinator and REQUIREMENTS instructions for OpenCode are also held in the agent files under `.opencode/agents/`; they have not been updated for the minimum delivery path.
- Parts of the framework were written for the previous operating model. Material inconsistencies must be resolved through the established governance process rather than silently overridden.
