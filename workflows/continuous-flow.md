# Continuous Flow (Priority-Driven Kanban)

The permanent way of working for the Software Factory: all projects, workstreams, agents and runtimes. Owner directive, 2026-12-24, with continuous-flow Kanban and exclusive write ownership approved the same day. The aim is accepted outcomes, not agent activity.

This file governs when work starts and what is picked next. It adds no board status, field, label, tracker, agent or approval stage, and changes no gate or authority. Where it differs from the [engineering lifecycle](engineering-lifecycle.md), any other workflow, the [outcome-driven requirements standard](../docs/outcome-driven-requirements.md) or a role file, those win.

## Principles

- **Priority** decides what is next, **capacity** when ready work starts, and **dependencies** legitimate sequencing.
- A **milestone** is an independently accepted business capability ([completion versus accepted outcomes](../docs/outcome-driven-requirements.md#completion-versus-accepted-outcomes)), not a date; lifecycle evidence milestones are checkpoints. A **forecast** informs and never holds back ready work.
- **Completion** triggers the next eligible item; **blocked** work triggers dependency resolution while unrelated ready work proceeds.
- External deadlines, security holds and subscription limits bind; quality, security and independent acceptance stay mandatory.
- Routine execution needs no repeated owner instruction. Human gates still pause the affected item.

## Pull rule

The [Project Coordinator](../agents/meta/project-coordinator.md) applies this without asking, at session start and whenever an item completes, blocks, unblocks or frees capacity. Specialists do not pull their own work, and board reads and writes go through the [Task Coordinator](../agents/meta/task-coordinator.md).

1. A security or safety stop overrides everything it covers.
2. Take the next agent action on work already started (unblock, review, fix, verify), in rank order. Started work ranked below the rank-1 item never blocks starting it: where they compete, rank 1 goes first.
3. Then, while the [flow signals](#adaptive-work-in-progress) allow, start the highest-ranked eligible item. Order follows the [Priority Rule](../agents/meta/project-coordinator.md#priority-rule); items it does not rank go `P0`, `P1`, `P2`, then oldest first. Lower-ranked work never delays the rank-1 item.
4. If an item is ineligible, record why where the existing blocker or readiness rules require it, and take the next one.
5. Stop only under the [idle conditions](#idle-state-and-resumption). Do not invent work to stay busy.

**Eligible** means all of: already authorised within recorded scope; for implementation, meets the [Definition of Ready](../docs/outcome-driven-requirements.md#definition-of-ready-existing-items) (refinement and design items need only an authorised, clear scope); dependencies satisfied; no conflicting claim and no [overlap with an owned path](#exclusive-write-ownership); specialist, review and quota capacity available. Priority never grants authority: a proposal awaiting approval is not eligible.

## Idle state and resumption

A coordinator goes idle only when no eligible authorised work remains, capacity (including review and quota) is exhausted, a genuine dependency prevents all safe progression, or an explicit suspension or security restriction applies. Full momentum is not artificial utilisation.

- **Before idling:** check for other ready work, pending verification, authorised refinement and dependencies agents can resolve.
- **Record:** the genuine reason and resumption condition on the affected board items (through the Task Coordinator) or existing checkpoint.
- **On start or resume:** reconcile priorities, ready work, capacity, dependencies and blockers from durable records, then pull. Do not wait for another coordinator's acknowledgement when independent work can proceed.
- **Defects:** avoidable inactivity, coordination deadlocks and dependence on repeated owner prompts are operational defects. Recover by pulling eligible work, and prevent recurrence through [continuous improvement](#preventive-maintenance-and-continuous-improvement).

## Adaptive work in progress

There is no fixed WIP number. A started item is one still needing agent action, including review, rework and verification. Where they compete for the same specialist, reviewer, environment or quota, finishing it comes before starting another, and never ahead of the rank-1 item. At each pull, the coordinator judges these signals from current evidence, without asking the owner:

| Signal | Pull more when | Stop pulling; finish or unblock when |
| --- | --- | --- |
| Capacity | A suitable specialist is free now | The item would only wait for a specialist or environment |
| Review and verification | Reviewers and verifiers can take the result when it is ready | Waiting review or verification work exceeds what reviewers are now taking up, or that backlog grew since the last pull |
| Dependencies | The item can reach acceptance, or a useful checkpoint, independently | Started items are blocked on something agents can resolve now |
| Flow and ageing | Started items show new evidence | An item has stalled or aged (see the triggers below) |
| Quality and risk | Rework is not rising | Reviews or verifications fail repeatedly, or a high-risk or integration-sensitive change would compete with another for review or integration |
| Resources | Quota and context cover the started items and this one | They may not cover finishing what is started, or conflicts, rebases and re-reviews are consuming them |
| Priority | It serves rank 1 or runs without delaying it | It would delay higher-ranked work |

Any stop signal that applies to the candidate wins: act on its cause, then judge again. It holds back only starts that would worsen that cause; other eligible work still starts. A signal without evidence is recorded as `Unavailable`; it neither proves headroom nor on its own holds a start. Note a material hold and its signal in existing coordinator evidence. Independent items follow [parallel-first execution](engineering-lifecycle.md#parallel-first-execution).

## Exclusive write ownership

**Firm rule: one writer per overlapping path set.** It is not adapted to capacity, deadline or priority.

- Before dispatch, the coordinator names the item's paths, has the [Task Coordinator](../agents/meta/task-coordinator.md) record them on the issue and checks them against existing claims and open pull requests, across scopes and runtimes. Only work with no concurrent writer in any scope or runtime needs no extra ceremony, and [slice stacking rules](slice-delivery.md) are unchanged.
- Ownership lasts from claim through review and rework until merge, closure or recorded release. Waiting on the owner or a blocker does not release it.
- Overlapping work is serialised or split into disjoint paths. A needed widening of scope is checked the same way before writing.
- Readers and reviewers are unaffected. Conflicting or stale claims follow the [board safety rules](engineering-lifecycle.md#concurrency-and-ownership) and are never taken over automatically.

## Owner decision queue

No count of outstanding decisions stops unrelated productive work. Manage the queue instead:

- **Prioritise:** order by the Priority Rule and blocked impact, stating urgency and expiry.
- **Consolidate:** present through [`pending`](../agents/meta/project-coordinator.md#command-pending), grouping related decisions into one request with a recommendation and merge order, each keeping its own approval target.
- **Resolve ahead:** finish gates and evidence before asking, surface coming decisions early, and reorder or split work so less depends on the answer. Preparation never presumes the approval.

## Blocked, completed and interrupted work

- **Blocked:** record it under the [blocker rules](../agents/meta/task-coordinator.md#core-responsibilities), name the owner and next step, start resolving it if within authority, and pull unrelated work. An item waiting only on the owner or an external party is not agent work in progress; its path ownership stays.
- **Completed:** follow the coordinator's on-merge duties (record evidence, unblock dependants, sync the board), then pull. Engineering completion frees build capacity; the capability stays open until accepted. Forecasts are labelled [Proxy](../docs/metrics.md#outcome-measures-and-investment-guardrails) and never reorder the queue.
- **Interrupted or handed over:** resume under [recovery and continuation](engineering-lifecycle.md#workflow-coverage-autonomy-and-recovery), the [operational recovery matrix](../agents/meta/project-coordinator.md#operational-recovery) and the [checkpoint rules](../agents/meta/task-coordinator.md#core-responsibilities). The successor, in any runtime, rebuilds state from the board, pull requests and checkpoints, never from chat memory, without using the owner as a relay. On quota exhaustion, checkpoint and suspend.

## Preventive maintenance and continuous improvement

Improvement work enters the same queue, ranked like any other item. There is no separate programme. The coordinator checks these triggers on completion, blocking and session start:

| Trigger | Fires on | Baseline to record first |
| --- | --- | --- |
| Material incident | One security, data, production or recovery failure | Impact and time to recover |
| Recurring defect | A second occurrence of the same cause, including an escape | Occurrences and their evidence |
| Repeated failed review | More than one remediation round on a pull request, or the same finding across pull requests | Rounds and finding |
| Flaky or slow test | Differing results on the same SHA, or a run time that has clearly grown or delays delivery | Failure occurrences or run times |
| Stalled or aged item | No new evidence since the previous coordinator session though agent action is due, or age well beyond comparable completed items | Age, last evidence and cycle time of comparable items |
| Repeated owner intervention | The owner corrects, prompts or relays the same thing again | Interventions and their evidence |
| Avoidable inactivity | Idle while eligible work existed, or a coordination deadlock | Idle period and the work held up |

A security finding, deprecation or stale guidance may also raise an item. Search for duplicates first, then record the trigger, baseline and expected benefit. The existing [retrospective triggers](engineering-lifecycle.md#mandatory-gates-and-exceptions) and improvement lifecycle still apply. A stalled or aged item gets its next action at once, not only a follow-up item.

Someone other than the change's author compares later evidence with the baseline before any benefit is claimed. Too little evidence is `NOT VERIFIED`; no improvement means revisit or revert. No fix skips, deletes or retry-masks a test, lowers a threshold, or otherwise weakens a gate; the [quality standard](engineering-lifecycle.md#quality-standard) governs.

## Measures

Use existing records only and label each result under [metrics guidance](../docs/metrics.md). PR, ticket, session and activity counts are not success measures.

| Measure | Existing evidence | Label |
| --- | --- | --- |
| Accepted capabilities, and their throughput per window | Acceptance evidence linked to the requirement | Verified |
| Cycle time (claim to acceptance) and ageing of open items | Issue, claim and evidence comment timestamps | Proxy |
| Rework | Review rounds and failed verifications | Proxy |
| Blocked time | Blocker-link and resolution comment timestamps | Proxy; Unavailable where not recorded |
| Resource efficiency | Provider meters beside accepted outcomes for the same window | Meters Verified; per-item cost Unavailable |
| Owner interventions | Owner decisions and corrections found in issues and PRs | Proxy |

## Demonstration scenarios

Demonstrate each on real authorised work and record the evidence on the existing item. No artificial workload. A scenario not run is `NOT VERIFIED`.

| Scenario | Observable pass condition |
| --- | --- |
| Automatic progression | After an item completes, the next eligible item is claimed with no owner message in between |
| Parallel streams | Two or more items with separate owners and paths are in progress together, without conflict |
| Priority selection | The claimed item is the highest-ranked eligible one; each higher item skipped has a recorded reason |
| Dependency recovery | A blocked item is recorded, unrelated work proceeds, and the item resumes once the blocker evidence is recorded |
| Cross-runtime handover | A coordinator in another runtime resumes from durable records with no owner relay, duplicate claim or repeated valid verification |
| Accurate visibility | Board and `pending` match pull request and issue evidence, and missing evidence is shown as such |
| Independent acceptance | Someone other than the builder records current acceptance evidence before the capability counts |
| Fewer owner interventions | Interventions per accepted capability fall against a baseline taken from existing history (Proxy) |
| Preserved gates | Every merged change has its required checks and SHA-bound reviews and was merged by the owner, and no two writers held overlapping paths |
| Adaptive WIP | A recorded stop signal leads to finishing or unblocking, unaffected work proceeds, and pulling resumes when it clears |
| Preventive improvement | A trigger raises one non-duplicate item whose benefit someone else verifies against its baseline |

## Enforced, procedural and not yet working

- **Mechanically enforced:** only the required checks, validators and branch protection that each repository configures. This file adds none.
- **Procedural:** the pull rule, flow signals, path ownership, improvement triggers, claims (cooperative, not atomic), completion and blocker triggers, checkpoints, handover, acceptance separation and owner-only merge.
- **Not yet working:** nothing wakes an idle session (there is no daemon or polling, and SF-REQ-11.07 forbids one runtime operating another), so progression happens only while a coordinator session runs or after someone resumes it; live [event activation](engineering-lifecycle.md#native-event-driven-execution-procedure-e4) remains gated. Neither flow signals nor path ownership is mechanically enforced. Parent coordinator recovery needs a manual resume. Stale claims are not detected automatically. The demonstration scenarios have not yet been run.
