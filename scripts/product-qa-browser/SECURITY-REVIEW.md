# Security Review Package — Product QA browser POC (PQ-EXEC-2026-12-24)

**Status:** UNREVIEWED, INACTIVE, not registered in any runtime. Independent Security review
has **not** yet been performed; this document is the request/evidence package. No runtime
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

The independent Security Reviewer must record a SHA-bound verdict covering each item below.
No self-approval, no activation before satisfied.

| # | Review item | Required determination | Evidence/current controls | Residual / not proven |
| --- | --- | --- | --- | --- |
| IS-1 | Effective browser isolation (`--no-sandbox`) | Decide whether outer `/usr/bin/sandbox-exec` profile over the whole Chrome process tree is an effective boundary with Chrome's own renderer sandbox disabled (nested seatbelt refused). Confirm allowed read/write/exec/process-tree surface and whether VM/separate OS user/container is required before any execution. | Outer profile: deny network by default, one outbound `localhost:14280`, writes limited to ephemeral run dir + system temp + `/dev/null`, home read denied, no unix-socket network-bind. Chrome runs `--headless=new --no-sandbox` inside that profile; CDP over pipe only. | Renderer compromise is not contained by Chrome's own sandbox; seatbelt is host-lane, not VM/account boundary; real Chrome execution not yet performed. |
| IS-2 | Keychain non-interaction | Confirm hardened implementation cannot access/modify personal Keychain or personal Chrome profile; determine whether the earlier incident attribution is sufficient and what controlled Chrome unified-log verification is required. | `--use-mock-keychain`, `--password-store=basic`, isolated `--user-data-dir` and HOME/TMPDIR; home read denied; Keychain path absent from Chrome args. Non-Chrome seatbelt probe denies reading `~/Library/Keychains/login.keychain-db` (exit 1, 0 bytes, metadata unchanged). See Section 3. | Hardened Chrome itself not yet launched; full unified-log check for zero `SecKeychain*` calls and no personal Chrome profile use remains required before execution. |
| IS-3 | Credential exposure | Confirm no personal/Product QA credentials are read, logged or written; approve executor environment handling and separate identity/access prerequisites (#458 R4 / #480). | Browser env is scrubbed to `HOME`, `TMPDIR`, `PATH`, `LANG`, `TZ`; evidence redacts sensitive keys/tokens/secrets/cookies; no input values stored; CLI/MCP do not print env; artifact record uses fixed read-only git/docker args, no env dump, home-sanitized path. | Executor Node process inherits caller environment (needed for PATH/docker host); it does not expose env in outputs. Product QA identity/credential access is out of scope and remains blocked on #458/#480. |
| IS-4 | Network boundaries | Confirm single-origin allowlist, no LAN/Internet/DNS/exfil path from browser, and no Docker socket exposure to browser. | Seatbelt `(deny network*)` + single `localhost:14280` outbound; CDP Fetch interception permits only `https://127.0.0.1:14280` and data/blob/about, fails/blocks others; no TCP debugging port; no network-bind unix socket in profile; Docker/git only in separate executor artifact module, not browser. | System temp write allowance remains; local service on 14280 is in scope. No live egress test yet (requires approved controlled run). |
| IS-5 | Mutation authorisation | Confirm default-deny state-changing API methods, authorisation model for `allowMutations`, UI interaction risk, and synthetic-environment-only scope. | `POST/PUT/PATCH/DELETE` refused unless explicit `allowMutations`; preflight validates before browser start; evidence records `allowMutations`; UI click/fill can still trigger application mutations and is documented. | No Product QA scenario authorisation workflow implemented; no activation; no state-changing live run performed. |
| IS-6 | Certificate validation | Confirm scoped SPKI pin (`--ignore-certificate-errors-spki-list`) is acceptable for local self-signed stack, how pin is sourced/rotated, and that no global ignore flag is used. | Global `--ignore-certificate-errors` removed; `spkiSha256` validated as base64 SHA-256; without pin Chrome will not trust the local cert; flag only emitted when pin supplied. | Pin value source/rotation not yet approved; certificate hostname/IP assumptions for `127.0.0.1:14280` need review. |
| IS-7 | Evidence confidentiality and integrity | Confirm redaction adequacy, screenshot masking limits, evidence permissions, retention and hash manifest sufficiency. | Redaction for API/console/read/error text and sensitive keys; cookie values redacted; screenshot DOM masking for inputs/`[data-sensitive]`/`[data-qa-redact]`; files 0600, dir 0700; per-run manifest with result/screenshot/profile SHA-256; artifact record read-only fixed args. | Redaction is best-effort pattern/DOM, not DLP; screenshot canvas/Shadow DOM etc not covered; evidence path contains local workspace path; retention/ownership policy not yet approved. |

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
- Current hardened design controls: `--use-mock-keychain`, `--password-store=basic`, isolated
  `--user-data-dir` and HOME/TMPDIR, home-read denial in seatbelt profile, no Keychain path in
  Chrome arguments. A non-Chrome seatbelt probe using the generated profile attempting to read
  `~/Library/Keychains/login.keychain-db` was denied (exit 1, 0 bytes stdout, `seatbelt-denied`)
  with Keychain metadata unchanged and allowed run-dir read/write working.

**Not established / not claimed**
- That the earlier interactive prompt was caused exclusively by the missing flag (plausible,
  not proven beyond the log/flag record).
- That the later Keychain/profile mtimes were or were not caused by the prototype.
- That real hardened Chrome never calls Keychain APIs or never touches the personal profile:
  this requires a controlled Chrome run under unified-log capture **after** independent
  Security review authorises execution. No such run was performed in this increment.

## 4. Implemented controls (verified by deterministic tests)

- Browser transport: CDP over `--remote-debugging-pipe` (no TCP debugging port).
- OS sandbox: `/usr/bin/sandbox-exec`; profile `(deny network*)`, one outbound
  `localhost:14280`, writes only run dir + system temp + `/dev/null`, home read denied; no
  network-bind allowance.
- Chrome flags: `--headless=new`, `--no-sandbox` (see IS-1), `--use-mock-keychain`,
  `--password-store=basic`, isolated `--user-data-dir`, isolated env, crash/background/
  extension/update features disabled, optional SPKI pin only.
- Request boundary: CDP Fetch interception allows `https://127.0.0.1:14280` + data/blob/about;
  blocks and records others.
- Validation: pure preflight rejects unknown ops, wrong origins/paths, oversized inputs/
  bodies/steps, invalid selectors/keys/screenshot names; API mutation methods denied unless
  `allowMutations`; bounded timeout/deadline.
- Evidence: cookie metadata only, redaction best-effort, screenshot masking, mode 0600 files/
  0700 dir, hash manifest; shared system-temp Chrome dirs not deleted; ephemeral run dir
  removed.
- Executor: CLI/MCP fail-closed validation before session construction; stdio JSON-RPC
  errors handled; artifact record fixed-argument git/docker commands without shell; no runtime
  registration/config change.

## 5. Residual risks / limitations

- No nested Chrome renderer sandbox; outer seatbelt only — independent determination required.
- Seatbelt allows writes to system temp; Chrome temp dirs outside run dir may persist.
- Screenshot/API/console/read redaction is best-effort, not a DLP boundary.
- SPKI pin is still a scoped certificate-error bypass; pin sourcing/rotation policy needed.
- Browser core exposes no shell/file API, but Chrome itself executes and reads system
  libraries/readable paths outside home deny; host-lane seatbelt is not a VM/account boundary.
- No Product QA identity/access (#458 R4 / #480), no controlled synthetic environment
  approval, no activation, no Product QA acceptance claim.
- Executor registration not performed; Claude runtime remains Read/Grep/Glob-only until
  reviewed registration route approved.
- CLI/MCP artifact record invokes read-only `git` and `docker` fixed args on the host; it does
  not expose those to the browser.

## 6. Controlled verification plan (blocked until independent Security approval)

After an independent Security Reviewer records a SHA-bound verdict on the repository PR head
satisfying IS-1..IS-7 (and any conditions), and with explicit controlled-environment
authorisation and separate Product QA access:

1. **Static/non-browser checks:** run full test suite (`node --test tests/*.test.mjs`), record
   hashes/manifest; verify no runtime registration changes.
2. **Keychain/profile controlled probe:** run hardened Chrome against a local blank/synthetic
   origin with unified-log capture (`log stream` filtered to Chrome PID tree), checking zero
   `SecKeychain*`/Safe Storage/Kechain prompt activity, while recording before/after metadata
   (no content) for `~/Library/Keychains/login.keychain-db` and personal Chrome profile; stop
   immediately on any Keychain access/prompt. Confirm `--use-mock-keychain`/isolated HOME/
   profile effective.
3. **Network boundary observation:** confirm via capture/logs that Chrome attempts only
   `https://127.0.0.1:14280` (+ data/blob/about) and blocked requests are recorded; no other
   host/DNS/Docker socket access.
4. **Read-only Product QA scenario:** run minimal read-only journey on synthetic local stack
   with SPKI pin; verify evidence manifest hashes, screenshot redaction, cookie value
   redaction, console/network capture.
5. **Authorised state-changing scenario (later gate):** only with explicit mutation
   authorisation and synthetic-environment reset/restore capability; verify final business
   state, failure/recovery behaviour and evidence.
6. **Both-runtime executor availability:** after reviewed registration route, verify Product QA
   independent execution in OpenCode and Claude without routine Business Owner intervention;
   negative journeys/failure tests included; accepted only through the existing Product QA
   acceptance process.

## 7. Verification evidence (local package)

- `evidence/test-results-20261224.txt` — deterministic tests pass (positive/negative
  validation, fail-closed CLI/MCP, redaction, artifact parsing, Keychain static+probe).
- `evidence/keychain-verification-20261224.json` — static checks and non-Chrome seatbelt
  negative read probe; `chromeLaunched: false`.
- `evidence/artifact-20261224173711499.json` — read-only running git HEAD
  (`34095c6dbe25083b3747c80c66c7362caa142d3f`, dirty checkout) and container image digests
  for `casino-local-web-1`, `casino-local-slot-1`, `casino-local-backend-1`,
  `casino-local-db-1`; repo path home-sanitized.
- `evidence/implementation-manifest-20261224.json` — SHA-256/size manifest for implementation,
  tests, docs and evidence files.
- Original POC preserved at `poc/qa-browser-core.poc-20261224T1643Z.mjs`
  (sha256 `28a3b3fea0ff3f570a25267ec786506aba97c740e2365e7363d39849ff19b7d0`).
