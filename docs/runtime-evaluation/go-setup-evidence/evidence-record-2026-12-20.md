# GO-SETUP evaluation record — 2026-12-20

Recorded 2026-12-20T10:05Z. Evidence labels follow `docs/metrics.md`.

## Environment verified (Verified)

- Provider: OpenCode Go, base URL `https://opencode.ai/inference/go/anthropic`.
- Model: `deepseek-v4.1-flash`; test verified all aliases and subagent pin:
  `ANTHROPIC_MODEL`, `ANTHROPIC_DEFAULT_SONNET_MODEL`, `ANTHROPIC_DEFAULT_OPUS_MODEL`,
  `ANTHROPIC_DEFAULT_HAIKU_MODEL`, `CLAUDE_CODE_SUBAGENT_MODEL`.
- Authentication: `ANTHROPIC_AUTH_TOKEN` present; launcher reads existing Keychain service
  `opencode-go-claude-code` at runtime without storing or printing credentials.
- Permissions: Accept Edits (`permissions.defaultMode: acceptEdits`) and
  `sandbox.autoAllowBashIfSandboxed: true`; canonical deny rules, network allowlist,
  `allowUnsandboxedCommands: false` preserved.
- Routine sandboxed operations: `ls`, `git status`, and a non-allowlisted Python command
  executed without approval prompts.
- Specialist delegation: canonical `code-reviewer` reviewed `fixtures/hello.js` read-only;
  completed 5.435 s, 8,836 tokens, 1 tool use, no approval prompt.

## Launchers and console (Verified offline tests; live free-OpenRouter smoke Verified; Go gateway model-list preflight pending)

- `bin/claude-eval`: persistent fail-closed Go launcher; Keychain credential at launch;
  rejects route env vars, model/fallback/settings/permission overrides and bypass flags;
  merges canonical framework settings + Accept Edits + sandbox auto-allow + eval status line.
  `bin/test-claude-eval.sh`: all behavioural tests passed.
- `bin/claude-openrouter-free`: free-only OpenRouter launcher pinned to `z-ai/glm-5.3:free`;
  uses existing `sk-or-*` environment credential; rejects overrides/bypass; unsets original
  key env vars; no paid fallback. `bin/test-claude-openrouter-free.sh`: all tests passed.
- Live free-OpenRouter validation: `bin/claude-openrouter-free -p 'Reply with exactly: FREE OK'
  --output-format json --max-turns 1` succeeded with result `FREE OK`, canonical model
  `z-ai/glm-5.3:free`; duration 19,813 ms, TTFT 19,807 ms, input 13,203 tokens,
  cache-read 1,408, output 4. OpenRouter published pricing confirms prompt `0` and
  completion `0`; free daily quota response reports `used: 1`, `limit: 1000`, `remaining: 999`.
- Console: eval status line renders model, session, elapsed time, context %, total tokens,
  git branch/changes/PR/CI, provider quota/reset times, and specialist activity. Fixed agent
  activity timeout (script 2.5 s -> 4.5 s; ccstatusline 3 s -> 5.5 s) because
  `claude agents --json` measured ~2.7 s; now renders `Agents: 0` instead of `Agents: n/a`.
  Quota custom-command timeout raised 4 s -> 5 s.

## Initial performance measurements

- 2026-12-20T01:58Z Go print test (`evidence/go-print-test.json`, model `deepseek-v4.1-flash`):
  duration 1,763 ms, TTFT 1,761 ms, input tokens 11,597, cache-read tokens 768,
  output tokens 8, context window 1,000,000, stop reason `end_turn`.
- 2026-12-20T~09:49Z canonical `code-reviewer` subagent via GO-SETUP:
  duration 5.435 s, 8,836 tokens, 1 tool use, result returned without approval prompt.
- 2026-12-20T03:03Z observed Go quota snapshot (`.state/quota-opencode-go.json`):
  `Go 5h 0% ↻2h47m | wk 33% ↻20h56m | mo 4% ↻30d15h`.
- 2026-12-20T10:04Z `claude agents --json` startup latency measured: 2.7 s.
