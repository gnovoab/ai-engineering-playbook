import test from 'node:test';
import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { PassThrough } from 'node:stream';
import {
  chmodSync, existsSync, mkdtempSync, mkdirSync, readFileSync, realpathSync, rmSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { BrowserSession, sha256 } from '../qa-browser-core.mjs';

function makeFakeChild() {
  const stdio = [null, null, new PassThrough(), new PassThrough(), new PassThrough()];
  class FakeChild extends EventEmitter {
    constructor() {
      super();
      this.stdio = stdio;
      this.stderr = stdio[2];
      this.exitCode = null;
      this.signalCode = null;
    }
    kill(signal) {
      this.exitCode = 1;
      this.signalCode = signal ?? 'SIGTERM';
      this.emit('exit', this.exitCode, this.signalCode);
      return true;
    }
  }
  return new FakeChild();
}

function makeEvidenceDir() {
  const dir = realpathSync(mkdtempSync(path.join(tmpdir(), 'qa-crash-evidence-')));
  chmodSync(dir, 0o700);
  return dir;
}

test('spawn error rejects send, skips dead CDP calls, writes evidence+manifest and cleans up', async () => {
  const evidenceDir = makeEvidenceDir();
  const session = new BrowserSession({
    evidenceDir,
    runId: 'spawn-error',
    chromePath: '/bin/sh',
    sandboxExecPath: '/bin/sh',
    spawnImpl: () => {
      const child = makeFakeChild();
      process.nextTick(() => child.emit('error', new Error('spawn EACCES')));
      return child;
    },
  });
  try {
    const rec = await session.runScenario([{ op: 'wait', ms: 0 }]);
    assert.equal(rec.ok, false);
    assert.match(rec.error, /spawn|error|exited|pipe/i);
    assert.equal(rec.steps.length, 0);
    assert.ok(rec.resultFile && existsSync(rec.resultFile));
    const resultBytes = readFileSync(rec.resultFile);
    assert.equal(rec.resultSha256, sha256(resultBytes));
    assert.ok(rec.manifestFile && existsSync(rec.manifestFile));
    const manifestBytes = readFileSync(rec.manifestFile);
    assert.equal(rec.manifestSha256, sha256(manifestBytes));
    const manifest = JSON.parse(manifestBytes.toString('utf8'));
    assert.equal(manifest.resultSha256, rec.resultSha256);
    assert.equal(manifest.screenshots.length, 0);
    assert.equal(existsSync(session.runTmp), false);
  } finally {
    rmSync(evidenceDir, { recursive: true, force: true });
  }
});

test('early child exit rejects pending CDP and still writes failure evidence', async () => {
  const evidenceDir = makeEvidenceDir();
  const session = new BrowserSession({
    evidenceDir,
    runId: 'early-exit',
    chromePath: '/bin/sh',
    sandboxExecPath: '/bin/sh',
    spawnImpl: () => {
      const child = makeFakeChild();
      process.nextTick(() => {
        child.exitCode = 1;
        child.emit('exit', 1, null);
      });
      return child;
    },
  });
  try {
    const rec = await session.runScenario([{ op: 'wait', ms: 0 }]);
    assert.equal(rec.ok, false);
    assert.match(rec.error, /exited|pipe/i);
    assert.ok(existsSync(rec.resultFile));
    assert.equal(rec.resultSha256, sha256(readFileSync(rec.resultFile)));
    assert.equal(existsSync(session.runTmp), false);
  } finally {
    rmSync(evidenceDir, { recursive: true, force: true });
  }
});

test('CDP pipe error does not crash and fails closed with evidence', async () => {
  const evidenceDir = makeEvidenceDir();
  const session = new BrowserSession({
    evidenceDir,
    runId: 'pipe-error',
    chromePath: '/bin/sh',
    sandboxExecPath: '/bin/sh',
    spawnImpl: () => {
      const child = makeFakeChild();
      process.nextTick(() => child.stdio[3].destroy(new Error('EPIPE')));
      return child;
    },
  });
  try {
    const rec = await session.runScenario([{ op: 'wait', ms: 0 }]);
    assert.equal(rec.ok, false);
    assert.match(rec.error, /pipe|closed|error/i);
    assert.ok(existsSync(rec.resultFile));
    assert.ok(existsSync(rec.manifestFile));
    assert.equal(existsSync(session.runTmp), false);
  } finally {
    rmSync(evidenceDir, { recursive: true, force: true });
  }
});

test('evidence/manifest write failure fails closed and still cleans up', async () => {
  const evidenceDir = makeEvidenceDir();
  mkdirSync(path.join(evidenceDir, 'qa-run-write-fail.json'));
  const session = new BrowserSession({
    evidenceDir,
    runId: 'write-fail',
    chromePath: '/bin/sh',
    sandboxExecPath: '/bin/sh',
    spawnImpl: () => {
      const child = makeFakeChild();
      process.nextTick(() => {
        child.exitCode = 1;
        child.emit('exit', 1, null);
      });
      return child;
    },
  });
  try {
    await assert.rejects(
      () => session.runScenario([{ op: 'wait', ms: 0 }]),
      /evidence write failed/,
    );
    assert.equal(existsSync(session.runTmp), false);
  } finally {
    rmSync(evidenceDir, { recursive: true, force: true });
  }
});
