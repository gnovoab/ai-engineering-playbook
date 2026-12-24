// QA browser core — restricted headless Chrome runner (POC, security review required).
//
// Design intent (see SECURITY-REVIEW.md):
// - one origin only: https://127.0.0.1:14280 (CSP-independent CDP request interception + OS sandbox)
// - Chrome runs inside macOS seatbelt (sandbox-exec) with network restricted to localhost:14280,
//   writes restricted to an ephemeral run dir + system temp, reads of the user home denied
// - fixed command vocabulary (no shell, no arbitrary navigation, no OS file API)
// - redacted screenshots to one evidence folder; cookie values never written to evidence
import { spawn } from 'node:child_process';
import {
  chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync, realpathSync,
  rmSync, writeFileSync,
} from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';

export const ALLOWED_ORIGIN = 'https://127.0.0.1:14280';
export const EVIDENCE_DIR = path.join(
  homedir(), 'agents-setup', 'isolated-runtime', 'product-qa-browser', 'evidence',
);
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const SANDBOX_EXEC = '/usr/bin/sandbox-exec';
const SYSTEM_TMP = existsSync(tmpdir()) ? realpathSync(tmpdir()) : tmpdir();
const EVIDENCE_DIR_RE = /^[a-z0-9][a-z0-9-]{0,39}$/;
const LIMITS = {
  maxSteps: 80,
  maxRuntimeMs: 120_000,
  maxReadChars: 8000,
  maxBodyChars: 4000,
  maxNetwork: 200,
  maxConsole: 200,
  maxWaitMs: 5000,
  maxWaitForMs: 15_000,
};
const LIMITATIONS = [
  'POC for independent security review; it does not itself change Product QA permissions or runtime configuration.',
  'Host-lane (owner macOS user) tool: sandbox-exec is a technical control inside the host lane, not a full account/VM boundary.',
  'Chrome runs with its own renderer sandbox disabled (--no-sandbox) because nested seatbelt is refused; the outer seatbelt profile applies to the whole Chrome process tree.',
  'OS-level network allowlist is TCP localhost:14280; strict scheme+host origin is additionally enforced by CDP request interception (Fetch domain).',
  'Screenshot redaction hides input/textarea text and [data-sensitive]/[data-qa-redact] elements; it is best-effort and does not sanitise arbitrary page content.',
  'Cookie values are not returned or stored; only names, flags, domains, paths and lengths.',
];

// ---------------------------------------------------------------------------
// helpers

function sha256(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

function newRunId() {
  return `${new Date().toISOString().replace(/[-:.TZ]/g, '')}-${crypto.randomBytes(3).toString('hex')}`;
}

function withTimeout(promise, ms, label) {
  let timer;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error(`${label} timed out after ${ms}ms`)), ms);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function sanitizeUrl(raw) {
  try {
    const u = new URL(raw);
    return `${u.origin}${u.pathname}${u.search ? '?<redacted>' : ''}`;
  } catch {
    return '<invalid-url>';
  }
}

function validateSelector(selector) {
  if (typeof selector !== 'string' || selector.length === 0 || selector.length > 300) {
    throw new Error('selector must be a non-empty string up to 300 chars');
  }
  return selector;
}

function resolveOriginUrl(step) {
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

function validateApiPath(apiPath) {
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

function buildSandboxProfile(runTmp) {
  const esc = (s) => `"${s.replace(/\\/g, '\\\\').replace(/"/g, '\\"')}"`;
  return [
    '(version 1)',
    '(allow default)',
    '(deny network*)',
    `(allow network-outbound (remote ip "localhost:14280"))`,
    `(allow network-bind (local unix-socket (subpath ${esc(SYSTEM_TMP)})))`,
    '(deny file-write*)',
    `(allow file-write* (subpath ${esc(runTmp)}))`,
    `(allow file-write* (subpath ${esc(SYSTEM_TMP)}))`,
    '(allow file-write-data (literal "/dev/null"))',
    `(deny file-read* (subpath ${esc(homedir())}))`,
    '',
  ].join('\n');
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
    this.child = null;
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
    this.chromeTempBefore = new Set();
  }

  onEvent(method, fn) {
    this.handlers.set(method, fn);
  }

  send(method, params = {}, sessionId) {
    const id = ++this.seq;
    const msg = { id, method, params };
    if (sessionId) msg.sessionId = sessionId;
    if (!this.child) return Promise.reject(new Error('browser not started'));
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
    this.child.stdio[3].write(JSON.stringify(msg) + '\0');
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
    if (!existsSync(CHROME)) throw new Error('Chrome binary not found; fail closed');
    if (!existsSync(SANDBOX_EXEC)) throw new Error('sandbox-exec not found; fail closed');
    mkdirSync(this.evidenceDir, { recursive: true, mode: 0o700 });

    try {
      for (const name of readdirSync(SYSTEM_TMP)) {
        if (name.startsWith('com.google.Chrome.')) this.chromeTempBefore.add(name);
      }
    } catch { /* best effort cleanup baseline */ }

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

    const args = [
      '-f', profilePath, CHROME,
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
      `--user-data-dir=${path.join(this.runTmp, 'profile')}`,
      '--ignore-certificate-errors', // local stack uses a self-signed certificate
      '--window-size=1440,1000',
      '--remote-debugging-pipe',
      'about:blank',
    ];
    const childEnv = {
      HOME: path.join(this.runTmp, 'home'),
      TMPDIR: path.join(this.runTmp, 'tmp'),
      PATH: '/usr/bin:/bin:/usr/sbin:/sbin',
      LANG: 'C.UTF-8',
      TZ: 'UTC',
    };
    this.child = spawn(SANDBOX_EXEC, args, {
      stdio: ['ignore', 'ignore', 'pipe', 'pipe', 'pipe'],
      env: childEnv,
      cwd: this.runTmp,
    });
    this.child.on('exit', (code, signal) => {
      this.exited = true;
      for (const { reject } of this.pending.values()) {
        reject(new Error(`browser exited (code=${code} signal=${signal})`));
      }
      this.pending.clear();
    });
    this.child.stderr.on('data', (d) => {
      const text = d.toString('utf8');
      this.stderrTail.push(text.slice(0, 1000));
      if (this.stderrTail.length > 20) this.stderrTail.shift();
    });
    this.child.stdio[4].on('data', (d) => {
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
        return String(s).slice(0, 500);
      });
      pushConsole({ kind: 'console', type: p.type, args, ts: p.timestamp });
    });
    this.onEvent('Runtime.exceptionThrown', (p) => {
      const d = p.exceptionDetails ?? {};
      pushConsole({
        kind: 'exception',
        text: (d.exception?.description ?? d.text ?? 'exception').slice(0, 500),
      });
    });
    this.onEvent('Log.entryAdded', (p) => {
      const e = p.entry ?? {};
      if (e.level === 'error' || e.level === 'warning') {
        pushConsole({ kind: 'log', level: e.level, text: String(e.text ?? '').slice(0, 500) });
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
      let allowed = false;
      try {
        const u = new URL(url);
        allowed = ['data:', 'blob:', 'about:'].includes(u.protocol) || u.origin === ALLOWED_ORIGIN;
      } catch { allowed = false; }
      if (allowed) {
        await this.send('Fetch.continueRequest', { requestId: p.requestId }, this.sessionId);
      } else {
        const rec = {
          method: p.request?.method ?? 'GET',
          url: sanitizeUrl(url),
          resourceType: p.resourceType ?? 'Other',
          blocked: true,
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
    // readyState poll (SPA / slow assets) and bounded network-idle wait
    const end = Date.now() + 10_000;
    while (Date.now() < end) {
      const ready = await this.evaluate('document.readyState');
      if (ready === 'complete') break;
      await sleep(100);
    }
    await this.waitNetworkIdle();
    const title = await this.evaluate('document.title');
    return { url: sanitizeUrl(await this.evaluate('location.href')), title, loaded };
  }

  async runStep(step) {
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
        return { text: String(text).slice(0, LIMITS.maxReadChars) };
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
        if (!['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS'].includes(method)) {
          throw new Error('api: unsupported method');
        }
        const apiPath = validateApiPath(step.path ?? '');
        if (method === 'GET' || method === 'HEAD') {
          if (step.body !== undefined) throw new Error('api: GET/HEAD must not have a body');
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
          return { status: r.status, contentType: r.headers.get('content-type') || '', body: text.slice(0, ${LIMITS.maxBodyChars}) };
        })()`;
        const res = await this.evaluate(expr, { timeoutMs: 15_000 });
        return res;
      }
      case 'cookies': {
        const all = await this.send('Network.getAllCookies', {}, this.sessionId);
        const host = new URL(ALLOWED_ORIGIN).hostname;
        const list = (all.cookies ?? [])
          .filter((c) => c.domain === host)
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
        return { cookies: list };
      }
      case 'network': {
        return { requests: this.events.network, blocked: this.events.blocked };
      }
      case 'console': {
        return { entries: this.events.console };
      }
      case 'screenshot': {
        const name = String(step.name ?? '');
        if (!EVIDENCE_DIR_RE.test(name)) {
          throw new Error('screenshot name must match ^[a-z0-9][a-z0-9-]{0,39}$');
        }
        await this.evaluate(`(() => {
          let s = document.getElementById('__qa_redact__');
          if (!s) {
            s = document.createElement('style');
            s.id = '__qa_redact__';
            s.textContent = 'input,textarea{color:transparent!important;-webkit-text-security:disc!important;caret-color:transparent!important}[data-sensitive],[data-qa-redact]{visibility:hidden!important}';
            document.documentElement.appendChild(s);
          }
          return true;
        })()`);
        const shot = await this.send('Page.captureScreenshot', { format: 'png', fromSurface: true }, this.sessionId);
        await this.evaluate(`(() => { const s = document.getElementById('__qa_redact__'); if (s) s.remove(); return true; })()`);
        const file = path.join(this.evidenceDir, `${this.runId}-${name}.png`);
        const bytes = Buffer.from(shot.data, 'base64');
        writeFileSync(file, bytes, { mode: 0o600 });
        this.screenshots.push({ name, path: file, bytes: bytes.length });
        return { path: file, bytes: bytes.length };
      }
      default:
        throw new Error(`unsupported op: ${step.op}`);
    }
  }

  async runScenario(steps) {
    if (!Array.isArray(steps) || steps.length === 0) throw new Error('scenario must be a non-empty array');
    if (steps.length > LIMITS.maxSteps) throw new Error(`scenario exceeds ${LIMITS.maxSteps} steps`);
    const started = Date.now();
    const deadline = started + LIMITS.maxRuntimeMs;
    const record = {
      runId: this.runId,
      origin: ALLOWED_ORIGIN,
      startedAt: new Date().toISOString(),
      ok: false,
      steps: [],
      screenshots: [],
      limitations: LIMITATIONS,
    };
    try {
      await this.start();
      record.sandbox = { executable: SANDBOX_EXEC, profileSha256: this.profileHash };
      for (let i = 0; i < steps.length; i += 1) {
        if (Date.now() > deadline) throw new Error('scenario runtime limit exceeded');
        const step = steps[i];
        try {
          const result = await this.runStep(step);
          record.steps.push({ index: i, op: step.op, ok: true, result });
        } catch (err) {
          record.steps.push({ index: i, op: step?.op ?? null, ok: false, error: String(err.message ?? err) });
          record.failedStep = { index: i, op: step?.op ?? null, error: String(err.message ?? err) };
          throw err;
        }
      }
      // always capture final state evidence
      const cookies = await this.runStep({ op: 'cookies' }).catch(() => ({ cookies: [] }));
      const page = await this.evaluate('({ url: location.href, title: document.title })').catch(() => ({}));
      record.finalUrl = sanitizeUrl(page.url ?? '');
      record.title = page.title ?? null;
      record.cookies = cookies.cookies;
      record.console = this.events.console;
      record.network = Array.from(this.netRequests.values());
      record.blockedRequests = this.events.blocked;
      record.screenshots = this.screenshots;
      record.ok = true;
    } catch (err) {
      record.error = String(err.message ?? err);
      // keep the evidence gathered before failure
      try { record.cookies = (await this.runStep({ op: 'cookies' })).cookies; } catch { record.cookies = []; }
      record.console = this.events.console;
      record.network = Array.from(this.netRequests.values());
      record.blockedRequests = this.events.blocked;
      record.screenshots = this.screenshots;
      record.title = await this.evaluate('document.title').catch(() => null);
    } finally {
      record.finishedAt = new Date().toISOString();
      // never persist input values or cookie values; network URLs are sanitized already
      const resultFile = path.join(this.evidenceDir, `qa-run-${this.runId}.json`);
      try {
        writeFileSync(resultFile, JSON.stringify(record, null, 2) + '\n', { mode: 0o600 });
        record.resultFile = resultFile;
      } catch { /* ignore */ }
      await this.close();
    }
    return record;
  }

  async close() {
    try {
      if (this.child && !this.exited) {
        try { await withTimeout(this.send('Browser.close', {}), 2000, 'Browser.close'); } catch { /* ignore */ }
        await sleep(150);
        if (!this.exited) {
          try { this.child.kill('SIGTERM'); } catch { /* ignore */ }
          await sleep(800);
          if (!this.exited) {
            try { this.child.kill('SIGKILL'); } catch { /* ignore */ }
          }
        }
      }
    } finally {
      if (this.runTmp) {
        try { rmSync(this.runTmp, { recursive: true, force: true }); } catch { /* ignore */ }
      }
      // remove Chrome profile/temp dirs created by this run in the shared system temp
      try {
        for (const name of readdirSync(SYSTEM_TMP)) {
          if (name.startsWith('com.google.Chrome.') && !this.chromeTempBefore.has(name)) {
            try {
              const p = path.join(SYSTEM_TMP, name);
              const st = lstatSync(p);
              if (st.mtimeMs >= Date.parse(this.startedAt ?? new Date().toISOString())) {
                rmSync(p, { recursive: true, force: true });
              }
            } catch { /* best effort */ }
          }
        }
      } catch { /* best effort */ }
    }
  }
}

export { LIMITS, LIMITATIONS, sha256, sanitizeUrl };
