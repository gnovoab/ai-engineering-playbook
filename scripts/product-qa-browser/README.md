# Product QA browser POC — hardened review candidate

**STATUS: UNREVIEWED / INACTIVE.** Independent Security assessment is required before any
execution or activation (including the Chrome `--no-sandbox` effective-isolation assessment).
Nothing here is registered in OpenCode, Claude, Cursor or any runtime; no permissions,
credentials, spend, configuration or board state were changed.

## Preservation

- Original partial POC preserved as a non-importable archive at
  `poc/qa-browser-core.poc-20261224T1643Z.txt` (sha256
  `28a3b3fea0ff3f570a25267ec786506aba97c740e2365e7363d39849ff19b7d0`).
- `qa-browser-core.mjs` is the hardened review candidate (same fixed-vocabulary design plus
  the changes below).

## Deliverables

| Path | Purpose |
| --- | --- |
| `qa-browser-core.mjs` | Hardened browser core: CDP-over-pipe, single origin `https://127.0.0.1:14280`, seatbelt profile, fixed vocabulary, mutation default-deny, redaction, evidence manifest. |
| `qa-browser-cli.mjs` | Runtime-neutral CLI executor: `run --scenario <file\|->` and `artifact --repo <path> --container <name> --save`. Validates/starts fail-closed; no runtime registration. |
| `qa-browser-mcp.mjs` | Minimal stdio MCP server exposing `qa_run_scenario` and `qa_artifact_record` (newline JSON-RPC 2.0; no registration/config change). |
| `lib/run-scenario.mjs` | Validated scenario runner shared by CLI/MCP; validates before constructing a browser session; bounded timeout and close on failure. |
| `lib/artifact-record.mjs` | Read-only git HEAD + container image digest record using fixed argument arrays (no shell). |
| `lib/keychain-verification.mjs` | Static Chrome-flag/profile checks + non-Chrome macOS seatbelt probe using a synthetic fixture under the ephemeral run dir (no real personal Keychain read, no shell). |
| `lib/mcp-handler.mjs` | Injectable MCP tool-call handler; returns `isError: true` when a scenario returns `ok:false` with redacted error context. |
| `tests/*.test.mjs` | Positive/negative deterministic tests (`node --test tests/*.test.mjs`; 24 tests, all pass). |
| `SECURITY-REVIEW.md` | Security review package: threat boundary, findings, Keychain incident evidence, required independent assessment, residual risks. |
| `evidence/keychain-verification-20261224.json` | Keychain non-interaction verification result (synthetic fixture only; no credential values, no personal paths). |
| `evidence/artifact-*.json` | Read-only running git SHA / container image digest record (generated locally). |
| `evidence/test-results-20261224.txt` | Captured test run. |

## Hardening changes vs original POC

- Removed global `--ignore-certificate-errors`; local self-signed certificate requires an explicit
  SPKI SHA-256 pin (`--ignore-certificate-errors-spki-list=<pin>`), validated at construction.
  Without a pin Chrome will not trust the local certificate (fail-closed).
- State-changing API methods (`POST/PUT/PATCH/DELETE`) are refused unless `allowMutations` is
  explicitly requested and a structured session-level mutation authorization exists;
  `Fetch.requestPaused` also blocks every non-safe method (including UI/JS-initiated writes)
  without active session authorization and records blocked attempt reason. Preflight validation
  runs before any browser process starts. UI click/fill can still mutate a synthetic application
  only when session authorization is active; that remains a review item.
- Seatbelt profile is deny-default with explicit allowed system/Chrome/root read paths,
  Chrome-app process execution (plus fixed probe binaries in tests), IPC/mach/sysctl allowances,
  and run-temp read/write; no `(allow default)`, no system-temp write allowance, no
  unix-socket `network-bind`; home read/write denied.
- Evidence redaction extended: Authorization/Proxy-Authorization remainder, Basic/Bearer/Digest,
  cookies, data/blob URLs, secret key=value, JWT, URL path secret segments and long hex values
  redacted in API/console/read/error fields; cookie values remain redacted; screenshot masking
  covers inputs/select/contenteditable and marked elements (best-effort).
- Evidence directory must be an absolute real 0700 directory (no symlinks/relative path);
  evidence manifest written per run (`qa-run-<id>.manifest.json`) with result SHA-256,
  screenshot SHA-256 hashes and sandbox profile hash; atomic fail-closed 0600 writes; write
  failure throws after cleanup.
- Removed shared system-temp `com.google.Chrome.*` cleanup (could delete another running Chrome
  instance's temp dirs); only this run's ephemeral directory is removed. Chrome temp needs under
  the narrowed profile require controlled verification before activation.
- Exported pure validators/builders for deterministic tests; archived original POC is a `.txt`
  non-importable file (mode 644).

## Usage (do not activate until Security review)

```sh
# tests (no Chrome launched)
node --test tests/*.test.mjs

# CLI invalid/fail-closed checks (no Chrome launched for invalid input)
node qa-browser-cli.mjs run --scenario /path/to/scenario.json [--allow-mutations] [--spki-sha256 <base64>]
node qa-browser-cli.mjs artifact --repo /path/to/repo --container <name> --save

# stdio MCP (manual evaluation only; not registered anywhere)
node qa-browser-mcp.mjs
```

Evidence is written only under `evidence/`; screenshot names must match
`^[a-z0-9][a-z0-9-]{0,39}$`; scenario limits are 80 steps / 120s / 8000-char reads / 4000-char
API bodies / 5000ms wait / 15000ms waitFor.

## Executor availability

The runtime-neutral CLI/stdio-MCP executor addresses the Product QA executor-unavailability
requirement (self-contained runs, fail-closed validation, bounded timeouts, durable evidence,
no unpublished state). **Registration** in any runtime (including Claude's Read/Grep/Glob-only
environment) requires the normal reviewed route and is not performed here.

## Remaining blockers (owner/Security decisions)

1. Independent Security assessment before any execution/activation, explicitly covering Chrome
   `--no-sandbox` effective isolation under the outer seatbelt.
2. Full-Chrome Keychain non-interaction verification (unified-log capture during a controlled
   run) after review authorises a run; current verification is static + non-Chrome seatbelt probe.
3. Product QA separate identity/access and controlled synthetic environment approval
   (#458 R4 / #480 dependencies); no Product QA acceptance claim.
4. Local certificate SPKI pin value source/approval and scenario mutation authorisation policy.
