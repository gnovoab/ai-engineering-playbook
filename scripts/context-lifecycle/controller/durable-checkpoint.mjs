// Durable operational checkpoint contract (P0 #211 context-lifecycle).
// Pure validation/serialisation only: no storage, daemon, polling, network, or
// runtime activation. Callers persist the returned record in existing
// authoritative evidence (repository evidence / tracking records) rather than
// relying on conversation compaction summaries.

const SESSION_ID_PATTERN = /^ses_[A-Za-z0-9]+$/;
const ISO_TIMESTAMP_PATTERN = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,3}))?Z$/;
const SHA_PATTERN = /^[0-9a-f]{40}$/;
const OWNER_STATUS = new Set(["received", "dispatched", "completed", "superseded", "blocked"]);
const ASSIGNMENT_STATUS = new Set(["queued", "running", "completed", "blocked", "cancelled"]);
const RESULT_STATE = new Set(["succeeded", "failed", "blocked"]);
const PR_STATE = new Set(["open", "merged", "closed"]);
const DEPENDENCY_STATUS = new Set(["satisfied", "pending", "blocked"]);
const ACTION_STATUS = new Set(["pending", "in_progress", "blocked", "completed"]);
const CHECKPOINT_FIELDS = new Set([
  "schemaVersion", "checkpointID", "coordinatorScope", "workspace", "sessionID", "updatedAt",
  "approvedRequirements", "ownerInstructions", "activeAssignments", "specialistResults",
  "prState", "dependencies", "nextActions", "evidenceReferences",
]);
const REQUIREMENT_FIELDS = new Set(["id", "statement", "source"]);
const OWNER_INSTRUCTION_FIELDS = new Set(["reference", "receivedAt", "sender", "summary", "status"]);
const ASSIGNMENT_FIELDS = new Set(["id", "agent", "title", "status", "childSessionID"]);
const SPECIALIST_RESULT_FIELDS = new Set(["agent", "childSessionID", "state", "summary", "completedAt", "evidenceReference"]);
const PR_STATE_FIELDS = new Set(["repository", "prNumber", "headSHA", "baseRef", "state", "requiredChecks", "observedAt"]);
const DEPENDENCY_FIELDS = new Set(["id", "dependsOn", "status"]);
const NEXT_ACTION_FIELDS = new Set(["id", "owner", "action", "status"]);

function fail(message) {
  throw new Error(`durable checkpoint invalid: ${message}`);
}

function requireString(value, label) {
  if (typeof value !== "string" || value.trim().length === 0) fail(`${label} is required`);
  return value;
}

// Strict canonical UTC +Z timestamp; calendar/time components must round-trip
// exactly through UTC Date semantics (leap years, month lengths, no 24:00).
function requireIso(value, label) {
  requireString(value, label);
  const match = ISO_TIMESTAMP_PATTERN.exec(value);
  if (!match) fail(`${label} must be a canonical UTC +Z timestamp (YYYY-MM-DDTHH:MM:SS[.SSS]Z)`);
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const hour = Number(match[4]);
  const minute = Number(match[5]);
  const second = Number(match[6]);
  const millis = match[7] === undefined ? 0 : Number(match[7].padEnd(3, "0"));
  const date = new Date(0);
  date.setUTCFullYear(year, month - 1, day);
  date.setUTCHours(hour, minute, second, millis);
  const matchesInput = date.getUTCFullYear() === year
    && date.getUTCMonth() + 1 === month
    && date.getUTCDate() === day
    && date.getUTCHours() === hour
    && date.getUTCMinutes() === minute
    && date.getUTCSeconds() === second
    && date.getUTCMilliseconds() === millis;
  if (!matchesInput) {
    fail(`${label} must be a valid calendar date/time in canonical UTC +Z form (YYYY-MM-DDTHH:MM:SS[.SSS]Z)`);
  }
  return value;
}

// Closed schema: unknown fields fail closed before serialization (for example
// avoiding raw JSON.stringify TypeErrors such as BigInt values).
function rejectUnknownFields(value, label, allowedFields) {
  for (const key of Object.keys(value)) {
    if (!allowedFields.has(key)) fail(`${label}.${key} is not an allowed field`);
  }
}

// Identifier/reference lists reject duplicates rather than collapsing via Set.
function requireUnique(values, label) {
  const seen = new Set();
  for (const value of values) {
    if (seen.has(value)) fail(`${label} must not contain duplicates: ${value}`);
    seen.add(value);
  }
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
  rejectUnknownFields(checkpoint, "checkpoint", CHECKPOINT_FIELDS);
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
      rejectUnknownFields(item, label, REQUIREMENT_FIELDS);
      requireString(item.id, `${label}.id`);
      requireString(item.statement, `${label}.statement`);
      requireString(item.source, `${label}.source`);
    },
    { nonEmpty: true },
  );
  requireUnique(checkpoint.approvedRequirements.map((item) => item.id), "approvedRequirements.id");

  validateItemArray(
    checkpoint.ownerInstructions,
    "ownerInstructions",
    (item, label) => {
      rejectUnknownFields(item, label, OWNER_INSTRUCTION_FIELDS);
      for (const field of ["reference", "sender", "summary"]) requireString(item[field], `${label}.${field}`);
      requireIso(item.receivedAt, `${label}.receivedAt`);
      requireEnum(item.status, `${label}.status`, OWNER_STATUS);
    },
    { nonEmpty: true },
  );
  requireUnique(checkpoint.ownerInstructions.map((item) => item.reference), "ownerInstructions.reference");

  validateItemArray(checkpoint.activeAssignments, "activeAssignments", (item, label) => {
    rejectUnknownFields(item, label, ASSIGNMENT_FIELDS);
    for (const field of ["id", "agent", "title"]) requireString(item[field], `${label}.${field}`);
    requireEnum(item.status, `${label}.status`, ASSIGNMENT_STATUS);
    if (item.childSessionID !== undefined) {
      requireString(item.childSessionID, `${label}.childSessionID`);
      if (!SESSION_ID_PATTERN.test(item.childSessionID)) fail(`${label}.childSessionID must be an exact native ses_... ID`);
    }
  });
  requireUnique(checkpoint.activeAssignments.map((item) => item.id), "activeAssignments.id");

  validateItemArray(checkpoint.specialistResults, "specialistResults", (item, label) => {
    rejectUnknownFields(item, label, SPECIALIST_RESULT_FIELDS);
    for (const field of ["agent", "summary", "evidenceReference"]) requireString(item[field], `${label}.${field}`);
    requireString(item.childSessionID, `${label}.childSessionID`);
    if (!SESSION_ID_PATTERN.test(item.childSessionID)) fail(`${label}.childSessionID must be an exact native ses_... ID`);
    requireEnum(item.state, `${label}.state`, RESULT_STATE);
    requireIso(item.completedAt, `${label}.completedAt`);
  });

  validateItemArray(checkpoint.prState, "prState", (item, label) => {
    rejectUnknownFields(item, label, PR_STATE_FIELDS);
    requireString(item.repository, `${label}.repository`);
    if (!Number.isInteger(item.prNumber) || item.prNumber <= 0) fail(`${label}.prNumber must be a positive integer`);
    requireString(item.headSHA, `${label}.headSHA`);
    if (!SHA_PATTERN.test(item.headSHA)) fail(`${label}.headSHA must be a lowercase 40-character hex SHA`);
    requireString(item.baseRef, `${label}.baseRef`);
    requireEnum(item.state, `${label}.state`, PR_STATE);
    requireArray(item.requiredChecks, `${label}.requiredChecks`);
    item.requiredChecks.forEach((check, i) => requireString(check, `${label}.requiredChecks[${i}]`));
    requireIso(item.observedAt, `${label}.observedAt`);
  });

  validateItemArray(checkpoint.dependencies, "dependencies", (item, label) => {
    rejectUnknownFields(item, label, DEPENDENCY_FIELDS);
    requireString(item.id, `${label}.id`);
    requireArray(item.dependsOn, `${label}.dependsOn`);
    item.dependsOn.forEach((dep, i) => requireString(dep, `${label}.dependsOn[${i}]`));
    requireUnique(item.dependsOn, `${label}.dependsOn`);
    requireEnum(item.status, `${label}.status`, DEPENDENCY_STATUS);
  });
  requireUnique(checkpoint.dependencies.map((item) => item.id), "dependencies.id");

  validateItemArray(checkpoint.nextActions, "nextActions", (item, label) => {
    rejectUnknownFields(item, label, NEXT_ACTION_FIELDS);
    for (const field of ["id", "owner", "action"]) requireString(item[field], `${label}.${field}`);
    requireEnum(item.status, `${label}.status`, ACTION_STATUS);
  }, { nonEmpty: true });
  requireUnique(checkpoint.nextActions.map((item) => item.id), "nextActions.id");

  requireArray(checkpoint.evidenceReferences, "evidenceReferences");
  checkpoint.evidenceReferences.forEach((ref, i) => requireString(ref, `evidenceReferences[${i}]`));
  requireUnique(checkpoint.evidenceReferences, "evidenceReferences");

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
    requireArray(expected[key], `expected.${key}`, { nonEmpty: true });
    expected[key].forEach((value, index) => requireString(value, `expected.${key}[${index}]`));
    requireUnique(expected[key], `expected.${key}`);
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
