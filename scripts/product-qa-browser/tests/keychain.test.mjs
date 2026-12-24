import test from 'node:test';
import assert from 'node:assert/strict';
import { runKeychainVerification } from '../lib/keychain-verification.mjs';

test('Keychain non-interaction uses synthetic fixture and deny-default seatbelt without personal Keychain access or shell', () => {
  const v = runKeychainVerification();
  assert.equal(v.chromeLaunched, false);
  assert.equal(v.realPersonalKeychainRead, false);
  assert.equal(v.syntheticFixtureOnly, true);
  assert.equal(v.staticChecks.usesMockKeychainFlag, true);
  assert.equal(v.staticChecks.usesBasicPasswordStore, true);
  assert.equal(v.staticChecks.userDataDirInsideEphemeralRun, true);
  assert.equal(v.staticChecks.noGlobalIgnoreCertificateErrorsFlag, true);
  assert.equal(v.staticChecks.isolatedHomeEnv, true);
  assert.equal(v.staticChecks.isolatedTempEnv, true);
  assert.equal(v.staticChecks.profileDenyDefault, true);
  assert.equal(v.staticChecks.noAllowDefault, true);
  assert.equal(v.staticChecks.productionHomeReadDenied, true);
  assert.equal(v.staticChecks.probeProfileDeniesSyntheticHome, true);
  assert.equal(v.staticChecks.networkDeniedByDefault, true);
  assert.equal(v.staticChecks.networkOnlyLocalOrigin, true);
  assert.equal(v.staticChecks.noNetworkBindAllow, true);
  assert.equal(v.staticChecks.noNetworkInboundAllow, true);
  assert.equal(v.staticChecks.noSystemTempWriteAllowance, true);
  assert.equal(v.staticChecks.keychainPathNeverInChromeArgs, true);
  assert.equal(v.staticChecks.noShellProbe, true);
  if (v.probe.skipped) {
    // Non-macOS CI runner: static controls still verified; dynamic seatbelt probe is macOS-only.
    assert.ok(['sandbox-exec unavailable', 'synthetic keychain fixture not present'].includes(v.probe.reason));
    return;
  }
  assert.equal(v.probe.syntheticKeychainFixturePresent, true);
  assert.equal(v.probe.denied, true);
  assert.equal(v.probe.stdoutBytes, 0);
  assert.equal(v.probe.syntheticFixtureUnchanged, true);
  assert.equal(v.probe.allowedRunTmpReadWorks, true);
  assert.equal(v.probe.allowedRunTmpWriteWorks, true);
  assert.equal(v.probe.homeWriteDenied, true);
});
