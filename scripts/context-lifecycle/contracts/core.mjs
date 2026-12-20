// C0 pure shared contracts for #211 context-lifecycle.
// No imports from controllers/launcher/plugin; no adapters, storage, I/O or activation.

export const MUTATION_NONE = "none";

export function verified(value) {
  return Object.freeze({ status: "verified", value });
}

export function absent(field) {
  if (typeof field !== "string" || !field) throw new Error("absent.field is required");
  return Object.freeze({ status: "absent", field });
}

export function mismatch(field, expected, actual) {
  if (typeof field !== "string" || !field) throw new Error("mismatch.field is required");
  return Object.freeze({ status: "mismatch", field, expected, actual });
}

export function unavailable(reason) {
  if (typeof reason !== "string" || !reason) throw new Error("unavailable.reason is required");
  return Object.freeze({ status: "unavailable", reason });
}

export function timeout(operation) {
  if (typeof operation !== "string" || !operation) throw new Error("timeout.operation is required");
  return Object.freeze({ status: "timeout", operation });
}

export function stop(reason) {
  if (typeof reason !== "string" || !reason) throw new Error("stop.reason is required");
  return Object.freeze({ status: "stop", reason, mutation: MUTATION_NONE });
}

export function isFailClosedStop(result) {
  return Boolean(result && result.status === "stop" && result.mutation === MUTATION_NONE);
}

export function assertSessionIdentityPort(port) {
  if (!port || typeof port.getExact !== "function") throw new Error("SessionIdentityPort.getExact is required");
  return port;
}

export function verifySessionIdentity(expected, observed) {
  if (!expected || typeof expected !== "object") return unavailable("expected-identity-missing");
  if (!observed || typeof observed !== "object") return absent("observed");
  for (const field of ["sessionID", "title", "agent", "workspace"]) {
    if (expected[field] === undefined) continue;
    if (observed[field] === undefined) return absent(field);
    if (observed[field] !== expected[field]) return mismatch(field, expected[field], observed[field]);
  }
  return verified(observed.sessionID);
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
  if (!event || typeof event !== "object" || Array.isArray(event)) return { status: "malformed", reason: "event-not-object" };
  if (typeof event.id !== "string" || !event.id) return { status: "malformed", reason: "missing-event-id" };
  if (typeof event.type !== "string" || !event.type) return { status: "malformed", reason: "missing-event-type" };
  if (TRUSTED_NATIVE_EVENT_TYPES.includes(event.type)) return { status: "trusted-native", eventID: event.id, type: event.type };
  if (KNOWN_EXTERNAL_EVENT_TYPES.includes(event.type) || !event.type.startsWith("session.")) {
    return { status: "untrusted", reason: "external-or-unverified", eventID: event.id, type: event.type };
  }
  return { status: "untrusted", reason: "unknown-type", eventID: event.id, type: event.type };
}

export function trustedDedupKey(eventID) {
  if (typeof eventID !== "string" || !eventID) throw new Error("eventID is required");
  return `trusted:${eventID}`;
}

export function unattestedDedupKey(eventID) {
  if (typeof eventID !== "string" || !eventID) throw new Error("eventID is required");
  return `unattested:${eventID}`;
}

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
  return Object.freeze({ kind, ...fields, grantsAuthority: false, ...(kind === "stop" ? { mutation: MUTATION_NONE } : {}) });
}

export function allowRotation(intent) {
  if (!intent || typeof intent !== "object") throw new Error("rotation intent is required");
  return Object.freeze({ status: "allow", intent });
}
