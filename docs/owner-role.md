# Owner Role

What the human owner does, and nothing else. Source: OWNER DIRECTIVE, 2026-12-22. Messages that agents send to the owner follow [`docs/owner-message-standard.md`](owner-message-standard.md); its [Owner boundary](owner-message-standard.md#owner-boundary) applies this document to every card, brief and PR.

## 1. The owner's role, in the owner's words

"I only merge on GitHub; no terminal execution, no devops, no sys admin work. The only other actions I accept are the ones nobody else can take."

The owner does three kinds of action, plus one interim delivery act, and only these:

1. **Merge** pull requests on GitHub.
2. **Decide**: answer numbered decisions, type `OWNER DIRECTIVE` lines, accept or decline a risk.
3. **Act where only the owner's identity works**: create an account that needs the owner's identity (for example Render and Neon), and approve a release gate (a GitHub environment approval).
4. **Interim: paste a brief** the coordinator wrote to another agent session: delivery only, no content decision, interim until B10 is fixed; an open owner decision whether this stays an owner act or an agent delivery channel is built (a separate `R3` runtime change).

Everything else is an agent's job. That includes dispatching workflows, running scripts and tests, installing and configuring tools, reading run results, and copying values between tools.

O3 (entering provider keys into GitHub environment secrets) is an open owner decision and not yet part of the owner's role.

### Open owner decisions

1. Confirm O3 and the B3 fix: provider keys live only as GitHub environment secrets that the owner enters in the browser, and `devops-cicd` provisions through a protected `uat-provision` workflow. Risk: R3 (credential handling). If the owner rejects it, B3 stays a blocker and never passes to the owner.
2. Brief delivery (B10): keep pasting briefs as an interim owner act, or build an agent delivery channel to sessions in other runtimes. Risk: R3 (runtime change).

## 2. Rule for agents

- Never ask the owner to run a command, test, script, install or configuration step, or to relay a value from one tool to another, except the identity-bound O3 step, if the owner decides B3.
- Never ask the owner to paste a secret, token or key into chat. If the owner confirms O3 (decision B3), secrets move only provider to GitHub secret (an identity-bound browser step; O3 is proposed and depends on decision B3) or runner to provider inside a workflow; until then no agent holds or moves a provider secret. Non-secret values (image digests, run ids, commit SHAs, and public service URLs that carry no key, token, password or signature) are copied by the agent that reads them. Deploy hook URLs, database connection strings, signed download URLs and any URL with credentials or a key in it are secrets: they never pass through chat, briefs, comments or logs, and move only as described above.
- If no agent can do a step, report a restriction blocker with its cost and a proposed fix, using the restriction-blocker rule proposed for `workflows/engineering-lifecycle.md` (open draft PR #127). Never turn it into a task for the owner.
- Capability limits (a missing tool, host or shell in one runtime) may be routed to the owning role, or to an OpenCode session through a brief that `project-coordinator` writes. Deny rules, automated permission checks and security stops are never routed around. A fix that changes a permission, credential, network reach, sandbox, guard or settings file is `R3` and needs the owner's own `OWNER DIRECTIVE` naming it. Reaching a denied action by another argument order, tool, script, workflow, identity or runtime is routing around it.
- Agents never approve or reject a pending deployment, environment review or release gate by any means (UI, `gh`, API or workflow), even when their credential would allow it; that is the owner's O5 and O6. While agents act under the owner's account, this is enforced only by this rule; the dispatch identity (O4), which must not be a required reviewer, closes it.

## 3. UAT go-live: who does each step

Project: `online-casino` (public repository). Read 2026-12-22 from `main` at `8f5908ba`. Labels: V Verified, P Proxy, U Unavailable (per [`docs/metrics.md`](metrics.md)). Blocker ids refer to section 4.

### Owner steps

| # | Step | Kind | Evidence | Status |
| --- | --- | --- | --- | --- |
| O1 | Sign off ADR-008 and decide its two open items (probe P3 outcome rule, rollback-limit wording) | Decision | `casino/adr-008-hosted-uat-topology.md` §11 (V) | Open |
| O2 | Create the Render and Neon accounts | Identity-bound account | ADR-008 §2; account existence U | Open |
| O3 | Create one Render API key and one Neon API key, and enter each straight into its GitHub environment secret in the browser (never in chat) | Identity-bound; proposed classification, owner to confirm | Proposed fix for B3 | Open, needs decision B3 |
| O4 | Create the separate agent dispatch identity (scope already decided: Actions read/write, Contents read) | Identity-bound account | ADR-008 §6, §7.1 (V) | Open |
| O5 | Approve the `uat-release` publish gate for each real publish | Release gate | Environment `uat-release` with owner as required reviewer (V, API); approved for run `51147878424`, its `push` job ran (V) | Done for that run |
| O6 | Approve each real deploy and rollback on environment `uat`, and each seed or reset on `uat-data` | Release gate | `casino/docs/uat-deploy.md`, `uat-rollback.md` (V) | Open (environments do not exist, B4) |
| O7 | Decide: rollback after a failed smoke, window renewal at 5 days or fewer, kill switch, teardown | Decision | ADR-008 §6, §7.2, §7.3 (V) | Open when triggered |
| O8 | Decide that UAT opens to the invited testers (after P1, P2 and P4 pass); then accept or reject UAT as the owner's verification gate | Decision | `casino/docs/uat-smoke.md` first-deploy checklist (V) | Open |
| O9 | Merge every UAT pull request on GitHub | Merge | Branch policy in `AGENTS.md` (V) | Ongoing |

### Agent steps

| # | Step | Role | Evidence | Status |
| --- | --- | --- | --- | --- |
| A1 | Run the UAT setup check and read its summary | `devops-cicd` | Run `51089162958` success, 2026-12-22 14:58Z (V) | Open (re-run after each settings change) |
| A2 | Dispatch `uat-release` (dry run, then real) | `devops-cicd` | Real run `51147878424`, 19:22Z: `scan` failed (Trivy, exit 1) (V); dispatcher shows as the owner account, agent or owner U | Blocked: fix the scan finding first (A3) |
| A3 | Fix the scanned vulnerability and pass the gate before push | `backend-developer` | Same run log (V); finding detail not extracted (U) | Open; local gate blocked by B1 |
| A4 | Read run results, including failed-job logs | `devops-cicd`, reported via `project-coordinator` | Job status readable (V); log download denied by the sandbox (V) | Blocked by B2 |
| A5 | Create the two Render services and the Neon project; set service settings and backend environment values (secret values such as the database connection string are set runner-side only) | `devops-cicd` | `casino/docs/uat-deploy.md` "What the owner creates first" (V) | Blocked by B3, B6 |
| A6 | Create environments `uat` and `uat-data` with the ADR-008 protections | `devops-cicd` | Only `uat-release` exists (V, API) | Blocked by B4 |
| A7 | Store the two Render deploy-hook secrets in `uat` (moved runner-side only; never read into an agent session) | `devops-cicd` | `casino/docs/uat-deploy.md` (V) | Blocked by B3, B4 |
| A8 | Dispatch `uat-deploy` (dry run, then real) with the digests copied from the release manifest | `devops-cicd` | No runs yet (V); ADR-008 §6 owner-only dispatch until O4 (V) | Blocked by B5 |
| A9 | Confirm the deployed backend digest | `devops-cicd` | ADR-008 §6 "the owner reads the digest on the Render dashboard" (V) | Blocked by B3, B6 |
| A10 | Run `uat-smoke` (dry run, then real) and probe P4 | `devops-cicd` | `casino/docs/uat-smoke.md`; agents may dispatch smoke (ADR-008 §6, V) | Open, after A8 |
| A11 | Run client-IP probes P1 to P3 from two networks | `devops-cicd` | ADR-008 §4.5 names "owner home connection and owner phone" (V) | Blocked by B6, B7 |
| A12 | Build and run the `uat-seed-reset` workflow | `devops-cicd`, `backend-developer` | Named in ADR-008 §7.1; not in `.github/workflows/` (V) | Open (not built); needs A6 |
| A13 | Run customer journeys on hosted UAT | `product-qa` | No shell for `product-qa` on Claude (V, restriction findings 2026-12-22) | Blocked by B8 |
| A14 | Apply the owner's O7 decisions: set `UAT_EXPIRES_ON`, `UAT_ENABLED`, `UAT_FRONTEND_HOST`; dispatch rollback | `devops-cicd` | ADR-008 §7.2 "Only the owner changes the variables" (V) | Blocked by B5, B6 |
| A15 | Recover a half-tagged release | `devops-cicd` | `casino/docs/uat-release-recovery.md` "The owner performs every step" (V) | Blocked by B6; credential scope is `R3` |
| A16 | Execute teardown in the ADR-008 §7.3 order | `devops-cicd` | ADR-008 §7.3 "Teardown (owner)" (V); conflict: §7.3 item 4 says GHCR package and attestation teardown stays owner-only (B6) | Blocked by B3, B4, B6 |
| A17 | Record owner steps on the task board so they show as waiting | `task-coordinator` | `docs/board-command.md` (V) | Blocked by B9 |
| A18 | Write each brief; deliver it to the other runtime | `project-coordinator` | Owner Message Standard item 4 (V) | Writing open; delivery blocked by B10 |

## 4. Restriction blockers and fixes

| Id | What blocks it | Kind | Cost | Proposed fix (risk) |
| --- | --- | --- | --- | --- |
| B1 | Claude sandbox cannot reach the container runtime (V, 2026-12-22) or the Gradle and Maven hosts (V) | Capability limit | No local `./gradlew check`, `npm run check` or preview before a push; each fix waits on CI | Parked: the owner's directive of 2026-12-22 in the coordinator session (Part 2, Docker setup) named an isolated Colima "agents" profile, run once by an OpenCode `devops-cicd` session (`R3`). The owner parked that setup on 2026-12-22 and the brief was not sent, so B1 remains open. The setup script prompts on a terminal, so it cannot run in Claude, which has no tty (P) |
| B2 | Sandbox allows only `github.com` and `api.github.com`; job logs come from another host (V). `project-coordinator`'s guard refuses `gh workflow run` and `gh run list --workflow` (V, guard source) | Capability limit | Agents see pass or fail but not why | Add the Actions log hosts to the sandbox allow-list (`R3`), or read logs from an OpenCode `devops-cicd` session by brief (`R3`). Allow exact hostnames only, never a storage-provider wildcard; a wildcard opens a data-exfiltration path. Dispatch and log reading stay with `devops-cicd`, not the coordinator |
| B3 | Owner decision 2026-12-20 (SF-REQ-06.05 in `docs/software-factory-requirements-baseline.md`, V): no agent-held provider tokens; the owner hand-provisions Render and Neon | Owner decision (credential floor) | Every provider step (A5, A7, A9, A16) lands on the owner | `R3`, needs an `OWNER DIRECTIVE`: keys live only as GitHub environment secrets (O3); `devops-cicd` builds a protected `uat-provision` workflow that creates services, moves values runner-side and reads the deployed digest. Designed so keys never reach chat, logs or agent sessions; this holds only with the controls above. This amends SF-REQ-06.05 ("no agent-held API tokens"); the owner's directive must name that amendment. Risks the owner accepts: provider keys may be account-wide and non-expiring (scope options U); anyone who can change and run `uat-provision` can use them. Required controls: `uat-provision` is `workflow_dispatch` only (never `pull_request_target` or `workflow_run`); its environment allows deployments from `main` only, has the owner as required reviewer, and has prevent-self-review on; changes to `.github/workflows/` need review before merge; every provider-returned value is masked before any log line; keys are rotated on any suspected exposure and revoked at teardown (A16) |
| B4 | Deny rule `gh api -X PUT`; owner rejected an Administration-write identity on 2026-12-22 | Deny rule and owner decision: never routed around | No agent can create or protect environments | `R3`, needs an `OWNER DIRECTIVE` naming the floor: one-time exception for `devops-cicd` to create exactly `uat` and `uat-data` with the ADR-008 settings, then the setup check confirms them. The exception uses the credential agents already hold, which has Administration write; the owner decides with that stated, and the deny is restored and re-checked by the setup check afterwards. If declined, the step stays a blocker; it does not pass to the owner |
| B5 | ADR-008 §6: protected jobs (deploy, rollback, seed or reset) are dispatched by the owner only until the dispatch identity exists | Owner decision (process rule) | Deploy and rollback dispatch land on the owner | Owner does O4; `devops-cicd` configures the identity; prevent-self-review on `uat` and `uat-data` needs B4 (`R3`) |
| B6 | Casino runbooks and ADR-008 name the owner for machine steps (recovery, P1 to P3 by hand, variables, Render dashboard, teardown); ADR-008 §7.3 item 4 says GHCR package and attestation teardown stays owner-only, which conflicts with A16 | Documentation conflict | Owner steps that break this document | Reviewed casino PR: `devops-cicd` rewrites the runbooks, the Architect amends ADR-008 to name agent roles (`R2`); moving a credential or settings write to an agent is `R3` |
| B7 | Each agent runtime has one network; `onrender.com` is not in the sandbox allow-list; ADR-008 §4.5 names the owner's phone, a physical device no agent can reach | Capability limit | P1 to P3 cannot run; UAT cannot open | `devops-cicd` runs one leg from a GitHub-hosted runner and one from the owner's machine (allow-list entry or OpenCode brief, `R3`); the Architect amends §4.5 to "two distinct client networks" |
| B8 | `product-qa` has no shell on Claude | Capability limit | No agent journey evidence on hosted UAT | Route to an OpenCode `product-qa` session by brief (`R3`: network reach) |
| B9 | `task-coordinator` guard: no label creation, multi-word quoted titles refused, no file-write tool for a body file (V, restriction findings) | Capability limit | Owner steps outside PRs do not appear as waiting | `R3` guard change through an OpenCode framework session under an `OWNER DIRECTIVE`; until then the coordinator reports these steps in its own messages |
| B10 | No agent channel to a session in another runtime | Capability limit | Every brief needs the owner's paste | Interim: the paste stays an owner act, delivery only with no content decision (section 1, item 4). Whether it stays so or an agent delivery channel is built (a separate `R3` runtime change) is open owner decision 2 |
| B11 | No technical deny for the GitHub pending-deployments approval API; while agents act under the owner's account, only the section 2 rule stops an agent approving its own deploy | Missing deny rule | An O5 or O6 gate could be passed without the owner | `R3` deny rule for that API, owner `devops-cicd`, decided by the owner; the dispatch identity (O4) closes it for dispatch |

Parked by the owner on 2026-12-22, briefs not sent: the Docker setup brief (B1) and the role-removal brief. Proposed, not applied: the fast-lane proposal (fast lane for `R1` changes, full review lane for `R2` and `R3`); it changes nothing in this document until the owner decides it.

## 5. Unavailable

- Whether the Render and Neon accounts exist (O2).
- When, or whether, the owner un-parks the Docker setup (B1).
- Whether the board-guard fix (B9) has a date.
- Whether any local runtime setting denies `gh workflow run` on `uat-*` workflows; ADR-008 §6 mentions one, the tracked `.claude/settings.json` has none.
- Whether `devops-cicd` can dispatch from Claude; not probed, because dispatch is a write.
- Whether the Render and Neon APIs support every step in the B3 fix; not checked.
- Which dependency failed the `scan` job in run `51147878424`.
