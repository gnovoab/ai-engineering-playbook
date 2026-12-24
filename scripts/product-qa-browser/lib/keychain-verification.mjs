// Keychain non-interaction verification without launching Chrome and without reading
// the real personal Keychain. Uses a synthetic fixture under the ephemeral run dir and
// fixed argv (no shell) with the deny-default seatbelt profile.
import { spawnSync } from 'node:child_process';
import { chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import {
  buildChromeArgs, buildChildEnv, buildSandboxProfile, resolveHomeDir,
} from '../qa-browser-core.mjs';

export function runKeychainVerification({
  sandboxExec = '/usr/bin/sandbox-exec',
} = {}) {
  const systemTmp = realpathSync(tmpdir());
  const runTmp = mkdtempSync(path.join(systemTmp, 'qa-keychain-probe-'));
  const syntheticHome = mkdtempSync(path.join(systemTmp, 'qa-synthetic-home-'));
  const result = {
    schema: 'qa-keychain-verification/v2',
    checkedAt: new Date().toISOString(),
    chromeLaunched: false,
    realPersonalKeychainRead: false,
    syntheticFixtureOnly: true,
    staticChecks: {},
    probe: {},
  };
  try {
    chmodSync(runTmp, 0o700);
    chmodSync(syntheticHome, 0o700);
    mkdirSync(path.join(syntheticHome, 'Library', 'Keychains'), { recursive: true, mode: 0o700 });
    const syntheticKeychain = path.join(syntheticHome, 'Library', 'Keychains', 'login.keychain-db');
    const sentinel = 'synthetic-keychain-fixture-not-personal\n';
    writeFileSync(syntheticKeychain, sentinel, { mode: 0o600 });
    mkdirSync(path.join(runTmp, 'profile'), { mode: 0o700 });
    mkdirSync(path.join(runTmp, 'tmp'), { mode: 0o700 });

    const realHome = resolveHomeDir();
    const productionProfile = buildSandboxProfile(runTmp);
    const probeProfilePath = path.join(runTmp, 'sandbox-probe.sb');
    const probeProfile = buildSandboxProfile(runTmp, {
      home: syntheticHome,
      probeExec: ['/bin/cat', '/usr/bin/touch'],
    });
    writeFileSync(probeProfilePath, probeProfile, { mode: 0o600 });
    const args = buildChromeArgs({
      runTmp, profilePath: probeProfilePath, spkiSha256: null, chromePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    });
    const env = buildChildEnv(runTmp);
    const profileLines = productionProfile.split('\n').map((l) => l.trim()).filter(Boolean);

    result.staticChecks = {
      usesMockKeychainFlag: args.includes('--use-mock-keychain'),
      usesBasicPasswordStore: args.includes('--password-store=basic'),
      userDataDirInsideEphemeralRun: args.some((a) => a.startsWith('--user-data-dir=') && a.endsWith('/profile') && a.includes('qa-keychain-probe-')),
      noGlobalIgnoreCertificateErrorsFlag: !args.includes('--ignore-certificate-errors'),
      isolatedHomeEnv: env.HOME.startsWith(runTmp),
      isolatedTempEnv: env.TMPDIR.startsWith(runTmp),
      profileDenyDefault: profileLines.includes('(deny default)'),
      noAllowDefault: !profileLines.includes('(allow default)'),
      productionHomeReadDenied: profileLines.includes(`(deny file-read* (subpath ${JSON.stringify(realHome)}))`),
      probeProfileDeniesSyntheticHome: probeProfile.includes(`(deny file-read* (subpath ${JSON.stringify(syntheticHome)}))`),
      networkDeniedByDefault: profileLines.includes('(deny network*)'),
      networkOnlyLocalOrigin: profileLines.includes('(allow network-outbound (remote ip "localhost:14280"))'),
      noNetworkBindAllow: !productionProfile.includes('network-bind'),
      noNetworkInboundAllow: !productionProfile.includes('network-inbound'),
      noSystemTempWriteAllowance: !profileLines.some((l) => l.includes('file-write*') && l.includes(JSON.stringify(systemTmp))),
      keychainPathNeverInChromeArgs: !args.some((a) => /Library\/Keychains|login\.keychain/i.test(a)),
      noShellProbe: true,
    };

    result.probe.syntheticKeychainFixturePresent = existsSync(syntheticKeychain);
    if (existsSync(sandboxExec) && result.probe.syntheticKeychainFixturePresent) {
      const before = lstatSync(syntheticKeychain);
      const probe = spawnSync(sandboxExec, ['-f', probeProfilePath, '/bin/cat', syntheticKeychain], {
        encoding: 'utf8',
        timeout: 10_000,
        maxBuffer: 64 * 1024,
      });
      const after = lstatSync(syntheticKeychain);
      result.probe.denied = probe.status !== 0 && (probe.stdout ?? '').length === 0;
      result.probe.exitStatus = probe.status;
      result.probe.stdoutBytes = Buffer.byteLength(probe.stdout ?? '');
      result.probe.denialEvidence = /operation not permitted|permission denied|deny|file-read/i.test(`${probe.stderr ?? ''}`)
        ? 'seatbelt-denied' : 'non-zero-no-output';
      result.probe.syntheticFixtureUnchanged = before.size === after.size
        && before.mtimeMs === after.mtimeMs
        && readFileSync(syntheticKeychain, 'utf8') === sentinel;

      const probeFile = path.join(runTmp, 'probe.txt');
      writeFileSync(probeFile, 'probe-ok\n', { mode: 0o600 });
      const read = spawnSync(sandboxExec, ['-f', probeProfilePath, '/bin/cat', probeFile], {
        encoding: 'utf8',
        timeout: 10_000,
        maxBuffer: 64 * 1024,
      });
      result.probe.allowedRunTmpReadWorks = read.status === 0 && read.stdout === 'probe-ok\n';

      const writeFile = path.join(runTmp, 'write-ok.txt');
      const write = spawnSync(sandboxExec, ['-f', probeProfilePath, '/usr/bin/touch', writeFile], {
        encoding: 'utf8',
        timeout: 10_000,
        maxBuffer: 64 * 1024,
      });
      result.probe.allowedRunTmpWriteWorks = write.status === 0 && existsSync(writeFile);

      const deniedWriteFile = path.join(syntheticHome, 'write-denied.txt');
      const homeWrite = spawnSync(sandboxExec, ['-f', probeProfilePath, '/usr/bin/touch', deniedWriteFile], {
        encoding: 'utf8',
        timeout: 10_000,
        maxBuffer: 64 * 1024,
      });
      result.probe.homeWriteDenied = homeWrite.status !== 0 && !existsSync(deniedWriteFile);
    } else {
      result.probe.skipped = true;
      result.probe.reason = !existsSync(sandboxExec) ? 'sandbox-exec unavailable' : 'synthetic keychain fixture not present';
    }
    return result;
  } finally {
    try { rmSync(runTmp, { recursive: true, force: true }); } catch { /* ignore */ }
    try { rmSync(syntheticHome, { recursive: true, force: true }); } catch { /* ignore */ }
  }
}
