import test from "node:test";
import assert from "node:assert/strict";
import {
  parseOperationalCheckpoint,
  serializeOperationalCheckpoint,
  validateOperationalCheckpoint,
  verifyOperationalCheckpointCoverage,
} from "../controller/durable-checkpoint.mjs";

const STALE_COMPACTION_SUMMARY =
  "#77 (#194 guidance adoption): merge-ready, awaiting human merge; Tier-2 principal approval recorded";

const FIXTURE = {
  schemaVersion: 1,
  checkpointID: "framework-compaction-20261219",
  coordinatorScope: "FRAMEWORK",
  sessionID: "ses_d720d1c09ffezbvBm23NcQ2FKH",
  workspace: "/Users/gnovoab/Development/ai-engineering-playbook",
  updatedAt: "2026-12-19T23:37:00Z",
  approvedRequirements: [
    { id: "SF-REQ-OWNERSHIP", statement: "Permanent Product and Delivery ownership", source: "owner seq 6830" },
    { id: "SF-REQ-COMMS", statement: "Four owner-facing communication categories", source: "owner seq 7271" },
    { id: "SF-REQ-M1A", statement: "Control Centre M1-A coordination under #192", source: "owner seq 7114/7354" },
  ],
  ownerInstructions: [
    { reference: "seq:6686", receivedAt: "2026-12-19T22:37:05Z", sender: "owner", summary: "requirements-to-board reconciliation", status: "completed" },
    { reference: "seq:6830", receivedAt: "2026-12-19T22:42:38Z", sender: "owner", summary: "Product and Delivery ownership", status: "completed" },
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
      repository: "gnovoab/ai-engineering-playbook",
      prNumber: 77,
      headSHA: "e6197200bb7fea2fc7e777e2d1721e894772dec9",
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

test("P0 #211 mandatory regression fixture: durable checkpoint retains operational state independently of stale compaction summary", () => {
  assert.equal(validateOperationalCheckpoint(FIXTURE), FIXTURE);
  const first = serializeOperationalCheckpoint(FIXTURE);
  const second = serializeOperationalCheckpoint(FIXTURE);
  assert.equal(first, second);
  assert.deepEqual(parseOperationalCheckpoint(first), JSON.parse(first));
  assert.match(first, /"reference":"seq:7053"/);
  assert.match(first, /"reference":"seq:7114"/);
  assert.match(first, /"SF-REQ-M1A"/);
  assert.match(first, /"state":"merged"/);
  assert.equal(first.includes(STALE_COMPACTION_SUMMARY), false);
  assert.equal(first.includes("awaiting human merge"), false);
  assert.deepEqual(
    verifyOperationalCheckpointCoverage(FIXTURE, {
      ownerInstructionReferences: ["seq:7053", "seq:7114", "seq:7578"],
      approvedRequirementIds: ["SF-REQ-M1A", "SF-REQ-COMMS"],
      activeAssignmentIds: ["pr3-code-review"],
    }),
    { valid: true, coverage: { ownerInstructionReferences: 7, approvedRequirementIds: 3, activeAssignmentIds: 2 } },
  );
});

test("P0 #211 mandatory regression: coverage check fails closed when recent owner instructions or requirements are missing", () => {
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { ownerInstructionReferences: ["seq:9999"] }),
    /missing required ownerInstructionReferences: seq:9999/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { approvedRequirementIds: ["SF-REQ-MISSING"] }),
    /missing required approvedRequirementIds: SF-REQ-MISSING/,
  );
  assert.throws(
    () => verifyOperationalCheckpointCoverage(FIXTURE, { activeAssignmentIds: ["missing-assignment"] }),
    /missing required activeAssignmentIds: missing-assignment/,
  );
});

test("P0 #211 durable checkpoint validation rejects missing fields and invalid shapes", () => {
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, schemaVersion: 2 }), /schemaVersion must be 1/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, sessionID: "FRAMEWORK" }), /exact native ses_/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, ownerInstructions: [] }), /must not be empty/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, approvedRequirements: [] }), /must not be empty/);
  assert.throws(() => validateOperationalCheckpoint({ ...FIXTURE, activeAssignments: "none" }), /must be an array/);
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, prState: [{ ...FIXTURE.prState[0], state: "unknown" }] }),
    /must be one of/,
  );
  assert.throws(
    () => validateOperationalCheckpoint({ ...FIXTURE, ownerInstructions: [{ ...FIXTURE.ownerInstructions[0], receivedAt: "not-a-date" }] }),
    /ISO timestamp/,
  );
});

test("P0 #211 durable checkpoint parse fails closed on malformed serialized input", () => {
  assert.throws(() => parseOperationalCheckpoint("{broken"), /not valid JSON/);
  assert.throws(() => parseOperationalCheckpoint("null"), /checkpoint must be an object/);
  assert.throws(
    () => parseOperationalCheckpoint(JSON.stringify({ ...FIXTURE, activeAssignments: [{}] })),
    /activeAssignments\[0\]\.id is required/,
  );
});
