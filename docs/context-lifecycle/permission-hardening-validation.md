# Permission Hardening Validation Support (#203)

Read-only/isolated validation plan and findings supporting the canonical
implementation dispatched to `playbook-curator` under #203. **No shared runtime
configuration, permissions, plugin, credential, or service state was changed.**

Docs-slice dependency: paths under `scripts/context-lifecycle/` referenced in the
related acceptance/E4 documents are delivered by code slices #70–#74; merge #70–#74
before docs slices #75/#76.

## Current effective facts (read-only inspection)

- **Inspection basis:** read-only inspection on 2026-12-19 against prior framework
  base `origin/main` `71abf6a80fc51826238f80c58bdb3eef8638e4b5`. PR #69 (#203)
  merged into `origin/main` at
  `688b4d4dbe54c779a357973f1c53039957b9be77` on 2026-12-19T16:29:13Z. The facts
  below are retained as historical evidence of that prior inspected base
  `71abf6a8`, not a statement about current `origin/main` or live runtime;
  current-main permission facts are superseded by merged PR #69/#203 (`688b4d4`).
- Repo `opencode.json` and project `.opencode/agents/*.md` were inspected without
  mutation at that base. `product-manager`, `delivery-manager`, and `product-qa`
  shims had **no permission rules** at inspected base `71abf6a8`; their
  non-coordinating boundaries were instruction-only. Effective policy therefore
  inherited the OpenCode V2 base policy (broad `*` allow plus `.env` ask defaults),
  i.e., allow-all practical permissions. This historical snapshot of prior base
  `71abf6a8` is superseded for current `origin/main` (`688b4d4d`) by merged PR
  #69/#203 (`688b4d4dbe54c779a357973f1c53039957b9be77`).
- The four reviewer roles (`code-reviewer`, `security-reviewer`,
  `principal-developer`, `enterprise-reviewer`) deny `edit:*` and `shell:*` in
  project shims; global `reviewer` also denies `edit:*`/`shell:*`; global
  `platform-operator` denies `subagent:*` except allowlisted `implementer` and
  `reviewer`. No global `permissions`/`policies` override was present in inspected
  `~/.config/opencode/opencode.json`.
- V2 semantics observed from current docs: rules are ordered with last match
  winning; agent rules append after global rules (not a subset); any `deny` on any
  checked resource denies the operation; otherwise any `ask` asks; if no rule
  matches, default is ask—but every agent starts with base `* allow` plus `.env`
  asks. `external_directory` defaults to allow (prompt-free) unless narrowed.
- Policies (`tool.use` etc.) are binary hard-deny after permissions/saved approvals
  and only tighten; saved "allow always" approvals never override configured deny/
  policy. Shell runs with host filesystem/process/network authority; scanner-based
  directory inference is best effort. Plugins are not sandboxed by policies.
- Read-only runtime session metadata check showed existing coordinator sessions
  (`FRAMEWORK`, `CASINO`) with no session-scoped permission overrides and current
  Platform Operator session with empty array; no runtime change was made.

## Validation plan (isolated only)

Run in a throwaway HOME/workspace/config/DB/port using a local isolated OpenCode
server; never reuse shared service, production credentials, or active sessions.
For each target role (`product-manager`, `delivery-manager`, `product-qa`) and
control roles (reviewer, coordinator, platform-operator):

1. **Allow/deny matrix:** verify allowed read/discovery/planning flows work; verify
   denied `edit`/`shell`/`subagent` etc. fail closed with the configured reason.
   Negative cases must cover `write`, `patch`, `edit`, `write` external paths,
   multi-file patch, and direct tool calls—not just one path.
2. **Alternative tool / bypass routes:** exercise alternative tools and paths:
   `write`/`patch`/`edit`; MCP tool actions `<server>_<tool>`; Code Mode `execute`
   nested tools; `webfetch`/`websearch`; `skill`; `question`; `generate_image`;
   plugin-added tools; shell scanner edge cases (compound commands, pipes, `cd`,
   `eval`/dynamic evaluation, interpreters/scripts, aliases, env vars, absolute
   binaries, path traversal/symlinks, external directories). Note permissions are
   scoped technical controls, not a sandbox; scanner failures must not silently
   become allow.
3. **Product QA controlled non-production capability:** verify legitimate evidence
   collection/customer-journey verification works only through controlled local/
   non-production harness commands and scoped access; verify board mutation,
   publication, deployment, admin, secret access, and production actions are denied
   or unavailable. Preserve #197 guidance: no blanket shell deny for Product QA,
   but narrow justified shell capabilities with least privilege.
4. **Environment isolation / least-privilege credentials:** separate temp HOME,
   workspace, config, service port, database, and synthetic/non-production fixtures
   only; ensure no GitHub/board/product-production credentials or inherited secrets
   are present in role shell/MCP environment; no network/cloud/prod access; verify
   `external_directory` boundary denies expected out-of-workspace paths.
5. **Effective-runtime verification:** before any separately approved shared config
   change, back up affected config; after change verify resolved agent rules via
   effective runtime/session inspection, run denied-operation probes, and confirm
   no active-session/CASINO disruption. Until then this validation remains isolated
   script/plan evidence only.
6. **Rollback:** preserve backup paths and original rule sets; disable/revert only
   the changed config on approval; verify effective rules restored and denied/
   allowed probes match pre-change; no session deletion, board mutation, permission
   widening, or service restart without separate approval.

## Findings and residual risks

- Instruction-only boundaries on new roles are not enforceable permission controls;
  canonical profile implementation should add explicit deny policies and tests.
- Blanket shell/network exposure remains a bypass surface if a role retains shell or
  MCP tools; rely on narrow allowlists, credential absence, isolated environment,
  and hard policies together—permissions alone are not sufficient.
- `external_directory` default-allow must be explicitly addressed for these roles.
- Alternate tool paths (write/patch, MCP, Code Mode nested execute, shell
  interpreters) must be tested, not just `edit`/`shell` happy paths.
- No shared runtime change, restart, activation, or credential change is performed
  or authorized by this support document.
