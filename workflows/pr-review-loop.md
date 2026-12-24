# Two-Tier PR Review Loop

## Purpose
Review every pull request with a Code Reviewer. Add a Principal Developer sign-off only for PRs that touch a high-risk path (listed under Trigger). The owner merges only when every required review for the same head SHA is in place:
1. **Code Reviewer** (first tier): correctness, spec conformance, tests, OpenAPI, readability, and quality gates.
2. **Principal Developer** (final sign-off, when Tier 2 applies): harmony and consistency with the codebase, plus a deep concurrency, transaction, and security audit on high-risk areas.

Authors apply every change. Read-only reviewers return findings and SHA-bound verdicts to the parent `project-coordinator` to post via `gh pr comment`; reviewers never commit to the PR branch and never submit GitHub review approvals.

## Trigger
- Every PR gets Tier 1 (Code Reviewer).
- Tier 2 (Principal Developer) applies only when the PR touches a high-risk path:
  - Auth, session, and refresh-token flows.
  - Wallet and ledger code.
  - Locking, concurrency, and transaction boundaries.
  - Self-exclusion, compliance, and registration.
  - Flyway migrations, JPA entities and repositories, and datasource config.
  - Security configuration, OIDC and secrets config, and dependency changes.
  - CI workflows and Dockerfiles.
  - Frontend auth/session refresh, client-side idempotency, self-exclusion, and the React-to-canvas bridge.
- Routine backend slices, routine frontend UI, docs, and formatting-only changes follow the Code Reviewer step only.
- The Code Reviewer can escalate `[harmony]` drift to Tier 2 even when no path above matches.

## Participants
- **Developer (Backend or Frontend author):** Owns the slice branch and PR, applies every comment, re-runs the stack gate, and replies on each thread. Follows `workflows/slice-delivery.md`.
- **Code Reviewer (tier 1):** Reviews every PR first. Approves when no Blocker is open.
- **Principal Developer (tier 2):** Final sign-off after the Code Reviewer approves, only for PRs touching a high-risk path (see Trigger).
- **Security Reviewer (advisory):** Invoked alongside Tier 1 when the PR touches dependencies/lockfiles, auth/session, secrets config, exposed endpoints, outbound clients, or other security-relevant risk triggers; skip trivial changes with no security-relevant surface (for example formatting-only or docs-only edits). Early security review is advisory, not approval, and does not guarantee zero later findings.
- **DevOps / CI-CD:** Owns the `check` status check on the PR head.
- **Code owner (human):** Performs the merge.

## Prerequisites
- Each PR comes from one slice branch (`feature/<spec>-<slice>`) created from `main`.
- The target repo has a `main` branch, and every slice branch is cut from it.
- Commit identity and push credentials are set by the code owner.

## Steps

### 1. Open the PR
- Open as draft. Put a concise **Decision / Evidence Card** at the top of the description per `.github/pull_request_template.md` (what changed; decision required, if any; exact applicable head SHA; verification evidence and outcomes; visual evidence; authoritative evidence links; not done/residual risk; required human action, if any), with detailed traceability available through the authoritative links rather than restated. The description also includes: linked `gnovoab/ai-task-board` issue(s) (board is source of truth; the PR must not be the sole home of remaining work), spec link, acceptance criteria covered, risk-proportionate traceability summary (applicable `REQ-###`/AC/security-boundary/contract IDs mapped to code and test evidence, reusing existing IDs without duplicating specs), commit list, pattern reference (the existing file the new code follows), measured production diff size against the applicable budget or code-owner-approved ceiling (default about 400 lines), any quality-gate threshold/exclusion/scope/configuration change with its justification, and the stack gate (`./gradlew check` or `npm run check`) result on the head SHA. For user-visible changes, include proportionate **Visual evidence** (before/after screenshot or short recording where relevant and available) or one of the template's stated alternatives; this presents existing evidence only and adds no verification gate or required capture run. For pilot-scoped tasks, also include the task reference, Alignment Tier, agreement revision label, and private-board reference only — never agreement body, threat details, PII, or secrets.
- Mark ready for review when the stack gate is green on the head SHA and the readiness evidence above is complete; `project-coordinator` verifies the card and authoritative evidence links (without reproducing detailed traceability) and returns incomplete evidence to the author before formal review dispatch. Early advisory review may be requested before the PR is ready, but it is not approval.

### 2. Automated gate
- The stack gate (`./gradlew check` for backend; `npm run check` for frontend) must be green on the head SHA. If it is not, the author fixes it before any reviewer is engaged.

### 3. Tier 1: Code Reviewer review
- Review the PR diff against `main`.
- Verify the traceability summary is complete for the change's risk and that tests exercise real application wiring where wiring is under test rather than hand-built substitutes.
- Inspect every change to quality-gate configuration, thresholds, exclusions, or mechanical coverage/mutation scope; require a justification and reject as a Blocker any skipped or disabled test, or weakened test or gate, without an owner-approved exception. Check scenario coverage and test proof per `## Quality standard` in `workflows/engineering-lifecycle.md`. Confirm mechanically verifiable scope is non-vacuous (targets resolve to production sources, thresholds nonzero, exclusions do not hide production code).
- Check the measured production diff size against the applicable budget or approved ceiling before line-by-line review; request a split when it exceeds the budget without a recorded code-owner exception.
- Classify findings as Blocker, Suggestion, or Nit, with `file:line` and a concrete fix.
- Mark any pattern or naming concern that goes beyond the spec as `[harmony]` so the principal can weigh in at tier 2.
- Consolidate compatible findings into one remediation pass where practical; this does not prohibit legitimate later findings or corrections.
- When risk triggers justify (dependencies/lockfiles, auth/session, secrets config, exposed endpoints, outbound clients), `project-coordinator` dispatches `security-reviewer` early alongside Tier 1 rather than waiting for Tier 1 completion; skip trivial changes with no security-relevant surface. Early security review does not guarantee zero later findings, and later pushes may surface new security findings that follow the same verdict and tracking rules.
- Every unresolved finding (including Low/Informational) is tracked with an owner and disposition on `gnovoab/ai-task-board` via `project-coordinator` → `task-coordinator` (follow-up issue, waiver with human owner and expiry, or accepted-risk record), and related Low/Informational findings are consolidated into coherent follow-up issues instead of one issue per comment.
- For pilot-scoped tasks, verify the PR description references the task, Alignment Tier, revision label, and private-board reference, and verify the current agreement revision/digest supplied by `project-coordinator` in the review dispatch brief is current (not stale, invalidated, or digest-mismatched) and matches approved scope. Missing, stale, invalidated, digest-mismatched, or unexplained mandatory agreement evidence — an actual diff touching a trigger path without matching declared scope, or any diff that diverges from approved scope without a recorded re-alignment or human exception — is a Blocker; escalate to the required alignment participant as triggered. Do not redo the pre-development assessment; preserve existing Principal/Security review scope.
- Verdict: `Request Changes` while any Blocker is open; `Approve` when none are open.

### 4. Author applies the Code Reviewer findings
- Read all review comments in full before making any edits so related findings are addressed together.
- Verify each finding against the actual code and spec before changing anything; do not apply suggestions blindly.
- If any comment is ambiguous or conflicts with another requirement, ask for clarification before starting partial implementation.
- Reply on each thread with technical facts (what changed and the commit SHA) or a reasoned rejection—avoid performative agreement.
- Apply every finding. For each, either:
  - push a fix commit and reply with its SHA, or
  - reply with a reasoned rejection.
- Batch all compatible findings from the review round into one remediation pass where practical before requesting re-review; do not defer compatible fixes to later rounds. Legitimate later findings or corrections are still allowed.
- Commit each fix group with the finding ID in the message (e.g. `fix(auth): CR-3 reject blank identifier`).
- Re-measure production diff size before pushing when remediation changes production lines and confirm it remains within the applicable budget or approved ceiling; obtain prior code-owner approval before pushing beyond the ceiling.
- Re-run the stack gate (`./gradlew check` or `npm run check`) on the new head SHA before pushing. Do not weaken or disable any test or gate; any quality-gate change requires the justification and review in Step 3.
- The Code Reviewer re-reviews the delta. Repeat until approval; every push still requires a fresh SHA-bound re-review even when the remediation was consolidated.
- **Any push after an approval needs a fresh review.** This includes a fix commit that looks small. The author does not request Principal sign-off, and does not rely on an earlier `APPROVED` comment, until the Code Reviewer has re-approved the new head SHA.
- If a thread is disputed twice, escalate to the code owner. Neither side overrides the other.

### 5. Code Reviewer approval (bound to a SHA)
- As a read-only reviewer, return the exact SHA-bound verdict (`Code Reviewer: APPROVED @ <full head SHA>`) to the parent `project-coordinator`, which posts it on the PR with `gh pr comment`. Reviewers never submit GitHub review approvals.
- When Tier 2 applies (a PR touching a high-risk path, see Trigger), hand off through `project-coordinator` so it comments `Ready for Principal sign-off @ <full head SHA>` and dispatches the Principal Developer. Other PRs are ready for human merge once CI and Tier 1 are green.

### 6. Tier 2: Principal sign-off
- **Scope of initial pass (Tier 2):** The principal's first review covers the entire PR diff against the merge base (`main...HEAD`), not just the last-push delta. Final sign-off always covers the whole PR diff. The initial pass must include:
  1. **Full `@Transactional` call graph** — callers up to the entry point plus callees down with propagation details.
  2. **Lock-peer inventory** — for every table the diff locks or writes, plus migration FK/unique constraints and the stated global lock order (`advisory(identity_hash)` → `players` → child tables).
  3. **Shared mutable singleton state** — reached by the diff, plus the PR's pattern-reference file.
  4. **On auth/endpoint PRs:** full contents of security classes (`SecurityConfig`, `JwtService`, `CookieAuthCsrfFilter`, or project equivalents).
  5. **On dependency PRs:** explicit `git diff main...HEAD` of lockfiles (`gradle.lockfile`, `package-lock.json`, `libs.versions.toml`) checking `resolved` hosts and `integrity` hashes.
- Review the whole PR diff against `main`, using the Code Reviewer's approved threads as context. Do not reopen resolved Code Reviewer threads unless you find a higher-severity issue.
- As a read-only reviewer, return findings (with severity, `file:line`, failure interleaving or reproduction, and the fix) and the SHA-bound verdict to the parent `project-coordinator`, which posts them on the PR with `gh pr comment`. Do **not** commit or push to the PR branch, and never submit GitHub review approvals.
- Verdict: `Request Changes` while any Blocker, Critical, or High finding is open. Otherwise return `Principal Developer: APPROVED @ <full head SHA>` for `project-coordinator` to post with `gh pr comment`.
- Any push after an approval voids that approval. The Code Reviewer re-approves the delta first, then the principal re-approves the new SHA.

### Clean merge from `main` (approval carry-over)
- When a PR branch is updated only by merging `main` (for example via the GitHub "Update branch" button) with no merge conflicts and no edits beyond the merge commit, existing tier 1 and tier 2 approvals carry over if:
  - The required status checks for the repository (see `AGENTS.md`, Branching & Pull Request Policy) are green on the new head SHA.
  - The merge is clean, with no conflicts and no edits beyond the merge commit. Check it with `git diff <approved-SHA> <new-head>`, which should show only changes that came from `main`.
  - If `main`'s changes touch a Tier-2 path that the PR also touches, the Principal Developer does a quick delta check before the approval carries over.
- Full tier 1 and tier 2 re-review is required if the PR's own changes differ from the approved diff, if any conflict is resolved, or if any file is edited beyond the merge commit.
- The merge commit itself does not need a new review. The owner notes the carry-over in the PR description.
- For the delegated pilot only, a rule-bound clean-sync successor head recorded under `bounded batch integration with clean-sync successor chain` additionally requires independent Code Reviewer carry-over verification at `H'` (posted as `APPROVED @ H'` through `project-coordinator` per Step 5), a quick Tier-2 Principal delta check when triggered, an advisory security verdict when triggered, and green required checks on `H'` before delegated merge; this record type does not replace or weaken the carry-over rule above.
- Agents still never merge except under the recorded unexpired pilot procedure below. The code owner merges.

### Override: merging with an open `Request Changes` verdict
- Merging despite an open `Request Changes` verdict is the code owner's prerogative. Agents still never merge except under the recorded unexpired pilot procedure below; the code owner merges.
- Before the merge, the coordinator records the override on the PR with `gh pr comment`:
  - The head SHA (checked with `gh pr view <number> --json headRefOid --jq .headRefOid`) against the latest approval comments.
  - The open Blocker, Critical, or High finding IDs being overridden.
  - The business reason for the override.
  - The follow-up board issue, filed before the merge (via `task-coordinator`) and linked on the PR.
  - The fix owner and target date.
  - The QA and security status.
- After the merge, the fix PR is an urgent follow-up. Its Tier-1 re-review on the new SHA is still required, and the original `Request Changes` verdict remains on record — no silent overwrite.

### 7. Merge (human only)
Human merge is the default; the sole exception is the unexpired bounded pilot procedure below. Merge to `main` only when all of these hold for the same head SHA:
- The required status checks for the repository (see `AGENTS.md`, Branching & Pull Request Policy) are all green.
- `Code Reviewer: APPROVED @ <SHA>` exists.
- `Principal Developer: APPROVED @ <SHA>` exists when Tier 2 applies (a PR touching a high-risk path). Other PRs need only the Tier-1 Code Reviewer approval.
- For pilot-scoped tasks, the Code Reviewer has verified a valid current pre-development agreement reference; a missing or invalid reference is a Blocker under the rule above.
- No open Blocker, Critical, or High thread from either reviewer.

Before the human merges, check that the head SHA matches the approvals:
```
gh pr view <number> --json headRefOid --jq .headRefOid
```
Compare the result with the newest `Code Reviewer: APPROVED @` comment and, when Tier 2 applies, the newest `Principal Developer: APPROVED @` comment. If a required approval names an older SHA, the merge is blocked until the reviewer approves the current head.
See [docs/pr-merge-checklist.md](../docs/pr-merge-checklist.md) for the operational merge checklist.
Agents never merge except under the bounded pilot procedure below.

### Pilot — Delegated Capability Merge Execution

Human merge remains the default. This bounded pilot is the only exception to "agents never merge" and applies **only** within an append-only, unexpired owner approval record on the private tracking issue `gnovoab/ai-task-board#215`, linked from `gnovoab/ai-task-board#179` and from each in-scope PR. The owner approval record must state the exact repository, base SHA, ordered PR numbers with exact head SHAs, expiry no later than 24 hours after its timestamp, authorised action (normal merge commits only, in the stated order, then evidence reporting), explicit exclusions, and risk acceptances or "none". It must include the full SHA-256 digest of the canonical payload using the canonical-form rule in `agents/meta/task-coordinator.md` and `workflows/engineering-lifecycle.md` (decoded GitHub `body` field encoded as UTF-8 with CRLF normalized to LF; no trailing newline added or stripped), plus comment ID, permalink, author, and timestamp. Digest verification compares the full digest, never a prefix. Without a valid record, no delegation exists and human merge remains required. A second bounded owner approval record type, `bounded batch integration with clean-sync successor chain`, is defined below for rule-bound clean-sync successor heads under this same pilot; the exact-head record rules and human merge default remain unchanged.

Under a valid record, `project-coordinator` may perform only mechanical exact-head normal merges, in order, after live pre-merge revalidation of all of the following:
- Owner approval author, full canonical payload digest match (never a prefix), expiry, and absence of a revocation comment.
- Each target PR is open, targets the approved base branch in the approved repository, and its live head SHA equals the approved head SHA.
- Current `main` matches the expected pre-merge state for the next ordered PR; mergeability is clean with no conflicts and no need to update, sync, or rebase the branch.
- Required checks for the repository are green on the exact head SHA, not pending, missing, failed, stale, or from another SHA.
- SHA-bound reviews and assurance match the exact head SHA, with no `HOLD`, open `Request Changes`, stale carry-over, or open Blocker/Critical/High/unresolved finding.
- The owner-provisioned dedicated least-privilege revocable execution credential is present and not revoked. Agents never create, broaden, or provision credentials.

`project-coordinator` may not approve, override, author, alter, or independently post new or changed reviews/verdicts (transmitting existing independent read-only reviewer findings and SHA-bound verdict comments to the PR remains permitted per Steps 3 and 5), edit branches, update/sync/rebase/force, bypass checks or protections, expand scope, use auto-merge, merge queue, daemon, scheduler, or a new agent, or merge outside the approved ordered set.

**Stop conditions:** changed head or base SHA, changed scope or order, failed/pending/missing/stale checks, conflicts or branch behind/sync need, missing/expired/revoked/digest-mismatched approval, review/assurance mismatch or `HOLD`, unexpected `main` or repository state, branch protection or required-check change, ambiguous result, credential/authority anomaly, or anything outside the approved set. On any stop condition, perform no further mutation and report to the owner.

**Partial completion and audit:** if execution stops after a merge or with an ambiguous result, reconcile actual repository state (PR merged status, merge-commit SHA and ancestry, actual `main` head, required checks) and report; do not blindly retry. Resume only under the same unexpired unchanged approval record or a fresh owner approval record. Record the ordered state table plus merge evidence, issue completion, and revocation records through `task-coordinator`. Audit fields are the record metadata, revalidation results, ordered state table, merge SHAs, check outcomes, verification results, and revocation records; never secrets, credentials, or PII.

**Post-merge verification and rollback:** after each merge verify the PR is merged, the merge commit is a normal merge commit, its SHA is an ancestor of actual `main`, and required checks on resulting `main` are green. Rollback is owner revocation (revocation comment and credential revocation) followed by the normal governance revert path and human-only merging; no force reset, history rewrite, or protection change. Any revert executed by delegation requires a fresh owner approval record.

**Initial pilot scope:** `FRAMEWORK` only, PR #77 → #79 → #78, exact head SHAs as listed in the owner approval record. All other PRs and contexts — including #70–#76, PR #80 (accepted in principle but excluded from execution scope), other repositories, and any PR not explicitly listed in the unexpired record — are excluded unless the owner later approves them in a new record.

#### Owner approval record type — `bounded batch integration with clean-sync successor chain`

This bounded owner approval record type applies only within the existing `gnovoab/ai-task-board#215` delegated pilot. The owner authorises; delegation only executes. This record type does not apply until this governance change is integrated, introduces no automation, scripts, daemon, merge queue, or new infrastructure, and does not replace the exact-head record above or the human merge default.

The record is an append-only comment on `gnovoab/ai-task-board#215`, linked from `gnovoab/ai-task-board#179` and from each in-scope PR. The existing canonical form and full SHA-256 digest rule in `agents/meta/task-coordinator.md` and `workflows/engineering-lifecycle.md`, full-digest comparison (never a prefix), companion metadata comment, comment ID/permalink/author/timestamp requirements, and verbatim append-only recording rules are unchanged.

**Required fields:** `decision_id`; `authorization_type` (`bounded batch integration with clean-sync successor chain`); `owner`; `repository`; `base_branch`; `expected_base_sha`; `ordered_prs_and_original_heads` (each ordered PR number with its exact original head `H`); `sync_successor_rule`; `authorized_action`; `required_checks`; `approvals`; `exclusions`; `risk_acceptances` (or `none`); `expiry_utc` (no later than 24 hours after the record timestamp); and `owner_instruction_ref`. A changed base, PR set, or order relative to these fields is a stop condition.

**Sync successor rule:** A successor head `H'` is permitted only when produced by a normal merge of current `main` `M` into the PR branch, clean with no conflicts and zero edits or conflict resolution; merge parents are exactly `[H, M]`; its tree equals the clean-merge result; and `git diff H H'` shows only changes from `main`. The record pre-authorises only rule-bound clean-sync successors, not arbitrary updated heads; `H'` is unknown until the sync and is valid only if it satisfies this rule and is recorded with parent, tree, and diff proof.

**Authorized action and authority:** The authorised action is the clean-`main` sync merge by the author, independent Code Reviewer carry-over verification at `H'` (posted as `APPROVED @ H'` through `project-coordinator` per Step 5, with Tier-2 Principal delta check and advisory security verdict when triggered), coordinator live revalidation, then ordered mechanical exact-head normal merges and reporting. Owner merge authority is not transferred: updated heads remain subject to required merge authorisation through the owner's bounded conditional pre-authorisation in this record, and required checks must be green at `H'`. `project-coordinator` derives and live-revalidates, and records results through `task-coordinator`; it never reviews, edits, syncs, rebases, overrides, or merges another head.

**Exclusions:** All other PRs and repositories; branch edits, rebase, force, or bypass; review or check bypass; branch-protection, admin, or configuration changes; releases or deployments; automatic revert; scope expansion; override merges; auto-merge, merge queue, daemon, or scheduler; and credential creation, broadening, or provisioning. Any action outside the record requires a fresh owner approval record.

**Stops:** Stop with no further mutation on any conflict, non-clean sync, extra edits or conflict resolution, non-derivable `H'`, changed base/order/scope, failed/pending/stale/missing checks, approval/`HOLD`/`Request Changes` mismatch, protection or configuration change, expiry or revocation, credential anomaly, ambiguity, or any existing stop condition in this pilot. Existing stop conditions remain unchanged.

**Audit, rollback, and non-waiver:** Audit records include `H`, `M`, `H'`, parent/tree/diff proof, required checks, SHA-bound verdicts, merge SHA and ancestry, and revocation records; revocation stops all successors and future merges under the record. Rollback remains the normal governance revert PR with human-only merge, never force reset, history rewrite, or protection change; any delegated revert requires a fresh owner approval record. Strict branch protection remains unchanged; merges remain normal merge commits with exact-head required checks, independent review per head, Tier-2 Principal and advisory security gates when triggered, owner authority and revocation, and no admin bypass. GitHub merge queue and auto-merge are not adopted; owner-only manual merge remains the fallback.

## Handoff Summary
| From | To | Artifact |
| --- | --- | --- |
| Developer (Backend/Frontend) | Code Reviewer | PR with Decision / Evidence Card, commit list, pattern reference, and stack gate result |
| Code Reviewer | Developer (Backend/Frontend) | Findings (Blocker, Suggestion, Nit) and `APPROVED @ <SHA>` |
| Developer (Backend/Frontend) | Principal Developer | `Ready for Principal sign-off @ <SHA>` (PRs touching a high-risk path) |
| Principal Developer | Developer (Backend/Frontend) | Harmony and deep-audit findings, then `APPROVED @ <SHA>` |
| Code owner | `main` | Merge commit |

## Exit Criteria
- The merged head SHA has a green stack gate (`./gradlew check` or `npm run check`), a Code Reviewer approval, a Principal Developer approval when Tier 2 applies (a PR touching a high-risk path), zero open Blocker, Critical, or High threads, verified traceability and size evidence, justified non-vacuous quality-gate configuration, and (for pilot-scoped tasks) a valid current pre-development agreement reference.

## Machine contract

`workflows/pr-review-loop.contract.json` is a validated declarative sidecar of machine-checkable facts using JSON Schema 2020-12 at `workflows/schema/workflow-contract.schema.json`. This Markdown remains authoritative for purpose, rationale, and procedures; the sidecar references this file and does not replace authoritative prose. Static validation checks anchors, ownership, roles, graph, gates, and permission invariants, but is not runtime enforcement and does not prove prose completeness or replace review, security, or human gates.

The validated sidecars (`workflows/pr-review-loop.contract.json` and `workflows/engineering-lifecycle.contract.json`) describe baseline human-only merge invariants (`agents never merge`, `project-coordinator` denies `merge`, human-only merge completion). The E1 schema and validator cannot express a bounded conditional override without weakening those default-deny invariants, so the sidecars do not model the owner-approved, unexpired bounded pilot exception; the authoritative pilot procedure in `### Pilot — Delegated Capability Merge Execution` governs that narrow exception, and the sidecars continue to describe baseline behaviour outside it. Contract/schema divergence for the bounded pilot is recorded as a linked follow-up on `gnovoab/ai-task-board#215` (via coordinator and `task-coordinator`) to reconcile the sidecars once the pilot boundary is settled.
