import test from 'node:test';
import assert from 'node:assert/strict';
import {
  chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, realpathSync, rmSync, symlinkSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import {
  ALLOWED_ORIGIN, BrowserSession, buildChromeArgs, buildChildEnv, buildSandboxProfile,
  createMutationAuthorization, LIMITS, mapCookieMetadata, prepareEvidenceDir, redactText,
  redactValue, resolveHomeDir, resolveOriginUrl, sanitizeUrl, SCREENSHOT_REDACT_CSS,
  validateApiPath, validateMutationAuthorization, validateScenarioSteps, validateSelector,
  validateSpkiSha256, withTimeout,
} from '../qa-browser-core.mjs';

const tmp = '/private/var/folders/test/T/qa-browser-run';

test('sandbox profile is deny-default with explicit system/Chrome/runTmp allowances and no broad temp write', () => {
  const p = buildSandboxProfile(tmp);
  const lines = p.split('\n');
  assert.ok(lines.includes('(deny default)'));
  assert.ok(!lines.includes('(allow default)'));
  assert.ok(lines.includes('(deny network*)'));
  assert.ok(lines.includes('(allow network-outbound (remote ip "localhost:14280"))'));
  assert.ok(!p.includes('network-bind'));
  assert.ok(!p.includes('network-inbound'));
  assert.ok(lines.includes('(deny file-write*)'));
  assert.ok(lines.includes(`(allow file-write* (subpath "${tmp}"))`));
  assert.ok(!lines.some((l) => l.includes('file-write*') && l.includes('file-write* (subpath "/private/var/folders")')));
  assert.ok(lines.includes(`(allow file-read* (subpath "${tmp}"))`));
  assert.ok(lines.includes('(allow file-read* (subpath "/Applications/Google Chrome.app"))'));
  assert.ok(lines.includes('(allow file-read* (subpath "/System"))'));
  assert.ok(lines.includes('(allow file-read* (subpath "/usr"))'));
  assert.ok(lines.includes('(allow process-exec (subpath "/Applications/Google Chrome.app"))'));
  assert.ok(lines.includes(`(deny file-read* (subpath ${JSON.stringify(resolveHomeDir())}))`));
  assert.throws(() => buildSandboxProfile('relative/path'), /absolute/);
  assert.throws(() => buildSandboxProfile('/tmp/bad\npath'), /control/);
  const probe = buildSandboxProfile(tmp, { home: '/tmp/fake-home', probeExec: ['/bin/cat'] });
  assert.ok(probe.includes('(allow process-exec (literal "/bin/cat"))'));
  assert.ok(probe.includes('(deny file-read* (subpath "/tmp/fake-home"))'));
});

test('Chrome args use mock keychain, isolated profile, no global cert ignore; SPKI pin optional/validated', () => {
  const args = buildChromeArgs({ runTmp: tmp, profilePath: `${tmp}/sandbox.sb`, spkiSha256: null });
  assert.ok(args.includes('--use-mock-keychain'));
  assert.ok(args.includes('--password-store=basic'));
  assert.ok(args.includes('--no-sandbox'));
  assert.ok(args.some((a) => a === `--user-data-dir=${tmp}/profile`));
  assert.ok(!args.includes('--ignore-certificate-errors'));
  assert.ok(!args.some((a) => a.startsWith('--ignore-certificate-errors-spki-list=')));
  const pin = 'A'.repeat(43) + '=';
  const pinned = buildChromeArgs({ runTmp: tmp, profilePath: `${tmp}/sandbox.sb`, spkiSha256: pin });
  assert.ok(pinned.includes(`--ignore-certificate-errors-spki-list=${pin}`));
  assert.throws(() => validateSpkiSha256('not-base64'), /spkiSha256/);
  assert.equal(validateSpkiSha256(''), null);
  const env = buildChildEnv(tmp);
  assert.equal(env.HOME, `${tmp}/home`);
  assert.equal(env.TMPDIR, `${tmp}/tmp`);
  assert.deepEqual(Object.keys(env).sort(), ['HOME', 'LANG', 'PATH', 'TMPDIR', 'TZ']);
  assert.throws(() => new BrowserSession({ spkiSha256: 'Bad!' }), /spkiSha256/);
});

test('origin/path/selector validation fail closed', () => {
  assert.equal(resolveOriginUrl({ path: '/' }), `${ALLOWED_ORIGIN}/`);
  assert.equal(resolveOriginUrl({ url: `${ALLOWED_ORIGIN}/api/x?y=1` }), `${ALLOWED_ORIGIN}/api/x?y=1`);
  assert.throws(() => resolveOriginUrl({ url: 'https://example.com/' }), /origin not allowed/);
  assert.throws(() => resolveOriginUrl({ url: '//evil.example/x' }), /protocol-relative/);
  assert.throws(() => resolveOriginUrl({ url: 'https://user:pass@127.0.0.1:14280/' }), /credentials/);
  assert.throws(() => resolveOriginUrl({ path: '/x\nHost: evil' }), /single-line/);
  assert.equal(validateApiPath('/api/wallet?x=1'), '/api/wallet?x=1');
  assert.throws(() => validateApiPath('//evil.example/x'), /single/);
  assert.throws(() => validateApiPath('https://example.com/x'), /single/);
  assert.throws(() => validateApiPath('/x\n'), /single-line/);
  assert.throws(() => validateSelector(''), /selector/);
  assert.throws(() => validateSelector('a'.repeat(301)), /selector/);
});

test('sanitizeUrl and redaction cover data URLs, path secrets, auth remainder, Basic/objects', () => {
  assert.equal(sanitizeUrl('https://127.0.0.1:14280/path?token=secret'), 'https://127.0.0.1:14280/path?<redacted>');
  assert.equal(sanitizeUrl('data:text/plain;base64,c2VjcmV0'), 'data:<redacted>');
  assert.equal(sanitizeUrl('blob:https://127.0.0.1:14280/secret-id'), 'blob:<redacted>');
  assert.equal(
    sanitizeUrl('https://127.0.0.1:14280/api/abcdefghijklmnopqrstuvwxyz012345'),
    'https://127.0.0.1:14280/api/<redacted>',
  );
  assert.equal(redactText('Authorization: Bearer abc.def.ghi password=secret'), 'Authorization: <redacted>');
  assert.equal(redactText('Proxy-Authorization: Basic testtoken'), 'Proxy-Authorization: <redacted>');
  assert.equal(redactText('Basic testtoken'), '<redacted>');
  assert.match(redactText('data:text/plain,secret'), /<redacted-data-url>/);
  assert.match(redactText('jwt eyJa.eyJb.sig'), /<redacted-jwt>/);
  assert.match(
    redactText('see https://127.0.0.1:14280/api/abcdefghijklmnopqrstuvwxyz012345?token=secret'),
    /https:\/\/127\.0\.0\.1:14280\/api\/<redacted>\?<redacted>/,
  );
  const redacted = redactValue({
    ok: true,
    password: 'fixture-password-not-real',
    data: 'data:text/plain,secret',
    nested: { accessToken: 'abc', keep: 'value', headers: { authorization: { scheme: 'Bearer', value: 'x' }, 'proxy-authorization': 'Basic x' } },
    list: [{ cookie: 'sid=1' }, { name: 'safe' }],
  });
  assert.equal(redacted.ok, true);
  assert.equal(redacted.password, '<redacted>');
  assert.match(redacted.data, /<redacted-data-url>/);
  assert.equal(redacted.nested.accessToken, '<redacted>');
  assert.equal(redacted.nested.headers.authorization, '<redacted>');
  assert.equal(redacted.nested.headers['proxy-authorization'], '<redacted>');
  assert.equal(redacted.nested.keep, 'value');
  assert.equal(redacted.list[0].cookie, '<redacted>');
  assert.equal(redacted.list[1].name, 'safe');
});

test('scenario validation accepts read-only steps and rejects invalid/oversized/mutating-by-default steps', () => {
  const ok = [
    { op: 'open', path: '/' },
    { op: 'waitFor', selector: '#app', timeoutMs: 2000 },
    { op: 'read' },
    { op: 'api', path: '/api/transactions' },
    { op: 'cookies' },
    { op: 'screenshot', name: 'home-1' },
  ];
  assert.equal(validateScenarioSteps(ok), true);
  assert.throws(() => validateScenarioSteps([]), /non-empty/);
  assert.throws(() => validateScenarioSteps(Array.from({ length: LIMITS.maxSteps + 1 }, () => ({ op: 'wait', ms: 0 }))), /exceeds/);
  assert.throws(() => validateScenarioSteps([{ op: 'shell' }]), /unsupported op/);
  assert.throws(() => validateScenarioSteps([{ op: 'open', url: 'https://evil.example/' }]), /origin not allowed/);
  assert.throws(() => validateScenarioSteps([{ op: 'click', selector: 'a'.repeat(301) }]), /selector/);
  assert.throws(() => validateScenarioSteps([{ op: 'wait', ms: LIMITS.maxWaitMs + 1 }]), /wait ms/);
  assert.throws(() => validateScenarioSteps([{ op: 'press', key: 'F1' }]), /unsupported key/);
  assert.throws(() => validateScenarioSteps([{ op: 'fill', selector: '#x', value: 'a'.repeat(1001) }]), /fill value/);
  assert.throws(() => validateScenarioSteps([{ op: 'api', path: '/api/transfer', method: 'POST', body: { amount: 1 } }]), /allowMutations/);
  assert.equal(validateScenarioSteps([{ op: 'api', path: '/api/transfer', method: 'POST', body: { amount: 1 } }], { allowMutations: true }), true);
  assert.throws(() => validateScenarioSteps([{ op: 'api', path: '/api/x', method: 'GET', body: {} }]), /must not have a body/);
  assert.throws(() => validateScenarioSteps([{ op: 'api', path: '/api/x', method: 'POST', body: { blob: 'a'.repeat(9000) } }], { allowMutations: true }), /body too large/);
  assert.throws(() => validateScenarioSteps([{ op: 'screenshot', name: '../escape' }]), /screenshot name/);
});

test('cookie metadata mapping filters host and redacts values; screenshot CSS covers inputs/editables', () => {
  const mapped = mapCookieMetadata([
    { name: 'sid', value: 'secret-value', domain: '127.0.0.1', path: '/', secure: true, httpOnly: true, sameSite: 'Strict', session: true, expires: 123 },
    { name: 'other', value: 'x', domain: 'example.com', path: '/' },
  ]);
  assert.equal(mapped.length, 1);
  assert.equal(mapped[0].name, 'sid');
  assert.equal(mapped[0].value, '<redacted>');
  assert.equal(mapped[0].valueLength, 'secret-value'.length);
  assert.equal(mapped[0].secure, true);
  assert.equal(mapped[0].httpOnly, true);
  assert.equal(mapped[0].domain, '127.0.0.1');
  assert.match(SCREENSHOT_REDACT_CSS, /input,textarea,select/);
  assert.match(SCREENSHOT_REDACT_CSS, /contenteditable/);
  assert.match(SCREENSHOT_REDACT_CSS, /\[data-sensitive\]/);
  assert.equal(validateScenarioSteps([{ op: 'screenshot', name: 'ok-1' }]), true);
});

test('mutation authorization is structured and Fetch interception default-denies UI/JS writes', async () => {
  const auth = createMutationAuthorization({ authorizedBy: 'unit-test', reason: 'negative/positive fixture' });
  assert.ok(validateMutationAuthorization(auth));
  assert.equal(validateMutationAuthorization({ ...auth, authorized: false }), null);
  assert.equal(validateMutationAuthorization({ ...auth, origin: 'https://evil.example' }), null);
  assert.throws(() => new BrowserSession({ mutationAuthorization: { authorized: true } }), /invalid session-level mutation/);
  await assert.rejects(
    () => new BrowserSession({ evidenceDir: path.join(tmp, 'unused') }).runScenario(
      [{ op: 'api', path: '/api/transfer', method: 'POST', body: { amount: 1 } }],
      { allowMutations: true },
    ),
    /session-level mutation authorization/,
  );

  const makeHandler = (opts = {}) => {
    const calls = [];
    const s = new BrowserSession(opts);
    s.sessionId = 'test-session';
    s.send = async (method, params) => { calls.push({ method, params }); return {}; };
    s.registerHandlers();
    return { s, calls, handler: s.handlers.get('Fetch.requestPaused') };
  };

  const denied = makeHandler();
  await denied.handler({ requestId: '1', request: { method: 'POST', url: `${ALLOWED_ORIGIN}/api/transfer` }, resourceType: 'Fetch' });
  assert.equal(denied.calls[0].method, 'Fetch.failRequest');
  assert.equal(denied.s.events.blocked.length, 1);
  assert.equal(denied.s.events.blocked[0].method, 'POST');
  assert.equal(denied.s.events.blocked[0].reason, 'mutation-not-authorized');
  assert.equal(denied.s.events.blocked[0].blocked, true);

  const safe = makeHandler();
  await safe.handler({ requestId: '2', request: { method: 'GET', url: `${ALLOWED_ORIGIN}/api/x` }, resourceType: 'Fetch' });
  assert.equal(safe.calls[0].method, 'Fetch.continueRequest');

  const crossOrigin = makeHandler();
  await crossOrigin.handler({ requestId: '3', request: { method: 'POST', url: 'https://evil.example/api' }, resourceType: 'Fetch' });
  assert.equal(crossOrigin.calls[0].method, 'Fetch.failRequest');
  assert.equal(crossOrigin.s.events.blocked[0].reason, 'origin-not-allowed');

  const trusted = makeHandler({ mutationAuthorization: auth });
  trusted.s.mutationsActive = true;
  await trusted.handler({ requestId: '4', request: { method: 'POST', url: `${ALLOWED_ORIGIN}/api/transfer` }, resourceType: 'Fetch' });
  assert.equal(trusted.calls[0].method, 'Fetch.continueRequest');
  assert.equal(trusted.s.events.blocked.length, 0);
});

test('evidence directory preparation enforces absolute real 0700 directory', () => {
  const base = realpathSync(mkdtempSync(path.join(tmpdir(), 'qa-evidence-dir-test-')));
  try {
    const okDir = path.join(base, 'evidence');
    assert.equal(prepareEvidenceDir(okDir), okDir);
    assert.equal(lstatSync(okDir).mode & 0o777, 0o700);
    assert.throws(() => prepareEvidenceDir('relative/evidence'), /absolute/);
    const wide = path.join(base, 'wide');
    mkdirSync(wide, { mode: 0o755 });
    chmodSync(wide, 0o755);
    assert.throws(() => prepareEvidenceDir(wide), /0700/);
    const link = path.join(base, 'link');
    symlinkSync(okDir, link);
    assert.throws(() => prepareEvidenceDir(link), /real directory|symlink/i);
    assert.ok(existsSync(okDir));
  } finally {
    rmSync(base, { recursive: true, force: true });
  }
});

test('withTimeout rejects with label and resolves normally', async () => {
  assert.equal(await withTimeout(Promise.resolve('ok'), 100, 'label'), 'ok');
  await assert.rejects(() => withTimeout(new Promise(() => {}), 10, 'test-op'), /test-op timed out/);
});
