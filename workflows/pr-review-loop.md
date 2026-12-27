# Two-Tier PR Review Loop

## Purpose
Review every pull request with a Code Reviewer. Add a Principal Developer sign-off only for PRs that touch a high-risk path (listed under Trigger), and a Security Reviewer approval when [Security approval](#security-approval) applies. The owner merges only when every required review for the same head SHA is in place:
1. **Code Reviewer** (first tier): correctness, spec conformance, tests, OpenAPI, readability, and quality gates.
2. **Principal Developer** (final sign-off, when Tier 2 applies): harmony and consistency with the codebase, plus a deep concurrency, transaction, and security audit on high-risk areas.

Authors apply every change. Read-only reviewers return findings and SHA-bound verdicts to their parent session. The parent posts them with `gh pr comment` when it has shell; because `delivery-lead` has no shell, it forwards the exact verdict to the author session (or another owner-designated shell-capable session), which posts it verbatim and records that the verdict is relayed by a parent and is not tamper-proof. Reviewers never commit to the PR branch and never submit GitHub review approvals. Security Reviewer verdicts are the exception: they follow `## Security approval` in `workflows/pr-review-loop.md` (never posted by the author session; on a public repository, verdict line and finding IDs only).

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
- Routine backend slices, routine frontend UI, docs, and formatting-only changes follow the Code Reviewer step only, unless Security approval applies.
- The Code Reviewer can escalate `[harmony]` drift to Tier 2 even when no path above matches.

## Security approval
`Security Reviewer: APPROVED @ <full head SHA>` is required before the owner merges a PR that changes any of:
- agent permissions, tool allowlists, hooks or guards;
- credentials, secrets configuration or identities;
- runtime isolation or other security controls;
- deployment or production access;
- external service authorisation or outbound clients;
- security-sensitive CI/CD (workflow files, Dockerfiles, OIDC or secret use, workflow token permissions, scanner or required-check configuration);
- review, approval, merge, override, carry-over, delegation or role-authority rules, including this section;
- dependencies or lockfiles, authentication or sessions, or exposed endpoints.

A change to the wording of rules on these subjects counts when it alters what is allowed or required. When in doubt, the approval is required.

The Security Reviewer is read-only. The author session does not post its verdict: the owner or another owner-designated session that did not write the change posts it, names the reviewer session it came from and marks it relayed. If the source cannot be shown, the approval does not count. On a public repository, post only the verdict line and finding IDs; finding details go to the private record or private board. This requirement is procedural: the owner checks it before merging, and nothing in GitHub enforces it yet.

## Participants
- **Developer (Backend or Frontend author):** Owns the slice branch and PR, applies every comment, re-runs the stack gate, and replies on each thread. Follows `workflows/slice-delivery.md`.
- **Code Reviewer (tier 1):** Reviews every PR first. Approves when no Blocker is open.
- **Principal Developer (tier 2):** Final sign-off after the Code Reviewer approves, only for PRs touching a high-risk path (see Trigger).
- **Security Reviewer:** Invoked alongside Tier 1 when a security trigger applies (see Security approval below) or for other security-relevant risk; skip trivial changes with no security-relevant surface (for example formatting-only edits, or docs edits that meet no Security approval trigger). Early security review is advisory, not approval, and does not guarantee zero later findings.
- **DevOps / CI-CD:** Owns the `check` status check on the PR head.
- **Code owner (human):** Performs the merge.

## Prerequisites
- Each PR comes from one slice branch (`feature/<spec>-<slice>`) created from `main`.
- The target repo has a `main` branch, and every slice branch is cut from it.
- Commit identity and push credentials are set by the code owner.

## Steps

### 1. Open the PR
- Open as draft. Put a concise **Decision / Evidence Card** at the top of the description per `.github/pull_request_template.md` (what changed; decision required, if any; exact applicable head SHA; verification evidence and outcomes; visual evidence; authoritative evidence links; not done/residual risk; required human action, if any), with detailed traceability available through the authoritative links rather than restated. The description also includes: linked `gnovoab/ai-task-board` issue(s) (board is source of truth; the PR must not be the sole home of remaining work), spec link, acceptance criteria covered, risk-proportionate traceability summary (applicable `REQ-###`/AC/security-boundary/contract IDs mapped to code and test evidence, reusing existing IDs without duplicating specs), commit list, pattern reference (the existing file the new code follows), measured production diff size against the applicable budget or code-owner-approved ceiling (default about 400 lines), any quality-gate threshold/exclusion/scope/configuration change with its justification, and the stack gate (`./gradlew check` or `npm run check`) result on the head SHA. For user-visible changes, include proportionate **Visual evidence** (before/after screenshot or short recording where relevant and available) or one of the template's stated alternatives; this presents existing evidence only and adds no verification gate or required capture run. For pilot-scoped tasks, also include the task reference, Alignment Tier, agreement revision label, and private-board reference only — never agreement body, threat details, PII, or secrets.
- Mark ready for review when the stack gate is green on the head SHA and the readiness evidence above is complete; `delivery-lead` verifies the card and authoritative evidence links (without reproducing detailed traceability) and returns incomplete evidence to the author before formal review dispatch. Early advisory review may be requested before the PR is ready, but it is not approval.

### 2. Automated gate
- The stack gate (`./gradlew check` for backend; `npm run check` for frontend) must be green on the head SHA. If it is not, the author fixes it before any reviewer is engaged.

### 3. Tier 1: Code Reviewer review
- Review the PR diff against `main`.
- Verify the traceability summary is complete for the change's risk and that tests exercise real application wiring where wiring is under test rather than hand-built substitutes.
- Inspect every change to quality-gate configuration, thresholds, exclusions, or mechanical coverage/mutation scope; require a justification and reject as a Blocker any skipped or disabled test, or weakened test or gate, without a documented non-security exception per `## Quality standard` in `workflows/engineering-lifecycle.md`. No exception may waive security-relevant gates or tests, required checks, SHA-bound review, or owner-only merge; existing security holds remain. Check scenario coverage and test proof per the Quality standard. Confirm mechanically verifiable scope is non-vacuous (targets resolve to production sources, thresholds nonzero, exclusions do not hide production code).
- Check the measured production diff size against the applicable budget or approved ceiling before line-by-line review; request a split when it exceeds the budget without a recorded code-owner exception.
- Classify findings as Blocker, Suggestion, or Nit, with `file:line` and a concrete fix.
- Mark any pattern or naming concern that goes beyond the spec as `[harmony]` so the principal can weigh in at tier 2.
- Consolidate compatible findings into one remediation pass where practical; this does not prohibit legitimate later findings or corrections.
- When risk triggers justify (see `## Security approval`), `delivery-lead` dispatches `security-reviewer` early alongside Tier 1 rather than waiting for Tier 1 completion; skip trivial changes with no security-relevant surface. Early security review does not guarantee zero later findings, and later pushes may surface new security findings that follow the same verdict and tracking rules.
- Every unresolved finding (including Low/Informational) is tracked with an owner and disposition on `gnovoab/ai-task-board` via `delivery-lead` (follow-up issue, waiver with human owner and expiry, or accepted-risk record), and related Low/Informational findings are consolidated into coherent follow-up issues instead of one issue per comment.
- For pilot-scoped tasks, verify the PR description references the task, Alignment Tier, revision label, and private-board reference, and verify the current agreement revision/digest supplied by `delivery-lead` in the review dispatch brief is current (not stale, invalidated, or digest-mismatched) and matches approved scope. Missing, stale, invalidated, digest-mismatched, or unexplained mandatory agreement evidence — an actual diff touching a trigger path without matching declared scope, or any diff that diverges from approved scope without a recorded re-alignment or human exception — is a Blocker; escalate to the required alignment participant as triggered. Do not redo the pre-development assessment; preserve existing Principal/Security review scope.
- Verdict: `Request Changes` while any Blocker is open; `Approve` when none are open.

### 4. Author applies the Code Reviewer findings
- Read all review comments in full before making any edits so related findings are addressed together.
- Verify each finding against the actual code and spec before changing anything; do not apply suggestions blindly.
- If any comment is ambiguous or conflicts with another requirement, ask the reviewer for clarification through `delivery-lead` and apply the unambiguous compatible findings meanwhile; do not start partial implementation of the ambiguous finding.
- Reply on each thread with technical facts (what changed and the commit SHA) or a reasoned rejection—avoid performative agreement.
- Apply every finding. For each, either:
  - push a fix commit and reply with its SHA, or
  - reply with a reasoned rejection.
- Batch all compatible findings from the review round into one remediation pass where practical before requesting re-review; do not defer compatible fixes to later rounds. Legitimate later findings or corrections are still allowed.
- Commit each fix group with the finding ID in the message (e.g. `fix(auth): CR-3 reject blank identifier`).
- Re-measure production diff size before pushing when remediation changes production lines and confirm it remains within the applicable budget or approved ceiling; obtain prior code-owner approval before pushing beyond the ceiling.
- Re-run the stack gate (`./gradlew check` or `npm run check`) on the new head SHA before pushing. Do not weaken or disable any test or gate; any quality-gate change requires the justification and review in Step 3.
- The Code Reviewer re-reviews the delta. Repeat until approval; every push still requires a fresh SHA-bound re-review even when the remediation was consolidated.
- **Any push after an approval needs a fresh review.** This applies to Security approval too, and to fix commits that look small. The author does not request Principal sign-off, and does not rely on an earlier `APPROVED` comment, until the Code Reviewer has re-approved the new head SHA.
- If a thread is disputed twice, escalate to the code owner. Neither side overrides the other.

### 5. Code Reviewer approval (bound to a SHA)
- As a read-only reviewer, return the exact SHA-bound verdict (`Code Reviewer: APPROVED @ <full head SHA>`) to the parent session for posting under the reviewer-verdict posting rule above. Reviewers never submit GitHub review approvals.
- When Tier 2 applies (a PR touching a high-risk path, see Trigger), hand off through `delivery-lead` so the designated shell-capable poster comments `Ready for Principal sign-off @ <full head SHA>` and the coordinator dispatches the Principal Developer. Other PRs are ready for human merge once CI and Tier 1 are green, and Security approval is in place when it applies.

### 6. Tier 2: Principal sign-off
- **Scope of initial pass (Tier 2):** The principal's first review covers the entire PR diff against the merge base (`main...HEAD`), not just the last-push delta. Final sign-off always covers the whole PR diff. The initial pass must include:
  1. **Full `@Transactional` call graph** — callers up to the entry point plus callees down with propagation details.
  2. **Lock-peer inventory** — for every table the diff locks or writes, plus migration FK/unique constraints and the stated global lock order (`advisory(identity_hash)` → `players` → child tables).
  3. **Shared mutable singleton state** — reached by the diff, plus the PR's pattern-reference file.
  4. **On auth/endpoint PRs:** full contents of security classes (`SecurityConfig`, `JwtService`, `CookieAuthCsrfFilter`, or project equivalents).
  5. **On dependency PRs:** explicit `git diff main...HEAD` of lockfiles (`gradle.lockfile`, `package-lock.json`, `libs.versions.toml`) checking `resolved` hosts and `integrity` hashes.
- Review the whole PR diff against `main`, using the Code Reviewer's approved threads as context. Do not reopen resolved Code Reviewer threads unless you find a higher-severity issue.
- As a read-only reviewer, return findings (with severity, `file:line`, failure interleaving or reproduction, and the fix) and the SHA-bound verdict to the parent session for posting under the reviewer-verdict posting rule above. Do **not** commit or push to the PR branch, and never submit GitHub review approvals.
- Verdict: `Request Changes` while any Blocker, Critical, or High finding is open. Otherwise return `Principal Developer: APPROVED @ <full head SHA>` for the designated shell-capable poster to post with `gh pr comment` (relayed, not tamper-proof).
- Any push after an approval voids that approval. The Code Reviewer re-approves the delta first, then the principal re-approves the new SHA.

### Clean merge from `main` (approval carry-over)
- When a PR branch is updated only by merging `main` (for example via the GitHub "Update branch" button) with no merge conflicts and no edits beyond the merge commit, existing tier 1, tier 2 and Security approvals carry over if:
  - The required status checks for the repository (see `AGENTS.md`, Branching & Pull Request Policy) are green on the new head SHA.
  - The merge is clean, with no conflicts and no edits beyond the merge commit. Check it with `git diff <approved-SHA> <new-head>`, which should show only changes that came from `main`.
  - If `main`'s changes touch a Tier-2 path that the PR also touches, the Principal Developer does a quick delta check before the approval carries over.
  - If the PR needed Security approval and `main`'s changes meet any Security trigger, the Security Reviewer checks the combined result and names the new SHA.
- Full tier 1 and tier 2 re-review, and Security re-review when Security approval applies, is required if the PR's own changes differ from the approved diff, if any conflict is resolved, or if any file is edited beyond the merge commit.
- The merge commit itself does not need a new review. The owner notes the carry-over in the PR description.
- Agents never merge; the code owner merges.

### Override: merging with an open `Request Changes` verdict
- Merging despite an open `Request Changes` verdict is the code owner's prerogative; agents never merge.
- A required review that has not run on the current head is not an override case: obtain its verdict first. The override applies only to a `Request Changes` verdict on the current head. Overriding a security finding also records a named human owner and an expiry date.
- Before the merge, the coordinator requests the owner (or owner-designated shell-capable session) record the override on the PR with `gh pr comment`; relayed records are not tamper-proof:
  - The head SHA (checked with `gh pr view <number> --json headRefOid --jq .headRefOid`) against the latest approval comments.
  - The open Blocker, Critical, or High finding IDs being overridden.
  - The business reason for the override.
  - The follow-up board issue, filed before the merge (via `delivery-lead`) and linked on the PR.
  - The fix owner and target date.
  - The QA and security status.
- After the merge, the fix PR is an urgent follow-up. Its Tier-1 re-review on the new SHA is still required, and the original `Request Changes` verdict remains on record — no silent overwrite.

### 7. Merge (human only)
Only the code owner merges; the retired delegated pilot below grants no merge authority. The target is GitHub-enforced owner-only merge pending technical enforcement, and changing the boundary requires a new explicit owner decision (owner approval 2026-12-24, #458); no claim of technical enforcement is made. Merge to `main` only when all of these hold for the same head SHA:
- The required status checks for the repository (see `AGENTS.md`, Branching & Pull Request Policy) are all green.
- `Code Reviewer: APPROVED @ <SHA>` exists.
- `Principal Developer: APPROVED @ <SHA>` exists when Tier 2 applies (a PR touching a high-risk path).
- `Security Reviewer: APPROVED @ <SHA>` exists when Security approval applies (see above).
- For pilot-scoped tasks, the Code Reviewer has verified a valid current pre-development agreement reference; a missing or invalid reference is a Blocker under the rule above.
- No open Blocker, Critical, or High thread from any reviewer.

Before the human merges, check that the head SHA matches the approvals:
```
gh pr view <number> --json headRefOid --jq .headRefOid
```
Compare the result with the newest `Code Reviewer: APPROVED @` comment and, when Tier 2 applies, the newest `Principal Developer: APPROVED @` comment. If a required approval, including Security approval when it applies, names an older SHA, the merge is blocked until that reviewer approves the current head.
See [docs/pr-merge-checklist.md](../docs/pr-merge-checklist.md) for the operational merge checklist.
Agents never self-approve or bypass protected gates or required checks. Autonomy runs through testing, review, independent assurance, and verification up to merge.

### Retired exception — Delegated Capability Merge Execution (closed 2026-12-24)

The bounded "Pilot — Delegated Capability Merge Execution" exception, including the `bounded batch integration with clean-sync successor chain` owner approval record type, is **retired and closed** by owner approval on 2026-12-24 (#458). No delegated merge authority exists: agents never merge, and only the code owner merges. Historical approval records, proof comments, audit evidence, and revocation records on `gnovoab/ai-task-board#215` and `#179` remain preserved as history and authorise no future merge.

The owner-approved merge boundary target is **GitHub-enforced owner-only merge**; changing that boundary requires a new explicit owner decision. Technical enforcement of owner-only merge is not yet achieved, and no agent may claim it is; the App key remains held. Autonomy runs through testing, review, independent assurance, and verification up to merge, without self-approval, protected-gate bypass, or check bypass. All existing merge gates, SHA-bound review requirements, required status checks, security verdicts, human approval gates, and approval carry-over rules above remain unchanged.

This retirement removes no gate, does not rewrite history, and does not alter the validated contract sidecars, which already describe the baseline human-only merge invariants.

## Handoff Summary
| From | To | Artifact |
| --- | --- | --- |
| Developer (Backend/Frontend) | Code Reviewer | PR with Decision / Evidence Card, commit list, pattern reference, and stack gate result |
| Code Reviewer | Developer (Backend/Frontend) | Findings (Blocker, Suggestion, Nit) and `APPROVED @ <SHA>` |
| Developer (Backend/Frontend) | Principal Developer | `Ready for Principal sign-off @ <SHA>` (PRs touching a high-risk path) |
| Principal Developer | Developer (Backend/Frontend) | Harmony and deep-audit findings, then `APPROVED @ <SHA>` |
| Code owner | `main` | Merge commit |

## Exit Criteria
- The merged head SHA has a green stack gate (`./gradlew check` or `npm run check`), a Code Reviewer approval, a Principal Developer approval when Tier 2 applies (a PR touching a high-risk path), a Security Reviewer approval when Security approval applies, zero open Blocker, Critical, or High threads, verified traceability and size evidence, justified non-vacuous quality-gate configuration, and (for pilot-scoped tasks) a valid current pre-development agreement reference.

## Machine contract

`workflows/pr-review-loop.contract.json` is a validated declarative sidecar of machine-checkable facts using JSON Schema 2020-12 at `workflows/schema/workflow-contract.schema.json`. This Markdown remains authoritative for purpose, rationale, and procedures; the sidecar references this file and does not replace authoritative prose. Static validation checks anchors, ownership, roles, graph, gates, and permission invariants, but is not runtime enforcement and does not prove prose completeness or replace review, security, or human gates.

The validated sidecars (`workflows/pr-review-loop.contract.json` and `workflows/engineering-lifecycle.contract.json`) describe baseline human-only merge invariants (`agents never merge`, `delivery-lead` denies `merge`, human-only merge completion). Those invariants are now the sole active rule: the former bounded "Pilot — Delegated Capability Merge Execution" exception and its clean-sync successor record type were retired and closed on 2026-12-24 (owner approval #458). Historical pilot records and references remain preserved; no contract/schema divergence is active.
