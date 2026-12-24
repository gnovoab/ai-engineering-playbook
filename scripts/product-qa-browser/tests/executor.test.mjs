import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync, writeFileSync, mkdtempSync, realpathSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { EVIDENCE_DIR, redactText, validateMutationAuthorization } from '../qa-browser-core.mjs';
import { runScenarioRequest } from '../lib/run-scenario.mjs';
import { collectArtifactRecord } from '../lib/artifact-record.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.dirname(here);

test('runScenarioRequest validates before constructing/starting a browser session', async () => {
  let constructed = false;
  class FakeSession {
    constructor() { constructed = true; throw new Error('must not construct'); }
    async runScenario() { throw new Error('must not run'); }
    async close() {}
  }
  await assert.rejects(
    () => runScenarioRequest({ scenario: [{ op: 'open', url: 'https://evil.example/' }] }, { BrowserSession: FakeSession }),
    /origin not allowed/,
  );
  assert.equal(constructed, false);
  await assert.rejects(
    () => runScenarioRequest({ scenario: [{ op: 'wait', ms: 1 }], extra: true }, { BrowserSession: FakeSession }),
    /unknown argument/,
  );
  assert.equal(constructed, false);
  await assert.rejects(
    () => runScenarioRequest({ scenario: [{ op: 'api', path: '/api/x', method: 'POST', body: {} }] }, { BrowserSession: FakeSession }),
    /allowMutations/,
  );
  assert.equal(constructed, false);
});

test('allowMutations true passes explicit authorisation to the session (no real browser)', async () => {
  let seen = null;
  class FakeSession {
    constructor(opts) { this.opts = opts; }
    async runScenario(steps, opts) {
      seen = { steps, opts, spki: this.opts.spkiSha256, auth: this.opts.mutationAuthorization };
      return { ok: true, evidence: 'fake' };
    }
    async close() {}
  }
  const steps = [{ op: 'api', path: '/api/transfer', method: 'POST', body: { amount: 1 } }];
  const out = await runScenarioRequest({ scenario: steps, allowMutations: true, spkiSha256: 'A'.repeat(43) + '=' }, { BrowserSession: FakeSession });
  assert.equal(out.ok, true);
  assert.equal(seen.opts.allowMutations, true);
  assert.equal(seen.spki, 'A'.repeat(43) + '=');
  assert.ok(validateMutationAuthorization(seen.auth));
  assert.equal(seen.auth.authorized, true);
  assert.equal(seen.auth.scope, 'synthetic-origin');
});

test('CLI invalid scenario fails closed without launching browser or writing evidence', () => {
  const tmpDir = mkdtempSync(path.join(tmpdir(), 'qa-cli-test-'));
  const scenarioPath = path.join(tmpDir, 'bad.json');
  writeFileSync(scenarioPath, JSON.stringify([{ op: 'open', url: 'https://evil.example/' }]));
  const before = existsSync(EVIDENCE_DIR) ? readdirSync(EVIDENCE_DIR).sort() : [];
  const r = spawnSync(process.execPath, [path.join(root, 'qa-browser-cli.mjs'), 'run', '--scenario', scenarioPath], {
    encoding: 'utf8', timeout: 15_000,
  });
  assert.notEqual(r.status, 0);
  assert.match(r.stderr, /origin not allowed/);
  assert.equal(r.stdout, '');
  const after = existsSync(EVIDENCE_DIR) ? readdirSync(EVIDENCE_DIR).sort() : [];
  assert.deepEqual(after, before);
});

test('CLI rejects unknown args and missing scenario', () => {
  const r1 = spawnSync(process.execPath, [path.join(root, 'qa-browser-cli.mjs'), 'run'], { encoding: 'utf8' });
  assert.notEqual(r1.status, 0);
  assert.match(r1.stderr, /--scenario/);
  const r2 = spawnSync(process.execPath, [path.join(root, 'qa-browser-cli.mjs'), 'artifact', '--repo', '/definitely/not/here'], { encoding: 'utf8' });
  assert.notEqual(r2.status, 0);
  assert.match(r2.stderr, /ENOENT|no such file/i);
});

test('artifact record uses fixed read-only git/docker args and sanitized env, parses digests', () => {
  const calls = [];
  const fakeExec = (cmd, args, opts) => {
    calls.push([cmd, args, opts]);
    if (cmd === 'git' && args.includes('rev-parse')) return 'a'.repeat(40);
    if (cmd === 'git' && args.includes('status')) return '';
    if (cmd === 'docker' && args.includes('inspect') && args.includes('--format') && args.includes('{{.Name}}\t{{.Config.Image}}\t{{.Image}}\t{{.State.Status}}')) {
      return '/demo-web\tcasino-local-web:latest\tsha256:deadbeef\tUp 1 hour (healthy)';
    }
    if (cmd === 'docker' && args.includes('image') && args.includes('{{json .RepoDigests}}')) {
      return JSON.stringify(['casino-local-web@sha256:2222']);
    }
    throw new Error(`unexpected call ${cmd} ${args.join(' ')}`);
  };
  const rec = collectArtifactRecord({ repo: root, containers: ['demo-web'], exec: fakeExec, dockerHost: null });
  assert.equal(rec.schema, 'qa-artifact-record/v1');
  assert.equal(rec.repo.head, 'a'.repeat(40));
  assert.equal(rec.repo.dirty, false);
  assert.equal(rec.containers[0].name, 'demo-web');
  assert.equal(rec.containers[0].imageId, 'sha256:deadbeef');
  assert.deepEqual(rec.containers[0].repoDigests, ['casino-local-web@sha256:2222']);
  assert.ok(calls.every(([cmd]) => cmd === 'git' || cmd === 'docker'));
  assert.ok(calls.every(([, args]) => !args.includes(';') && !args.some((a) => a.includes(';'))));
  assert.ok(calls.some(([cmd, args]) => cmd === 'docker' && args.includes('image') && args.includes('{{json .RepoDigests}}')));
  assert.ok(calls.every(([cmd, args]) => !(cmd === 'docker' && args.includes('{{json .}}'))));
  const gitCalls = calls.filter(([cmd]) => cmd === 'git');
  assert.ok(gitCalls.length >= 2);
  assert.ok(gitCalls.every(([, args]) => args.includes('--no-optional-locks')));
  assert.equal(gitCalls[0][2].env.GIT_OPTIONAL_LOCKS, '0');
  assert.equal(gitCalls[0][2].env.GIT_CONFIG_NOSYSTEM, '1');
  assert.equal(gitCalls[0][2].env.GIT_TERMINAL_PROMPT, '0');
  assert.ok(!Object.keys(gitCalls[0][2].env).some((k) => /API_KEY|TOKEN|SECRET|OPENROUTER/i.test(k)));
  const realRoot = realpathSync(root);
  const home = homedir();
  const expectedPath = realRoot.startsWith(home + '/') ? `~${realRoot.slice(home.length)}` : realRoot;
  assert.equal(rec.repo.path, expectedPath);
  if (realRoot.startsWith(home + '/')) assert.match(rec.repo.path, /^~/);
});

test('artifact record rejects invalid container names and deduplicates', () => {
  const fakeExec = (cmd, args) => {
    if (cmd === 'git' && args.includes('rev-parse')) return 'b'.repeat(40);
    if (cmd === 'git' && args.includes('status')) return ' M file\n';
    if (cmd === 'docker' && args.includes('{{json .RepoDigests}}')) return '[]';
    if (cmd === 'docker') return '/x\timg:1\tsha256:1\tExited';
    throw new Error('unexpected');
  };
  assert.throws(() => collectArtifactRecord({ repo: root, containers: ['bad name; rm'], exec: fakeExec }), /invalid container name/);
  const rec = collectArtifactRecord({ repo: root, containers: ['x', 'x'], exec: fakeExec });
  assert.equal(rec.repo.dirty, true);
  assert.equal(rec.containers.length, 1);
  assert.equal(rec.containers[0].repoDigests.length, 0);
});

test('redactText output is safe for CLI errors', () => {
  assert.doesNotMatch(redactText('token=abc123 failed'), /abc123/);
});
