// Keychain non-interaction verification without launching Chrome.
// Combines static flag/profile checks with a real macOS seatbelt negative read probe.
import { spawnSync } from 'node:child_process';
import {
  chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, realpathSync, rmSync, writeFileSync,
} from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import path from 'node:path';
import {
  buildChromeArgs, buildChildEnv, buildSandboxProfile,
} from '../qa-browser-core.mjs';

export function runKeychainVerification({
  sandboxExec = '/usr/bin/sandbox-exec',
  home = homedir(),
} = {}) {
  const systemTmp = realpathSync(tmpdir());
  const runTmp = mkdtempSync(path.join(systemTmp, 'qa-keychain-probe-'));
  const result = {
    schema: 'qa-keychain-verification/v1',
    checkedAt: new Date().toISOString(),
    chromeLaunched: false,
    staticChecks: {},
    probe: {},
  };
  try {
    chmodSync(runTmp, 0o700);
    mkdirSync(path.join(runTmp, 'home'), { mode: 0o700 });
    mkdirSync(path.join(runTmp, 'tmp'), { mode: 0o700 });
    mkdirSync(path.join(runTmp, 'profile'), { mode: 0o700 });
    const profilePath = path.join(runTmp, 'sandbox.sb');
    const profileText = buildSandboxProfile(runTmp);
    writeFileSync(profilePath, profileText, { mode: 0o600 });
    const args = buildChromeArgs({ runTmp, profilePath, spkiSha256: null });
    const env = buildChildEnv(runTmp);
    const profileLines = profileText.split('\n').map((l) => l.trim()).filter(Boolean);

    result.staticChecks = {
      usesMockKeychainFlag: args.includes('--use-mock-keychain'),
      usesBasicPasswordStore: args.includes('--password-store=basic'),
      userDataDirInsideEphemeralRun: args.some((a) => a.startsWith('--user-data-dir=') && a.endsWith('/profile') && a.includes('qa-keychain-probe-')),
      noGlobalIgnoreCertificateErrorsFlag: !args.includes('--ignore-certificate-errors'),
      isolatedHomeEnv: env.HOME.startsWith(runTmp),
      isolatedTempEnv: env.TMPDIR.startsWith(runTmp),
      homeReadDeniedInProfile: profileLines.includes(`(deny file-read* (subpath ${JSON.stringify(home)}))`),
      networkDeniedByDefault: profileLines.includes('(deny network*)'),
      networkOnlyLocalOrigin: profileLines.includes('(allow network-outbound (remote ip "localhost:14280"))'),
      noNetworkBindAllow: !profileText.includes('network-bind'),
      keychainPathNeverInChromeArgs: !args.some((a) => /Library\/Keychains|login\.keychain/i.test(a)),
    };

    const keychainFile = path.join(home, 'Library', 'Keychains', 'login.keychain-db');
    result.probe.keychainFilePresent = existsSync(keychainFile);
    if (existsSync(sandboxExec) && result.probe.keychainFilePresent) {
      const before = lstatSync(keychainFile);
      const probe = spawnSync(sandboxExec, ['-f', profilePath, '/bin/cat', keychainFile], {
        encoding: 'utf8',
        timeout: 10_000,
        maxBuffer: 64 * 1024,
      });
      const after = lstatSync(keychainFile);
      result.probe.denied = probe.status !== 0 && (probe.stdout ?? '').length === 0;
      result.probe.exitStatus = probe.status;
      result.probe.stdoutBytes = Buffer.byteLength(probe.stdout ?? '');
      result.probe.denialEvidence = /operation not permitted|permission denied|deny/i.test(`${probe.stderr ?? ''}`)
        ? 'seatbelt-denied' : 'non-zero-no-output';
      result.probe.keychainMetadataUnchanged = before.size === after.size && before.mtimeMs === after.mtimeMs;

      const probeFile = path.join(runTmp, 'probe.txt');
      writeFileSync(probeFile, 'probe-ok\n', { mode: 0o600 });
      const read = spawnSync(sandboxExec, ['-f', profilePath, '/bin/cat', probeFile], {
        encoding: 'utf8',
        timeout: 10_000,
        maxBuffer: 64 * 1024,
      });
      result.probe.allowedRunTmpReadWorks = read.status === 0 && read.stdout === 'probe-ok\n';
      const writeFile = path.join(runTmp, 'write-ok.txt');
      const write = spawnSync(sandboxExec, ['-f', profilePath, '/bin/sh', '-c', `printf ok > ${JSON.stringify(writeFile)}`], {
        encoding: 'utf8',
        timeout: 10_000,
        maxBuffer: 64 * 1024,
      });
      result.probe.allowedRunTmpWriteWorks = write.status === 0 && existsSync(writeFile);
    } else {
      result.probe.skipped = true;
      result.probe.reason = !existsSync(sandboxExec) ? 'sandbox-exec unavailable' : 'keychain file not present';
    }
    return result;
  } finally {
    try { rmSync(runTmp, { recursive: true, force: true }); } catch { /* ignore */ }
  }
}
