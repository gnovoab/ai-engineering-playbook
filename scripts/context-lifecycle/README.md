# Context Lifecycle Safety Tools (Isolated)

Isolated implementation of the owner-approved smallest viable context-lifecycle
capability for issue #196. These files are **not** discovered automatically:
the plugin lives outside `.opencode/plugins/`, no shared-runtime configuration
references it, and no service reload or activation has occurred.

## Contents

- `controller/context-lifecycle.mjs` — dependency-free controller primitives:
  bounded compaction result, idempotent checkpoint delivery, failed-compaction
  containment, exclusive ownership fencing, interrupted-transition
  reconciliation, native event gate, and rollback plan.
- `plugin/` — isolated OpenCode V2 plugin prototype using only the demonstrated
  `compaction` session hook and public event subscription. Default mode is
  `observe` (no mutation); `contain` mode is explicit and isolated-only.
- `tests/` — deterministic Node tests (`node --test`) covering S2–S5, P0
  incident recovery, E4 event safety, and rollback. No network, shared service,
  session, or configuration access.

## Verified vs procedural controls

Technically enforced in the isolated code: passing a bounded deterministic
compaction result without a provider call; idempotent checkpoint message IDs;
native conflict rejection on cross-session reuse; event-ID deduplication and
allowlist; exact session-ID resolution checks.

Procedural controls retained: proactive threshold rotation (not implemented),
context-aware dispatch bounds, durable checkpoint authoring, ownership rotation
gate execution, background continuity verification, external event authority
checks, rollback execution, and effective-runtime verification. Complete
proactive dispatch enforcement and safe automatic threshold rotation are not
claimed. See `docs/context-lifecycle/` for acceptance scenarios, E4 validation,
limitations, and activation approvals.

## Isolated test command

```sh
node --test scripts/context-lifecycle/tests/context-lifecycle.test.mjs
```

## Activation boundary

Live plugin enablement, persistent shared-runtime/global configuration,
service reload/restart, and operational rollout remain separately gated owner
approvals coordinated through the Platform Operator. No daemon, polling
service, generic orchestrator, or provider migration is introduced.
