# ADR-0014: Automation-first, the owner does four kinds of action only

- **ID / Title:** `ADR-0014`: Automation-first, the owner does four kinds of action only
- **Status:** `proposed`
- **Date:** 2026-12-22
- **Owner:** Human code owner

> **Proposed, not accepted.** Nothing in this record is approved or in force, and no implementation is authorised by it. Acceptance is the human owner's decision alone. Every governance, permission, guard, sandbox, hook, workflow or role-file change named below needs its own reviewed pull request that the owner merges. R1, R2 and R3 are used as labels only; [ADR-0011](0011-delegated-owner-decisions-by-risk-class.md) is proposed and not in force, and nothing here depends on it.

## Context

### The owner's requirement

On 22 December 2026 the owner typed this requirement (quoted as data, verbatim):

> "no step that can be automated may be given to the owner. The owner does only four things: (1) decides; (2) merges on GitHub; (3) creates accounts that need his identity and places a credential once, as a secret, never in chat; (4) clears release and deploy gates. Everything else is an agent's job: dispatching workflows, reading runs and logs, running scripts and gates, repo and environment settings, package visibility, labels, board views and pins, relaying results between tabs, and read-back checks after any owner step. If a step still needs the owner, the card must state why it cannot be automated and what would remove it; otherwise it is a defect, counted and reported. Definition of done: the owner's actions per day are only those four types, measured weekly and shown on the dashboard."

The owner set the execution order P0 to P7 (see Decision item 6) and the frame: "Everything stays inside the existing gates: no governance bypass, no delegated merges, no secrets in chat."

### What failed

- **Owner turned into an operator.** Over several days the owner was asked to run commands, press "Run workflow", read run logs, change repository and environment settings, change package visibility, set labels and pins, and paste results from one coordinator tab into another. None of these is a decision. Each one is a chance for a typing error and a wait for the owner.
- **Approved jobs failed late.** The owner cleared release gates for UAT publish runs that then failed afterwards on checks an agent could have run first. The second UAT publish failed the image scan on the frontend image (HIGH findings in an Alpine base package). The owner's gate approval was spent on an artefact that was never going to pass.
- **Owner asked to set up deployment environments.** Provisioning the UAT hosting and database was planned as owner work in a browser, although both providers offer an API.
- **Silent gaps.** Developers pushed for days without being able to run the quality gate, and the gap reached the owner late. The restriction-blocker rule (draft PR #127) addresses the reporting; this ADR addresses the work assignment.

### Constraints that do not move

- The human owner merges, releases and accepts risk ([ADR-0007](0007-consolidated-platform-architecture.md), [ADR-0008](0008-organisational-roles-and-operating-model.md), [`workflows/pr-review-loop.md`](../../workflows/pr-review-loop.md)). The owner has said "no delegated merges", so the bounded delegated-merge pilot in that workflow is not used by anything in this ADR.
- `project-coordinator` keeps exclusive dispatch; `task-coordinator` stays the sole board operator; Product Manager, Delivery Manager and Product QA stay non-coordinating.
- No secrets in chat, in the repository, in board items or in logs. SF-REQ-18.01: approval is never inferred.
- Protected floor: `AGENTS.md`, `agents/**` and `.claude/**` change only through reviewed pull requests the owner merges. The sandbox, its network allowlist, the credential-protection controls and the permission guard are owner-held controls. A guard or sandbox refusal is never worked around with another tool, wrapper, script or role.
- The public playbook holds no project state, prices or plan details.
- No daemon, poller, merge queue or agent scheduler is added ([ADR-0007](0007-consolidated-platform-architecture.md)).

## Decision drivers

1. Owner time goes only to things that need the owner's authority or identity.
2. Fewer human-typed steps, so fewer human errors.
3. No weakening of the merge, review, CI, security, release or deploy gates.
4. No credential leaves its boundary; any agent credential is narrow, expiring and revocable.
5. The outcome is measured honestly with Verified, Proxy or Unavailable labels ([`docs/metrics.md`](../metrics.md)), never by ticket counts or agent activity.
6. Each step is reversible and lands through the normal reviewed path.

## Options considered

| Option | Summary | Benefit | Cost or risk | Verdict |
| --- | --- | --- | --- | --- |
| A. Status quo with better cards | Keep asking the owner for operational steps, but batch them and pre-fill commands | No new authority, no new credential | The owner is still an operator; human errors stay; does not meet the requirement | Rejected |
| B. Four-action owner contract, agent execution through CI-hosted workflows and a dedicated agent identity, inside existing gates | Owner decides, merges, places credentials once, clears gates; agents do all other steps; credentialed work runs in GitHub Actions with environment secrets; owner steps that remain are justified or counted as defects | Meets the requirement; keeps every gate; credentials stay in GitHub secret storage instead of agent sessions | One-off setup work; a new identity to manage; some owner steps stay until their removal item lands | **Recommended** |
| C. Give agents the owner's credentials locally | Agents run everything under the owner's login with the sandbox off | Fastest to start | Owner-wide credential exposure in agent sessions; agent could technically approve gates or merge; audit cannot tell agent from owner | Rejected |
| D. Full delegation | Agents also merge and clear release or deploy gates | Fewest owner actions | Contradicts the owner's frame ("no delegated merges") and AGENTS.md; an agent would approve its own release | Rejected |

## Decision (proposed)

### 1. The four owner action types

The owner's work is limited to these types. Every owner-step card names one.

| Type | Code | Includes | Excludes (agent work) |
| --- | --- | --- | --- |
| Decide | `D` | Priority, scope, risk acceptance, R3 choices, accepting ADRs, approving governance changes | Preparing options, evidence, defaults and recommendations |
| Merge | `M` | Pressing merge on GitHub for a reviewed PR | Rebasing, updating branches, checking verdicts and checks before asking |
| Identity and credential | `C` | Creating an account that needs the owner's identity; creating a credential once and placing it as a GitHub secret (never in chat); revoking or rotating it when asked | Reading back that the secret exists, testing it from a runner, recording expiry |
| Gate | `G` | Approving or rejecting a release or deploy environment gate on GitHub | Making sure every automatable precondition has passed on the same digest before asking |

Anything else asked of the owner is type `X` and is handled by item 2.

### 2. Owner-step card rule and automation defects

- Every request for an owner action is a card that states: the type (`D`, `M`, `C`, `G` or `X`), the exact action, where to do it (a link), what it unblocks, and the read-back the agent will do afterwards.
- A type `X` card must also state **why it cannot be automated today** and **what would remove it** (a board item title). With both, it is a **justified exception**. Without both, it is an **automation defect**.
- Every `X` card, justified or not, is counted and reported. A justified exception is a temporary allowance with a removal item, not a pass.
- **Gate readiness first.** An agent never asks the owner to clear a gate (`G`) until all automatable preconditions for that gate have passed on the same commit SHA or image digest: build, tests, image scan, and any smoke that can run before the gate. Asking for a gate that then fails on a check an agent could have run first is an automation defect. This is the direct fix for approved release jobs that failed late.
- **Read-back after every owner step.** After the owner reports a step done, an agent checks the result through the API (for example, the merge commit exists, the secret name and its update time are present in the environment, the gate approval is recorded on the run) and reports the result. The owner is never asked to confirm what an agent can read.
- A guard, sandbox or permission refusal is reported in the restriction-blocker form (draft PR #127), never worked around. If the only path left is the owner doing the step, the card is type `X` with the refusal as the reason.

### 3. Weekly measure on the dashboard

- **Unit counted:** one owner action, not one card. Batching several merges into one card still counts each merge. Splitting a card does not add actions. This prevents ticket-count optimisation.
- **Measure:** owner actions per day by type (`D`, `M`, `C`, `G`, `X`), with `X` split into justified exceptions and automation defects, plus the list of open removal items. Shown weekly on the owner dashboard issue on the private board.
- **Who records:** the coordinator that issues an owner-step card assigns the type at the time it asks; `task-coordinator` records the card on the dashboard (it is the sole board operator); the Process Analyst reviews the week's records at the coordinator's first owner message of each week (event trigger, no scheduler) and may propose a reclassification with evidence; the owner may reclassify any item. The Delivery Manager tracks removal items in the integrated plan.
- **Never inferred.** Only owner actions that were asked through a card, read back from GitHub, or reported by the owner are counted. Actions the owner did without a card and did not report are not guessed; the dashboard states that they are not covered.
- **Evidence labels** ([`docs/metrics.md`](../metrics.md)):
  - Merges: Verified (merged-by and time from GitHub).
  - Gate approvals: Verified (environment approval records on workflow runs).
  - Secret placement: Verified for name and update time only (never the value).
  - Decisions: Verified when recorded as an owner decision on the authoritative issue; Proxy when only stated in a session.
  - Account creation and other off-GitHub actions: Proxy (the owner's report and the agent's read-back).
  - Total owner actions per day: Proxy, because unreported, off-card actions are not observable.
  - Owner time spent, interruptions and context switches: Unavailable; not estimated.
- **Not measured:** agent activity, agent productivity, number of dispatches, number of board items. The measure is about the owner's work only.
- **Definition of done:** a full week in which every recorded owner action is of type `D`, `M`, `C` or `G` and there is no `X`. Justified exceptions do not meet the definition of done.

### 4. Agent identity for dispatch (P1, board #276 and #347)

- **Today.** The owner's R3 decision of 22 December 2026 (recorded on board #240, follow-up #347) lets agents dispatch the named UAT workflows (release, deploy, smoke, rollback) under the owner's login, with the owner approving environment gates. That is a process rule, not a technical control: the run's actor is the owner, the agent session holds a token with the owner's full permissions, and an audit cannot tell agent dispatch from owner dispatch.
- **Guard allow entries.** Under the standing authorization, dispatch is allowed only by exact-match allow entries in the runtime's permission guard for `gh workflow run <named workflow> --repo <repo> --ref <ref>` and the matching read-only `gh run view` and `gh run watch` commands. Guard entries live under `.claude/**` (and the other runtimes' native configuration), so they land only through a reviewed PR the owner merges (R3). A guard refusal is never worked around.
- **Explicit denies stay.** The guard keeps denying, for agents, any command or API call that approves or rejects pending deployments, merges a PR, changes branch protection or environment protection, or reads or writes secret values.
- **Target: a dedicated agent identity (#276).** A GitHub App, owned by the owner's account and installed only on the repositories that need it, with the smallest permission set: Actions write (dispatch), Contents read, Metadata read. Its private key is stored only as a GitHub secret or in an owner-held location, never in an agent session or the repository. The agent identity is never a required reviewer of any environment. Short-lived installation tokens are minted inside workflows where needed.
- **Why the identity matters for gates.** With dispatch under the owner's login, the owner both starts and approves the run, so "prevent self-review" on the environment cannot be turned on. With a separate agent identity, the agent starts and the owner approves; the owner can then enable "prevent self-review" and the separation of duties is technical, not only procedural.
- **Retirement.** When #276 is live and verified, dispatch under the owner's login stops and its guard allow entries are removed by PR.

### 5. Provisioning by API with a secret the owner places once (P0 and P2)

- **Owner steps (`C`).** The owner creates the hosting and database accounts that need his identity, creates one API credential per provider using the narrowest scope the provider offers, sets an expiry where the provider supports it, and places it once as a GitHub environment secret on the UAT environment. Never in chat.
- **Where it runs.** Provisioning runs as a reviewed GitHub Actions workflow that an agent dispatches. The credential is available only to that job on the protected UAT environment. It never enters an agent session, so the local sandbox network allowlist and credential-protection controls do not need to change. Those stay owner-held controls; an agent never edits them.
- **Scope where the provider is coarse.** If a provider offers only account-wide keys, the narrowing comes from where the key can be used (one environment, one workflow, required reviewer) and from a recorded revoke-by date. The exact key types each provider offers are Unavailable until verified at implementation, and are recorded then.
- **Read-back after every owner step.** After the owner places a secret, an agent confirms the secret name and update time on the environment (never the value) and runs a read-only API call from the runner (for example, list projects) that reports only success or failure. After provisioning, the agent reads back the created resources and records their identifiers (no secrets) on the board.
- **Connection strings and service secrets** produced by provisioning are written by the workflow straight into the destination (environment secrets or the hosting provider's secret store) and are masked in logs. They are never printed, committed or posted.
- **Rotation and revocation.** Each credential has a recorded owner, expiry or revoke-by date, and rotation path. Rotation and revocation are owner `C` actions; the agent prepares the card and does the read-back. Revoke when the provisioning purpose ends if deploys do not need the credential.
- **Environment and package administration (P2).** Repository and environment settings, package visibility and labels are done by agents through a separate, narrow, expiring permission granted for a stated purpose and window (for example, a fine-grained token limited to one repository and the needed permissions, held as a GitHub secret and used from a workflow). Its creation is an owner `C` action and an R3 decision; each use is recorded; it expires or is revoked at the end of the window. Branch protection, environment protection rules and required reviewers are excluded from agent administration.

### 6. Priorities P0 to P7 inside the existing gates

| Priority | Agent work | Owner steps that remain | Gate position |
| --- | --- | --- | --- |
| P0 UAT chain end to end | Finish publish (fix the image scan finding first, re-run the scan before asking for any gate), provision hosting and database by API (item 5), deploy, smoke, journeys, read-backs | `C` create accounts and place one credential per provider; `G` approve the release and deploy gates; `M` merge the fix and provisioning workflow PRs; `D` any scope choice | Every PR reviewed; gates approved by the owner only after automatable checks passed on the same digest |
| P1 agent dispatch identity and standing authorization | Build the GitHub App setup workflow and docs; propose guard allow entries by PR; dispatch and read runs | `C` create and install the App (identity-bound); `M` merge the guard entries PR; `D` accept the permission set (R3) | Guard entries via reviewed PR; agent identity is never an environment reviewer |
| P2 environment and package administration | Settings, package visibility, labels through the narrow expiring permission, with read-back | `C` create the narrow credential; `D` approve scope and window (R3) | Branch and environment protection excluded |
| P3 quality gates before every push | Run `./gradlew check` and `npm run check` before every push in an isolated profile (item 7) | `D` choose the profile (R3); `M` merge the hook and profile PRs | CI stays the authoritative gate |
| P4 Product QA journeys from a runner | Journey workflow on a GitHub Actions runner against UAT, evidence bound to the image digest and environment | `C` place UAT test-account credentials if needed; `M` merge the workflow | Non-production only; Product QA stays non-coordinating; never a merge gate |
| P5 board in agents' hands | `task-coordinator` does board writes, labels, pin, board command and digest | `D` any board schema, field or view change (R3); `X` with reason for any operation the API does not support | Sole board operator unchanged |
| P6 CI speed-ups | Security scan before mutation testing, daily CVE scan over all lockfiles, scanner version pinned | `M` merge the CI PRs; `D` confirm a scheduled CI workflow is acceptable (it is CI, not an agent scheduler) | Required checks unchanged or stricter |
| P7 durable handover | A handover file each coordinator reads at session start, written through the recorded path | `D` location and cross-runtime scope (item 9) | Private repository only; no secrets |

### 7. Quality gates before every push (P3): sandbox off is R3

- The local quality gates need network access and local ports that the sandbox blocks. Turning the sandbox off for them is a **protected-floor and credential-exposure decision (R3)**. With the sandbox off, the gate runs build scripts, plugins and test code from dependencies with the owner's full user rights; any of them can read local credentials or reach the network.
- **Precondition.** If sandbox-off is ever chosen, a credential-protection hook that denies reading the credential paths and secret files listed in the runtime policy must exist, be tested and be merged first. The hook is pattern-based: it checks the agent's own commands, not what a build script or dependency does at run time.
- **Residual risk even with the hook:** code run by the build (Gradle plugins, npm scripts, test code) is not inspected by the hook and can read any file the owner can read; a compromised dependency or a prompt-injected change can exfiltrate credentials; the network is open while the sandbox is off.
- **Recommended default:** (a) CI remains the authoritative gate, and every push is to a branch whose CI runs the same gates; (b) the local pre-push gate runs in a container runtime with an isolated profile whose file sharing is limited to the workspace and which mounts no credential directories, with network limited to package registries. The container runtime's own access (for example its control socket) is itself an owner-held sandbox exception and is R3. Sandbox-off is the last resort, time-boxed, hook first.

### 8. Boundaries that stay

- Agents never merge, including under the delegated-merge pilot.
- Agents never approve, reject or clear a release or deploy gate, including their own. An agent that dispatched or built an artefact has no path to approve its deployment; the guard denies the pending-deployment approval API for agents.
- Agents never use the owner's credentials beyond the narrow expiring permission (item 5) and the recorded standing dispatch authorization (item 4).
- No secrets in chat, repository, board, PR text or logs.
- No bypass of a guard denial, sandbox restriction, security finding or protected floor. Changes to `AGENTS.md`, `agents/**` and `.claude/**` land only through reviewed PRs the owner merges. R3 decisions are named by the owner.

### 9. What still stops without the owner

- Accepting this ADR and each R3 decision in it.
- Creating accounts and credentials that need the owner's identity (hosting, database, the GitHub App), placing them as secrets, and rotating or revoking them.
- Approving every release and deploy gate.
- Merging every PR, including the guard allow entries, workflows, hooks and profiles that remove other owner steps.
- Any change to the sandbox, its network allowlist, credential-protection controls or the permission guard.
- Any operation a provider or GitHub exposes only in a browser (for example, if a board view cannot be created by API). Each one is an `X` card with its reason and removal item until confirmed otherwise.
- Cross-runtime relay. SF-REQ-11.07 and SF-REQ-22.04 prohibit cross-runtime communication. A handover file read by coordinators in different runtimes may count as such. Default: the handover file serves coordinators in the same runtime; reading it across runtimes needs an owner R3 decision that names and amends those requirements. The file lives in the private board repository, never in the public playbook.

## Consequences

- **Positive:** the owner's work narrows to decisions, merges, identity steps and gates; typed operational steps and their errors move to agents; gates are asked for only when they can pass; credentials live in GitHub secret storage and are used from runners, not from agent sessions; the measure makes every remaining owner operation visible with a removal path.
- **Negative:** one-off setup work (App, workflows, guard entries, isolated gate profile); a new identity and credentials to rotate; some `X` steps remain until their removal items land; weekly classification work for the coordinator, `task-coordinator` and the Process Analyst.
- **Main risk:** an agent credential with broader reach than intended. Mitigations: narrowest scope, expiry or revoke-by date, runner-only use, guard denies for gate approval and merge, read-back, revocation path.
- **Secondary risk:** misclassification to hide `X` steps. Mitigations: type assigned at ask time, unit is the action not the card, Process Analyst review, owner reclassification.
- **Residual risk:** dispatch under the owner's login until #276 lands (audit cannot separate agent from owner); sandbox-off if ever chosen (item 7).

## Rollback

- The ADR stays proposed until accepted; rejecting it changes nothing.
- Each priority is separately reversible: revoke the GitHub App installation or key; delete the environment secrets and revoke provider keys; remove guard allow entries by PR; disable or delete the provisioning, journey and CI workflows; return the gate profile to sandboxed with CI as the gate; stop the weekly measure.
- Reverting never needs data migration. Provisioned UAT resources are removed through the same API workflow or by the owner in the provider console.

## Validation criteria

1. P0: UAT deployed from one image digest, smoke and journeys green on that digest, and every owner action in the chain recorded as `D`, `M`, `C` or `G` (Verified for merges and gates, Proxy for account creation).
2. No gate is requested while an automatable check for the same digest is failing or not yet run (Verified from run records).
3. P1: dispatch runs show the agent identity as actor; the agent identity has no environment reviewer rights; owner-login dispatch entries removed (Verified).
4. Every remaining `X` card carries a reason and a removal item (Verified from dashboard records).
5. Definition of done: one full week with no `X` actions (Proxy, because off-card actions are not observable).
6. No secret value appears in any chat, commit, board item or log (Verified by secret scanning and log review on the sampled runs; Proxy beyond the sample).

## Relationship to other decisions

- [ADR-0007](0007-consolidated-platform-architecture.md): coordinator authority, the Platform Operator's runtime-only scope and the no-daemon rule are unchanged. Runtime permission and sandbox diagnostics for P3 go through the Platform Operator for its own runtime.
- [ADR-0008](0008-organisational-roles-and-operating-model.md): Product QA runs P4 journeys as evidence, not as a gate; the Delivery Manager tracks removal items; no role gains dispatch or board authority.
- [ADR-0011](0011-delegated-owner-decisions-by-risk-class.md): proposed, not in force. This ADR delegates no decisions; dispatching a workflow or reading a log is not a decision. R1, R2 and R3 are used as labels only.
- Restriction-blocker rule (draft PR #127): guard and sandbox refusals and owner-step gaps are reported in its blocker form; its standing register holds the removal items.
- Owner role document (draft PR #130): its UAT step table is the P0 instance of the four types; this ADR generalises it.

## Follow-up work (board item titles only)

- P0: UAT frontend image scan fix and pre-gate scan re-run
- P0: UAT provisioning workflow for hosting and database by API with environment secrets
- P0: UAT owner-step cards with type codes and read-backs
- P1: Agent dispatch identity, GitHub App setup and permission set (#276)
- P1: Guard allow entries for named UAT workflow dispatch and explicit denies for gate approval
- P1: Retire owner-login dispatch after the agent identity is verified
- P2: Narrow expiring permission for environment and package administration
- P3: Isolated container profile for local pre-push quality gates
- P3: Credential-protection hook (precondition for any sandbox-off option)
- P4: Product QA journey workflow on a GitHub Actions runner against UAT
- P5: Board operations by task-coordinator: labels, pin, board command, digest
- P6: Security scan before mutation testing in project CI
- P6: Daily CVE scan over all lockfiles with a pinned scanner
- P7: Durable handover file in the private board repository
- Weekly owner-action measure on the owner dashboard
- Owner decision: cross-runtime scope of the handover file (SF-REQ-11.07, SF-REQ-22.04)

## Links

- Board issue and PR: board issues [gnovoab/ai-task-board#276](https://github.com/gnovoab/ai-task-board/issues/276), [#347](https://github.com/gnovoab/ai-task-board/issues/347), [#240](https://github.com/gnovoab/ai-task-board/issues/240); owner dashboard [#348](https://github.com/gnovoab/ai-task-board/issues/348); PR: this pull request. A dedicated board item for this ADR is to be created by `task-coordinator`.
- Related ADRs: [ADR-0007](0007-consolidated-platform-architecture.md), [ADR-0008](0008-organisational-roles-and-operating-model.md), [ADR-0011](0011-delegated-owner-decisions-by-risk-class.md).
- Related drafts: PR #127 (restriction-blocker rule), PR #130 (owner role document).
- Related guidance: [`docs/metrics.md`](../metrics.md), [`workflows/pr-review-loop.md`](../../workflows/pr-review-loop.md).

## Supersession

- Supersedes: none.
- Superseded by: none.
