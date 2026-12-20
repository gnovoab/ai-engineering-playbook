# GO-SETUP evaluation artefacts and evidence (archived 2026-12-20)

These are **sanitised, non-canonical prototype artefacts and evidence** recovered from the isolated temporary evaluation workspace used by GO-SETUP on 2026-12-20. They are preserved here so temporary workspace loss does not destroy the evidence or traceability of the evaluation. They are **not** permanent framework authorities, implementations or operational dependencies.

## Status and provenance

- **Evaluation context:** Claude Code through OpenCode Go (`deepseek-v4.1-flash`) and free OpenRouter (`z-ai/glm-5.3:free`), isolated workspace outside the framework root, temporary path omitted.
- **Evidence labels:** Verified / Proxy / Unavailable per [metrics](../../metrics.md). Connectivity smoke tests are not engineering capability, independent security assurance, permanent integration or operational acceptance.
- **Sanitisation:** no credentials, tokens, private keys, session identifiers or PII are included. Dummy credential values used by the offline test scripts are constructed at runtime rather than stored as literal key-shaped strings. User-local absolute path values in the archived prototype scripts and console/config snapshots have been replaced with the non-executable placeholders `<EVAL_WORKSPACE_ROOT>` and `<FRAMEWORK_ROOT>` for provenance-only retention; the archive is not operational configuration and its snapshots are not runnable canonical scripts.
- **Authority:** see [multi-provider execution proposal](../../software-factory-multi-provider-execution-proposal.md), [incident and efficiency record](../framework-quota-incident-2026-12-20.md), `docs/software-factory-requirements-baseline.md` (SF-REQ-26/27) and [GO-SETUP #224](https://github.com/gnovoab/ai-task-board/issues/224). Canonical implementation must evolve existing framework launcher/profile/settings/status-line authorities (PR #93/#94 etc.), not copy these prototypes as parallel implementations.

## Archived files

- `evidence-record-2026-12-20.md` — sanitised measurement and verification record (connectivity, quota, timing, launcher/console notes).
- `prototype-claude-eval.sh` — fail-closed OpenCode Go Keychain launcher prototype.
- `prototype-claude-openrouter-free.sh` — free-only OpenRouter launcher prototype pinned to `z-ai/glm-5.3:free`.
- `prototype-test-claude-eval.sh` and `prototype-test-claude-openrouter-free.sh` — offline behavioural tests (stubs; no real credential/network/model call). They reference original workspace-relative paths (`bin/...`) and are archived as evidence rather than canonical test entry points. In `prototype-test-claude-eval.sh` the workspace path assertion was weakened from an exact original temporary-workspace path match to `^PWD:/.*` because the original workspace path was removed during sanitisation; the archived test is therefore not runnable canonical verification.
- `prototype-statusline.sh`, `prototype-provider-quota.mjs`, `prototype-provider-quota.sh`, `prototype-agent-activity.mjs`, `prototype-agent-activity.sh`, `prototype-ccstatusline-settings.json`, `prototype-claude-settings-local.json` — console/quota/activity prototype and configuration snapshots; the agent-activity timeout was raised from 2.5 s to 4.5 s after `claude agents --json` measured ~2.7 s.
- `fixture-hello.js` — harmless fixture used for the canonical specialist-delegation smoke test.
- `SHA256SUMS` — SHA-256 digests of the archived files in this directory.

## Scope limitations

The archive contains no evidence of representative engineering capability, independent security assurance, quota-exhaustion recovery tests, dual-runtime restoration verification or Product QA/operational acceptance. Those remain outstanding activities recorded in the proposal and #224.
