import test from 'node:test';
import assert from 'node:assert/strict';
import {
  ALLOWED_ORIGIN, BrowserSession, buildChromeArgs, buildChildEnv, buildSandboxProfile,
  buildSandboxProfile as buildProfile, LIMITS, redactText, redactValue, resolveOriginUrl,
  sanitizeUrl, validateApiPath, validateScenarioSteps, validateSelector, validateSpkiSha256,
} from '../qa-browser-core.mjs';

const tmp = '/private/var/folders/test/T/qa-browser-run';

test('sandbox profile denies home read, denies network, allows only local origin and ephemeral writes', () => {
  const p = buildProfile(tmp);
  assert.match(p, /\(deny network\*\)/);
  assert.match(p, /\(allow network-outbound \(remote ip "localhost:14280"\)\)/);
  assert.doesNotMatch(p, /network-bind/);
  assert.match(p, /\(deny file-write\*\)/);
  assert.ok(p.includes(`(allow file-write* (subpath "${tmp}"))`));
  assert.ok(p.includes('(deny file-read* (subpath'));
  assert.ok(p.endsWith('\n'));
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
  const p = buildProfile(tmp);
  assert.equal((p.match(/network-outbound/g) || []).length, 1);
  assert.doesNotMatch(p, /network-inbound/);
});

test('default mock keychain / cert pin and mutation default-deny limits stay explicit', () => {
  const profile = buildSandboxProfile(tmp);
  assert.doesNotMatch(profile, /allow network\*/);
  const args = buildChromeArgs({ runTmp: tmp, profilePath: `${tmp}/sandbox.sb`, spkiSha256: null });
  assert.ok(!args.some((a) => a.includes('ignore-certificate-errors')));
  assert.deepEqual(Object.keys(buildChildEnv(tmp)).sort(), ['HOME', 'LANG', 'PATH', 'TMPDIR', 'TZ']);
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
  assert.equal(sanitizeUrl('https://127.0.0.1:14280/path?token=secret'), 'https://127.0.0.1:14280/path?<redacted>');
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

test('redaction removes sensitive keys/tokens before evidence persistence', () => {
  const redacted = redactValue({
    ok: true,
    password: 'hunter2',
    nested: { accessToken: 'abc', keep: 'value', headers: { authorization: 'Bearer x' } },
    list: [{ cookie: 'sid=1' }, { name: 'safe' }],
  });
  assert.equal(redacted.ok, true);
  assert.equal(redacted.password, '<redacted>');
  assert.equal(redacted.nested.accessToken, '<redacted>');
  assert.equal(redacted.nested.headers.authorization, '<redacted>');
  assert.equal(redacted.nested.keep, 'value');
  assert.equal(redacted.list[0].cookie, '<redacted>');
  assert.equal(redacted.list[1].name, 'safe');
  assert.equal(redactText('Authorization: Bearer abc.def.ghi password=secret'), 'Authorization: <redacted> <redacted> password=<redacted>');
  assert.match(redactText('jwt eyJa.eyJb.sig'), /<redacted-jwt>/);
});
