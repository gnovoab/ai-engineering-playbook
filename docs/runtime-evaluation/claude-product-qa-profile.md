# Claude Product QA journey profile: design note

**Status:** design note (2026-12-20), design only. Nothing here is wired, activated or authorised. Tracks the stakeholder priority "establish an approved Product QA journey profile under equivalent independent acceptance standards" (recorded on PR #107 and board #235). The canonical role (`agents/04-verify/product-qa.md`) and skill (`skills/product/product-qa-journey-assurance.md`) are unchanged: the standard is identical across runtimes, only the tool mechanism differs.

## 1. Where Claude stands today (classification)

| Limit | Class | Evidence |
| --- | --- | --- |
| `product-qa` shim has `Read, Grep, Glob` only, so no journey can be executed | **Structural restriction** (deliberate fallback), not a runtime limitation | `adapters/claude/README.md` tools table; `.claude/agents/product-qa.md` |
| Reviewer Bash guard `.claude/hooks/ro-guard.py` is staged and not wired; `product-qa` is not in its guarded set | **Structural restriction** pending Security Review (L1 to L3) | README "Staged guard"; open mediums on `ai-task-board#227` |
| Preview access for protected deployments needs owner-side access or a project-wide bypass secret the owner declined | **Unavailable evidence** until a scoped mechanism exists | `claude-autonomy-gaps.md`, Product QA evidence row |
| Whether `--agent product-qa` as a main thread carries `agent_type` to the hook | **Unavailable evidence** (unprobed) | README staged-guard finding 5 |

None of these is a demonstrated runtime failure. They must not be scored as one in the comparative evaluation.

## 2. Design: smallest profile that keeps the standard

The profile is staged so each step is independently useful and reversible, and each needs exact-SHA Security Reviewer approval before wiring.

| Stage | Capability | Mechanism | Gate |
| --- | --- | --- | --- |
| **S1: V1 evidence review and reuse** | Retrieve own evidence (PR, exact-SHA tree, checks, comments) read-only, check engineering automation coverage, executed artefact, applicability and freshness | Add `product-qa` to the guarded set in `ro-guard.py`, add `Bash` to its shim, extend the allowlist only with read-only forms it needs (for example `gh run view`, `gh issue view`), keep `"onFailure": "block"`; update the shim text and the README tools row (both currently say there is no shell) and the validator | Security Review of L1 to L3 on the exact SHA; the security conditions in section 3; wiring by the owner or an explicitly authorised session (the authoring session's permissions deny edits to `.claude/**` and `agents/**`) |
| **S2: V2 and V3 on a local non-production stack** | Execute browser and API journeys, async and failure/recovery scenarios against a stack that runs on the owner's machine with synthetic data only (for the casino: test and simulated funds only, per the #163 boundary) | A single fixed-argv launcher, for example `scripts/product-qa/run-journey.sh <journey-id>`, that runs the project's existing engineering automation against a base URL taken from a committed non-production allowlist; the guard gains a new branch that allows only that launcher (everything it executes is untrusted repository code) and read-only observation; no secrets, no production hosts, no deployment | Security Review of launcher and guard; QA Engineer confirms the automation to reuse; Product QA catalogue entry per journey |
| **S3: remote preview (V2/V3 on deployed non-production)** | Same journeys against a deployed preview | A preview-scoped, time-bound, revocable access mechanism that cannot open production (the owner declined the project-wide bypass secret) | Depends on the remote UAT decision (#222) and the environment owner; not started here |

S2 needs no cloud access and no new credential, so it is the earliest route to real Claude-run Product QA evidence for the casino and other containerised projects. S3 is deliberately last because its blocker is an owner decision, not engineering.

## 3. Equivalence to OpenCode and acceptance of the profile itself

Same canonical role and skill, same evidence binding and freshness fields, same refusal rules (no production, secret, administrative, real-money, destructive or PII-bearing action), same reporting format. The profile may be called equivalent only when:

1. Guard tests pass: commands outside the allowlist, production hosts, control characters, non-canonical quoting and `agent_type`-less calls: the expected outcome is that guarded roles are denied and an `agent_type`-less main-thread call is passed through as unguarded, recorded as a known limit; hook failure blocks (tested, not assumed).
2. A synthetic journey on a throwaway project produces a bound evidence record (journey ID, SHA or digest, environment, level, data class, executor role, result, limitations) with no secrets.
3. A deliberately stale or mismatched artefact is rejected as stale, not accepted.
4. Independent Security Reviewer approval on the exact head SHA, as for the existing guards.

Failures at these steps are classified as operational failures or runtime limitations only with evidence; otherwise they remain structural or Unavailable.

## 3a. Security conditions (Security Reviewer advisory, 2026-12-20, design only)

Advisory verdict: `Security Reviewer (advisory, design only): ACCEPTABLE WITH CONDITIONS @ 917f294afe3da84ea7a79bff787e74f4d8a20e6d`. This is not an approval to wire. The conditions below must be evidenced, each with regression tests, before wiring.

**S1 (read-only evidence review)**

- `ro-guard.py` needs parity with `bash-guard.py` before `product-qa` joins the guarded set: raw command must equal its canonical form; `-R` and `--repo` limited to `gnovoab/*`; secret-path filtering (a token such as `<sha>:.env` currently passes); allowlist growth limited to read-only forms with no `--log` or `--log-failed`, and `gh run download`, `gh run rerun` and `gh api` stay denied. `gh issue view` returns untrusted text (prompt-injection surface) and must be restricted by repository.
- Probe `agent_type` for `product-qa` specifically, as a main thread and as a subagent, and test a nested-repository or non-launcher start where project settings are not loaded.
- Test that a missing, crashing or slow hook blocks.
- Every role with Bash widens the existing 0-approval `main` exposure if the guard fails; S1 is not a reduction of it. Activation needs the separately gated L4 control or a recorded, expiring risk acceptance.
- S1 can ride the pending L1 to L3 review only if the reviewed SHA already contains the guarded-set entry, shim change, extended allowlist, parity fixes and tests; otherwise it needs its own review.

**S2 (launcher), separate Security Review**

- The owner starts the local stack; the launcher only runs tests against it. If anything starts the stack through Docker, the daemon runs outside the sandbox and a bind mount of `$HOME` is a full escape.
- Place the launcher and its allowlist under a path implementer roles cannot edit, or pin them in the validator; call it by its generated absolute path.
- Run from a clean worktree at the exact SHA and refuse a dirty tree; stay sandboxed with no unsandboxed retry; clear the environment (no `GH_TOKEN`, cloud or provider variables); no dependency fetch at run time except from a lockfile.
- Base URL: IP-literal loopback only (`127.0.0.1` or `::1` plus a fixed port), exact scheme, host and port match on the parsed URL, redirects off or checked per hop, browser-level interception aborting any off-allowlist request; the validator rejects any non-loopback allowlist entry.
- Journey id: `^[a-z0-9][a-z0-9-]{0,63}$`, looked up in the committed catalogue, never used to build a path, no extra argv.
- Casino: before running, assert the stack reports a non-production profile with a simulated wallet and provider; refuse if any live-key pattern is present; synthetic accounts only; check evidence output for PII and secrets.

## 4. Boundaries and ownership

- This note adds a design only. Wiring `.claude/settings.json` hooks, editing `.claude/agents/product-qa.md` and any `agents/**` change are owner-executed or need an explicitly authorised session; the authoring session's permissions deny them.
- Product QA verdicts stay advisory acceptance evidence, never a merge gate and never a substitute for SHA-bound review or QA Engineer ownership.
- Board record of the claim goes through `task-coordinator` (interim OpenCode mirroring until a runtime-neutral path exists).
- Proportionality: no new checklist or tracker; the existing activation path and README staged-guard section are the readiness record.

## 5. Next smallest actions

1. Security Reviewer scope decision: confirm that S1 can ride the pending L1 to L3 review rather than a separate one.
2. Probe `agent_type` under `--agent product-qa` (read-only, synthetic repo, no credentials).
3. QA Engineer identifies the existing automation the S2 launcher would run for the first casino journey (selection of the journey is the Product QA catalogue's job, not this note's).
