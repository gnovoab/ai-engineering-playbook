import test from 'node:test';
import assert from 'node:assert/strict';
import { runKeychainVerification } from '../lib/keychain-verification.mjs';

test('Keychain non-interaction controls are present and seatbelt denies Keychain read without launching Chrome', () => {
  const v = runKeychainVerification();
  assert.equal(v.chromeLaunched, false);
  assert.equal(v.staticChecks.usesMockKeychainFlag, true);
  assert.equal(v.staticChecks.usesBasicPasswordStore, true);
  assert.equal(v.staticChecks.userDataDirInsideEphemeralRun, true);
  assert.equal(v.staticChecks.noGlobalIgnoreCertificateErrorsFlag, true);
  assert.equal(v.staticChecks.isolatedHomeEnv, true);
  assert.equal(v.staticChecks.isolatedTempEnv, true);
  assert.equal(v.staticChecks.homeReadDeniedInProfile, true);
  assert.equal(v.staticChecks.networkDeniedByDefault, true);
  assert.equal(v.staticChecks.networkOnlyLocalOrigin, true);
  assert.equal(v.staticChecks.noNetworkBindAllow, true);
  assert.equal(v.staticChecks.keychainPathNeverInChromeArgs, true);
  if (v.probe.skipped) {
    // Non-macOS CI runner: static controls still verified; dynamic seatbelt probe is macOS-only.
    assert.ok(['sandbox-exec unavailable', 'keychain file not present'].includes(v.probe.reason));
    return;
  }
  assert.equal(v.probe.keychainFilePresent, true);
  assert.equal(v.probe.denied, true);
  assert.equal(v.probe.stdoutBytes, 0);
  assert.equal(v.probe.keychainMetadataUnchanged, true);
  assert.equal(v.probe.allowedRunTmpReadWorks, true);
  assert.equal(v.probe.allowedRunTmpWriteWorks, true);
});
