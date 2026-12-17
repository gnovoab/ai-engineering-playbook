# Engineering Lifecycle Router

Compact task-class applicability router. Existing domain workflows remain authoritative for detailed stages, gates, and handoffs; this file only selects the minimum path and reviewers for a task class. The eight lifecycle concerns under `## Stage applicability` are capabilities, not a mandatory sequence: apply only the concerns a task needs and keep small tasks on a lightweight path.

## Task tracks

| Task class | Minimum path | Minimum gates and reviews | Triggered reviews and human approvals |
| --- | --- | --- | --- |
| `docs-only` | Direct edit to PR | Markdown and reference checks, Tier 1 `code-reviewer`, human merge | Security or Principal only when a risk path applies; merge approval |
| `framework-governance` | Existing governance edit process | Relevant validators, Tier 1 `code-reviewer`, existing lint and secret checks, human governance gate | Principal, Enterprise, or Security as triggered; governance approval and merge |
| `config-ci` | Direct edit or `devops-cicd` path | Shell, config, and reference checks; relevant CI, lint, and secret checks; Tier 1 `code-reviewer` | Tier 2 `principal-developer` for CI or high-risk paths; merge; release when deployed |
| `small-bug` | `workflows/bug-fixing.md` | Triage, failing reproduction test, fix, targeted and full tests, Tier 1 `code-reviewer` | Architect if design-related; Security if triggered; merge; release or hotfix only if applicable |
| `routine-refactor` | Direct implementation plus stack gate | Existing tests and stack gate, Tier 1 `code-reviewer` | Architect if boundaries change; merge |
| `standard-feature` | `workflows/feature-development.md` and `workflows/slice-delivery.md` | Applicable discovery, specification, design, implementation, QA verification, Tier 1 `code-reviewer` | API Designer, Product Designer, Security, or Principal as triggered; existing feature, design, and merge gates |
| `high-risk` | Feature workflow plus the high-risk path rules in `workflows/pr-review-loop.md` | Applicable design and ADR, security and Principal review, full verification | Enterprise at phase or milestone gates; existing security, architecture, merge, and release gates |

Select the narrowest task class that matches the change, then add every triggered review. A change that touches a high-risk path in `workflows/pr-review-loop.md` is `high-risk` even when it started in another class. When in doubt, escalate to the stricter class.

## Stage applicability

The lifecycle concerns are capabilities; the authoritative workflow owns their order and detailed gates.

| Concern | Applies when | Authoritative source |
| --- | --- | --- |
| Discovery | Problem, constraints, or outcomes are not yet validated | `workflows/feature-development.md`; `agents/01-discovery/idea-validator.md` |
| Specification | Requirements or acceptance criteria are not yet defined | `workflows/feature-development.md`; `agents/01-discovery/business-analyst.md` |
| Architecture | Design, contracts, data boundaries, ADRs, or UI, security, and DevOps design is needed | `workflows/feature-development.md`; `agents/02-design/architect.md` and applicable specialists |
| Implementation | Code, configuration, documentation, or framework change is required | Existing workflows and `workflows/slice-delivery.md` |
| Testing and verification | Behavior changes or risk-relevant artifacts require verification | `workflows/feature-development.md`, `workflows/bug-fixing.md`, `workflows/slice-delivery.md` |
| Independent review | Every PR, plus risk-triggered reviewers | `workflows/pr-review-loop.md` |
| Approval | Human merge decision for the current head SHA | `workflows/pr-review-loop.md` and the coordinator human gates |
| Release | Deployable release scope exists | `workflows/release-management.md` |

Lightweight paths skip concerns that do not apply. `docs-only` and `routine-refactor` usually need implementation, verification, review, and approval only. `small-bug` follows `workflows/bug-fixing.md`. `config-ci` uses implementation, verification, review, and approval unless a release is deployed.

## Mandatory gates and exceptions

- **Reviewers:** Tier 1 `code-reviewer` reviews every PR. Tier 2 `principal-developer` is required for high-risk paths listed in `workflows/pr-review-loop.md`, including CI workflow changes. `enterprise-reviewer` reviews phase and milestone gates when required. API Designer, Product Designer, and DevOps are invoked when their domains are touched.
- **Security semantics:** `security-reviewer` invocation is mandatory for PRs touching dependencies, auth or session, secrets config, or exposed endpoints. Its SHA-bound verdict is advisory, meaning it is not a required merge-gate approval or status check, and that does not make invocation optional. Blocker, Critical, or High findings must be resolved before merge unless the documented human override path in `workflows/pr-review-loop.md` is followed and recorded on the PR. Release management still requires Security Reviewer sign-off, and any security waiver records a human owner and expiry date.
- **Delegation and ownership:** `project-coordinator` is the parent-only single human entry point. One-level delegation means only `project-coordinator` dispatches specialists, and specialists never launch other subagents. `task-coordinator` is the sole operator of `gnovoab/ai-task-board` (GitHub Projects is authoritative for live task state). Read-only reviewers return findings and SHA-bound verdicts to `project-coordinator` for posting; specialists never post or self-approve reviewer verdicts.
- **Canonical board model and labels:** Board `#3` "Software Engineering Projects" is the single board for work under `projects/` and its `Project` field is authoritative for classification; board `#4` "workspace tasks" represents workspace membership with `Project` optional. Do not create per-project boards or merge boards `#3` and `#4`. Do not add `project:*` labels to new items; legacy conflicting labels require a separate owner-approved cleanup plan, and historical `Project` classification must not be inferred from stale labels (ambiguous historical closed items remain `unclassified`).
- **Issue-body ownership:** The GitHub Projects `Owner` field is the sole authoritative task-ownership source; an issue body's requested specialist capability is not assignment. Issue bodies use Context, Scope, Requested specialist capability where useful, Acceptance criteria, Dependencies and blockers as durable context, and Links where available; no assigned `Owner` field or mutable status/priority lines. See `ADR-0001`.
- **Closure semantics:** Board `Status` remains `Todo`, `In Progress`, `Blocked`, `Done` with no custom `NOT_PLANNED` Status option. Completed work is closed as completed with `Status = Done` and completion evidence recorded before closure and is included in completed reporting. Non-completion closure requires human-owner approval, uses GitHub `stateReason = NOT_PLANNED` plus a disposition comment, is never counted completed, and is excluded from active and completed operational views and metrics (previous board `Status` may remain historical context). Verify actual GitHub Projects closure-to-`Status` behaviour before specifying any required transition; do not assume closing an issue updates project `Status`.
- **Task-management evolution stage gates:** Stages 0, 1A, 1B, 2 and 3 are separate, explicitly authorised assignments; approval of the baseline or one stage does not authorise a later stage. Stage 1B begins only after Stage 1A is accepted; Stage 2 only after Stage 1B acceptance; Stage 3 only after Stage 2 acceptance with measured results. Stage 1A snapshot/governance-audit/dry-run-manifest work does not authorise cleanup; every Stage 1A mutation batch requires an accepted manifest and separate explicit code-owner approval.
- **Human gates preserved:** existing approval gates remain unchanged: Concept Brief, UI spec and tokens, slice over about 400 lines, stacked slices, disputed review threads, playbook or governance edits, releases, security waivers, and PR merge. Task-management governance additionally requires explicit code-owner approval for board schema/view/workflow changes, non-completion closures, each Stage 1A board-cleanup mutation batch, any future write-back or new auth/token flow, and each task-management stage; no numeric retry counter is introduced.
- **Exceptions:** follow the documented override paths in `workflows/pr-review-loop.md` and `workflows/release-management.md`; record finding IDs, business reason, follow-up board issue, fix owner, target date, and QA and security status on the PR. Findings are never silently overwritten. Failed gates return work to the author; unresolved items become board `Blocked` and escalate to the human owner under the existing dispute rules.
- **Authority:** only the human code owner merges or approves a release; agents never merge. A SHA-bound reviewer verdict applies only to the full head SHA it names, and any new push requires re-approval. Existing domain workflows remain authoritative whenever this router is silent.

## Concurrency and ownership

This section supplements docs/pr-merge-checklist.md, which remains authoritative for merge sequencing.

- **One owner per issue:** The GitHub Projects `Owner` field is the sole authoritative task-ownership source and every board issue has one primary specialist owner (or `human`/`unassigned`); supporting work uses a separate scoped issue or stays read-only. Issue-body requested specialist capability is not assignment.
- **Path ownership:** `task-coordinator` records owned paths or modules in the issue body or comments. PR, ADR, and spec links use the same issue body or comments; issue bodies use the durable structure (Context, Scope, Requested specialist capability where useful, Acceptance criteria, Dependencies/blockers context, Links) and never carry mutable status/priority or assigned ownership lines. Do not add new board fields.
- **Parallel writers:** use separate git worktrees or branches only for genuinely parallel writers, per docs/pr-merge-checklist.md. The implementing developer or human owner creates and cleans up worktrees; the coordinator does not. Overlapping paths are serialized or split.
- **Sequential work:** no worktree or path-overlap ceremony is required.
- **Integration checkpoints:** before opening a PR, integrate current `main`, rerun gates, and resolve conflicts explicitly. After merge, verify the merged SHA and board sync.
- **Board safety:** keep one active `project-coordinator` session per project (and one per workspace). Board `#3` may serve concurrent project sessions because `task-coordinator` is the sole writer and re-reads each item before mutation; item-level mutations are serialised by `task-coordinator` using a dispatch/claim comment with session/worktree ID and recorded `Owner`/`Status` transitions. Conflicting or stale ownership is reported to the human owner, never silently overwritten. Bulk hygiene/backfill runs only while other board activity is paused, with a fresh pre-change snapshot (including original issue bodies archived read-only and hashes), an accepted per-issue dry-run manifest, and separate explicit code-owner approval for each mutation batch.
- **Failure states:** work is completed-with-evidence, blocked, failed, or needs-human. A live blocker is board `Status = Blocked` plus a blocker-link comment; issue-body dependency text is durable history. `task-coordinator` records blockers; reassign stale ownership only with recorded context and the human decision where needed.
