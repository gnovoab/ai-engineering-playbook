# ADR-0007: Consolidated platform architecture

- **ID / Title:** `ADR-0007` — Consolidated platform architecture
- **Status:** `accepted`
- **Date:** 2026-12-19
- **Owner:** Human code owner

## Context

The human code owner accepted the native-first three-layer platform architecture on 2026-12-19 with mandatory corrections D1–D8, recorded on the consolidated tracking issue [gnovoab/ai-task-board#178](https://github.com/gnovoab/ai-task-board/issues/178). The framework freeze is lifted only for the explicitly authorised scope on that issue; all other framework changes remain frozen pending separate authorisation. This ADR records the canonical architecture decision for that scope and is delivered with the human handbook and canonical pointers in one documentation PR.

The accepted architecture builds on existing framework governance and preserves prior accepted decisions and completed work: [ADR-0003](0003-task-management-option-d-governance.md), [ADR-0004](0004-suspend-task-board-web-evolution.md), [ADR-0005](0005-governance-prevention-g1-g6.md), [ADR-0006](0006-pre-development-alignment-ceremony.md) (inactive, unchanged), and merged PRs [#57](https://github.com/gnovoab/ai-engineering-playbook/pull/57), [#58](https://github.com/gnovoab/ai-engineering-playbook/pull/58), [#59](https://github.com/gnovoab/ai-engineering-playbook/pull/59), [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60), [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61), and [#62](https://github.com/gnovoab/ai-engineering-playbook/pull/62). #172 remains Done; #173 remains Blocked; #149 remains unchanged; Packages 4–5 remain unauthorised; ADR-0006 remains inactive.

This ADR records **documented target contracts**. Runtime-enforced capabilities and current implementation state are distinguished explicitly: documenting a contract does not implement a runtime helper, automatic recovery, agent isolation, or a rename (the `platform-operator` native ID migration was completed separately after acceptance; see D4). Any persistent runtime change requires one separate consolidated owner approval coordinated through TOOLING.

## Decision

### D1 — Accepted native-first three-layer architecture

Adopt three layers without replacing the existing platform or adding infrastructure:

1. **FRAMEWORK (governance and canonical architecture):** `gnovoa-ai-space` / `ai-engineering-playbook` holds the tool-agnostic playbook, canonical roles, skills, workflows, adapters, validators, policies, and ADRs.
2. **TOOLING (Platform Operator and runtime):** a global on-demand operational role owns runtime, configuration, providers, quotas, plugins, diagnostics, and session management. It retains the visible identity `TOOLING`; the current native agent ID is `platform-operator` (migrated from the decision-time `tooling-coordinator`; see D4 implementation status).
3. **Project and station coordinators plus specialists:** each workspace scope uses its coordinator as the single human entry point and existing specialist roles through one-level delegation.

Mandatory corrections and preserved boundaries:

- No platform replacement, master orchestrator, custom speculative helpers, plugins, brokers, monitoring, provider migration, or new runtime infrastructure.
- Preserve the custom tool-agnostic playbook, native coordinators, one-level delegation, `task-coordinator` as sole board operator, GitHub Projects (`gnovoab/ai-task-board`), SHA-bound independent review, security/quality gates, and human merge/release/risk authority.
- Preserve existing runtime, configuration, permissions, model routing, and active sessions; this ADR makes no runtime or configuration change.
- Preserve #172 Done, #173 Blocked, #149 unchanged, Packages 4–5 unauthorised, and ADR-0006 inactive.

### D2 — Canonical workspace structure

The canonical workspace layout is:

```text
ai-engineering-playbook/
  projects/
    .keep
    online-casino/
    task-board-web/
    job-radar/
  stations/
    .keep
    medium-writing/
    cv-writing/
    game-studio/
```

- `projects/` holds software-engineering workspace repositories; `stations/` holds non-engineering/personal station repositories.
- Every project and station is an **independent repository**. The parent framework tracks only canonical directory markers (`projects/.keep`, `stations/.keep`), never workspace contents.
- The external `Development/stations` architecture is superseded; no separate external stations root is used.
- Existing workspaces, repositories, and content are preserved: do not relocate, recreate, or overwrite them.
- Unused workspaces are not created until human owner onboarding. `projects/job-radar` and `stations/game-studio` are documented canonical names only until onboarded.
- Verified existing state at decision time: `projects/online-casino` and `projects/task-board-web` are independent repositories; `stations/medium-writing` is an independent repository; `stations/cv-writing` is an existing empty workspace marker directory. No external `Development/stations` directory exists.
- Canonical marker/ignore/manifest/validator alignment to `projects/.keep` and `stations/.keep` was delivered by PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60), merged by the human code owner; this documentation ADR records the canonical workspace contract and does not itself apply marker, ignore, manifest, or validator changes.

### D3 — Coordinator lifecycle

- Autonomous coordinator lifecycle management remains the architectural target, not the current implementation.
- Manual parent-coordinator recovery from a durable checkpoint is the interim safety limitation defined by Package 2 (PR #58), not a permanent model.
- Preserve Package 2 restrictions unchanged until a safe replacement is separately validated and approved: one bounded specialist re-dispatch after verifying inactivity/completion, manual parent resume, provider/quota suspension without loops, hard-stop escalation, existing-evidence checkpoints, and no duplicate or unauthorised mutations.
- Native-first remains mandatory. Introduce a minimal continuity mechanism only if verified gaps justify it; do not implement a custom helper, broker, database, or new storage now.
- Do not claim automatic coordinator recovery, autonomous lifecycle management, or automatic title/identity repair is implemented.

### D4 — Authority, Platform Operator, and canonical native agent ID

- **Exclusive coordinator authority:** Project, station, and framework coordinators are the exclusive coordinators for their assigned workspace scope. Generic `build`, `general`, or orchestrator fallback is prohibited; specialists do not gain orchestration authority. One-level delegation remains mandatory.
- **Platform Operator:** A global operational role distinct from project/station coordinators, retaining visible identity `TOOLING`. It owns runtime/tooling operations, never takes over project/station delivery or their authority, and remains on demand. Current native agent ID: `platform-operator` (global agent file, `mode: primary`, subagent permission allowlist restricted to `implementer`/`reviewer`; migrated from decision-time `tooling-coordinator`).
- **Canonical native agent ID `platform-operator` compatibility assessment (decision-time record):** At acceptance, `platform-operator` was the desired canonical native agent ID contract, and the rename was **not performed** then. The decision-time ID `tooling-coordinator` remained in use pending a safe migration because it was bound to the protected TOOLING session binding history and `agent-switched` events, the global agent file and permissions, references/configuration, session/title mappings, and validation.
- **Migration requirements and implementation status:** The migration to `platform-operator` was subsequently completed and verified under explicit owner authorisation: `tooling-coordinator.md` was removed, the global agent file is `platform-operator`, the visible identity `TOOLING` is preserved, and the current TOOLING session runs agent `platform-operator`. The decision-time compatibility requirements remain the standard for any future identity change: preserve existing session history and visible identity, prove permission parity and independent review, migrate references/config/session-title mappings, validate discovery and permissions, provide backup and rollback, and obtain explicit human owner approval. Documentation-only closure or an unsafe rename is prohibited.

### D5 — Security target

- Prioritize the verified reviewer permission discrepancy as the narrow runtime correction: project `code-reviewer`, `principal-developer`, and `security-reviewer` deny `edit`, and — following merged PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61) and post-merge effective-config runtime verification — also deny `shell`, while `enterprise-reviewer` and the global `reviewer` deny both `edit` and `shell`. The merged correction preserved existing `edit` deny and all enterprise/global restrictions; coordination with TOOLING used the normal PR/review path, with effective-config verification, source ownership, backup/rollback, denied-operation and read-only capability validation, no drift, and no active-session disruption.
- Broader default-deny is a staged target: validate it error-free without breaking legitimate workflows, with the target contract clearly distinguished from current implementation state.
- No broader permission change, unrestricted approval, gate weakening, or active-session disruption is authorised by this ADR.

### D6 — Native authorised coordinator communication protocol

Cross-coordinator communication uses only supported native session prompt/API surfaces; no broker, plugin, or custom messaging helper is added.

- **Allowlist and verification:** Permit messaging only between approved coordinator identities/targets; verify the exact session ID, workspace, and agent before sending.
- **Structured envelope:** Include sender, purpose, task/PR/decision/condition reference, urgency, requested action, scope, and idempotency/condition ID.
- **Delivery control:** Use bounded retries and idempotency, suppress duplicates and loops, and remain quota-aware.
- **Authority preservation:** Do not use routine human relay. The receiver's authority, approval gates, and workspace boundaries remain unchanged; never bypass approvals or mutate another workspace.
- **Evidence and safety:** Record consequential messages in existing authoritative evidence; fail safe to the human owner/TOOLING; include no secrets or PII.
- **Current state:** This is a target protocol using existing native capabilities; no new communication mechanism is implemented or claimed.

### D7 — Context, compaction, and session lifecycle

- Use native summary compaction defaults unless a provider-specific benefit and portability are verified; no cache warming, new telemetry, or artificial workloads.
- Preserve multi-day quota measurement and distinguish provider-reported quota, metered/subscription cost, cache, output, reasoning, specialist, recovery, and outcome evidence. Do not claim precise attribution from overlapping sessions.
- Apply context-efficiency practices: load only the active role, relevant skill/workflow, and scoped files; link detailed evidence instead of restating it; avoid duplicating policies across shims and docs.
- Target minimal successor context around 500–1,500 tokens (a guideline, not a hard limit).
- Session rotation triggers and safety gate: never rotate on idle time alone; before rotation verify the parent and all children are inactive/completed, no pending input, permissions, or approvals exist, authoritative board/PR state is checked, coordinator identity is certain, and a durable checkpoint is present.
- Documented targets remain separate from implemented runtime helpers.

### D8 — Canonical human handbook

- Entry point: [`docs/human/README.md`](../human/README.md), linked from the root [README.md](../../README.md).
- Supporting docs are created only where useful; reuse existing tutorials, metrics guidance, decision records, registries, and checklists rather than duplicating them.
- The handbook is concise, uses placeholders instead of secrets/PII/private board issue or session IDs, and distinguishes target contracts from current runtime-enforced capabilities.

### Workspace and agent isolation contract

- **Workspace classes:** framework root (`ai-engineering-playbook` / `gnovoa-ai-space`); project repositories under `projects/`; station repositories under `stations/`. Each workspace is an independent repository; the framework parent tracks only canonical directory markers.
- **Explicit configuration inheritance:** OpenCode configuration resolves global then project (`.opencode` profile) with explicit overrides; inheritance must be explicit and intentional, not accidental permission widening.
- **Default-deny target:** staged default-deny for tools and subagents is the target, validated without breaking legitimate workflows; permissions are not hard policy guarantees.
- **Permissions versus hard policies:** runtime permissions are scoped technical controls; human gates, merge/release/risk authority, SHA-bound review, board ownership, and gate preservation remain mandatory procedural policies regardless of permissions.
- **External directory restriction:** restrict out-of-workspace access to explicit, least-privilege cases and validate before widening; do not use broad approvals.
- **Reviewer read-only enforcement:** all four reviewers deny `edit`; `enterprise-reviewer` and global `reviewer` deny `shell`; the three project reviewers deny `shell` as in D5 (merged in PR #61 and runtime-verified). No reviewer may commit, merge, or submit GitHub approvals. Additional read-only reviewer profiles added later are recorded in [`adapters/README.md`](../../adapters/README.md); no runtime-verification claim is made for later profiles without separate evidence.
- **Coordinator/subagent allowlists:** coordinators and subagents receive only verified allowlisted targets (for example Platform Operator subagents limited to `implementer`/`reviewer`); no generic fallback or broad delegation.
- **Gate protection:** never weaken, skip, or broadly approve gates, permissions, reviews, or human authority to make automation work.
- **Runtime change authority:** any persistent runtime, configuration, or permission change requires one consolidated explicit owner approval coordinated through TOOLING with verification, backup, rollback, and no active-session disruption.

### Current implementation state and enforcement

The following remain **documented target contracts**, not claimed runtime capabilities:

- Automatic canonical title assignment, title restoration on resume/recovery/rotation, and the autonomous coordinator lifecycle helper.
- Default-deny runtime isolation and external-directory restriction beyond existing configuration.
- Native authorised cross-coordinator communication mechanism.
- Automatic parent-coordinator recovery; Package 2 manual resume applies.

Delivered and verified since acceptance:

- The Platform Operator native agent ID migration to `platform-operator` (visible identity `TOOLING`) is complete; `tooling-coordinator` is the historical decision-time ID. The current TOOLING session runs agent `platform-operator`.
- Canonical marker/ignore/manifest/validator alignment to `projects/.keep` and `stations/.keep` was delivered by PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60), merged by the human code owner; this ADR and handbook record the canonical contract without themselves applying those changes.
- Project reviewer `shell` deny correction (D5) was delivered by PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61), merged by the human code owner, and its effective runtime configuration was verified after post-merge sync on `40c5157386b23afeb05edc927cbc5f26f8ee7a30` without session disruption. Existing `edit` deny and enterprise/global reviewer restrictions are preserved.
- Consolidated tracking issue [#178](https://github.com/gnovoab/ai-task-board/issues/178) is closed; this ADR and handbook were delivered by merged PR [#62](https://github.com/gnovoab/ai-engineering-playbook/pull/62).

Enforcement of this ADR is procedural through canonical role/workflow instructions, independent review, existing validators/CI, and human governance. Runtime mechanisms require separate owner-approved changes; do not claim implementation merely because it is documented.

## Acceptance criteria and validation

- Corrected accepted ADR-0007 exists and covers D1–D8, the workspace/agent isolation contract, Platform Operator and `platform-operator` compatibility assessment, and target-versus-current-state distinction.
- `docs/human/README.md` exists, is linked from `README.md`, and covers the authority model, canonical workspace map, canonical labels/title contract, communication, identity/resume, context/compaction/quota, recovery, security, common tasks, and existing documentation links.
- `AGENTS.md`, `README.md`, and `agents/meta/project-coordinator.md` contain concise canonical pointers and workspace/authority guidance without duplicating detailed procedures or adding runtime changes.
- Changed files are limited to the five authorised files; validation passes: `bash -n scripts/*.sh`, `./scripts/validate-agents.sh`, `./scripts/validate-workflows.sh`, `./scripts/validate-framework.sh`, and `npx --yes markdownlint-cli2@0.24.2 "**/*.md" "#node_modules"`.
- Existing gates, roles, permissions, runtime configuration, active sessions, #172/#173/#149 status, Packages 4–5, and ADR-0006 state are preserved.

## Risks and limitations

- Documentation does not enforce runtime behavior; target contracts may be misread as implemented unless the target/current distinction is maintained.
- Default-deny isolation, automatic identity/title handling, and native cross-coordinator messaging helpers remain pending separate runtime validation and owner approval; project reviewer `shell` deny was merged in PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61) and its effective runtime configuration was verified after post-merge sync on `40c5157386b23afeb05edc927cbc5f26f8ee7a30`.
- Native APIs and session behavior can change; future runtime work must verify behavior rather than assume this ADR.
- Workspace marker/validator alignment was delivered by PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60), merged by the human code owner; onboarding of `projects/job-radar`/`stations/game-studio` remains separate owner action.
- Manual parent recovery remains the interim limitation and may require human resume after interruption.
- No new telemetry, cache warming, provider migration, or artificial workload is introduced; measurement uses existing evidence with attribution limits.

## Alternatives considered

- **Platform replacement or master orchestrator:** rejected; would discard the custom tool-agnostic playbook, native coordinators, and existing governance.
- **Generic `build`/`general`/orchestrator fallback:** rejected; violates exclusive coordinator authority and blurs project/station boundaries.
- **Custom broker, plugin, identity helper, or new storage:** rejected; speculative infrastructure without a verified gap.
- **Unsafe decision-time `tooling-coordinator` to `platform-operator` rename:** rejected at acceptance as an unreviewed migration because it would risk protected session history, permissions, and visible identity; the migration was later completed safely under explicit owner authorisation with parity and runtime verification.
- **External `Development/stations` layout:** superseded; canonical workspace layout lives under the framework root with independent repositories.
- **Status quo on reviewer shell permissions and broad approvals:** rejected; target read-only enforcement is least privilege.

## Consequences

- Establishes one canonical architecture and handbook reference while preserving the existing playbook, coordinators, board operations, review gates, and human authority.
- Makes current runtime gaps and target contracts explicit, reducing the risk of claiming unimplemented automation.
- Keeps the five-file documentation change reversible by reverting this PR; no data migration, directory move, or runtime state change.
- Remaining runtime changes (title/lifecycle helper, automatic recovery, default-deny isolation, native cross-coordinator messaging helper) require separate approved work; the `platform-operator` migration is complete, marker alignment (PR #60) is merged, and project reviewer shell deny (PR #61) is merged with post-merge effective-config runtime verification.

## Links

- Consolidated tracking issue: [gnovoab/ai-task-board#178](https://github.com/gnovoab/ai-task-board/issues/178) (Done/closed). ADR PR: [#62](https://github.com/gnovoab/ai-engineering-playbook/pull/62) (merged); marker/validator alignment PR [#60](https://github.com/gnovoab/ai-engineering-playbook/pull/60) and reviewer shell deny PR [#61](https://github.com/gnovoab/ai-engineering-playbook/pull/61) (merged).
- Related completed or blocked records: [#172](https://github.com/gnovoab/ai-task-board/issues/172) (Done), [#173](https://github.com/gnovoab/ai-task-board/issues/173) (Blocked), [#149](https://github.com/gnovoab/ai-task-board/issues/149) (unchanged); PRs [#57](https://github.com/gnovoab/ai-engineering-playbook/pull/57), [#58](https://github.com/gnovoab/ai-engineering-playbook/pull/58), [#59](https://github.com/gnovoab/ai-engineering-playbook/pull/59).
- Related ADRs: [ADR-0003](0003-task-management-option-d-governance.md), [ADR-0004](0004-suspend-task-board-web-evolution.md), [ADR-0005](0005-governance-prevention-g1-g6.md), [ADR-0006](0006-pre-development-alignment-ceremony.md).
- Canonical handbook: [`docs/human/README.md`](../human/README.md). Decision policy/template: [`docs/decisions/README.md`](README.md) and [`docs/decisions/0000-template.md`](0000-template.md).
- Existing operational docs: [`docs/opencode-tutorial.md`](../opencode-tutorial.md), [`docs/using-agents-tutorial.md`](../using-agents-tutorial.md), [`docs/metrics.md`](../metrics.md), [`docs/pr-merge-checklist.md`](../pr-merge-checklist.md), and [`docs/project-registry.md`](../project-registry.md).

## Addendum — 2026-12-19: second native runtime (Claude Code)

Clarification only; no decision above changes. Tracking: [gnovoab/ai-task-board#216](https://github.com/gnovoab/ai-task-board/issues/216).

- **Runtime neutrality:** D1/D4 define roles and authority, not a vendor. The Platform Operator (`TOOLING`) is a global runtime role that is **not permanently OpenCode-specific**. Amended 2026-12-19 (owner-approved): the canonical, runtime-neutral definition is [`agents/meta/platform-operator.md`](../../agents/meta/platform-operator.md), reconciled from the existing OpenCode global `platform-operator` definition. During the runtime evaluation each runtime has its own Platform Operator that operates only its own runtime; there is no cross-runtime messaging, supervision or operation. The Claude native shim is `.claude/agents/platform-operator.md` (`Read, Grep, Glob, Bash`, no edit tools; never dispatchable by `project-coordinator`); OpenCode and Cursor keep their global native definitions outside the repository, so `validate-agents.sh` exempts global roles from repository shim parity there. Persistent configuration changes still need one consolidated owner approval.
- **Same contract, native controls:** Claude Code shims in `.claude/agents/` map D4/D5 onto `tools` allowlists, an `Agent(...)` allowlist for the coordinator, and `.claude/settings.json`; see [`adapters/claude/README.md`](../../adapters/claude/README.md). Differences from OpenCode are documented there and are not a weaker contract: reviewers have no shell at all until a guarded profile receives formal Security Reviewer approval.
- **Ownership and transfer:** one coordinator owns a scope at a time. FRAMEWORK, CASINO and TOOLING stay on OpenCode; no delivery scope moves to Claude Code without prior validation and explicit owner approval. *(Superseded 2026-12-21: the runtime posture in the preceding sentence is replaced by the 2026-12-21 addendum below; the rest of this bullet stands.)* No merge or push-to-main authority is delegated to the Claude runtime. This is an authority statement, not a technical inability: Claude Bash-capable roles keep pattern denies only (defence in depth), and technical prevention of merge needs the separately gated read-only credential and merge restriction (L4). Push to `main` is already blocked server-side by branch protection, and the Claude coordinator launch stays disabled by `.claude/activation` until a reviewed change enables it. *(Superseded 2026-12-26: the `.claude/activation` interlock is removed; see the 2026-12-26 addendum below. The rest of this bullet and the authority and L4 limits stand.)*

## Addendum — 2026-12-20: runtime-independent GitHub credential containment requirement

Every runtime must reach the same security outcomes for shell-capable roles that hold or can reach the owner's existing GitHub authentication: (1) no role can merge, push, delete, change settings or rewrite credentials unless a separately authorised bounded delegation applies; (2) command access is role-specific, least-privilege and technically enforced, not only instructed; (3) shell composition, argument injection, alternative execution paths, configuration overrides and indirect credential access are covered; (4) enforcement is demonstrated by positive and negative behavioural tests and independent Security Reviewer and Principal Developer assurance; (5) residual limits are stated, with no claim of complete containment while the credential stays reachable by the same operating-system user. No identical mechanism is prescribed: Claude Code uses a settings-level argument allowlist hook (`.claude/hooks/bash-guard.py`); OpenCode and Cursor choose their own native mechanisms and are not assumed sufficient merely because they are established.

**Guard scope limit (PR #92 remediation):** the Claude Bash guard matches only `project-coordinator`, `task-coordinator` and `platform-operator` by `agent_type`, and its raw command must equal the canonical `shlex.join(argv)` form so shell safety does not depend on the runtime applying `updatedInput`. `project-coordinator` can still reach merge and the GitHub credential by delegating to unguarded roles (`devops-cicd`, `backend-developer`, `project-scaffolder` and others). The guard therefore does not close the PR #88 Medium for `project-coordinator`; closing it requires the separately gated L4 control (narrowed credential plus merge restriction), tracked in the PR #92 consolidated follow-up issue `gnovoab/ai-task-board#227`, with no accepted risk recorded. Residual open Mediums stay documented there: if the runtime ignores `updatedInput`, raw canonical commands remain shell-inert but the git hardening rewrite (`-c` settings and the `--no-textconv`/`--no-ext-diff` flags) does not apply; secret-path basenames are refused for read forms (`show`/`log`/`diff`/`ls-tree`/`cat-file`), while arbitrary blob-hash or history content discovery (`git show <blob-hash>`, history diffs/logs by object) is not fully filterable; allowed writes permitted by the hook without a prompt and public-repository comments as an unlisted disclosure channel are stated limits in [`adapters/claude/README.md`](../../adapters/claude/README.md). The operator launcher `scripts/claude-operator.sh` deep-merges its overlay so the wired `PreToolUse` Bash guard survives alongside `Notification` and the status line; `validate-agents.sh` asserts both hook events remain.

## Addendum — 2026-12-21: runtime posture (supersedes the 2026-12-19 posture sentence only)

Owner-approved record of current fact and direction. Tracking: [gnovoab/ai-task-board#266](https://github.com/gnovoab/ai-task-board/issues/266). No decision D1–D8 changes, and no other part of the 2026-12-19 or 2026-12-20 addenda changes.

- **Superseded text:** the 2026-12-19 sentence "FRAMEWORK, CASINO and TOOLING stay on OpenCode; no delivery scope moves to Claude Code without prior validation and explicit owner approval." It is retained above, marked superseded, for history.
- **Current fact:** the CASINO UAT stream has been coordinated by the Claude runtime since 2026-12-20 under Option A (supervised, owner-merged); the Football lane remains on OpenCode ([gnovoab/ai-task-board#254](https://github.com/gnovoab/ai-task-board/issues/254)); FRAMEWORK and TOOLING sessions exist on Claude but no scope has moved to them.
- **Source:** owner statement (2026-12-21, on #266), with the activation enabled by PR [#113](https://github.com/gnovoab/ai-engineering-playbook/pull/113) (merged 2026-12-20) and the Option A owner decision recorded in [`docs/runtime-evaluation/claude-activation-path.md`](../runtime-evaluation/claude-activation-path.md); activation boundary in [`adapters/claude/README.md`](../../adapters/claude/README.md).
- **Conflicting earlier record:** an owner comment on [gnovoab/ai-task-board#216](https://github.com/gnovoab/ai-task-board/issues/216) (2026-12-20 13:06Z) designated OpenCode as temporary operational primary with Claude activation disabled; PR #113 later that day enabled activation under Option A. This addendum records the posture after PR #113 and supersedes the posture sentence only.
- **Unchanged limits:** no agent on any runtime has merge or push authority; the owner performs every merge. The L4 control (narrowed credential plus merge restriction, [gnovoab/ai-task-board#227](https://github.com/gnovoab/ai-task-board/issues/227)) is still open. Option B is required before any unattended Claude use; Option A covers supervised use only. The `.claude/activation` interlock and its rollback to `coordinator=disabled` are unchanged. *(Superseded 2026-12-26: the `.claude/activation` interlock is removed; the replacement stop procedure is in the 2026-12-26 addendum below. The other limits stand.)*
- **Owner direction (not a decision to switch):** *(Superseded 2026-12-24: see the 2026-12-24 addendum below; no primary-runtime designation applies and the limit on moving further scope to Claude stands.)* Claude is likely to become the primary runtime. OpenCode stays installed as a fallback until switch criteria are met. Those criteria are a pending set to be defined by research item [gnovoab/ai-task-board#267](https://github.com/gnovoab/ai-task-board/issues/267) (held, not started). Until then no further scope moves to Claude without explicit owner approval.
- **Not claimed:** FRAMEWORK or TOOLING are not primary on Claude; runtime validation is not complete; L4 is not closed; no unattended operation is authorised.

**2026-12-24 note:** the "Owner direction" bullet above is superseded by the 2026-12-24 addendum below; no primary-runtime designation applies, and the remaining limits in this addendum stand.

## Addendum — 2026-12-24: permanent support for both runtimes (supersedes the 2026-12-21 owner-direction bullet)

Owner clarification recorded 2026-12-24 in [gnovoab/ai-task-board#228](https://github.com/gnovoab/ai-task-board/issues/228#issuecomment-8042209425) (comment 8042209425, recorded by ASESOR; see also owner strategic correction [comment 8042271675](https://github.com/gnovoab/ai-task-board/issues/228#issuecomment-8042271675)), matching SF-REQ-11.09 as amended in the [requirements baseline](../software-factory-requirements-baseline.md). No decision D1–D8 changes.

- **Superseded:** the 2026-12-21 bullet "Owner direction (not a decision to switch)": Claude is likely to become the primary runtime, with OpenCode as fallback until switch criteria are met. It is retained above, marked superseded, for history.
- **Direction:** both runtimes are permanently supported; workload is allocated by capacity, cost, capability and priority; no single primary runtime is required.
- **Unchanged:** no further scope moves to Claude without explicit owner approval; runtimes stay independent, with no cross-runtime communication or orchestration (SF-REQ-11.07, SF-REQ-22.04); all other limits in earlier addenda stand.

## Addendum — 2026-12-26: Claude machine-wide overlay, replacement stop procedure and supervised use limit

Clarification of current runtime controls; no decision D1–D8 changes. Tracking: [gnovoab/ai-task-board#260](https://github.com/gnovoab/ai-task-board/issues/260) and [gnovoab/ai-task-board#216](https://github.com/gnovoab/ai-task-board/issues/216).

- **Removed interlock:** `.claude/activation` and its `coordinator=disabled` rollback are removed and are not read by any launcher. The 2026-12-19 and 2026-12-21 addendum references to that switch are superseded for the stop mechanism only; the supervised-use and authority limits stand.
- **Replacement stop procedure:** to stop or roll back the Claude runtime, the owner stops active Claude sessions and removes or restores the installed `~/.claude/settings.json` overlay from the pre-activation backup (and restores any approved repository settings change if needed). New launches through `scripts/claude-operator.sh`, `scripts/claude-provider.sh` and `scripts/coordinate.sh --cli claude` refuse to start while the installed overlay is missing or invalid; `scripts/doctor.sh` reports `overlay.installed` `FAIL`; repository settings validation rejects relative control-path duplicates. This is not a technical kill switch for already-running or direct sessions, which the owner stops directly.
- **Machine-wide overlay scope:** the overlay generated from `adapters/claude/machine-settings.json` and installed at `~/.claude/settings.json` applies to every Claude session on the machine, including unrelated projects; it is not folder-scoped. It carries only denies and fail-closed switches: credential, command and agent denies (including `general-purpose`, `Explore` and `Plan`), `permissions.disableBypassPermissionsMode: disable`, fail-closed sandbox (`enabled: true`, `failIfUnavailable: true`, `allowUnsandboxedCommands: false`), filesystem `denyWrite`/`denyRead`, root-anchored absolute `Edit(...)` denies and sandbox `denyWrite` for the running folder's control files, and protection of `~/.claude/settings.json`. It carries no network allowlist, default mode, auto-allow or other permissive settings; those stay in repository `.claude/settings.json`.
- **Narrower alternative considered:** omit the machine-wide `~/.claude/settings.json` overlay and rely on repository `.claude/settings.json` plus launch-time `--settings` generated from it. This would avoid affecting unrelated projects, but direct `claude` sessions (including direct in-folder sessions) would bypass the rendered settings and overlay checks, the installed-overlay `FAIL` report and launch refusal would no longer apply, and `~/.claude/settings.json` would lose its self-protection. The available user-level settings layer is machine-wide and managed settings are deferred for later evaluation, so the overlay is retained and restricted to denies and fail-closed switches.
- **Supervised use and delegation/credential limit:** the Claude runtime remains restricted to supervised Option A use only; no merge or push-to-main authority is delegated and the owner performs every merge. Option A reuses the owner's existing login, so merge/push capability is limited only by pattern denies and the sandbox, not technically. L4 credential containment and merge restriction ([gnovoab/ai-task-board#227](https://github.com/gnovoab/ai-task-board/issues/227)) remains open, and Option B (separate free credential) is required before any unattended Claude use.

## Supersession

- Supersedes: none.
- Superseded by: none.
