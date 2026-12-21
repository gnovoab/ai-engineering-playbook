// C0 pure shared contracts for #211 context-lifecycle.
// No imports from controllers/launcher/plugin; no adapters, storage, I/O or activation.

export const MUTATION_NONE = "none";

// Kept local to preserve the module's import-free contract; aligned with
// launcher/resolve-session.mjs SESSION_ID_PATTERN.
const SESSION_ID_PATTERN = /^ses_[A-Za-z0-9]+$/;
const IDENTITY_OPTIONAL_FIELDS = Object.freeze(["title", "agent", "directory"]);
const EXPECTED_IDENTITY_KEYS = Object.freeze(["sessionID", ...IDENTITY_OPTIONAL_FIELDS]);
const RESERVED_GATE_DECISION_FIELDS = Object.freeze(["kind", "grantsAuthority", "mutation", "status"]);

function isNonEmptyString(value) {
  return typeof value === "string" && value.trim().length > 0;
}

function isPlainObject(value) {
  if (value === null || typeof value !== "object" || Array.isArray(value)) return false;
  const prototype = Object.getPrototypeOf(value);
  return prototype === Object.prototype || prototype === null;
}

function requiredString(value, label) {
  if (!isNonEmptyString(value)) throw new Error(`${label} is required`);
  return value;
}

export function verified(value) {
  if (value === undefined || value === null) throw new Error("verified.value is required");
  return Object.freeze({ status: "verified", value });
}

export function absent(field) {
  requiredString(field, "absent.field");
  return Object.freeze({ status: "absent", field });
}

export function mismatch(field, expected, actual) {
  requiredString(field, "mismatch.field");
  return Object.freeze({ status: "mismatch", field, expected, actual });
}

export function unavailable(reason) {
  requiredString(reason, "unavailable.reason");
  return Object.freeze({ status: "unavailable", reason });
}

export function timeout(operation) {
  requiredString(operation, "timeout.operation");
  return Object.freeze({ status: "timeout", operation });
}

export function stop(reason) {
  requiredString(reason, "stop.reason");
  return Object.freeze({ status: "stop", reason, mutation: MUTATION_NONE });
}

export function isFailClosedStop(result) {
  return Boolean(
    result &&
      (result.status === "stop" || result.kind === "stop") &&
      result.mutation === MUTATION_NONE,
  );
}

export function assertSessionIdentityPort(port) {
  if (!port || typeof port.getExact !== "function") throw new Error("SessionIdentityPort.getExact is required");
  return port;
}

function observedIdentityField(observed, field) {
  if (field !== "directory") return observed[field];
  const location = isPlainObject(observed.location) ? observed.location : null;
  return location?.directory ?? observed.directory;
}

// Expected keys are the closed allowlist {sessionID, title, agent, directory}.
// `directory` is the workspace directory, aligned with launcher/resolve-session.mjs
// which reads session.location.directory ?? session.directory; `workspace` is rejected.
export function verifySessionIdentity(expected, observed) {
  if (!isPlainObject(expected)) return unavailable("expected-identity-missing");
  if (typeof expected.sessionID !== "string" || expected.sessionID.length === 0) {
    return unavailable("expected-identity-missing");
  }
  if (!SESSION_ID_PATTERN.test(expected.sessionID)) return unavailable("expected-session-id-invalid");
  for (const key of Object.keys(expected)) {
    if (!EXPECTED_IDENTITY_KEYS.includes(key)) return unavailable("expected-identity-unsupported-field");
  }
  for (const field of IDENTITY_OPTIONAL_FIELDS) {
    const expectedValue = expected[field];
    if (expectedValue === undefined || expectedValue === null) continue;
    if (!isNonEmptyString(expectedValue)) return unavailable("expected-identity-invalid");
  }
  if (!isPlainObject(observed)) return absent("observed");
  for (const field of EXPECTED_IDENTITY_KEYS) {
    const expectedValue = expected[field];
    if (expectedValue === undefined || expectedValue === null) continue;
    const observedValue = observedIdentityField(observed, field);
    if (observedValue === undefined || observedValue === null) return absent(field);
    if (observedValue !== expectedValue) return mismatch(field, expectedValue, observedValue);
  }
  return verified(expected.sessionID);
}

export const TRUSTED_NATIVE_EVENT_TYPES = Object.freeze([
  "session.compaction.failed",
  "session.compaction.started",
  "session.inbox.enqueued",
  "session.inbox.delivered",
  "session.archived",
  "session.execution.failed",
  "session.execution.succeeded",
]);

export const KNOWN_EXTERNAL_EVENT_TYPES = Object.freeze([
  "human.approval",
  "approval.granted",
  "pr.merged",
  "ci.completed",
  "ci.check.completed",
  "deployment.completed",
  "dependency.resolved",
  "product-qa.verdict",
]);

export function classifyEventTrust(event) {
  if (!isPlainObject(event)) return Object.freeze({ status: "malformed", reason: "event-not-object" });
  if (!isNonEmptyString(event.id)) return Object.freeze({ status: "malformed", reason: "missing-event-id" });
  if (!isNonEmptyString(event.type)) return Object.freeze({ status: "malformed", reason: "missing-event-type" });
  if (TRUSTED_NATIVE_EVENT_TYPES.includes(event.type)) {
    return Object.freeze({ status: "trusted-native", eventID: event.id, type: event.type });
  }
  if (KNOWN_EXTERNAL_EVENT_TYPES.includes(event.type) || !event.type.startsWith("session.")) {
    return Object.freeze({ status: "untrusted", reason: "external-or-unverified", eventID: event.id, type: event.type });
  }
  return Object.freeze({ status: "untrusted", reason: "unknown-type", eventID: event.id, type: event.type });
}

export function trustedDedupKey(eventID) {
  requiredString(eventID, "eventID");
  return `trusted:${eventID}`;
}

export function unattestedDedupKey(eventID) {
  requiredString(eventID, "eventID");
  return `unattested:${eventID}`;
}

// Decision discriminator is `kind`; controller/events.mjs NativeEventGate returns
// equivalent `action` names, with documented mapping `ignored-untrusted` -> `ignored-untrusted-source`.
export const GATE_DECISION_KINDS = Object.freeze([
  "observed",
  "processed",
  "duplicate-ignored",
  "ignored-untrusted",
  "rejected-malformed",
  "ignored-authoritative-mismatch",
  "rejected-not-current-owner",
  "failure-contained",
  "stop",
]);

export function gateDecision(kind, fields = {}) {
  if (!GATE_DECISION_KINDS.includes(kind)) throw new Error(`unknown gate decision kind: ${kind}`);
  if (!isPlainObject(fields)) throw new Error("gateDecision.fields must be a plain object");
  for (const key of RESERVED_GATE_DECISION_FIELDS) {
    if (Object.prototype.hasOwnProperty.call(fields, key)) {
      throw new Error(`gateDecision.fields cannot set reserved key: ${key}`);
    }
  }
  const decision = { ...fields, kind, grantsAuthority: false };
  if (kind === "stop") decision.mutation = MUTATION_NONE;
  return Object.freeze(decision);
}

export function allowRotation(intent) {
  if (!isPlainObject(intent) || Object.keys(intent).length === 0) throw new Error("rotation intent is required");
  if (!isNonEmptyString(intent.sessionID) || !SESSION_ID_PATTERN.test(intent.sessionID)) {
    throw new Error("rotation intent.sessionID must be an exact ses_... session ID");
  }
  return Object.freeze({
    status: "allow",
    grantsAuthority: false,
    intent: Object.freeze({ ...intent }),
  });
}
