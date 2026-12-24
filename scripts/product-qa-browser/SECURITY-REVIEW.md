# Security Review Package — Product QA browser POC (PQ-EXEC-2026-12-24)

**Status:** UNREVIEWED, INACTIVE, not registered in any runtime. Independent Security review
has **not** yet been completed; this document is the request/evidence package. No runtime
configuration, permission, credential, spending, security-exception or activation change was
made. Deterministic tests, executor code and documentation are engineering evidence only, not
Product QA acceptance.

## 1. Scope and planned Product QA outcome

- Origin: single local synthetic origin `https://127.0.0.1:14280` only.
- Fixed browser vocabulary: open/wait/waitFor/exists/read/click/fill/press, same-origin API,
  cookie metadata, network/console summaries, redacted screenshots in one evidence folder.
- No browser shell, repository write, Docker socket or arbitrary network API.
- Executor: CLI and stdio MCP (runtime-neutral), fail-closed, self-contained runs, bounded
  timeouts, durable evidence, no runtime registration performed.
- Future Product QA outcome (not claimed): autonomous, independent Product QA across OpenCode
  and Claude covering positive and negative user journeys including authorised state-changing
  operations against an isolated local synthetic environment. Read-only browser connectivity is
  only an intermediate milestone.

## 2. Independent Security review — required explicit determinations

All items remain **OPEN — pending independent Security Reviewer verdict on the exact PR head**.
No self-approval and no activation before satisfied.

| # | Review item | Required determination | Current controls/evidence | Residual / not proven |
| --- | --- | --- | --- | --- |
| IS-1 | Effective browser isolation (`--no-sandbox`) | Decide whether the deny-default outer `/usr/bin/sandbox-exec` profile over the whole Chrome process tree is effective with Chrome's renderer sandbox disabled (nested seatbelt refused), or require VM/separate OS user/container. | Profile is `(deny default)` (no `(allow default)`): explicit read allowances for root directory `/`, `/System`, `/usr`, `/bin`, `/sbin`, `/Library`, Chrome app bundle, dyld/timezone/system config/dev paths and run temp; explicit process-exec only for Chrome app bundle (plus fixed test probes); process-fork, mach-lookup, mach-task-name, ipc-posix-shm, sysctl-read; writes only run dir + `/dev/null`; home read/write denied; network deny with single outbound `localhost:14280`; no network-bind/inbound. Non-Chrome seatbelt probes prove home read/write denial, run-dir read/write allowance, synthetic Keychain denial. | Renderer compromise is not contained by Chrome's own sandbox; seatbelt is host-lane, not VM/account boundary. Real Chrome execution not yet performed; controlled run must confirm Chrome works under the narrower profile (system-temp write was removed) or approve a narrowly scoped per-run temp allowance. |
| IS-2 | Keychain non-interaction | Confirm hardened implementation cannot access/modify personal Keychain or personal Chrome profile; determine whether earlier incident attribution is sufficient and what controlled Chrome unified-log verification is required. | `--use-mock-keychain`, `--password-store=basic`, isolated `--user-data-dir` and HOME/TMPDIR; home read deny; Keychain path absent from Chrome args. Verification uses a synthetic fixture under a separate ephemeral dir (no real personal Keychain read), fixed argv without shell, and seatbelt probe denying synthetic Keychain read/write. | Hardened Chrome itself not yet launched; full unified-log check for zero `SecKeychain*` calls and no personal Chrome profile use remains required before execution. |
| IS-3 | Credential exposure | Confirm no personal/Product QA credentials are read, logged or written; approve executor environment handling and separate identity/access prerequisites (`#458` R4 / `#480`). | Browser env scrubbed to `HOME`, `TMPDIR`, `PATH`, `LANG`, `TZ`; artifact record uses fixed read-only git/docker args with sanitized environment (no host API keys/tokens; `GIT_OPTIONAL_LOCKS=0`, `GIT_CONFIG_NOSYSTEM=1`, `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_TERMINAL_PROMPT=0`); evidence redacts sensitive keys/tokens/secrets/cookies; no input values stored; CLI/MCP never print env. | Executor Node process inherits caller environment needed for PATH/docker host; it does not expose env in outputs. Product QA identity/credential access remains blocked on `#458`/`#480`. |
| IS-4 | Network boundaries | Confirm single-origin allowlist, no LAN/Internet/DNS/exfil path from browser, and no Docker socket exposure to browser. | Deny-default + `(deny network*)` with single `(allow network-outbound (remote ip "localhost:14280"))`; no network-bind/inbound; CDP Fetch interception permits only `https://127.0.0.1:14280` + data/blob/about and records blocked requests; CDP over pipe, no TCP debugging port; Docker/git only in separate executor artifact module, not browser. | No live egress test yet (requires approved controlled Chrome run); static profile and Fetch handler tests cover configured boundary. |
| IS-5 | Mutation authorisation | Confirm default-deny state-changing API methods, structured session-level authorization, UI/JS-initiated write blocking, and synthetic-environment-only scope. | Preflight rejects mutation methods unless `allowMutations`; core requires structured `createMutationAuthorization`/`validateMutationAuthorization` session object; `Fetch.requestPaused` blocks every non-safe method (`POST/PUT/PATCH/DELETE` etc.) unless session `mutationsActive` is true, recording `method`/`url`/`reason` (`mutation-not-authorized` or `origin-not-allowed`); negative tests cover UI/JS Fetch POST default-deny and trusted session allow; evidence records `allowMutations`/`mutationAuthorized`. | Caller still explicitly requests `allowMutations` (CLI/MCP) before session authorization exists; no Product QA scenario authorisation workflow; UI click/fill risk remains and requires Security approval; no live state-changing run performed. |
| IS-6 | Certificate validation | Confirm scoped SPKI pin (`--ignore-certificate-errors-spki-list`) is acceptable for local self-signed stack, how pin is sourced/rotated, and no global ignore flag. | Global `--ignore-certificate-errors` removed; `spkiSha256` validated as base64 SHA-256; pin only emitted when supplied; no pin means Chrome will not trust local self-signed cert (fail-closed). | Pin value source/rotation not yet approved; certificate hostname/IP assumptions for `127.0.0.1:14280` need review. |
| IS-7 | Evidence confidentiality and integrity | Confirm redaction adequacy, screenshot masking scope, evidence directory/file permissions, fail-closed writes, retention and hash manifests. | Extended redaction for Authorization/Proxy-Authorization remainder, Basic/Bearer/Digest, cookies, data/blob URLs, JWT, secret key=value, URL path secret-like segments; cookie values redacted; screenshot masking covers input/textarea/select/contenteditable/data-sensitive/redact; evidence dir must be absolute real 0700 directory (no symlink, relative path refused); atomic temp/rename writes with 0600 validation; failure to write result/manifest throws fail-closed while still cleaning up; manifest hashes result/screenshots/profile; executor errors redacted. | Redaction remains best-effort (not DLP); screenshot canvas/Shadow DOM etc not covered; evidence retention/ownership policy not yet approved; rejection tests cover directory/write failures. |

## 3. Keychain incident evidence — established vs not established

**Established facts**
- Earlier macOS unified-log capture recorded Google Chrome PIDs from FRAMEWORK prototype tests
  invoking `SecKeychainAddCallback` (PID 5520 at 16:38:04Z; PIDs 7179/7532/8111/8209 around
  16:39–16:40Z, as reported in the incident record).
- The first unsandboxed prototype test lacked `--use-mock-keychain`; that is the documented
  likely explanation for the interactive Chrome Keychain prompt.
- No credential value was printed, exported or written to evidence; temporary profiles were
  deleted. Current code never reads or prints Keychain contents.
- Roughly 17:00Z read-only metadata checks showed `login.keychain-db` mtime 16:49:26Z and the
  personal Chrome profile directory mtime 16:47:56Z while normal user Chrome processes were
  running. File contents were never read by us. These later mtimes **cannot be attributed** to
  the prototype on metadata alone.
- A unified-log query for 16:37–16:44Z in this session returned 0 persisted entries
  (privacy/retention limits); the earlier captured log references remain the incident evidence.
- Current verification (`lib/keychain-verification.mjs`) never accesses the real personal
  Keychain: it creates a synthetic fixture under a separate ephemeral directory and a profile
  that denies both reading and writing that synthetic home. Seatbelt probe denied the synthetic
  Keychain read (exit 1, 0 bytes stdout, `seatbelt-denied`), synthetic fixture unchanged, and
  allowed run-dir read/write succeeded; no shell was used (fixed `/bin/cat` and `/usr/bin/touch`
  argv).
- Current hardened design controls: `--use-mock-keychain`, `--password-store=basic`, isolated
  `--user-data-dir` and HOME/TMPDIR, deny-default seatbelt with home read/write deny, no
  Keychain path in Chrome arguments.

**Not established / not claimed**
- That the earlier interactive prompt was caused exclusively by the missing flag (plausible,
  not proven beyond the log/flag record).
- That the later Keychain/profile mtimes were or were not caused by the prototype.
- That real hardened Chrome never calls Keychain APIs or never touches the personal profile:
  this requires a controlled Chrome run under unified-log capture **after** independent
  Security review authorises execution. No such run was performed in this increment.

## 4. Remediation status against Code Reviewer/Security findings on 8d0b8f7

All fixes are engineering changes only; independent review of the new head remains required.

| Finding | Status on remediation candidate | Evidence / residual |
| --- | --- | --- |
| CR-1 MCP `isError:false` on `record.ok===false` | Fixed: `lib/mcp-handler.mjs` returns `isError: record?.ok === false` with redacted error context; `qa-browser-mcp.mjs` delegates to it. | Fake-`runScenarioRequest` failure test passes; MCP spawn suite passes. |
| CR-2 browser crash/early-exit path | Fixed: `send()` rejects when child exited/pipe unavailable; child/pipe error handlers; `failPending`; runScenario catch skips CDP calls when not alive; writes evidence/manifest and cleans up. | Spawn-error, early-exit, pipe-error and evidence-write-failure tests pass. |
| F1 High — effective isolation (deny-default) | Amended: `buildSandboxProfile` is deny-default with explicit system/Chrome/root read, Chrome-app process-exec, mach/IPC, run-tmp read/write; no `allow default`, no system-temp write, no network-bind; non-Chrome probes prove home read/write deny and run-tmp read/write allow. | Open: real Chrome execution not performed; Security must assess whether outer seatbelt suffices or VM/container/dedicated user required, and whether Chrome needs a narrowly scoped temp allowance. |
| F2 High — runtime mutation enforcement | Fixed: Fetch.requestPaused blocks any non-safe method unless session-level `mutationsActive` from structured authorization; blocked attempts recorded with reason; negative tests for Fetch/UI/JS POST default-deny and trusted session allow. | Open: authorisation policy/scenario approval and live verification remain for Security/Product QA. |
| F3 — Keychain probe/shell | Fixed: synthetic fixture only (no real personal Keychain read), fixed argv no shell, separate synthetic home dir, read+write deny proven. | Full Chrome unified-log verification still required before execution. |
| F4 — redaction | Fixed/tested: Authorization/Proxy-Authorization remainder, Basic/Bearer/Digest, cookies, objects, data/blob URLs, URL path secret segments, JWT, key=value secrets, long hex. | Best-effort redaction residual; DLP not claimed. |
| F5 — passwd home/realpath/EVIDENCE_DIR trust | Fixed: `resolveHomeDir()` uses `userInfo().homedir` + realpath; evidence dir must be normalized absolute real 0700 directory (relative/symlink/wide modes refused). | Tested; default path under resolved home. |
| F6 — fail-closed evidence/manifest, masking scope, dir modes, retention | Fixed: atomic temp/rename 0600 writes with post-write permission/type checks; evidence write failure throws fail-closed and still closes/cleans; expanded screenshot masking CSS; retention remains documented policy gap for owner/Security. | Tested directory/write-failure paths; retention policy requires approval. |
| F7 — artifact-record env/git hardening | Fixed: sanitized git env (`GIT_OPTIONAL_LOCKS=0`, `GIT_CONFIG_NOSYSTEM=1`, `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_TERMINAL_PROMPT=0`, `GIT_PAGER=cat`, fixed PATH/locale), `git --no-optional-locks`; sanitized docker env with explicit host. | Tested with fake exec args/env; no shell. |
| F8 — preserved POC archive | Fixed: renamed to non-importable `poc/qa-browser-core.poc-20261224T1643Z.txt` mode 644; sha256 preserved. | Docs/manifest updated. |
| F9 — docs/test count/consistency | Fixed: README updated to current 24-test suite, synthetic Keychain description, archive path; SECURITY-REVIEW updated; evidence regenerated. | Confirm final test count/output in evidence. |

## 5. Verified controls and residual risks

- CDP over `--remote-debugging-pipe` (no TCP debugging port); fixed vocabulary; pure
  preflight; bounded timeout/deadline; state-changing API methods preflight-denied by default
  and CDP-Fetch default-denied without session-level structured authorization.
- Seatbelt deny-default profile with explicit allowances; home read/write deny; run-tmp
  read/write; no system-temp write; no network-bind/inbound; single-origin outbound.
- Evidence: cookie metadata only; redaction best-effort; screenshot masking; 0700 dir /
  0600 files; atomic fail-closed writes; manifest hashes; evidence dir symlink/relative refusal.
- Residual: no nested Chrome renderer sandbox; outer seatbelt host-lane not VM/account
  boundary; Chrome temp requirement under narrowed profile unverified; redaction best-effort;
  SPKI pin source/rotation; no Product QA identity/access, no controlled synthetic-environment
  approval, no activation/registration, no Product QA acceptance.

## 6. Controlled verification plan (blocked until independent Security approval)

After an independent Security Reviewer records a SHA-bound verdict on the repository PR head
satisfying IS-1..IS-7 (and any conditions), and with explicit controlled-environment
authorisation and separate Product QA access:

1. **Static/non-browser checks:** run full test suite (`node --test tests/*.test.mjs`), record
   hashes/manifest; verify no runtime registration changes.
2. **Keychain/profile controlled probe:** run hardened Chrome against a local blank/synthetic
   origin with unified-log capture filtered to the Chrome PID tree, checking zero
   `SecKeychain*`/Safe Storage/Keychain prompt activity while recording before/after metadata
   (no content) for `~/Library/Keychains/login.keychain-db` and personal Chrome profile; stop
   immediately on any Keychain access/prompt. Confirm `--use-mock-keychain`/isolated HOME/
   profile effective and whether Chrome requires a narrowly scoped temp allowance.
3. **Network boundary observation:** confirm only `https://127.0.0.1:14280` (+ data/blob/about)
   requests occur and blocked requests are recorded; no other host/DNS/Docker socket access.
4. **Read-only Product QA scenario:** run minimal read-only journey on synthetic local stack
   with SPKI pin; verify evidence manifest hashes, screenshot redaction, cookie value redaction,
   console/network capture.
5. **Authorised state-changing scenario (later gate):** only with explicit mutation
   authorisation and synthetic-environment reset/restore capability; verify final business
   state, failure/recovery behaviour and evidence.
6. **Both-runtime executor availability:** after reviewed registration route, verify Product QA
   independent execution in OpenCode and Claude without routine Business Owner intervention;
   negative journeys/failure tests included; accepted only through the existing Product QA
   acceptance process.

## 7. Verification evidence

- `evidence/test-results-20261224.txt` — deterministic tests pass (24 tests; positive/negative
  validation, fail-closed CLI/MCP, redaction, artifact parsing, Keychain/isolation probes,
  crash/early-exit paths, evidence-write fail-closed).
- `evidence/keychain-verification-20261224.json` — static deny-default/profile checks and
  non-Chrome seatbelt probes using synthetic fixture; `chromeLaunched:false`,
  `realPersonalKeychainRead:false`.
- `evidence/artifact-20261224173711499.json` — read-only running git HEAD
  (`34095c6dbe25083b3747c80c66c7362caa142d3f`, dirty checkout) and container image digests
  for `casino-local-web-1`, `casino-local-slot-1`, `casino-local-backend-1`,
  `casino-local-db-1`; repo path home-sanitized.
- `evidence/implementation-manifest-20261224.json` — SHA-256/size manifest for implementation,
  tests, docs and evidence files.
- Original POC preserved non-importable at `poc/qa-browser-core.poc-20261224T1643Z.txt`
  (sha256 `28a3b3fea0ff3f570a25267ec786506aba97c740e2365e7363d39849ff19b7d0`).
