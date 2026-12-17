# Task Management Architecture Reassessment

- **Status:** assessment only — no implementation or board mutation authorised by this document.
- **Repository copy:** sanitized derivative of the accepted private assessment (original private artifact SHA-256 `a597adcb2896aa05867310568e54547f577360d3257dfab62d02e8e904db9064`). Sanitisation replaced one machine-specific local archive path with repository-safe wording; no architectural findings, recommendations, evidence conclusions, governance decisions or implementation scope were changed.
- **Date:** 2026-12-17.
- **Canonical governance baseline:** remote `main` `684ff516e8bd63efd2451c9e18d7bfd0aae25ec5` (PR #51; Stage 0 complete).
- **Original proposal baseline:** The recovered original proposal artifact is preserved in the private Stage 1A archive, together with its provenance and integrity-verification evidence. SHA-256 verified `90652e55c7b913a08e5d3f0c9cf634abb97d351393aa43e44c991e8d34c37b6d`.
- **Specialist input:** consolidated read-only assessments from Architect, Process Analyst and Task Coordinator; no specialist performed mutations or recursive delegation.
- **Evidence labels:** **[Verified]** checked against repository/docs/live read-only APIs; **[Recommendation]** specialist/consolidated judgement; **[Assumption]** planning premise; **[Unresolved]** requires evidence or decision; **[Human decision]** requires code-owner choice.
- **Live board caveat:** board counts and issue states are timestamp-bound (Task Coordinator read-only query window `2026-12-17T18:53:30Z–18:53:38Z`) and continued changing during the assessment. No board state, issue, Project, file, branch, worktree, webapp or deployment was modified by this assessment; the assessment document is the only file created.

## 1. Executive recommendation

Adopt **Option D now**: retain shared board `#3` “Software Engineering Projects” and workspace board `#4`, with **native GitHub Projects views as the primary human interface**, **project-scoped coordinator responsibilities**, **scope-based concurrency safeguards**, **central issue repository `gnovoab/ai-task-board`**, and **custom `task-board-web` development suspended**.

- **[Recommendation] Challenge the preferred Option C/B direction:** separate project boards are not justified by current evidence. The only local project repositories are `online-casino` (one umbrella repository containing slots, football and tennis workstreams) and `task-board-web` (the read-only dashboard tool). Creating boards per product domain would multiply fields, options, views, workflows, routing and API reads without fixing the shared issue repo, shared identity, or same-issue concurrency risks.
- **[Recommendation] Treat board architecture and visibility separately:** Option D keeps the simplest authoritative task architecture and uses native saved views for project-specific and cross-project visibility across `#3` (`Project` filter/grouping) and `#4`. Native capabilities verified from GitHub docs — table/board/roadmap layouts, filters/grouping/sorting, `reason:completed` and `reason:"not planned"` filters, Insights and built-in auto-add — cover the demonstrated needs. No custom dashboard is currently justified.
- **[Recommendation] Incident lesson:** Stage 1A stopped at 0/111 operations after other active coordinator sessions mutated the board during a requested global maintenance window. The primary cause was **unenforceable coordination and a global-pause assumption**, compounded by shared board/config and shared issue-repo surfaces — not proof that one shared project board is architecturally unsafe. Separate boards alone would not eliminate concurrent issue, comment, closure, label or same-project risks. Adopt project-scoped coordination with per-item revalidation and scoped maintenance rather than assuming workspace-wide exclusivity.
- **[Recommendation] Webapp disposition:** suspend development and retain the existing read-only deployment unchanged for now; use native Projects. Do not justify continued webapp work merely because it exists. If the deployment remains live, preserve essential security/operational verification obligations (Deployment Protection, token least privilege/rotation, out-of-band write-script quarantine). Eventual retain/retire/decommission choices remain separate human decisions.

## 2. Current architecture and confirmed operational problems

### Current-state diagram

```text
Human owner / independent project-coordinator sessions (one per project/scope)
       |  shared GitHub identity (gnovoab); GH CLI/API + comments
       v
gnovoab/ai-task-board (central private issues + comments + claims + history)
       |                                           |
       | linked PRs from project repos             | shared issue repo
       v                                           v
Project #3 "Software Engineering Projects"     Project #4 "workspace tasks"
 (Project field: online-casino, slots,          (no Project field; workspace
  football, tennis, task-board-web;              membership; 19 items)
  shared fields/views/workflows; 120 items)             |
       \_________________________________________________/
                              |
                    task-coordinator (sole operator;
                    cooperative claims, not atomic lock)
                              |
                 task-board-web (Vercel read-only viewer;
                 serverless GraphQL /api/board polling #3/#4)
```

### Confirmed problems **[Verified]**

| Problem | Evidence (live query `18:53:30Z–18:53:38Z` unless noted) | Consequence |
| --- | --- | --- |
| Shared-board global maintenance is not operationally enforceable | Stage 1A accepted manifest 0/111 executed; `#138` created 18:20Z, `#139` 18:41Z; `#128/#130` closed completed/Done 18:26Z; `#124` closed 18:45:55Z; `#129/#131` changed and `#129/#137/#138/#139` moved to In Progress while snapshot was 17:27Z (`137` issues) | Bulk cleanup and snapshot-based manifests become stale immediately; pauses block legitimate work and still fail to guarantee exclusivity |
| Two-board configuration drift | `#3`: 16 fields, Project field with options `online-casino`, `slots`, `football`, `tennis`, `task-board-web`; `#4`: 15 fields, no Project field; only `Auto-add sub-issues to project` enabled on both; each board has one unfiltered `View 1` table | Duplicate/fragmented view/workflow config, onboarding overhead, inconsistent fields, weak native oversight |
| Classification and label drift | Board `#3` `Project` distribution: unset 48 (closed), `online-casino` 39, `slots` 18, `football` 14, `tennis` 1, `task-board-web` 0; all 120 `#3` items carry label `project:online-casino`, including non-`online-casino` work; `#4` items carry `project:workspace` except `#136` with no labels | Legacy labels conflict with authoritative Project field; filters/reporting misclassify work; historical closed items unclassified |
| Active workflow/invariant gaps | Repo 139 issues (63 open/76 closed); `#3` 120 items = 58 open/62 closed with Status Done 62, In Progress 5 (`#103,#129,#137,#138,#139`), Todo 53, Blocked 0; `#4` 19 items = 5 open/14 closed with Status Done 18, Todo 1; open Done items remain `#65,#67,#68,#133` on `#4`; `#4` has 2 items missing Owner and 2 missing Priority | Board counts, blocked visibility and completion views are unreliable; active claims and lifecycle updates are hidden in comments |
| Webapp carries unverified maintenance/security burden | Existing app has 3 failing tests at Stage 0 baseline, Vercel build not test-gated, 60s per-tab polling, no explicit stale/error contract, server-side token/deployment-protection/headers verification still outstanding per ADR-0002/Stage 1B | Ongoing correctness, security, deployment and polling work adds cost; no demonstrated requirement yet that native views cannot meet |
| Shared identity/cooperative claims limit attribution | All edits attribute to GitHub account `gnovoab`; atomic lock/compare-and-swap is absent; claims are comments + re-read. No technical enforcement of “one mutating coordinator” | Conflicting/stale sessions require human escalation; cannot claim board topology or GitHub Projects provides locking |

## 3. Actual project inventory and recommended board boundaries

- **[Verified] Workspace inventory:** `projects/` contains only `online-casino` and `task-board-web`. `projects/online-casino` is one repository (`gnovoab/online-casino`) with sub-projects `casino/`, `casino-games/slot-engine/`, `virtual-sports/football/` and `virtual-sports/tennis/`; `online-casino/AGENTS.md` and `README.md` describe one umbrella project sharing a Wallet. `projects/task-board-web` is the separate repository `gnovoab/task-board-web` implementing the existing Vercel read-only dashboard.
- **[Verified] Current board data:** all 139 repo issues are on exactly one of `#3` (120) or `#4` (19), overlap 0. `#3` includes 39 `online-casino`, 18 `slots`, 14 `football`, 1 `tennis`, 0 `task-board-web`, and 48 closed items with unset `Project`. New `#138`/`#139` are football items; `#137/#138/#139` moved during live drift.
- **[Recommendation] Board boundaries:** do not create boards for every repository, domain or active session. Board boundaries should follow independent ownership/access, release lifecycle, maintenance isolation or coordinator responsibility — not product taxonomy. Keep `#3` as the shared projects board and `#4` as the workspace board now. Model `online-casino` as one project boundary with slots/football/tennis as workstreams/domains; decide separately whether existing `Project` values remain as view filters or whether a secondary workstream taxonomy is ever warranted (adding a custom field would require separate governance approval; no new fields are added by this assessment).
- **[Recommendation] Pilot if independent boards are ever chosen:** `task-board-web` (separate repo, 0 current `#3` items) or workspace `#4` (19 items, 5 open) is the lowest-risk pilot; `online-casino` (120 items, 58 open) must not be the first destructive migration. Under Option D there is no board migration and therefore no immediate board pilot.
- **[Unresolved] Routing classification decisions:** confirm whether `task-board-web` work belongs on `#3` with `Project = task-board-web` or on workspace `#4`; confirm whether existing `slots`/`football`/`tennis` `Project` options remain workstream filters or are eventually normalized. The canonical registry should map each `projects/<project>/` directory deterministically to board `#3`/matching `Project` value or board `#4` workspace; no registry or routing file was changed here.

## 4. Comparison of Options A, B, C and D

| Criterion (weighted by actual evidence) | A: current architecture | B: independent project boards + native UI + central issues, webapp suspended | C: B + optional read-only portfolio dashboard | D: shared `#3/#4` + native UI + project-scoped coordination + webapp suspended |
| --- | --- | --- | --- | --- |
| Architectural simplicity | Moderate: existing boards plus webapp/stage upkeep | Higher: per-board fields/options/views/workflows/routing | Highest: adds aggregation service/config/ops | **Lowest:** two boards, existing `Project` classifier, no aggregation code |
| Operational isolation | Shared blast radius/config | Better board schema isolation, but shared issue repo/identity remain | Same as B + app dependency | Scoped by `Project` filtering, coordinator scope and per-item revalidation; shared board config still owner/workspace-scoped |
| Concurrency safety | Cooperative claims; global pause failed | Does not eliminate shared issue/comments/closure/same-project conflicts | Same as B | Requires project-scoped coordination and scoped batches; still cooperative unless technical controls added |
| Human visibility | Custom app exists; value/gaps unproven | Native per-board views; portfolio requires board switching | Restores cross-project portfolio via custom app | Native `#3` shows all projects via `Project` views/filters/grouping + `#4`; native close-reason filters/roadmap/insights verified |
| Governance compatibility | ADR-0002 accepted but active stages questioned | Requires superseding/amending ADR-0001 no-per-project-boards decision and Stage 0 docs | Same as B | Aligned with ADR-0001; targeted concurrency/batch governance amendment + explicit ADR-0002/webapp status decision |
| Coordinator complexity | One coordinator per project; global task-coordinator writer | Board registry adds board IDs/options/IDs; routing complexity | Same as B plus dashboard | One project coordinator per project scope; deterministic `Project` routing; workspace scope for `#4`/shared hygiene |
| GitHub API consumption/config maintenance | Two boards + webapp GraphQL/polling | API calls scale with boards/pages; field/option IDs per board; schema drift across boards | Higher | Fewest boards/pages; one `#3` query supports all project filters; existing `gh`/script configs |
| Cross-project dependencies | Central issues/links + comments; works | Central issue links still required; cross-board views not native | Aggregation can show if justified | Central issue links/comments + `Blocked`; no duplicate task state |
| Migration effort | None | Moderate–high per-board setup, item membership/field mapping, verification, rollback; item history stays repo-owned but project item fields/history are board-local | Higher | **None for board topology**; small view/coordination/doc changes |
| Security exposure | Vercel app/token/protection risk | Same as D if webapp retired; plus more board config/permissions | Higher: aggregation/deployment surface | **Lowest if webapp deployment is paused/decommissioned or safeguarded**; GitHub-native permissions |
| Long-term maintenance/scalability | Webapp + polling + shared config upkeep | Board count/config/routing multiply; cross-board visibility cost | Adds dashboard maintenance proportional to boards | **Lowest:** new project/domain needs only a `Project` option/registry entry (subject to governance) |

**Why not B/C now:** B adds configuration and migration overhead while leaving the actual failure surfaces (shared issue repository, shared GitHub identity, comment/closure races, same-project concurrent sessions) intact. C would restore cross-project visibility by maintaining a custom aggregation layer for a gap not yet demonstrated. D preserves the simplest governance-compatible architecture and keeps a clean future trigger: revisit independent boards only if independent maintainers, access-control boundaries, repository ownership or maintenance autonomy appear.

## 5. Recommended authoritative task-management architecture

**Option D:**

1. **[Recommendation] Authoritative live state** remains GitHub Projects fields (`Status`, `Owner`, `Priority`, `Project` where applicable); issue bodies remain durable context/structure, never mutable status/owner duplication.
2. **[Recommendation] One authoritative board per task:** `projects/` work on `#3` with deterministic `Project` classification; framework/workspace/cross-project tracking on `#4`. Do not create per-project boards now; do not create new custom fields or merge boards `#3/#4`.
3. **[Recommendation] Sole operator / parent coordinator:** `task-coordinator` remains sole authorised board-operating role; `project-coordinator` remains parent-only single human entry point. Coordination scope (`project:<name>` or workspace) is explicit in claims, dispatches and handoffs.
4. **[Recommendation] Project registration/routing:** maintain a small explicit registry mapping `projects/<project>` to board `#3` plus registered `Project` option, or `#4` workspace; deterministic creation rule in `task-coordinator`; no labels as routing authority. Keep existing labels for search only until separately approved cleanup.
5. **[Recommendation] Cross-project dependencies:** keep central issues; represent dependency as a linked issue/comment (`Blocked` + blocker-link comment on dependent item) without mirroring blocked state on the blocker; cross-project initiatives may use `#4` tracking issue/sub-issues without duplicate task records.
6. **[Recommendation] Native views as primary UI:** create/configure project-scoped/saved views on `#3` (active/Operations, by Owner, Blocked/attention, Completed excluding non-completion via `reason:"not planned"` filters) and workspace equivalent on `#4`; verify all filter/layout behavior at implementation time; keep built-in close/PR automation disabled per ADR-0001.

### Target-state diagram

```text
Human owner
   |  native GitHub Projects UI (#3/#4 saved views, filters, roadmap, Insights)
   |  + issue/PR comments, existing framework reports (no custom dashboard required)
   v
Project-coordinator sessions (one per project/scope; parent-only)
   |  explicit coordination scope + claim comment + revalidate pre-image
   v
task-coordinator (sole authorised board operator; existing GitHub claims/fields; no new infra)
   |                                  |
   v                                  v
Board #3 "Software Engineering Projects"     Board #4 "workspace tasks"
 (single shared board; Project field          (workspace membership; no Project field;
  views/filters per project; native            views/filters; cross-project tracking)
  Status/Owner/Priority/Project)                |
   \___________________________________________/
                         |
          gnovoab/ai-task-board (central issues/history/comments/claims; no issue move)
                         |
          project repos (online-casino, task-board-web) -- non-closing PR references/links

task-board-web: existing read-only deployment retained untouched; development suspended;
                 optional read-only portfolio aggregation only after measured need + owner decision
```

## 6. Webapp necessity assessment and recommendation

- **[Verified] Native capabilities checked against official GitHub docs:** table/board/roadmap layouts; multiple saved views with independent filters/grouping/sorting/slicing; filter expressions include `is:open`, `no:`, `reason:completed`, `reason:"not planned"`; custom Projects fields scoped per project (max 50 fields and 50 single-select options per project; issue fields org-level max 25/100 options); Insights charts exclude archived/deleted items; roadmap uses date/iteration fields; no combined cross-project/cross-board view or chart documented in pages checked; adding an issue to another project creates a new project item whose fields/history are board-local; API is GraphQL/REST with field/option IDs per project (`addProjectV2ItemById` then field updates are separate calls); auto-add does not backfill existing items.
- **[Recommendation] Visibility mapping:** human needs currently demonstrated — active projects/tasks, In Progress, responsible agents (`Owner` field), blocked work, completed work, priorities, PR/delivery traceability, human decisions, stale/abandoned work — are representable with native `#3`/`#4` views, fields, issue comments, existing reports and built-in Insights; `#3` also gives cross-project portfolio visibility via `Project` grouping/filtering. A single-screen merged `#3`+`#4` portfolio, historical analytics or live agent telemetry is **not** demonstrated. **Do not claim GitHub Projects provides live agent telemetry:** `In Progress` is task status, not proof an agent process is running; live session evidence remains separate/runtime-specific.
- **[Recommendation] Webapp recommendation: suspend development and retain existing read-only implementation/deployment unchanged for now.** Native GitHub Projects covers current demonstrated requirements; the webapp is not architecturally necessary. If the deployment stays live, record and satisfy essential operational/security obligations: verify Vercel Deployment Protection on Production/Preview (or ensure inaccessible), verify/rotate least-privilege server-side token and avoid browser exposure, and quarantine/remove the out-of-band `update-online-casino-projects.cjs` write script consistent with sole-writer governance. These are future authorised actions, not performed during assessment. Retain/improve, deprecate/retire, or reduce-to-optional-dashboard are distinct deployment decisions for the human owner; do not delete/disable/archive the app now.
- **[Verified] Cost/maintenance:** existing app carries token handling, Vercel hosting, testing/deploy gate, polling/API usage, stale/error and headers/security obligations; native views avoid custom synchronisation/polling. Webapp `api/board` GraphQL reads are cheap at current scale (5,000 GraphQL points/hour/user; single snapshot cost low) but operational/security maintenance is not free.

## 7. Central versus project-local issue repository decision

- **[Recommendation] Retain central `gnovoab/ai-task-board` initially.** It preserves existing issue numbers, URLs, comments, claims, PR references, cross-project dependency links and history; all 139 issues already live there cleanly (120 on `#3`, 19 on `#4`, overlap 0). Splitting issues per project would add cross-repo references/permissions/routing/search complexity and risk duplication/recreation/renumbering without a demonstrated access/retention boundary.
- **[Verified/Assumption] Migration facts if boards ever split:** adding an existing central issue to another GitHub Project preserves repository-owned issue content/comments/labels/timeline, but new project items have their own project-scoped field values and local history; Insights excludes archived/deleted items. Keeping central issues avoids repo migration even if independent boards are later justified.
- **[Recommendation] Revisit trigger:** consider project-local issue repositories only if independent access-control/retention/security boundaries or separate maintainers make central `ai-task-board` untenable; not now.

## 8. Proposed coordinator responsibilities and routing

- **`project-coordinator`:** parent-only single human entry point per project/workspace; owns scope declaration, dispatch, handoffs and human-gate presentation; never touches the board directly; records explicit coordination scope (`project:<name>` or `workspace`) in dispatches/handoffs; does not repeat full board data that native views already show.
- **`task-coordinator`:** sole authorised board operator; owns deterministic routing from registered `projects/<project>` mapping to `#3` `Project` or `#4`; verifies capture fields (`Status`, `Owner`, `Priority`, `Project`); maintains native view/field consistency only under separate owner-approved configuration changes; re-reads authoritative state before each mutation; records claim/ownership/status evidence; reports conflicts rather than overwriting.
- **Routing rules:** project work under `projects/<project>/` → `#3` with exact `Project` option from registry; workspace/framework/governance/shared work → `#4`; cross-project dependencies link separate issues/comments, no duplicate task on two boards; `#4` tracking issue may own sub-issues. New work #138/#139 follows normal capture rules; no retroactive policy exceptions inferred from the Stage 1A incident.
- **Process simplifications [Recommendation]:** combine claim and transition evidence into one attributable comment when one action does both; stop requiring global workspace pauses for routine project updates; keep human merge/security/release/governance/non-completion-closure gates unchanged; keep reusable handoff/status templates but source board facts natively. No new agents, services, databases or queues.

## 9. Concurrency safeguards and remaining limitations

### Incident causal assessment **[Verified evidence + Recommendation]**

| Factor | Assessment |
| --- | --- |
| Shared board architecture | Contributed shared blast radius for board fields/options/views and global config; not the sole cause — same-project sessions and shared issue repo would still collide |
| Shared central issue repository | Shared issue bodies/comments/closures/labels; new issue creation and closure/comment races would occur with independent boards too |
| Multiple coordinator sessions / shared GitHub identity | Independent sessions ran legitimate lifecycle work; all edits attribute to `gnovoab`; no atomic per-session lock; global pause could not be enforced |
| Automatic lifecycle updates / maintenance operations | Timely PR/merge updates occurred (e.g. #128/#130 closures, #124 closure, #129/#139 transitions); accepted snapshot-based manifest became stale; global maintenance attempted to cover all projects |
| Missing enforceable coordination | Cooperative claim protocol and readiness blocker worked as designed once loss was observed, but no technical exclusion existed; separate boards alone would not supply one |

**Distinguish:** architectural isolation (separate board fields/views) ≠ workflow-enforced authority (sole operator, claims, re-read, stop/escalate) ≠ technically enforced concurrency (not provided by GitHub Projects or cooperative comments). **Do not claim separate boards eliminate concurrent mutation risk.**

### Required exclusivity by operation type **[Recommendation]**

- **Routine project-specific task updates** (issue create/comment/PR link/claim/Status/Owner/Priority on an item in one project): project-scope coordination suffices — claim with session/worktree + scope, re-read item/pre-image, verify Owner/Status, apply, verify result, stop/report on conflict or stale claim. No workspace-wide pause.
- **Same-issue concurrent updates:** same risk under any board topology; require per-issue claim/ownership verification, pre-image comparison (issue state, board fields, labels, body hash, item presence), idempotent retry check, and human escalation for disputed/stale claims. Never auto-steal stale/interrupted claims; release only by explicit human decision or recorded owner-approved stale rule; preserve partial outcomes in handoff.
- **Shared structural changes** (Project fields/options, views, workflows, labels, issue bodies/closure across multiple projects, workspace board `#4`/cross-project tracking): require workspace-level owner acknowledgement/exclusivity and a fresh pre-change snapshot; batch per scope; stop on material discrepancy; rollback per item/configuration.
- **Bulk hygiene/cleanup:** do not rely on a workspace-wide maintenance window. Use small project/scope batches, regenerate/revalidate manifest immediately before mutation, execute only items whose pre-image matches, record outcomes/exceptions, adapt batch approval only for approved unchanged items; materially changed items require new owner decision. Proposed simple mechanism uses existing `gh`/claims/fields/comments only — no DB, distributed lock, broker or new service.

### Remaining limitations **[Verified/Assumption]**

- GitHub Projects has no atomic lock/compare-and-swap for project fields/issue state; cooperative claims can still race between independently started sessions.
- Shared GitHub identity means audit attribution is account-level; session identity comes from claim comments/handoff records, not token-level separation.
- Separate boards would still share issue repository, identity and same-project sessions; if hard isolation becomes necessary, independent repositories/scoped credentials/permissions or a controlled single-mutator process are separate architectural decisions, not board splitting alone.
- Native Projects has no documented combined cross-project view/chart across separate Projects; `#3` covers its projects via `Project` filter, `#4` remains separate; live agent telemetry is not native.

## 10. Existing Stage 0–3 disposition

| Stage | Disposition | Specific actions/evidence |
| --- | --- | --- |
| **Stage 0 — Governance** | **Preserve completed work unchanged** | Keep ADR-0001/0002 and canonical files/history; do not reopen Stage 0. Under Option D, ADR-0001 board model remains valid; add a targeted follow-up governance amendment for project-scoped concurrency/stale-claim rules, removal of global paused-board reliance, batch revalidation policy and project registry/routing. ADR-0002 webapp decision needs explicit suspension/amendment/supersession decision reflecting webapp development suspension; record as owner governance decision, not silent doc edit. |
| **Stage 1A — Board cleanup** | **Pause; accepted manifest stale; regenerate/revalidate if cleanup resumed** | 0/111 accepted operations executed; archive/snapshot/audit/manifest and recovered proposal preserved unchanged; no `111→107` assumption. Live drift after 17:27Z snapshot: repo 139 issues; `#138`/`#139` new; `#124/#128/#130` closed completed/Done; `#129/#131` changed; `#129/#137/#138/#139` In Progress; `#65/#67/#68/#133` remain open Done on `#4` at query. Categorize old operations: **necessary/reassess after re-baseline** — active-item hygiene (open-Done disposition, unresolved blocker reconciliation, mutable status/owner/priority lines on active bodies, Owner option correction on `#3/#4`, new-item capture); **pre-migration/during-migration** — none under D (no board migration; if B chosen later, fresh snapshot/rollback and per-project migration manifests required); **unnecessary/deferrable under D** — bulk backfill of 48 closed historical unset `Project` values (can remain `unclassified` unless classified from verifiable evidence), legacy `project:*` label cleanup, closed historical body cleanup, global maintenance-window mechanism; **requires reassessment** — any operation touching `#124,#128,#129,#130,#131,#138,#139` or relying on old state/preconditions; do not treat explicitly as 4-operation reduction. Preserve legitimate `#128/#130/#124` closures and `#129/#131` updates; do not reverse progress. |
| **Stage 1B — Webapp correctness** | **Deferred/suspended from active roadmap by explicit owner decision; do not implement** | Supersede/amend ADR-0002’s active Stage 1B/2/3 webapp commitments (owner decision) while leaving existing deployment untouched. Essential obligations if deployment remains live: verify Deployment Protection on Production/Preview or ensure inaccessible; verify/rotate/least-privilege server-side token; quarantine out-of-band `update-online-casino-projects.cjs`; record failing-test/deploy-gate risk. If owner later decommissions/pauses deployment, handle token revocation and deployment separately. |
| **Stage 2 — Operational visibility** | **Retain native-first; prioritise near-term** | Configure owner-approved native views on `#3` (Operations/active, By owner, Blocked & attention, Completed excluding non-completion using verified `reason:completed`/`reason:"not planned"` filters) and `#4` workspace views; use Insights/roadmap only where useful; keep close/PR workflows disabled; no polling/dashboard webapp work. Stage 2 can proceed without Stage 1B webapp correctness if owner explicitly adjusts sequencing and approves view configuration. |
| **Stage 3 — Traceability/automation** | **Retain only justified minimum; defer/supersede webapp-specific items** | Standard non-closing PR-issue/spec/ADR reference convention + one-PR pilot + issue-comment PR/merge evidence; deep links from native Projects/issues; no API-enriched PR detail/token-scope expansion or speculative automation without measured need and owner approval. |

## 11. Minimal incremental implementation or migration plan

**Under recommended Option D — no board migration and no issue transfer.** No implementation occurs during this assessment.

1. **Decision/governance follow-up (next):** owner records Option D choice; targeted ADR/governance amendment for scope-based coordination, stale-claim handling, batch revalidation, project registry/routing, and explicit webapp suspension/ADR-0002 status; do not edit canonical docs/ADRs until authorised through normal governance path.
2. **Native view configuration (small, reversible, separately approved):** export current board config; add agreed views/filters to `#3` and `#4`; verify filter behavior including completion reason; acceptance: views show correct active/owner/blocked/completed scopes and no non-completion items counted completed; rollback: restore previous view names/filters from config snapshot without touching item data.
3. **Coordination/routing rollout (docs/process only):** publish registry (`projects/<project>` → `#3` Project / `#4`), scope-input convention, claim/pre-image revalidation and stale-claim rule; acceptance: dry-run sample on open items and handoff pack shows scope/claim/revalidation; rollback: revert process docs only.
4. **Optional re-baselined active hygiene (if owner authorises):** fresh timestamped snapshot/archive; small project-scoped batches for active high-value issues only (open-Done/blocker/body metadata/Owner options etc.); manifest revalidated per item immediately before mutation; stop on mismatch; explicit deferral record for historical bulk backfill/labels/closed bodies; acceptance: post-batch audit and preserved rollback evidence; rollback: per-item from snapshot/manifest under owner approval. Preserve `#136` OPEN/fields and `#133`/Stage 0 history.
5. **Webapp disposition (separate):** owner chooses keep live with security verification vs take offline/decommission later; no deletion/disable/modify now; optional read-only portfolio aggregation only after a measured visibility gap and separate owner decision.
6. **If Option B/C is later selected instead (not recommended now):** pilot one low-risk scope (`task-board-web` or workspace `#4`) before `online-casino`; add issues to new Project preserving central issue numbers/history; document per-board field/option IDs; do not dual-write authoritative values; verify Status/Owner/Priority/Project/dependencies/claims; keep `#3` legacy until all scopes move; rollback via pre-change snapshot and old board membership. This path requires superseding ADR-0001’s board decision and a new migration manifest.

## 12. Required framework and governance changes

**[Recommendation/not implemented; no files changed during assessment]**

- **Targeted Stage 0 follow-up governance amendment (new ADR/decision or ADR-0001 amendment as owner chose):** replace global maintenance-window prerequisite with project/workspace scope definitions, per-item pre-image revalidation, claim/stale/interrupted-claim rules, batch revalidation/approval, and rollback boundaries; add deterministic project registry/routing and clarify `task-board-web` routing; preserve existing human gates, sole-writer role, owner source, closure/non-completion rules and stage approvals.
- **Canonical documentation updates (future authorised change):** `docs/decisions/0001-task-management-board-governance.md` (or superseding ADR) for coordination/routing; `docs/decisions/0002-task-board-web-read-only-architecture.md` status/scope for webapp suspension; `agents/meta/task-coordinator.md` and `agents/meta/project-coordinator.md` for scope-based coordination, routing registry, claim/pre-image protocol, native view responsibility; `workflows/engineering-lifecycle.md` board safety/stage sequencing; `AGENTS.md`/`README.md` board model and stage status if needed. Keep tool-agnostic Markdown and one-level delegation.
- **No new custom fields/services/agents by default:** optional sub-domain/workstream taxonomy, issue fields or future independent boards require separate evidence/owner decision; do not duplicate projects fields or build another project-management platform.
- **Native view template/standard:** lightweight documented naming/filter conventions for `#3/#4` views and close-reason exclusion; existing auto-add policy remains only Auto-add sub-issues enabled unless separately changed.

## 13. Risks, trade-offs and rollback approach

| Risk/trade-off | Mitigation / rollback |
| --- | --- |
| Shared board `#3` misclassification via `Project` field | Registry + capture rule + open-item metadata audit; filters/queries scoped by `Project`; if a value is wrong, fix per item with recorded owner-approved change; no labels inferred as authority |
| Board-level config/view/field changes affect all projects in Option D | Workspace-scoped owner approval, pre-change config export, small reversible view-only changes, guarded batch execution; rollback view/field config from snapshot |
| Cooperative claims not atomic; same-issue/session races remain | Explicit scope/session/worktree claims, pre-image revalidation, stop/escalate on conflict, idempotent retry check, no auto-steal; separate boards do not remove this limitation |
| Stage 1A manifest/data recurrence | Do not execute stale 111 operations; regenerate fresh snapshot/manifest for only authorised scoped batches; record deferred items; preserve archive/proposal and legitimate live progress |
| Native visibility limitations | Verified capabilities cover current needs; accept no combined cross-project view/chart documented across separate Projects; use `#3` Project filters/views + `#4`; revisit optional dashboard only on measured gap |
| Webapp deployment/token risk if retained | Owner decision on live vs offline; minimal security verification/least privilege/token rotation/out-of-band write-script quarantine; no modification during assessment |
| Over-migration/board proliferation | Trigger-based boundary rule (independent ownership/access/release/maintenance), no boards for slots/football/tennis; pilot low-risk scope before high-volume; central issues retained |
| Rollback boundaries | Assessment created only this document; no repo/board/webapp changes. Future changes staged per scope with fresh snapshot; item data rollback from archived body/field snapshot under owner approval; config rollback from exported view/field config; no automatic destructive rollback |

## 14. Explicit human decisions required

1. **[Human decision] Architecture choice:** approve **Option D now** (recommended) or choose Option B/C with explicit ADR-0001/governance supersession and per-project migration plan; confirm no boards per slots/football/tennis domain now.
2. **[Human decision] Project boundaries/registry:** confirm `online-casino` is one project boundary with `slots`/`football`/`tennis` as workstreams (and whether existing `Project` values remain filters or are later normalized); decide `task-board-web` routing to `#3` `Project` vs `#4` workspace; approve registry rule and any optional sub-domain taxonomy.
3. **[Human decision] Concurrency governance:** approve scope-based coordination, stale/interrupted-claim release rule, per-item pre-image revalidation, removal of global paused-activity reliance and batch revalidation/approval; decide whether policy-only cooperative claims suffice for routine work or extra human-acknowledged pause is required for shared structural changes.
4. **[Human decision] Stage 1A path:** accept stale accepted manifest will not execute; decide whether to authorise a fresh re-baselined active-only cleanup (and which small batches) or explicitly record all remaining cleanup batches deferred/unapproved; confirm `#65/#67/#68/#133` open-Done dispositions; preserve archive/proposal/Stage 0.
5. **[Human decision] Webapp/deployment disposition:** approve suspending custom webapp development and explicitly amend/supersede ADR-0002 active roadmap; choose whether existing Vercel deployment remains live with necessary security verification/least-privilege token/out-of-band write-script quarantine or is taken offline/decommissioned later; define any future read-only portfolio aggregation trigger.
6. **[Human decision] Native visibility/stage sequencing:** approve native view configuration on `#3/#4` (names, filters, completion-reason exclusion) and whether Stage 2 native visibility may proceed without Stage 1B webapp correctness; approve Stage 3 traceability-only scope or defer.
7. **[Human decision] Next stage authorisation:** authorise the targeted governance decision/amendment + native visibility slice (and any re-baselined scoped hygiene) before implementation; Stage 1B/2/3 implementation and webapp modifications remain unauthorised until separately approved.

## 15. Recommended next implementation stage

**Next stage: recorded architecture decision + targeted governance follow-up, then native visibility configuration and (if chosen) re-baselined scoped hygiene.** Specifically:

1. Record the code-owner decision for Option D (or alternative) and required governance/ADR amendments; no implementation in this assessment.
2. Then—only after separate explicit authorisation—implement the smallest reversible native view configuration on `#3`/`#4`, the project registry/routing documentation, and the scope-based coordination protocol; if owner elects cleanup, generate a fresh snapshot/manifest and execute small active-only project-scoped batches with revalidation and rollback evidence.
3. Defer/supersede webapp work per owner decision; do not modify/delete/disable the existing deployment; do not execute the stale 111-operation manifest; preserve Stage 0 history, `#136`, `#133`, recovered proposal/provenance and archive integrity.

**[Unresolved questions carried forward]** Maximum views per project, projects per user/org, max Projects per issue, Projects-specific rate limits and historical Insights retention beyond archived/deleted exclusion were not confirmed in official docs checked; actual live Vercel protection/token state was not re-inspected here; whether a single merged `#3`+`#4` portfolio view is ever needed remains a human visibility question.
