# Claude Product QA journey profile: design note

**Status:** proposal (2026-12-20), design only. Nothing here is wired, activated or authorised. Tracks the stakeholder priority "establish an approved Product QA journey profile under equivalent independent acceptance standards" (recorded on PR #107 and board #235). The canonical role (`agents/04-verify/product-qa.md`) and skill (`skills/product/product-qa-journey-assurance.md`) are unchanged: the standard is identical across runtimes, only the tool mechanism differs.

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
| **S1: V1 evidence review and reuse** | Retrieve own evidence (PR, exact-SHA tree, checks, comments) read-only, check engineering automation coverage, executed artefact, applicability and freshness | Add `product-qa` to the guarded set in `ro-guard.py`, add `Bash` to its shim, extend the allowlist only with read-only forms it needs (for example `gh run view`, `gh issue view`), keep `"onFailure": "block"` | Security Review of L1 to L3 on the exact SHA; probe of `agent_type` under `--agent`; wiring by the owner or an explicitly authorised session (this session cannot edit `.claude/**` or `agents/**`) |
| **S2: V2 and V3 on a local non-production stack** | Execute browser and API journeys, async and failure/recovery scenarios against a stack that runs on the owner's machine with synthetic data only (for the casino: test and simulated funds only, per the #163 boundary) | A single fixed-argv launcher, for example `scripts/product-qa/run-journey.sh <journey-id>`, that runs the project's existing engineering automation against a base URL taken from a committed non-production allowlist; the guard allows only that launcher and read-only observation; no secrets, no production hosts, no deployment | Security Review of launcher and guard; QA Engineer confirms the automation to reuse; Product QA catalogue entry per journey |
| **S3: remote preview (V2/V3 on deployed non-production)** | Same journeys against a deployed preview | A preview-scoped, time-bound, revocable access mechanism that cannot open production (the owner declined the project-wide bypass secret) | Depends on the remote UAT decision (#222) and the environment owner; not started here |

S2 needs no cloud access and no new credential, so it is the earliest route to real Claude-run Product QA evidence for the casino and other containerised projects. S3 is deliberately last because its blocker is an owner decision, not engineering.

## 3. Equivalence to OpenCode and acceptance of the profile itself

Same canonical role and skill, same evidence binding and freshness fields, same refusal rules (no production, secret, administrative, real-money, destructive or PII-bearing action), same reporting format. The profile may be called equivalent only when:

1. Guard tests pass: commands outside the allowlist, production hosts, control characters, non-canonical quoting and `agent_type`-less calls are denied or documented as unguarded; hook failure blocks (tested, not assumed).
2. A synthetic journey on a throwaway project produces a bound evidence record (journey ID, SHA or digest, environment, level, data class, executor role, result, limitations) with no secrets.
3. A deliberately stale or mismatched artefact is rejected as stale, not accepted.
4. Independent Security Reviewer approval on the exact head SHA, as for the existing guards.

Failures at these steps are classified as operational failures or runtime limitations only with evidence; otherwise they remain structural or Unavailable.

## 4. Boundaries and ownership

- This note adds a design only. Wiring `.claude/settings.json` hooks, editing `.claude/agents/product-qa.md` and any `agents/**` change are owner-executed or need an explicitly authorised session; this session's permissions deny them.
- Product QA verdicts stay advisory acceptance evidence, never a merge gate and never a substitute for SHA-bound review or QA Engineer ownership.
- Board record of the claim goes through `task-coordinator` (interim OpenCode mirroring until a runtime-neutral path exists).
- Proportionality: no new checklist or tracker; the existing activation path and README staged-guard section are the readiness record.

## 5. Next smallest actions

1. Security Reviewer scope decision: confirm that S1 can ride the pending L1 to L3 review rather than a separate one.
2. Probe `agent_type` under `--agent product-qa` (read-only, synthetic repo, no credentials).
3. QA Engineer identifies the existing automation the S2 launcher would run for the first casino journey (selection of the journey is the Product QA catalogue's job, not this note's).
