# Claude Code lifecycle evidence (preliminary)

Evidence labels follow [docs/metrics.md](../metrics.md): Verified, Proxy, Unavailable. This record is **preliminary validation from an isolated scratch test, not production acceptance**. Observed 2026-12-19 on Claude Code CLI 2.1.353 with the smallest model, in a throwaway directory, with no credentials and no paid usage. Session identifiers and local paths are deliberately omitted.

| Outcome | Result | Label |
| --- | --- | --- |
| Durable checkpoint | The agent wrote a checkpoint file (scope, epoch, code word, next action) that persisted on disk | Verified (one run) |
| Compaction hooks | `PreCompact`, `SessionStart` (source `compact`) and `PostCompact` fire in that order and can inject the checkpoint | Verified (one run) |
| Context after compaction | The resumed session answered the code word, scope and epoch correctly | Verified (one run) |
| Safe rotation | A brand-new session with no history recovered scope, epoch and next action only from the checkpoint injected at session start and declined to act at a different epoch | Verified as model behaviour, not technical enforcement |
| Resume by title | Works only from the project directory that created the session | Verified limitation |
| Resume by session id | Works from a different directory | Verified |
| Fork | `--fork-session` continues with context | Verified |
| Usage signal | `stream-json` output carries five-hour and seven-day utilisation with reset times at no cost; `claude -p "/usage"` returned identical parseable output on four consecutive runs | Verified (provider-reported utilisation) |
| Quota-exhaustion recovery | Not induced; detection path is the rate-limit status event, recovery is checkpoint then resume after reset | Unavailable |
| Interrupted child-result reconciliation | Not exercised | Unavailable |
| Exclusive ownership enforcement | Procedural only (epoch in the checkpoint, honoured by the model); no technical lock | Verified, weak |
| Long-running delivery without owner intervention | No wake mechanism; not tested | Unavailable |

Remaining P0 tests: interrupted child-result reconciliation, ownership enforcement against a stale epoch, quota-exhaustion recovery, and long-running delivery across compaction.
