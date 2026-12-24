import test from 'node:test';
import assert from 'node:assert/strict';
import { buildSandboxProfile, resolveHomeDir } from '../qa-browser-core.mjs';

test('effective-isolation profile is deny-default with explicit system/Chrome/IPC/run-temp allowances and restricted writes', () => {
  const runTmp = '/private/var/folders/test/T/qa-browser-run';
  const home = resolveHomeDir();
  const profile = buildSandboxProfile(runTmp);
  const lines = profile.split('\n');
  assert.ok(lines.includes('(deny default)'));
  assert.ok(!lines.includes('(allow default)'));
  assert.ok(lines.includes('(deny network*)'));
  assert.equal(lines.filter((l) => l.startsWith('(allow network-outbound')).length, 1);
  assert.ok(lines.includes('(allow network-outbound (remote ip "localhost:14280"))'));
  assert.ok(!profile.includes('network-bind'));
  assert.ok(!profile.includes('network-inbound'));
  assert.ok(lines.includes('(deny file-write*)'));
  assert.ok(lines.includes(`(allow file-write* (subpath "${runTmp}"))`));
  assert.ok(lines.includes('(allow file-write-data (literal "/dev/null"))'));
  assert.ok(lines.includes('(allow file-read* (literal "/"))'));
  for (const p of ['/System', '/usr', '/bin', '/Library', '/Applications/Google Chrome.app', '/private/var/db/dyld', '/private/etc', '/dev']) {
    assert.ok(lines.includes(`(allow file-read* (subpath "${p}"))`), `missing read allowance ${p}`);
  }
  assert.ok(lines.includes('(allow process-exec (subpath "/Applications/Google Chrome.app"))'));
  assert.ok(!lines.includes('(allow process-exec)'));
  assert.ok(lines.includes('(allow process-fork)'));
  assert.ok(lines.includes('(allow mach-lookup)'));
  assert.ok(lines.includes('(allow ipc-posix-shm)'));
  assert.ok(lines.includes('(allow sysctl-read)'));
  assert.ok(lines.includes(`(deny file-write* (subpath ${JSON.stringify(home)}))`));
  assert.ok(lines.includes(`(deny file-read* (subpath ${JSON.stringify(home)}))`));
  assert.ok(!lines.some((l) => l.includes('file-write*') && l.includes('"/private/var/folders"')));
});
