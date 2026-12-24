// QA browser core — restricted headless Chrome runner (hardened review candidate).
//
// STATUS: unreviewed, INACTIVE. Independent Security assessment is required before any
// execution/activation, especially because Chrome runs with --no-sandbox under an outer
// macOS seatbelt (sandbox-exec) profile. This module never registers itself in any runtime.
//
// Security design summary:
// - one origin only: https://127.0.0.1:14280 (CDP Fetch request interception + OS sandbox)
// - Chrome runs inside macOS seatbelt (sandbox-exec): network limited to localhost:14280,
//   writes limited to the ephemeral run directory + system temp, reads of the user home denied
// - fixed command vocabulary (no shell, no arbitrary navigation, no OS file API); state-changing
//   API methods require explicit allowMutations authorisation (default deny)
// - redacted screenshots to one evidence folder; cookie values never written; API/console
//   text redacted best-effort; evidence manifest binds result/screenshot SHA-256 hashes
// - Chrome flags include --use-mock-keychain, --password-store=basic and isolated HOME/profile
// - local self-signed certificate must be pinned via SPKI SHA-256; no global ignore-cert-errors
import { spawn } from 'node:child_process';
import {
  chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, realpathSync, renameSync, rmSync, statSync, unlinkSync, writeFileSync,
} from 'node:fs';
import { homedir, tmpdir, userInfo } from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';

export function resolveHomeDir() {
  let h;
  try { h = userInfo().homedir; } catch { h = homedir(); }
  if (!h || typeof h !== 'string' || !path.isAbsolute(h) || /[\x00-\x1f\x7f]/.test(h)) {
    throw new Error('home directory unavailable or invalid');
  }
  const real = existsSync(h) ? realpathSync(h) : h;
  if (real === '/' || real === '') throw new Error('refusing root home directory');
  return real;
}

const DEFAULT_HOME = resolveHomeDir();
export const ALLOWED_ORIGIN = 'https://127.0.0.1:14280';
export const EVIDENCE_DIR = path.join(
  DEFAULT_HOME, 'agents-setup', 'isolated-runtime', 'product-qa-browser', 'evidence',
);
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const SANDBOX_EXEC = '/usr/bin/sandbox-exec';
const SYSTEM_TMP = existsSync(tmpdir()) ? realpathSync(tmpdir()) : tmpdir();
export const EVIDENCE_NAME_RE = /^[a-z0-9][a-z0-9-]{0,39}$/;
export const LIMITS = {
  maxSteps: 80,
  maxRuntimeMs: 120_000,
  maxReadChars: 8000,
  maxBodyChars: 4000,
  maxNetwork: 200,
  maxConsole: 200,
  maxWaitMs: 5000,
  maxWaitForMs: 15_000,
};
export const LIMITATIONS = [
  'Review candidate for independent Security assessment; inactive and not registered in any runtime.',
  'Host-lane (owner macOS user) tool: sandbox-exec is a technical control inside the host lane, not a full account/VM boundary.',
  'Chrome runs with its renderer sandbox disabled (--no-sandbox) because nested seatbelt is refused; the outer seatbelt profile applies to the whole Chrome process tree and its effective isolation is a required Security review item.',
  'Local self-signed certificate requires an explicit SPKI SHA-256 pin (Chrome --ignore-certificate-errors-spki-list); global --ignore-certificate-errors is not used.',
  'State-changing same-origin API methods (POST/PUT/PATCH/DELETE) are refused unless the caller passes explicit allowMutations authorisation; UI click/fill can still trigger application mutations in a synthetic environment.',
  'Screenshot redaction hides input/textarea text and [data-sensitive]/[data-qa-redact] elements; it is best-effort and does not sanitise arbitrary page content.',
  'Cookie values are not returned or stored; only names, flags, domains, paths and lengths.',
  'API/console/read text redaction is best-effort pattern/key redaction; no raw input values are stored by fill.',
  'Writes are limited to the ephemeral run directory and /dev/null; shared system-temp write was removed from the profile. Controlled Chrome verification must confirm whether Chrome requires a narrowly scoped temp allowance before activation.',
  'Chrome system-temp directories are not deleted by this module to avoid touching other running Chrome instances; only the ephemeral run directory is removed.',
];

export const SCREENSHOT_REDACT_CSS = 'input,textarea,select{color:transparent!important;-webkit-text-security:disc!important;caret-color:transparent!important}[contenteditable="true"],[contenteditable=""],[data-sensitive],[data-qa-redact]{visibility:hidden!important}';

export function mapCookieMetadata(allCookies, expectedHost = new URL(ALLOWED_ORIGIN).hostname) {
  return (Array.isArray(allCookies) ? allCookies : [])
    .filter((c) => c && c.domain === expectedHost)
    .map((c) => ({
      name: c.name,
      domain: c.domain,
      path: c.path,
      secure: Boolean(c.secure),
      httpOnly: Boolean(c.httpOnly),
      sameSite: c.sameSite ?? null,
      session: Boolean(c.session),
      expires: c.expires ?? null,
      valueLength: typeof c.value === 'string' ? c.value.length : 0,
      value: '<redacted>',
    }));
}

const SENSITIVE_KEY_RE = /pass(word|phrase)?|secret|token|authorization|cookie|api[-_]?key|credential|private[-_]?key|session/i;

function sha256(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

function newRunId() {
  return `${new Date().toISOString().replace(/[-:.TZ]/g, '')}-${crypto.randomBytes(3).toString('hex')}`;
}

export function withTimeout(promise, ms, label) {
  let timer;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error(`${label} timed out after ${ms}ms`)), ms);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function redactUrlPathSegment(segment) {
  if (/^[A-Za-z0-9._~-]+$/.test(segment)) {
    if (segment.length >= 32) return '<redacted>';
    if (segment.length >= 24 && /[0-9]/.test(segment) && /[A-Za-z]/.test(segment)) return '<redacted>';
  }
  return segment;
}

export function sanitizeUrl(raw) {
  try {
    const u = new URL(raw);
    if (u.protocol === 'data:' || u.protocol === 'blob:') return `${u.protocol}<redacted>`;
    if (u.protocol === 'about:') return `about:${u.pathname}`;
    const safePath = u.pathname.split('/').map(redactUrlPathSegment).join('/');
    return `${u.origin}${safePath}${u.search ? '?<redacted>' : ''}`;
  } catch {
    return '<invalid-url>';
  }
}

export function validateSelector(selector) {
  if (typeof selector !== 'string' || selector.length === 0 || selector.length > 300) {
    throw new Error('selector must be a non-empty string up to 300 chars');
  }
  return selector;
}

export function resolveOriginUrl(step) {
  const raw = step.url ?? step.path ?? '/';
  if (typeof raw !== 'string' || raw.length > 2000 || /[\r\n]/.test(raw)) {
    throw new Error('target must be a single-line string');
  }
  let u;
  if (raw.startsWith('/')) {
    if (raw.startsWith('//')) throw new Error('protocol-relative targets are not allowed');
    u = new URL(raw, ALLOWED_ORIGIN);
  } else {
    try {
      u = new URL(raw);
    } catch {
      throw new Error('target is not a valid URL');
    }
  }
  if (u.origin !== ALLOWED_ORIGIN) {
    throw new Error(`target origin not allowed: ${u.origin} (only ${ALLOWED_ORIGIN})`);
  }
  if (u.username || u.password) throw new Error('credentials in URL are not allowed');
  return u.href;
}

export function validateApiPath(apiPath) {
  if (typeof apiPath !== 'string' || apiPath.length === 0 || apiPath.length > 2000 || /[\r\n]/.test(apiPath)) {
    throw new Error('path must be a single-line string up to 2000 chars');
  }
  if (!apiPath.startsWith('/') || apiPath.startsWith('//')) {
    throw new Error('path must be a same-origin absolute path starting with a single /');
  }
  const u = new URL(apiPath, ALLOWED_ORIGIN);
  if (u.origin !== ALLOWED_ORIGIN || u.username || u.password) {
    throw new Error('path resolves outside the allowed origin');
  }
  return `${u.pathname}${u.search}`;
}

export function validateSpkiSha256(value) {
  if (value === undefined || value === null || value === '') return null;
  if (typeof value !== 'string' || !/^[A-Za-z0-9+/]{43}=$/.test(value)) {
    throw new Error('spkiSha256 must be a base64-encoded SHA-256 SPKI hash (44 chars ending =)');
  }
  return value;
}

const escapeProfileString = (s) => {
  if (typeof s !== 'string' || !s || /[\x00-\x1f\x7f]/.test(s)) {
    throw new Error('invalid control characters in sandbox path');
  }
  return `"${s.replace(/\\/g, '\\\\').replace(/"/g, '\\"')}"`;
};

export function buildSandboxProfile(runTmp, { home = DEFAULT_HOME, probeExec = [] } = {}) {
  if (typeof runTmp !== 'string' || !path.isAbsolute(runTmp)) throw new Error('runTmp must be an absolute path');
  if (typeof home !== 'string' || !path.isAbsolute(home)) throw new Error('home must be an absolute path');
  if (!Array.isArray(probeExec)) throw new Error('probeExec must be an array');
  const esc = escapeProfileString;
  const systemReadPaths = [
    '/System', '/usr', '/bin', '/sbin', '/Library', '/Applications/Google Chrome.app',
    '/private/var/db/dyld', '/private/etc', '/etc', '/dev', '/private/dev',
    '/private/var/db/timezone',
  ];
  const traversalPaths = new Set(['/']);
  const addAncestors = (p) => {
    let cur = p;
    while (cur && cur !== '/') {
      traversalPaths.add(cur);
      cur = path.dirname(cur);
    }
  };
  addAncestors(runTmp);
  systemReadPaths.forEach(addAncestors);
  const lines = [
    '(version 1)',
    '(deny default)',
    '(deny network*)',
    '(allow network-outbound (remote ip "localhost:14280"))',
    '(deny file-write*)',
    `(allow file-write* (subpath ${esc(runTmp)}))`,
    '(allow file-write-data (literal "/dev/null"))',
    '(allow file-read* (literal "/"))',
    ...systemReadPaths.map((p) => `(allow file-read* (subpath ${esc(p)}))`),
    `(allow file-read* (subpath ${esc(runTmp)}))`,
    ...Array.from(traversalPaths).sort().map((p) => `(allow file-read-metadata (literal ${esc(p)}))`),
    `(allow file-write* (subpath ${esc(runTmp)}))`,
    '(allow process-exec (subpath "/Applications/Google Chrome.app"))',
    ...probeExec.map((p) => `(allow process-exec (literal ${esc(p)}))`),
    '(allow process-fork)',
    '(allow signal)',
    '(allow mach-lookup)',
    '(allow mach-task-name)',
    '(allow ipc-posix-shm)',
    '(allow sysctl-read)',
    `(deny file-write* (subpath ${esc(home)}))`,
    `(deny file-read* (subpath ${esc(home)}))`,
    '',
  ];
  // De-duplicate identical lines while preserving order.
  const seen = new Set();
  return lines.filter((line) => {
    if (!line || seen.has(line)) return false;
    seen.add(line);
    return true;
  }).join('\n');
}

export function buildChildEnv(runTmp) {
  return {
    HOME: path.join(runTmp, 'home'),
    TMPDIR: path.join(runTmp, 'tmp'),
    PATH: '/usr/bin:/bin:/usr/sbin:/sbin',
    LANG: 'C.UTF-8',
    TZ: 'UTC',
  };
}

export function buildChromeArgs({ runTmp, profilePath, spkiSha256, chromePath = CHROME }) {
  const pin = validateSpkiSha256(spkiSha256);
  return [
    '-f', profilePath, chromePath,
    '--headless=new',
    '--no-sandbox', // nested seatbelt unavailable; outer seatbelt applies to the process tree
    '--disable-gpu',
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-background-networking',
    '--disable-sync',
    '--disable-extensions',
    '--disable-component-update',
    '--disable-default-apps',
    '--disable-crash-reporter',
    '--disable-breakpad',
    '--metrics-recording-only',
    '--disable-features=Translate,MediaRouter,OptimizationHints,InterestFeedContentSuggestions,AutofillServerCommunication',
    '--password-store=basic',
    '--use-mock-keychain',
    `--user-data-dir=${path.join(runTmp, 'profile')}`,
    ...(pin ? [`--ignore-certificate-errors-spki-list=${pin}`] : []),
    '--window-size=1440,1000',
    '--remote-debugging-pipe',
    'about:blank',
  ];
}

export function redactText(text, maxLen = 4000) {
  let s = String(text ?? '');
  s = s.replace(/data:[^\s"'<>]+/gi, '<redacted-data-url>');
  s = s.replace(/((?:proxy-)?authorization\s*[:=]\s*)[^\r\n]*/gi, '$1<redacted>');
  s = s.replace(/((?:set-)?cookie\s*[:=]\s*)[^\r\n]*/gi, '$1<redacted>');
  s = s.replace(/\b(?:Basic|Bearer|Digest)\s+[A-Za-z0-9._~+/=-]+/gi, '<redacted>');
  s = s.replace(/\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b/g, '<redacted-jwt>');
  s = s.replace(
    /((?:password|passwd|token|secret|api[-_]?key|credential|private[-_]?key|session)\s*[:=]\s*)("[^"]*"|'[^']*'|[^\s&,;]+)/gi,
    '$1<redacted>',
  );
  s = s.replace(/https?:\/\/[^\s"'<>]+/gi, (m) => sanitizeUrl(m));
  s = s.replace(/[A-Fa-f0-9]{64,}/g, '<redacted-hash>');
  return s.slice(0, maxLen);
}

export function redactValue(value, depth = 0) {
  if (depth > 8) return '<truncated>';
  if (value === null || value === undefined) return value;
  if (typeof value === 'string') return redactText(value, 4000);
  if (typeof value !== 'object') return value;
  if (Array.isArray(value)) return value.slice(0, 200).map((v) => redactValue(v, depth + 1));
  const out = {};
  for (const [k, v] of Object.entries(value).slice(0, 200)) {
    out[k] = SENSITIVE_KEY_RE.test(k) ? '<redacted>' : redactValue(v, depth + 1);
  }
  return out;
}

export function createMutationAuthorization({
  authorizedBy = 'explicit-execution-request',
  reason = 'authorised synthetic-environment mutation session',
} = {}) {
  const safeStr = (v) => {
    if (typeof v !== 'string' || v.length === 0 || v.length > 200 || /[\x00-\x1f\x7f]/.test(v)) {
      throw new Error('mutation authorization fields must be single-line strings up to 200 chars');
    }
    return v;
  };
  return Object.freeze({
    authorized: true,
    origin: ALLOWED_ORIGIN,
    scope: 'synthetic-origin',
    authorizationId: `mut_${crypto.randomBytes(8).toString('hex')}`,
    authorizedBy: safeStr(authorizedBy),
    reason: safeStr(reason),
  });
}

export function validateMutationAuthorization(auth) {
  if (!auth || typeof auth !== 'object') return null;
  if (auth.authorized !== true || auth.origin !== ALLOWED_ORIGIN || auth.scope !== 'synthetic-origin') return null;
  if (!/^mut_[a-f0-9]{16}$/.test(String(auth.authorizationId ?? ''))) return null;
  if (typeof auth.authorizedBy !== 'string' || auth.authorizedBy.length === 0 || auth.authorizedBy.length > 200) return null;
  if (typeof auth.reason !== 'string' || auth.reason.length === 0 || auth.reason.length > 200) return null;
  if (/[\x00-\x1f\x7f]/.test(auth.authorizedBy + auth.reason)) return null;
  return Object.freeze({ ...auth });
}

const VALID_OPS = new Set([
  'open', 'wait', 'waitFor', 'exists', 'read', 'click', 'fill', 'press', 'api',
  'cookies', 'network', 'console', 'screenshot',
]);
const API_METHODS = new Set(['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS']);
const SAFE_API_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);
const PRESS_KEYS = new Set(['Enter', 'Escape', 'Tab', 'ArrowDown', 'ArrowUp', 'Space']);
export const MUTATING_API_METHODS = new Set(['POST', 'PUT', 'PATCH', 'DELETE']);

export function validateScenarioSteps(steps, { allowMutations = false } = {}) {
  if (!Array.isArray(steps) || steps.length === 0) throw new Error('scenario must be a non-empty array');
  if (steps.length > LIMITS.maxSteps) throw new Error(`scenario exceeds ${LIMITS.maxSteps} steps`);
  steps.forEach((step, i) => {
    if (!step || typeof step !== 'object' || Array.isArray(step)) {
      throw new Error(`step ${i}: must be an object with a string op`);
    }
    if (typeof step.op !== 'string' || !VALID_OPS.has(step.op)) {
      throw new Error(`step ${i}: unsupported op: ${String(step.op)}`);
    }
    switch (step.op) {
      case 'open':
        resolveOriginUrl(step);
        break;
      case 'wait': {
        const ms = Number(step.ms ?? 0);
        if (!Number.isInteger(ms) || ms < 0 || ms > LIMITS.maxWaitMs) {
          throw new Error(`step ${i}: wait ms must be an integer 0..${LIMITS.maxWaitMs}`);
        }
        break;
      }
      case 'waitFor':
      case 'exists':
      case 'click':
      case 'read':
        if (step.selector !== undefined || step.op !== 'read') validateSelector(step.selector);
        if (step.op === 'waitFor') {
          const t = Number(step.timeoutMs ?? 5000);
          if (!Number.isFinite(t) || t <= 0) throw new Error(`step ${i}: waitFor timeoutMs must be positive`);
        }
        break;
      case 'fill': {
        validateSelector(step.selector);
        if (typeof step.value !== 'string' || step.value.length > 1000) {
          throw new Error(`step ${i}: fill value must be a string up to 1000 chars`);
        }
        break;
      }
      case 'press': {
        if (!PRESS_KEYS.has(String(step.key ?? ''))) throw new Error(`step ${i}: press: unsupported key`);
        if (step.selector !== undefined) validateSelector(step.selector);
        break;
      }
      case 'api': {
        const method = String(step.method ?? 'GET').toUpperCase();
        if (!API_METHODS.has(method)) throw new Error(`step ${i}: api: unsupported method`);
        validateApiPath(step.path ?? '');
        if (SAFE_API_METHODS.has(method) && step.body !== undefined) {
          throw new Error(`step ${i}: api: GET/HEAD/OPTIONS must not have a body`);
        }
        if (MUTATING_API_METHODS.has(method) && !allowMutations) {
          throw new Error(`step ${i}: api: state-changing method ${method} requires explicit allowMutations authorisation`);
        }
        if (step.body !== undefined) {
          const body = JSON.stringify(step.body);
          if (body.length > 8000) throw new Error(`step ${i}: api: body too large`);
        }
        break;
      }
      case 'screenshot': {
        const name = String(step.name ?? '');
        if (!EVIDENCE_NAME_RE.test(name)) {
          throw new Error(`step ${i}: screenshot name must match ${EVIDENCE_NAME_RE}`);
        }
        break;
      }
      default:
        break;
    }
  });
  return true;
}

export function prepareEvidenceDir(dir = EVIDENCE_DIR) {
  if (typeof dir !== 'string' || !path.isAbsolute(dir) || /[\x00-\x1f\x7f]/.test(dir)) {
    throw new Error('evidenceDir must be an absolute path without control characters');
  }
  if (path.normalize(dir) !== dir) throw new Error('evidenceDir must be a normalized absolute path');
  let st;
  if (existsSync(dir)) {
    st = lstatSync(dir);
    if (st.isSymbolicLink() || !st.isDirectory()) throw new Error('evidenceDir must be a real directory');
    if ((st.mode & 0o077) !== 0) throw new Error('evidenceDir must have mode 0700');
  } else {
    mkdirSync(dir, { recursive: true, mode: 0o700 });
    chmodSync(dir, 0o700);
    st = lstatSync(dir);
    if (st.isSymbolicLink() || !st.isDirectory()) throw new Error('evidenceDir must be a real directory');
  }
  const real = realpathSync(dir);
  if (real !== dir) throw new Error('evidenceDir must not traverse symlinks');
  return real;
}

function writeEvidenceFile(file, content) {
  const tmp = `${file}.tmp-${process.pid}-${crypto.randomBytes(4).toString('hex')}`;
  try {
    writeFileSync(tmp, content, { mode: 0o600 });
    chmodSync(tmp, 0o600);
    renameSync(tmp, file);
    const st = lstatSync(file);
    if (st.isSymbolicLink() || !st.isFile()) throw new Error('evidence output is not a regular file');
    if ((st.mode & 0o777) !== 0o600) throw new Error('evidence output permissions are not 0600');
  } catch (err) {
    try { unlinkSync(tmp); } catch { /* ignore */ }
    throw err;
  }
}

// ---------------------------------------------------------------------------
// browser session

export class BrowserSession {
  constructor(opts = {}) {
    this.evidenceDir = opts.evidenceDir ?? EVIDENCE_DIR;
    this.runId = opts.runId ?? newRunId();
    this.runTmp = null;
    this.profile = null;
    this.profileHash = null;
    this.spkiSha256 = validateSpkiSha256(opts.spkiSha256);
    this.chromePath = opts.chromePath ?? CHROME;
    this.sandboxExecPath = opts.sandboxExecPath ?? SANDBOX_EXEC;
    this.spawnFn = opts.spawnImpl ?? spawn;
    this.mutationAuthorization = opts.mutationAuthorization === undefined
      ? null : validateMutationAuthorization(opts.mutationAuthorization);
    if (opts.mutationAuthorization !== undefined && !this.mutationAuthorization) {
      throw new Error('invalid session-level mutation authorization');
    }
    this.mutationsActive = false;
    this.child = null;
    this.cdpIn = null;
    this.stderrStream = null;
    this.cdpOut = null;
    this.pipeClosed = false;
    this.seq = 0;
    this.pending = new Map();
    this.handlers = new Map();
    this.buf = Buffer.alloc(0);
    this.exited = false;
    this.stderrTail = [];
    this.targetId = null;
    this.sessionId = null;
    this.events = { network: [], blocked: [], console: [] };
    this.netPending = new Set();
    this.netRequests = new Map();
    this.startedAt = null;
    this.deadline = null;
    this.screenshots = [];
  }

  onEvent(method, fn) {
    this.handlers.set(method, fn);
  }

  failPending(error) {
    const err = error instanceof Error ? error : new Error(String(error));
    for (const { reject } of this.pending.values()) reject(err);
    this.pending.clear();
  }

  isBrowserAlive() {
    const child = this.child;
    if (!child || this.exited || this.pipeClosed) return false;
    if (child.exitCode !== null && child.exitCode !== undefined) return false;
    if (child.signalCode !== null && child.signalCode !== undefined) return false;
    const pipe = this.cdpIn ?? child.stdio?.[3];
    return Boolean(pipe && !pipe.destroyed && pipe.writable !== false && !pipe.writableEnded);
  }

  send(method, params = {}, sessionId) {
    if (!this.child) return Promise.reject(new Error('browser not started'));
    if (!this.isBrowserAlive()) return Promise.reject(new Error('browser exited or CDP pipe unavailable'));
    const id = ++this.seq;
    const msg = { id, method, params };
    if (sessionId) msg.sessionId = sessionId;
    const pipe = this.cdpIn ?? this.child.stdio?.[3];
    const p = new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new Error(`CDP ${method} timed out`));
      }, 20_000);
      this.pending.set(id, {
        resolve: (v) => { clearTimeout(timer); resolve(v); },
        reject: (e) => { clearTimeout(timer); reject(e); },
      });
    });
    try {
      pipe.write(JSON.stringify(msg) + '\0', (writeErr) => {
        if (!writeErr) return;
        const pending = this.pending.get(id);
        if (pending) {
          this.pending.delete(id);
          pending.reject(new Error(`CDP pipe write failed: ${writeErr.message}`));
        }
      });
    } catch (writeErr) {
      const pending = this.pending.get(id);
      if (pending) {
        this.pending.delete(id);
        pending.reject(new Error(`CDP pipe write failed: ${writeErr.message}`));
      }
    }
    return p;
  }

  handleMessage(raw) {
    let msg;
    try {
      msg = JSON.parse(raw);
    } catch {
      return;
    }
    if (msg.id && this.pending.has(msg.id)) {
      const { resolve, reject } = this.pending.get(msg.id);
      this.pending.delete(msg.id);
      if (msg.error) reject(new Error(`CDP error ${msg.error.code}: ${msg.error.message}`));
      else resolve(msg.result ?? {});
      return;
    }
    if (msg.method) {
      const fn = this.handlers.get(msg.method);
      if (fn) Promise.resolve(fn(msg.params ?? {}, msg.sessionId)).catch(() => {});
    }
  }

  async start() {
    if (!existsSync(this.chromePath)) throw new Error('Chrome binary not found; fail closed');
    if (!existsSync(this.sandboxExecPath)) throw new Error('sandbox-exec not found; fail closed');
    prepareEvidenceDir(this.evidenceDir);

    this.runTmp = mkdtempSync(path.join(SYSTEM_TMP, 'qa-browser-'));
    chmodSync(this.runTmp, 0o700);
    mkdirSync(path.join(this.runTmp, 'home'), { mode: 0o700 });
    mkdirSync(path.join(this.runTmp, 'tmp'), { mode: 0o700 });
    mkdirSync(path.join(this.runTmp, 'profile'), { mode: 0o700 });
    const profilePath = path.join(this.runTmp, 'sandbox.sb');
    const profileText = buildSandboxProfile(this.runTmp);
    writeFileSync(profilePath, profileText, { mode: 0o600 });
    this.profile = profilePath;
    this.profileHash = sha256(profileText);

    const args = buildChromeArgs({
      runTmp: this.runTmp, profilePath, spkiSha256: this.spkiSha256, chromePath: this.chromePath,
    });
    this.child = this.spawnFn(this.sandboxExecPath, args, {
      stdio: ['ignore', 'ignore', 'pipe', 'pipe', 'pipe'],
      env: buildChildEnv(this.runTmp),
      cwd: this.runTmp,
    });
    if (!this.child || typeof this.child.on !== 'function') throw new Error('browser spawn returned no child process');
    this.cdpIn = this.child.stdio?.[3] ?? null;
    this.stderrStream = this.child.stderr ?? this.child.stdio?.[2] ?? null;
    this.cdpOut = this.child.stdio?.[4] ?? null;
    if (!this.cdpIn || !this.cdpOut) throw new Error('browser CDP pipes unavailable; fail closed');

    const markStopped = (reason) => {
      this.exited = true;
      this.failPending(new Error(reason));
    };
    this.child.on('error', (err) => {
      markStopped(`browser spawn/process error: ${err?.message ?? err}`);
    });
    this.child.on('exit', (code, signal) => {
      markStopped(`browser exited (code=${code} signal=${signal})`);
    });
    this.cdpIn.on('error', (err) => {
      this.pipeClosed = true;
      this.failPending(new Error(`CDP pipe error: ${err?.message ?? err}`));
    });
    this.cdpIn.on('close', () => {
      this.pipeClosed = true;
      this.failPending(new Error('CDP pipe closed'));
    });
    if (this.cdpOut.on) {
      this.cdpOut.on('error', (err) => {
        this.pipeClosed = true;
        this.failPending(new Error(`CDP output pipe error: ${err?.message ?? err}`));
      });
    }
    if (this.stderrStream?.on) {
      this.stderrStream.on('data', (d) => {
        const text = redactText(d.toString('utf8'), 1000);
        this.stderrTail.push(text);
        if (this.stderrTail.length > 20) this.stderrTail.shift();
      });
      this.stderrStream.on('error', () => { /* ignore stderr stream errors */ });
    }
    this.cdpOut.on('data', (d) => {
      this.buf = Buffer.concat([this.buf, d]);
      for (;;) {
        const i = this.buf.indexOf(0);
        if (i < 0) break;
        const raw = this.buf.subarray(0, i).toString('utf8');
        this.buf = this.buf.subarray(i + 1);
        if (raw) this.handleMessage(raw);
      }
    });
    this.startedAt = new Date().toISOString();
    this.registerHandlers();

    await withTimeout(this.send('Browser.getVersion'), 15_000, 'Browser.getVersion');
    const target = await this.send('Target.createTarget', { url: 'about:blank' });
    this.targetId = target.targetId;
    const attached = await this.send('Target.attachToTarget', { targetId: this.targetId, flatten: true });
    this.sessionId = attached.sessionId;

    await this.send('Page.enable', {}, this.sessionId);
    await this.send('Runtime.enable', {}, this.sessionId);
    await this.send('Network.enable', {}, this.sessionId);
    await this.send('Log.enable', {}, this.sessionId);
    await this.send('Fetch.enable', { patterns: [{ urlPattern: '*' }] }, this.sessionId);
  }

  registerHandlers() {
    const pushConsole = (item) => {
      this.events.console.push(item);
      if (this.events.console.length > LIMITS.maxConsole) this.events.console.shift();
    };
    this.onEvent('Runtime.consoleAPICalled', (p) => {
      const args = (p.args ?? []).map((a) => {
        const v = a.value ?? a.description ?? a.unserializableValue ?? a.type;
        const s = typeof v === 'string' ? v : JSON.stringify(v);
        return redactText(String(s), 500);
      });
      pushConsole({ kind: 'console', type: p.type, args, ts: p.timestamp });
    });
    this.onEvent('Runtime.exceptionThrown', (p) => {
      const d = p.exceptionDetails ?? {};
      pushConsole({
        kind: 'exception',
        text: redactText(d.exception?.description ?? d.text ?? 'exception', 500),
      });
    });
    this.onEvent('Log.entryAdded', (p) => {
      const e = p.entry ?? {};
      if (e.level === 'error' || e.level === 'warning') {
        pushConsole({ kind: 'log', level: e.level, text: redactText(String(e.text ?? ''), 500) });
      }
    });
    this.onEvent('Network.requestWillBeSent', (p) => {
      const id = p.requestId;
      this.netPending.add(id);
      this.netRequests.set(id, {
        method: p.request?.method ?? 'GET',
        url: sanitizeUrl(p.request?.url ?? ''),
        resourceType: p.type ?? 'Other',
        status: null,
        failed: false,
        blocked: false,
      });
    });
    this.onEvent('Network.responseReceived', (p) => {
      const rec = this.netRequests.get(p.requestId);
      if (rec) {
        rec.status = p.response?.status ?? null;
        rec.mimeType = p.response?.mimeType ?? null;
      }
    });
    this.onEvent('Network.loadingFinished', (p) => {
      this.netPending.delete(p.requestId);
    });
    this.onEvent('Network.loadingFailed', (p) => {
      this.netPending.delete(p.requestId);
      const rec = this.netRequests.get(p.requestId);
      if (rec) {
        rec.failed = true;
        rec.errorText = p.blockedReason ? String(p.blockedReason) : (p.errorText ? String(p.errorText) : 'failed');
      }
    });
    this.onEvent('Fetch.requestPaused', async (p) => {
      const url = p.request?.url ?? '';
      const method = String(p.request?.method ?? 'GET').toUpperCase();
      let originAllowed = false;
      try {
        const u = new URL(url);
        originAllowed = ['data:', 'blob:', 'about:'].includes(u.protocol) || u.origin === ALLOWED_ORIGIN;
      } catch { originAllowed = false; }
      const mutationAllowed = SAFE_API_METHODS.has(method) || this.mutationsActive === true;
      if (originAllowed && mutationAllowed) {
        await this.send('Fetch.continueRequest', { requestId: p.requestId }, this.sessionId);
      } else {
        const reason = !originAllowed ? 'origin-not-allowed' : 'mutation-not-authorized';
        const rec = {
          method,
          url: sanitizeUrl(url),
          resourceType: p.resourceType ?? 'Other',
          blocked: true,
          reason,
        };
        this.events.blocked.push(rec);
        if (this.events.blocked.length > LIMITS.maxNetwork) this.events.blocked.shift();
        await this.send('Fetch.failRequest', { requestId: p.requestId, errorReason: 'BlockedByClient' }, this.sessionId);
      }
    });
  }

  async evaluate(expression, { timeoutMs = 10_000 } = {}) {
    if (!this.sessionId) throw new Error('browser not started');
    const res = await withTimeout(
      this.send('Runtime.evaluate', {
        expression,
        returnByValue: true,
        awaitPromise: true,
        userGesture: true,
      }, this.sessionId),
      timeoutMs, 'Runtime.evaluate',
    );
    if (res.exceptionDetails) {
      const d = res.exceptionDetails;
      throw new Error(`page evaluation failed: ${d.exception?.description ?? d.text ?? 'unknown'}`);
    }
    return res.result?.value;
  }

  async waitNetworkIdle(maxWaitMs = 4000) {
    const end = Date.now() + maxWaitMs;
    let quietSince = null;
    while (Date.now() < end) {
      if (this.netPending.size === 0) {
        if (quietSince === null) quietSince = Date.now();
        if (Date.now() - quietSince >= 250) return;
      } else {
        quietSince = null;
      }
      await sleep(50);
    }
  }

  async navigate(step) {
    const href = resolveOriginUrl(step);
    let loaded = false;
    const loadPromise = new Promise((resolve) => {
      this.onEvent('Page.loadEventFired', () => { loaded = true; resolve(); });
    });
    const nav = await withTimeout(this.send('Page.navigate', { url: href }, this.sessionId), 20_000, 'Page.navigate');
    if (nav.errorText) throw new Error(`navigation failed: ${nav.errorText}`);
    await Promise.race([loadPromise, sleep(15_000)]);
    const end = Date.now() + 10_000;
    while (Date.now() < end) {
      const ready = await this.evaluate('document.readyState');
      if (ready === 'complete') break;
      await sleep(100);
    }
    await this.waitNetworkIdle();
    const title = await this.evaluate('document.title');
    return { url: sanitizeUrl(await this.evaluate('location.href')), title: redactText(title, 200), loaded };
  }

  async runStep(step, opts = {}) {
    const allowMutations = Boolean(opts.allowMutations);
    if (!step || typeof step !== 'object' || typeof step.op !== 'string') {
      throw new Error('step must be an object with a string op');
    }
    switch (step.op) {
      case 'open':
        return this.navigate(step);
      case 'wait': {
        const ms = Number(step.ms ?? 0);
        if (!Number.isInteger(ms) || ms < 0 || ms > LIMITS.maxWaitMs) {
          throw new Error(`wait ms must be an integer 0..${LIMITS.maxWaitMs}`);
        }
        await sleep(ms);
        return { waitedMs: ms };
      }
      case 'waitFor': {
        const sel = validateSelector(step.selector);
        const timeout = Math.min(Number(step.timeoutMs ?? 5000), LIMITS.maxWaitForMs);
        const end = Date.now() + timeout;
        for (;;) {
          const ok = await this.evaluate(`Boolean(document.querySelector(${JSON.stringify(sel)}))`);
          if (ok) return { found: true };
          if (Date.now() > end) throw new Error(`waitFor timed out: ${sel}`);
          await sleep(100);
        }
      }
      case 'exists': {
        const sel = validateSelector(step.selector);
        const exists = await this.evaluate(`Boolean(document.querySelector(${JSON.stringify(sel)}))`);
        return { exists };
      }
      case 'read': {
        const sel = step.selector ? validateSelector(step.selector) : null;
        const expr = sel
          ? `(() => { const el = document.querySelector(${JSON.stringify(sel)}); return el ? el.innerText : null; })()`
          : 'document.body ? document.body.innerText : ""';
        const text = await this.evaluate(expr);
        if (text === null) throw new Error(`read: selector not found: ${sel}`);
        return { text: redactText(String(text), LIMITS.maxReadChars) };
      }
      case 'click': {
        const sel = validateSelector(step.selector);
        const rect = await this.evaluate(`(() => {
          const el = document.querySelector(${JSON.stringify(sel)});
          if (!el) return { error: 'not found' };
          el.scrollIntoView({ block: 'center', inline: 'center' });
          const r = el.getBoundingClientRect();
          if (r.width === 0 || r.height === 0) return { error: 'zero size' };
          return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
        })()`);
        if (rect.error) throw new Error(`click: ${sel} (${rect.error})`);
        await this.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: rect.x, y: rect.y }, this.sessionId);
        await this.send('Input.dispatchMouseEvent', { type: 'mousePressed', x: rect.x, y: rect.y, button: 'left', clickCount: 1 }, this.sessionId);
        await this.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: rect.x, y: rect.y, button: 'left', clickCount: 1 }, this.sessionId);
        await sleep(120);
        await this.waitNetworkIdle(1500);
        return { clicked: sel };
      }
      case 'fill': {
        const sel = validateSelector(step.selector);
        if (typeof step.value !== 'string' || step.value.length > 1000) {
          throw new Error('fill value must be a string up to 1000 chars');
        }
        const ok = await this.evaluate(`(() => {
          const el = document.querySelector(${JSON.stringify(sel)});
          if (!el) return 'not found';
          el.focus();
          const proto = el instanceof HTMLTextAreaElement ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
          const desc = Object.getOwnPropertyDescriptor(proto, 'value');
          if (desc && desc.set) desc.set.call(el, ${JSON.stringify(step.value)});
          else el.value = ${JSON.stringify(step.value)};
          el.dispatchEvent(new Event('input', { bubbles: true }));
          el.dispatchEvent(new Event('change', { bubbles: true }));
          return 'ok';
        })()`);
        if (ok !== 'ok') throw new Error(`fill: ${sel} (${ok})`);
        return { filled: sel, valueLength: step.value.length };
      }
      case 'press': {
        const key = String(step.key ?? '');
        const map = {
          Enter: { code: 'Enter', windowsVirtualKeyCode: 13 },
          Escape: { code: 'Escape', windowsVirtualKeyCode: 27 },
          Tab: { code: 'Tab', windowsVirtualKeyCode: 9 },
          ArrowDown: { code: 'ArrowDown', windowsVirtualKeyCode: 40 },
          ArrowUp: { code: 'ArrowUp', windowsVirtualKeyCode: 38 },
          Space: { code: 'Space', windowsVirtualKeyCode: 32 },
        };
        const km = map[key];
        if (!km) throw new Error('press: unsupported key (Enter, Escape, Tab, ArrowDown, ArrowUp, Space)');
        if (step.selector) {
          const sel = validateSelector(step.selector);
          const focused = await this.evaluate(`(() => { const el = document.querySelector(${JSON.stringify(sel)}); if (!el) return false; el.focus(); return true; })()`);
          if (!focused) throw new Error(`press: selector not found: ${sel}`);
        }
        await this.send('Input.dispatchKeyEvent', {
          type: 'rawKeyDown', key, code: km.code, windowsVirtualKeyCode: km.windowsVirtualKeyCode,
          nativeVirtualKeyCode: km.windowsVirtualKeyCode,
        }, this.sessionId);
        await this.send('Input.dispatchKeyEvent', {
          type: 'keyUp', key, code: km.code, windowsVirtualKeyCode: km.windowsVirtualKeyCode,
          nativeVirtualKeyCode: km.windowsVirtualKeyCode,
        }, this.sessionId);
        await sleep(120);
        await this.waitNetworkIdle(1500);
        return { pressed: key };
      }
      case 'api': {
        const method = String(step.method ?? 'GET').toUpperCase();
        if (!API_METHODS.has(method)) throw new Error('api: unsupported method');
        if (MUTATING_API_METHODS.has(method) && !(allowMutations && this.mutationsActive && this.mutationAuthorization)) {
          throw new Error('api: state-changing method requires session-level mutation authorisation');
        }
        const apiPath = validateApiPath(step.path ?? '');
        if (SAFE_API_METHODS.has(method) && step.body !== undefined) {
          throw new Error('api: GET/HEAD/OPTIONS must not have a body');
        }
        const body = step.body === undefined ? null : JSON.stringify(step.body);
        if (body && body.length > 8000) throw new Error('api: body too large');
        const expr = `(async () => {
          const init = { method: ${JSON.stringify(method)}, credentials: 'include', headers: {} };
          if (${JSON.stringify(body)} !== null) {
            init.headers['content-type'] = 'application/json';
            init.body = ${JSON.stringify(body)};
          }
          const r = await fetch(${JSON.stringify(apiPath)}, init);
          const text = await r.text();
          return { status: r.status, contentType: r.headers.get('content-type') || '', body: text };
        })()`;
        const res = await this.evaluate(expr, { timeoutMs: 15_000 });
        let bodyText = String(res.body ?? '');
        const truncated = bodyText.length > LIMITS.maxBodyChars;
        const sliced = bodyText.slice(0, LIMITS.maxBodyChars);
        let safeBody;
        try {
          safeBody = JSON.stringify(redactValue(JSON.parse(sliced)));
        } catch {
          safeBody = redactText(sliced, LIMITS.maxBodyChars);
        }
        return {
          status: res.status,
          contentType: res.contentType,
          body: safeBody.slice(0, LIMITS.maxBodyChars),
          bodyTruncated: truncated,
          bodyRedacted: true,
        };
      }
      case 'cookies': {
        const all = await this.send('Network.getAllCookies', {}, this.sessionId);
        return { cookies: mapCookieMetadata(all.cookies) };
      }
      case 'network':
        return { requests: this.events.network, blocked: this.events.blocked };
      case 'console':
        return { entries: this.events.console };
      case 'screenshot': {
        const name = String(step.name ?? '');
        if (!EVIDENCE_NAME_RE.test(name)) {
          throw new Error('screenshot name must match ^[a-z0-9][a-z0-9-]{0,39}$');
        }
        await this.evaluate(`(() => {
          let s = document.getElementById('__qa_redact__');
          if (!s) {
            s = document.createElement('style');
            s.id = '__qa_redact__';
            s.textContent = ${JSON.stringify(SCREENSHOT_REDACT_CSS)};
            document.documentElement.appendChild(s);
          }
          return true;
        })()`);
        const shot = await this.send('Page.captureScreenshot', { format: 'png', fromSurface: true }, this.sessionId);
        await this.evaluate(`(() => { const s = document.getElementById('__qa_redact__'); if (s) s.remove(); return true; })()`);
        const file = path.join(this.evidenceDir, `${this.runId}-${name}.png`);
        const bytes = Buffer.from(shot.data, 'base64');
        writeFileSync(file, bytes, { mode: 0o600 });
        this.screenshots.push({ name, path: file, bytes: bytes.length, sha256: sha256(bytes) });
        return { path: file, bytes: bytes.length, sha256: sha256(bytes) };
      }
      default:
        throw new Error(`unsupported op: ${step.op}`);
    }
  }

  async runScenario(steps, opts = {}) {
    const allowMutations = Boolean(opts.allowMutations);
    validateScenarioSteps(steps, { allowMutations });
    if (allowMutations && !this.mutationAuthorization) {
      throw new Error('allowMutations requires a session-level mutation authorization');
    }
    this.evidenceDir = prepareEvidenceDir(this.evidenceDir);
    this.mutationsActive = Boolean(allowMutations && this.mutationAuthorization);
    const started = Date.now();
    const deadline = started + LIMITS.maxRuntimeMs;
    const record = {
      runId: this.runId,
      origin: ALLOWED_ORIGIN,
      startedAt: new Date().toISOString(),
      ok: false,
      allowMutations,
      mutationAuthorized: Boolean(this.mutationAuthorization),
      spkiPinned: Boolean(this.spkiSha256),
      steps: [],
      screenshots: [],
      limitations: LIMITATIONS,
    };
    let evidenceError = null;
    try {
      await this.start();
      record.sandbox = { executable: this.sandboxExecPath, profileSha256: this.profileHash };
      for (let i = 0; i < steps.length; i += 1) {
        if (Date.now() > deadline) throw new Error('scenario runtime limit exceeded');
        const step = steps[i];
        try {
          const result = await this.runStep(step, { allowMutations });
          record.steps.push({ index: i, op: step.op, ok: true, result });
        } catch (err) {
          const safeError = redactText(String(err.message ?? err), 500);
          record.steps.push({ index: i, op: step?.op ?? null, ok: false, error: safeError });
          record.failedStep = { index: i, op: step?.op ?? null, error: safeError };
          throw err;
        }
      }
      const cookies = await this.runStep({ op: 'cookies' }, { allowMutations }).catch(() => ({ cookies: [] }));
      const page = await this.evaluate('({ url: location.href, title: document.title })').catch(() => ({}));
      record.finalUrl = sanitizeUrl(page.url ?? '');
      record.title = redactText(page.title ?? '', 200);
      record.cookies = cookies.cookies;
      record.console = this.events.console;
      record.network = Array.from(this.netRequests.values());
      record.blockedRequests = this.events.blocked;
      record.screenshots = this.screenshots;
      record.ok = true;
    } catch (err) {
      record.error = redactText(String(err.message ?? err), 500);
      record.cookies = [];
      record.console = this.events.console;
      record.network = Array.from(this.netRequests.values());
      record.blockedRequests = this.events.blocked;
      record.screenshots = this.screenshots;
      record.title = null;
      // Never call CDP on an exited/dead child; skip secondary capture when not alive.
      if (this.isBrowserAlive()) {
        try { record.cookies = (await this.runStep({ op: 'cookies' }, { allowMutations })).cookies; } catch { record.cookies = []; }
        try {
          const page = await this.evaluate('({ url: location.href, title: document.title })');
          record.finalUrl = sanitizeUrl(page.url ?? '');
          record.title = redactText(page.title ?? '', 200);
        } catch { /* ignore secondary capture failure */ }
      }
    } finally {
      record.finishedAt = new Date().toISOString();
      const resultFile = path.join(this.evidenceDir, `qa-run-${this.runId}.json`);
      try {
        const content = JSON.stringify(record, null, 2) + '\n';
        writeEvidenceFile(resultFile, content);
        const resultSha256 = sha256(Buffer.from(content));
        const manifest = {
          schema: 'qa-browser-evidence-manifest/v1',
          runId: this.runId,
          origin: ALLOWED_ORIGIN,
          resultFile,
          resultBytes: Buffer.byteLength(content),
          resultSha256,
          screenshots: this.screenshots.map(({ name, path: p, bytes, sha256: h }) => ({ name, path: p, bytes, sha256: h })),
          profileSha256: this.profileHash,
          spkiPinned: Boolean(this.spkiSha256),
          mutationAuthorized: Boolean(this.mutationAuthorization),
          allowMutations,
          startedAt: record.startedAt,
          finishedAt: record.finishedAt,
        };
        const manifestFile = path.join(this.evidenceDir, `qa-run-${this.runId}.manifest.json`);
        const manifestContent = JSON.stringify(manifest, null, 2) + '\n';
        writeEvidenceFile(manifestFile, manifestContent);
        record.resultFile = resultFile;
        record.resultSha256 = resultSha256;
        record.manifestFile = manifestFile;
        record.manifestSha256 = sha256(Buffer.from(manifestContent));
      } catch (writeErr) {
        evidenceError = writeErr;
        record.ok = false;
        record.error = redactText(`evidence write failed: ${writeErr.message ?? writeErr}`, 500);
      }
      this.mutationsActive = false;
      await this.close();
    }
    if (evidenceError) throw new Error(record.error ?? 'evidence write failed');
    return record;
  }

  async close() {
    try {
      if (this.child && !this.exited && this.isBrowserAlive()) {
        try { await withTimeout(this.send('Browser.close', {}), 2000, 'Browser.close'); } catch { /* ignore */ }
        await sleep(150);
        if (!this.exited) {
          try { this.child.kill('SIGTERM'); } catch { /* ignore */ }
          await sleep(800);
          if (!this.exited) {
            try { this.child.kill('SIGKILL'); } catch { /* ignore */ }
          }
        }
      } else if (this.child && !this.exited) {
        try { this.child.kill('SIGTERM'); } catch { /* ignore */ }
      }
    } finally {
      if (this.runTmp) {
        try { rmSync(this.runTmp, { recursive: true, force: true }); } catch { /* ignore */ }
      }
      // Deliberately does not delete com.google.Chrome.* directories in the shared system temp:
      // that could touch another running user Chrome instance's temp directories.
    }
  }
}

export { LIMITS as LIMIT_CONFIG, sha256, sleep };
