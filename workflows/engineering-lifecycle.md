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
- **Delegation and ownership:** `project-coordinator` is the parent-only single human entry point. One-level delegation means only `project-coordinator` dispatches specialists, and specialists never launch other subagents. `task-coordinator` is the sole operator of `gnovoab/ai-task-board`; read-only reviewers return findings and SHA-bound verdicts to `project-coordinator` for posting.
- **Human gates preserved:** existing approval gates remain unchanged: Concept Brief, UI spec and tokens, slice over about 400 lines, stacked slices, disputed review threads, playbook or governance edits, releases, security waivers, and PR merge. No new human gate or numeric retry counter is introduced.
- **Exceptions:** follow the documented override paths in `workflows/pr-review-loop.md` and `workflows/release-management.md`; record finding IDs, business reason, follow-up board issue, fix owner, target date, and QA and security status on the PR. Findings are never silently overwritten. Failed gates return work to the author; unresolved items become board `Blocked` and escalate to the human owner under the existing dispute rules.
- **Authority:** only the human code owner merges or approves a release; agents never merge. A SHA-bound reviewer verdict applies only to the full head SHA it names, and any new push requires re-approval. Existing domain workflows remain authoritative whenever this router is silent.

## Concurrency and ownership

This section supplements docs/pr-merge-checklist.md, which remains authoritative for merge sequencing.

- **One owner per issue:** assign one primary specialist per board issue. Supporting work uses a separate scoped issue or stays read-only.
- **Path ownership:** `task-coordinator` records owned paths or modules in the issue body or comments. PR, ADR, and spec links use the same issue body or comments. Do not add new board fields.
- **Parallel writers:** use separate git worktrees or branches only for genuinely parallel writers, per docs/pr-merge-checklist.md. The implementing developer or human owner creates and cleans up worktrees; the coordinator does not. Overlapping paths are serialized or split.
- **Sequential work:** no worktree or path-overlap ceremony is required.
- **Integration checkpoints:** before opening a PR, integrate current `main`, rerun gates, and resolve conflicts explicitly. After merge, verify the merged SHA and board sync.
- **Board safety:** keep one active `project-coordinator` session per project board. `task-coordinator` re-reads issue state before mutations and reports conflicting or stale ownership; the human owner arbitrates.
- **Failure states:** work is completed-with-evidence, blocked, failed, or needs-human. `task-coordinator` records blockers; reassign stale ownership only with recorded context and the human decision where needed.
