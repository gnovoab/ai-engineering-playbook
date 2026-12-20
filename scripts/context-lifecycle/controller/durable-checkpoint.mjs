// Durable operational checkpoint contract (P0 #211 context-lifecycle).
// Pure validation/serialisation only: no storage, daemon, polling, network, or
// runtime activation. Callers persist the returned record in existing
// authoritative evidence (repository evidence / tracking records) rather than
// relying on conversation compaction summaries.

const SESSION_ID_PATTERN = /^ses_[A-Za-z0-9]+$/;
const ISO_TIMESTAMP_PATTERN = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?Z$/;
const SHA_PATTERN = /^[0-9a-f]{40}$/i;
const OWNER_STATUS = new Set(["received", "dispatched", "completed", "superseded", "blocked"]);
const ASSIGNMENT_STATUS = new Set(["queued", "running", "completed", "blocked", "cancelled"]);
const RESULT_STATE = new Set(["succeeded", "failed", "blocked"]);
const PR_STATE = new Set(["open", "merged", "closed"]);
const DEPENDENCY_STATUS = new Set(["satisfied", "pending", "blocked"]);
const ACTION_STATUS = new Set(["pending", "in_progress", "blocked", "completed"]);

function fail(message) {
  throw new Error(`durable checkpoint invalid: ${message}`);
}

function requireString(value, label) {
  if (typeof value !== "string" || value.trim().length === 0) fail(`${label} is required`);
  return value;
}

function requireIso(value, label) {
  requireString(value, label);
  if (!ISO_TIMESTAMP_PATTERN.test(value) || Number.isNaN(Date.parse(value))) fail(`${label} must be an ISO timestamp`);
  return value;
}

function requireArray(value, label, { nonEmpty = false } = {}) {
  if (!Array.isArray(value)) fail(`${label} must be an array`);
  if (nonEmpty && value.length === 0) fail(`${label} must not be empty`);
  return value;
}

function requireEnum(value, label, allowed) {
  if (!allowed.has(value)) fail(`${label} must be one of: ${[...allowed].join(", ")}`);
  return value;
}

function validateItemArray(items, label, validator, options) {
  requireArray(items, label, options).forEach((item, index) => {
    if (!item || typeof item !== "object" || Array.isArray(item)) fail(`${label}[${index}] must be an object`);
    validator(item, `${label}[${index}]`);
  });
}

export function validateOperationalCheckpoint(checkpoint) {
  if (!checkpoint || typeof checkpoint !== "object" || Array.isArray(checkpoint)) {
    fail("checkpoint must be an object");
  }
  if (checkpoint.schemaVersion !== 1) fail("schemaVersion must be 1");
  for (const field of ["checkpointID", "coordinatorScope", "workspace"]) {
    requireString(checkpoint[field], field);
  }
  requireString(checkpoint.sessionID, "sessionID");
  if (!SESSION_ID_PATTERN.test(checkpoint.sessionID)) fail("sessionID must be an exact native ses_... ID");
  requireIso(checkpoint.updatedAt, "updatedAt");

  validateItemArray(
    checkpoint.approvedRequirements,
    "approvedRequirements",
    (item, label) => {
      requireString(item.id, `${label}.id`);
      requireString(item.statement, `${label}.statement`);
      requireString(item.source, `${label}.source`);
    },
    { nonEmpty: true },
  );

  validateItemArray(
    checkpoint.ownerInstructions,
    "ownerInstructions",
    (item, label) => {
      for (const field of ["reference", "sender", "summary"]) requireString(item[field], `${label}.${field}`);
      requireIso(item.receivedAt, `${label}.receivedAt`);
      requireEnum(item.status, `${label}.status`, OWNER_STATUS);
    },
    { nonEmpty: true },
  );

  validateItemArray(checkpoint.activeAssignments, "activeAssignments", (item, label) => {
    for (const field of ["id", "agent", "title"]) requireString(item[field], `${label}.${field}`);
    requireEnum(item.status, `${label}.status`, ASSIGNMENT_STATUS);
    if (item.childSessionID !== undefined) {
      requireString(item.childSessionID, `${label}.childSessionID`);
      if (!SESSION_ID_PATTERN.test(item.childSessionID)) fail(`${label}.childSessionID must be an exact native ses_... ID`);
    }
  });

  validateItemArray(checkpoint.specialistResults, "specialistResults", (item, label) => {
    for (const field of ["agent", "summary", "evidenceReference"]) requireString(item[field], `${label}.${field}`);
    requireString(item.childSessionID, `${label}.childSessionID`);
    if (!SESSION_ID_PATTERN.test(item.childSessionID)) fail(`${label}.childSessionID must be an exact native ses_... ID`);
    requireEnum(item.state, `${label}.state`, RESULT_STATE);
    requireIso(item.completedAt, `${label}.completedAt`);
  });

  validateItemArray(checkpoint.prState, "prState", (item, label) => {
    requireString(item.repository, `${label}.repository`);
    if (!Number.isInteger(item.prNumber) || item.prNumber <= 0) fail(`${label}.prNumber must be a positive integer`);
    requireString(item.headSHA, `${label}.headSHA`);
    if (!SHA_PATTERN.test(item.headSHA)) fail(`${label}.headSHA must be a 40-character hex SHA`);
    requireString(item.baseRef, `${label}.baseRef`);
    requireEnum(item.state, `${label}.state`, PR_STATE);
    requireArray(item.requiredChecks, `${label}.requiredChecks`);
    item.requiredChecks.forEach((check, i) => requireString(check, `${label}.requiredChecks[${i}]`));
    requireIso(item.observedAt, `${label}.observedAt`);
  });

  validateItemArray(checkpoint.dependencies, "dependencies", (item, label) => {
    requireString(item.id, `${label}.id`);
    requireArray(item.dependsOn, `${label}.dependsOn`);
    item.dependsOn.forEach((dep, i) => requireString(dep, `${label}.dependsOn[${i}]`));
    requireEnum(item.status, `${label}.status`, DEPENDENCY_STATUS);
  });

  validateItemArray(checkpoint.nextActions, "nextActions", (item, label) => {
    for (const field of ["id", "owner", "action"]) requireString(item[field], `${label}.${field}`);
    requireEnum(item.status, `${label}.status`, ACTION_STATUS);
  }, { nonEmpty: true });

  requireArray(checkpoint.evidenceReferences, "evidenceReferences");
  checkpoint.evidenceReferences.forEach((ref, i) => requireString(ref, `evidenceReferences[${i}]`));

  return checkpoint;
}

function sortKeys(value) {
  if (Array.isArray(value)) return value.map(sortKeys);
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.keys(value).sort().map((key) => [key, sortKeys(value[key])]));
  }
  return value;
}

export function serializeOperationalCheckpoint(checkpoint) {
  return JSON.stringify(sortKeys(validateOperationalCheckpoint(checkpoint)));
}

export function parseOperationalCheckpoint(serialized) {
  requireString(serialized, "serialized checkpoint");
  let parsed;
  try {
    parsed = JSON.parse(serialized);
  } catch {
    fail("serialized checkpoint is not valid JSON");
  }
  return validateOperationalCheckpoint(parsed);
}

const COVERAGE_KEYS = ["ownerInstructionReferences", "approvedRequirementIds", "activeAssignmentIds"];

export function verifyOperationalCheckpointCoverage(checkpoint, expected) {
  validateOperationalCheckpoint(checkpoint);
  if (!expected || typeof expected !== "object" || Array.isArray(expected)) {
    fail("coverage expectations must be an object with all coverage keys");
  }
  for (const key of Object.keys(expected)) {
    if (!COVERAGE_KEYS.includes(key)) fail(`unknown coverage expectation: ${key}`);
  }
  for (const key of COVERAGE_KEYS) {
    requireArray(expected[key], `expected.${key}`);
    expected[key].forEach((value, index) => requireString(value, `expected.${key}[${index}]`));
  }
  const groups = [
    ["ownerInstructionReferences", new Set(checkpoint.ownerInstructions.map((item) => item.reference))],
    ["approvedRequirementIds", new Set(checkpoint.approvedRequirements.map((item) => item.id))],
    ["activeAssignmentIds", new Set(checkpoint.activeAssignments.map((item) => item.id))],
  ];
  for (const [key, present] of groups) {
    for (const required of expected[key]) {
      if (!present.has(required)) fail(`missing required ${key}: ${required}`);
    }
  }
  return { valid: true, coverage: Object.fromEntries(groups.map(([key, set]) => [key, set.size])) };
}
