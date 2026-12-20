# Isolated S1 Capability Spike Artifact

`spike-plugin.js` is the sanitized plugin loaded by the isolated OpenCode 2.6.4
spike for issue #196. It is preserved for reproducibility and is **not** live
activated or discoverable from `.opencode/plugins/`.

The isolated spike used a temporary HOME/config/DB/workspace and a private server
port; the shared background service, active sessions, config, and repository
checkout were untouched. The plugin logs only synthetic event metadata to the
`SPIKE_LOG` path; no credentials, prompts, or personal data are recorded.

| Proven capability | Recording reference |
| --- | --- |
| Compaction hook returns bounded summary and skips provider call | `docs/context-lifecycle/evidence/s1-capability-spike-2026-12-19.json` |
| Server-side event subscription (compaction/inbox/archive/execution events) | same evidence record |
| Same message ID idempotency and cross-session conflict | same evidence record |
| `resume:false` inbox item, archive flag, successor identity preservation | same evidence record |
| Unsafe proactive veto paths (`experimental.step`, `tool.execute.before`) not claimed | same evidence record |

Never issue `/compact` as a probe on a session with pending input: the spike
observed that it delivered pending input and triggered model execution.
