# Context Lifecycle Safety Tools (Isolated)

Isolated implementation of the owner-approved smallest viable context-lifecycle
capability for issue #196. These files are **not** discovered automatically: the
plugin lives outside `.opencode/plugins/`, no shared-runtime configuration
references it, and no service reload or activation has occurred.

## Slice contents

- `contracts/core.mjs` — C0 pure shared contracts (typed result variants, exact
  session-identity comparison, event trust/dedup namespacing, gate decisions and
  rotation allow/stop shapes; no I/O, adapters or activation).
- `tests/contracts.test.mjs` — deterministic C0 contract tests including
  `controller/events.mjs` allowlist parity.
- `launcher/resolve-session.mjs` — read-only exact-session-ID resolver/attachment
  identity verification (refuses title-only lookup, no auto-attach mutation).
- `tests/launcher.test.mjs` — deterministic P0-4 resolver tests.
- `spike/spike-plugin.js` — sanitized reproducible S1 isolated spike plugin.
- `spike/README.md` — isolated spike method and sanitisation notes.
- `scripts/context-lifecycle/controller/`, `plugin/`, `tests/` controller
  primitives, isolated OpenCode V2 plugin, and deterministic safety tests are
  delivered in separate coherent slices (see repository PRs linked to #196).
- `docs/context-lifecycle/` — acceptance scenarios, E4 native-event validation,
  permission-hardening validation support, controls/limitations/rollback, and
  sanitized evidence.

## Verification

```sh
node --test scripts/context-lifecycle/tests/launcher.test.mjs
node --test scripts/context-lifecycle/tests/contracts.test.mjs
```

No network, shared-service, session, board, or configuration access is used by
these tests.

## Activation boundary

Live plugin enablement, persistent shared-runtime/global configuration, service
reload/restart, and operational rollout remain separately gated owner approvals
coordinated through the Platform Operator. No daemon, polling service, generic
orchestrator, or provider migration is introduced.
