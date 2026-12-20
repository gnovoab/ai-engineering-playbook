import test from "node:test";
import assert from "node:assert/strict";
import {
  parseOperationalCheckpoint,
  serializeOperationalCheckpoint,
  validateOperationalCheckpoint,
  verifyOperationalCheckpointCoverage,
} from "../controller/durable-checkpoint.mjs";

function reverseKeysDeep(value) {
  if (Array.isArray(value)) return value.map(reverseKeysDeep);
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.entries(value).reverse().map(([key, nested]) => [key, reverseKeysDeep(nested)]));
  }
  return value;
}

const COVERAGE_EXPECTATIONS = {
  ownerInstructionReferences: ["seq:6876", "seq:6913", "seq:7053", "seq:7114", "seq:7578"],
  approvedRequirementIds: ["SF-REQ-SELF-MGMT", "SF-REQ-M1A", "SF-REQ-COMMS"],
  activeAssignmentIds: ["pr3-code-review", "pr3-boundary"],
};

const FIXTURE = {
  schemaVersion: 1,
  checkpointID: "framework-compaction-20261219",
  coordinatorScope: "FRAMEWORK",
  sessionID: "ses_durableFramework00000001",
  workspace: "/workspace/ai-engineering-playbook",
  updatedAt: "2026-12-19T23:37:00Z",
  approvedRequirements: [
    { id: "SF-REQ-OWNERSHIP", statement: "Permanent Product and Delivery ownership", source: "owner seq 6830" },
    { id: "SF-REQ-COMMS", statement: "Four owner-facing communication categories", source: "owner seq 7271" },
    { id: "SF-REQ-M1A", statement: "Control Centre M1-A coordination under #192", source: "owner seq 7114/7354" },
    { id: "SF-REQ-SELF-MGMT", statement: "Autonomous delivery self-management pilot acceptance", source: "owner seq 6876" },
  ],
  ownerInstructions: [
    { reference: "seq:6686", receivedAt: "2026-12-19T22:37:05Z", sender: "owner", summary: "requirements-to-board reconciliation", status: "completed" },
    { reference: "seq:6830", receivedAt: "2026-12-19T22:42:38Z", sender: "owner", summary: "Product and Delivery ownership", status: "completed" },
    { reference: "seq:6876", receivedAt: "2026-12-19T22:43:55Z", sender: "owner", summary: "Self-Management live acceptance pilot", status: "received" },
    { reference: "seq:6913", receivedAt: "2026-12-19T22:45:52Z", sender: "owner", summary: "PR #82 remediation reviews", status: "completed" },
    { reference: "seq:7053", receivedAt: "2026-12-19T22:57:50Z", sender: "owner", summary: "AT-01-AT-19 Product QA ownership", status: "received" },
    { reference: "seq:7114", receivedAt: "2026-12-19T23:10:20Z", sender: "owner", summary: "Control Centre M1-A / #192", status: "dispatched" },
    { reference: "seq:7271", receivedAt: "2026-12-19T23:18:06Z", sender: "owner", summary: "permanent owner communication categories", status: "completed" },
    { reference: "seq:7354", receivedAt: "2026-12-19T23:25:29Z", sender: "owner", summary: "PR #3 M1-A delivery", status: "dispatched" },
    { reference: "seq:7578", receivedAt: "2026-12-19T23:34:27Z", sender: "owner", summary: "Independent Execution Model", status: "received" },
  ],
  activeAssignments: [
    { id: "pr3-code-review", agent: "code-reviewer", title: "Review PR3 M1-A exact head", status: "running", childSessionID: "ses_childAssignment01" },
    { id: "pr3-boundary", agent: "architect", title: "Confirm M1-A PR3 architectural boundary", status: "completed", childSessionID: "ses_childAssignment02" },
  ],
  specialistResults: [
    {
      agent: "product-manager",
      childSessionID: "ses_childAssignment03",
      state: "succeeded",
      summary: "Authoritative AT-to-SF-REQ mapping locked including SF-REQ-21",
      completedAt: "2026-12-19T23:21:50Z",
      evidenceReference: "session:ses_childAssignment03",
    },
  ],
  prState: [
    {
      repository: "example/ai-engineering-playbook",
      prNumber: 77,
      headSHA: "0123456789abcdef0123456789abcdef01234567",
      baseRef: "main",
      state: "merged",
      requiredChecks: ["lint", "secrets"],
      observedAt: "2026-12-19T23:37:00Z",
    },
  ],
  dependencies: [{ id: "pr3-validation", dependsOn: ["boundary-confirmations", "exact-head-reviews"], status: "pending" }],
  nextActions: [
    { id: "complete-pr3-coordination", owner: "FRAMEWORK", action: "Record PR #3 review outcomes and #192 ownership evidence", status: "in_progress" },
    { id: "commit-management-baseline", owner: "FRAMEWORK", action: "Commit PM/DM/PQA baselines after final alignment", status: "pending" },
  ],
  evidenceReferences: ["docs/context-lifecycle/evidence/framework-compaction-incident-2026-12-19.json"],
};

test("P0 #211 mandatory regression fixture: durable checkpoint retains operational state fields and coverage", () => {
  assert.equal(validateOperationalCheckpoint(FIXTURE), FIXTURE);
  const first = serializeOperationalCheckpoint(FIXTURE);
  const parsed = parseOperationalCheckpoint(first);
  assert.deepEqual(parsed, FIXTURE);
  assert.equal(serializeOperationalCheckpoint(reverseKeysDeep(FIXTURE)), first);
  assert.equal(serializeOperationalCheckpoint(parsed), first);
  assert.match(first, /"reference":"seq:6876"/);
  assert.match(first, /"reference":"seq:6913"/);
  assert.match(first, /"reference":"seq:7053"/);
  assert.match(first, /"reference":"seq:7114"/);
  assert.match(first, /"SF-REQ-SELF-MGMT"/);
  assert.match(first, /"SF-REQ-M1A"/);
  assert.match(first, /"state":"merged"/);
  assert.deepEqual(verifyOperationalCheckpointCoverage(FIXTURE, COVERAGE_EXPECTATIONS), {
    valid: true,
    coverage: { ownerInstructionReferences: 9, approvedRequirementIds: 4, activeAssignmentIds: 2 },
  });
});

test("P0 #211 mandatory regression: coverage check fails closed when expectations are missing, misspelled or unmet", () => {
  assert.throws(() => verifyOperationalCheckpointCoverage(FIXTURE), /coverage expectations must be an object/);
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, ownerInstructionReferences: ["seq:9999"] }),
    /missing required ownerInstructionReferences: seq:9999/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, approvedRequirementIds: ["SF-REQ-MISSING"] }),
    /missing required approvedRequirementIds: SF-REQ-MISSING/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, activeAssignmentIds: ["missing-assignment"] }),
    /missing required activeAssignmentIds: missing-assignment/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, ownerInstructionReference: ["seq:7053"] }),
    /unknown coverage expectation: ownerInstructionReference/,
  );
  const { activeAssignmentIds: _omit, ...missingKey } = COVERAGE_EXPECTATIONS;
  assert.throws(() => verifyOperationalCheckpointCoverage(FIXTURE, missingKey), /expected\.activeAssignmentIds must be an array/);
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, approvedRequirementIds: "SF-REQ-M1A" }),
    /expected\.approvedRequirementIds must be an array/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, activeAssignmentIds: [""] }),
    /expected\.activeAssignmentIds\[0\] is required/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, activeAssignmentIds: [] }),
    /expected\.activeAssignmentIds must not be empty/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ...COVERAGE_EXPECTATIONS, approvedRequirementIds: ["SF-REQ-M1A", "SF-REQ-M1A"] }),
    /expected\.approvedRequirementIds must not contain duplicates/,
  );
});

test("P0 #211 durable checkpoint validation rejects missing fields and invalid shapes", () => {
  const { ownerInstructions: _missing, ...withoutOwnerInstructions } = FIXTURE;
  assert.throws(() => validateOperationalCheckpoint(withoutOwnerInstructions), /ownerInstructions must be an array/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, schemaVersion: 2 }), /schemaVersion must be 1/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, sessionID: "FRAMEWORK" }), /exact native ses_/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, ownerInstructions: [] }), /must not be empty/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, approvedRequirements: [] }), /must not be empty/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, activeAssignments: "none" }), /must be an array/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, specialistResults: {} }), /must be an array/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, dependencies: [{}] }), /dependencies\[0\]\.id is required/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, evidenceReferences: [""] }), /evidenceReferences\[0\] is required/);
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, activeAssignments: [{ ...FIXTURE.activeAssignments[0], childSessionID: ["ses_childAssignment01"] }] }),
    /childSessionID is required/,
  );
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, activeAssignments: [{ ...FIXTURE.activeAssignments[0], childSessionID: "bad-id" }] }),
    /exact native ses_/,
  );
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, prState: [{ ...FIXTURE.prState[0], prNumber: 0 }] }),
    /prNumber must be a positive integer/,
  );
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, prState: [{ ...FIXTURE.prState[0], headSHA: "not-a-sha" }] }),
    /headSHA must be a lowercase 40-character hex SHA/,
  );
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, prState: [{ ...FIXTURE.prState[0], headSHA: "0123456789ABCDEF0123456789ABCDEF01234567" }] }),
    /headSHA must be a lowercase 40-character hex SHA/,
  );
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, prState: [{ ...FIXTURE.prState[0], state: "unknown" }] }),
    /must be one of/,
  );
  const missingSpecialistChild = { ...FIXTURE.specialistResults[0] };
  delete missingSpecialistChild.childSessionID;
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, specialistResults: [missingSpecialistChild] }),
    /specialistResults\[0\]\.childSessionID is required/,
  );
  const missingSpecialistState = { ...FIXTURE.specialistResults[0] };
  delete missingSpecialistState.state;
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, specialistResults: [missingSpecialistState] }),
    /specialistResults\[0\]\.state must be one of/,
  );
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, nextActions: [] }), /nextActions must not be empty/);
  for (const [field, duplicate] of [
    ["approvedRequirements", [FIXTURE.approvedRequirements[0], FIXTURE.approvedRequirements[0]]],
    ["ownerInstructions", [FIXTURE.ownerInstructions[0], FIXTURE.ownerInstructions[0]]],
    ["activeAssignments", [FIXTURE.activeAssignments[0], FIXTURE.activeAssignments[0]]],
    ["nextActions", [FIXTURE.nextActions[0], FIXTURE.nextActions[0]]],
  ]) {
    assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, [field]: duplicate }), /must not contain duplicates/);
  }
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, dependencies: [{ ...FIXTURE.dependencies[0], dependsOn: ["dep", "dep"] }] }),
    /dependencies\[0\]\.dependsOn must not contain duplicates/,
  );
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, evidenceReferences: ["ref", "ref"] }),
    /evidenceReferences must not contain duplicates/,
  );
  for (const badDate of [
    "2026", "12/19/2026", "2026-12-19", " 2026-12-19T23:37:00Z ",
    "2026-02-30T00:00:00Z", "2026-02-29T00:00:00Z", "2026-04-31T12:00:00Z", "2026-12-19T24:00:00Z",
  ]) {
    assert.throws(
      () => validateOperationalCheckpoint({ ...FIXTURE, updatedAt: badDate }),
      /canonical UTC \+Z/,
    );
  }
  assert.equal(validateOperationalCheckpoint({ ...FIXTURE, updatedAt: "2024-02-29T00:00:00Z" }).updatedAt, "2024-02-29T00:00:00Z");
  assert.equal(validateOperationalCheckpoint({ ...FIXTURE, updatedAt: "2026-12-19T23:37:00.500Z" }).updatedAt, "2026-12-19T23:37:00.500Z");
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, extra: 1n }), /checkpoint\.extra is not an allowed field/);
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, approvedRequirements: [{ ...FIXTURE.approvedRequirements[0], extra: true }] }),
    /approvedRequirements\[0\]\.extra is not an allowed field/,
  );
  assert.throws(() => serializeOperationalCheckpoint({ ...FIXTURE, schemaVersion: 2 }), /schemaVersion must be 1/);
  assert.throws(
    () => serializeOperationalCheckpoint({ ...FIXTURE, extra: 1n }),
    (error) => error instanceof Error && !(error instanceof TypeError) && /checkpoint\.extra is not an allowed field/.test(error.message),
  );
});

test("P0 #211 durable checkpoint parse fails closed on malformed serialized input", () => {
  assert.throws(() => parseOperationalCheckpoint("{broken"), /not valid JSON/);
  assert.throws(() => parseOperationalCheckpoint("null"), /checkpoint must be an object/);
  assert.throws(() => parseOperationalCheckpoint(123), /serialized checkpoint is required/);
  assert.throws(() => parseOperationalCheckpoint("   "), /serialized checkpoint is required/);
  assert.throws(
    () => parseOperationalCheckpoint(JSON.stringify({ ...FIXTURE, activeAssignments: [{}] })),
    /activeAssignments\[0\]\.id is required/,
  );
});
