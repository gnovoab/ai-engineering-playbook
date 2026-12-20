import test from "node:test";
import assert from "node:assert/strict";
import {
  MUTATION_NONE,
  absent,
  allowRotation,
  assertSessionIdentityPort,
  classifyEventTrust,
  gateDecision,
  isFailClosedStop,
  mismatch,
  stop,
  timeout,
  trustedDedupKey,
  unattestedDedupKey,
  unavailable,
  verified,
  verifySessionIdentity,
  GATE_DECISION_KINDS,
  KNOWN_EXTERNAL_EVENT_TYPES,
  TRUSTED_NATIVE_EVENT_TYPES,
} from "../contracts/core.mjs";
import { NATIVE_EVENT_TYPES, classifyEventSource } from "../controller/events.mjs";

test("C0 fixture: shared result variants are immutable and stop is always mutation:'none'", () => {
  const named = verified("value");
  const missing = absent("field");
  const differing = mismatch("field", "expected", "actual");
  const unavail = unavailable("reason");
  const timedOut = timeout("operation");
  const stopped = stop("conflict");
  assert.deepEqual(named, { status: "verified", value: "value" });
  assert.deepEqual(missing, { status: "absent", field: "field" });
  assert.deepEqual(differing, { status: "mismatch", field: "field", expected: "expected", actual: "actual" });
  assert.deepEqual(unavail, { status: "unavailable", reason: "reason" });
  assert.deepEqual(timedOut, { status: "timeout", operation: "operation" });
  assert.deepEqual(stopped, { status: "stop", reason: "conflict", mutation: MUTATION_NONE });
  for (const variant of [named, missing, differing, unavail, timedOut, stopped]) {
    assert.equal(Object.isFrozen(variant), true);
  }
  assert.equal(isFailClosedStop(stopped), true);
  assert.equal(isFailClosedStop({ status: "stop", reason: "x", mutation: "archive" }), false);
  assert.equal(isFailClosedStop({ status: "stop", reason: "x", mutation: MUTATION_NONE }), true);
  assert.equal(isFailClosedStop(named), false);
  assert.throws(() => verified(null), /verified\.value is required/);
  assert.throws(() => verified(undefined), /verified\.value is required/);
  assert.throws(() => stop(""), /stop\.reason is required/);
  assert.throws(() => stop("   "), /stop\.reason is required/);
  assert.throws(() => absent("  "), /absent\.field is required/);
  assert.throws(() => mismatch(" ", "expected", "actual"), /mismatch\.field is required/);
  assert.throws(() => unavailable(" "), /unavailable\.reason is required/);
  assert.throws(() => timeout(" "), /timeout\.operation is required/);
});

test("C0 fixture: identity port and pure identity comparison return typed variants", () => {
  const port = { async getExact() { return verified("ses_contract0001"); } };
  assert.equal(assertSessionIdentityPort(port), port);
  assert.throws(() => assertSessionIdentityPort({}), /SessionIdentityPort\.getExact/);
  const expected = { sessionID: "ses_contract0001", title: "FRAMEWORK", agent: "project-coordinator", directory: "/workspace" };
  const observed = { sessionID: "ses_contract0001", title: "FRAMEWORK", agent: "project-coordinator", directory: "/workspace" };
  assert.deepEqual(verifySessionIdentity(expected, observed), verified("ses_contract0001"));
  assert.equal(Object.isFrozen(verifySessionIdentity(expected, observed)), true);
  assert.deepEqual(verifySessionIdentity(expected, { ...observed, title: "OTHER" }), mismatch("title", "FRAMEWORK", "OTHER"));
  assert.deepEqual(verifySessionIdentity(expected, { ...observed, sessionID: undefined }), absent("sessionID"));
  assert.deepEqual(verifySessionIdentity(expected, { ...observed, sessionID: null }), absent("sessionID"));
  assert.deepEqual(verifySessionIdentity(expected, null), absent("observed"));
  assert.deepEqual(verifySessionIdentity(expected, []), absent("observed"));
  assert.deepEqual(verifySessionIdentity(null, observed), unavailable("expected-identity-missing"));
  assert.deepEqual(verifySessionIdentity([], observed), unavailable("expected-identity-missing"));
  assert.deepEqual(verifySessionIdentity({}, {}), unavailable("expected-identity-missing"));
  assert.deepEqual(verifySessionIdentity({}, { sessionID: "ses_other" }), unavailable("expected-identity-missing"));
  assert.deepEqual(verifySessionIdentity({ sessionID: "ses_expected" }, { sessionID: "ses_other" }), mismatch("sessionID", "ses_expected", "ses_other"));
  assert.deepEqual(verifySessionIdentity({ sessionID: "ses_expected" }, {}), absent("sessionID"));
  assert.deepEqual(verifySessionIdentity({ sessionID: null }, { sessionID: null }), unavailable("expected-identity-missing"));
  assert.deepEqual(verifySessionIdentity({ sessionID: "bad" }, observed), unavailable("expected-session-id-invalid"));
  assert.deepEqual(
    verifySessionIdentity({ sessionID: "ses_contract0001", workspace: "/workspace" }, observed),
    unavailable("expected-identity-unsupported-field"),
  );
  assert.deepEqual(
    verifySessionIdentity({ sessionID: "ses_contract0001", directory: "/right" }, { sessionID: "ses_contract0001", directory: "/wrong" }),
    mismatch("directory", "/right", "/wrong"),
  );
  assert.deepEqual(
    verifySessionIdentity({ sessionID: "ses_contract0001", directory: "/right" }, { sessionID: "ses_contract0001", workspace: "/right" }),
    absent("directory"),
  );
  assert.deepEqual(
    verifySessionIdentity({ sessionID: "ses_contract0001", directory: "/right" }, { sessionID: "ses_contract0001", location: { directory: "/right" } }),
    verified("ses_contract0001"),
  );
  assert.deepEqual(
    verifySessionIdentity({ sessionID: "ses_contract0001", title: "   " }, observed),
    unavailable("expected-identity-invalid"),
  );
});

test("C0 fixture: trust classification separates trusted native, external-or-unverified, unknown-type and malformed", () => {
  const trustedNative = classifyEventTrust({ id: "evt_1", type: "session.compaction.started" });
  const external = classifyEventTrust({ id: "evt_2", type: "pr.merged" });
  const unknown = classifyEventTrust({ id: "evt_3", type: "session.future.event" });
  const malformedMissingId = classifyEventTrust({ type: "session.compaction.started" });
  const malformedMissingType = classifyEventTrust({ id: "evt_4" });
  const malformedNull = classifyEventTrust(null);
  assert.deepEqual(trustedNative, {
    status: "trusted-native",
    eventID: "evt_1",
    type: "session.compaction.started",
  });
  assert.equal(external.reason, "external-or-unverified");
  assert.equal(unknown.reason, "unknown-type");
  assert.equal(malformedMissingId.status, "malformed");
  assert.equal(malformedMissingType.status, "malformed");
  assert.equal(malformedNull.status, "malformed");
  for (const result of [trustedNative, external, unknown, malformedMissingId, malformedMissingType, malformedNull]) {
    assert.equal(Object.isFrozen(result), true);
  }
});

test("C0 parity: contract event allowlists match controller/events.mjs and exported constants are frozen", () => {
  assert.deepEqual([...TRUSTED_NATIVE_EVENT_TYPES], [...NATIVE_EVENT_TYPES]);
  assert.equal(new Set(TRUSTED_NATIVE_EVENT_TYPES).size, TRUSTED_NATIVE_EVENT_TYPES.length);
  assert.equal(new Set(KNOWN_EXTERNAL_EVENT_TYPES).size, KNOWN_EXTERNAL_EVENT_TYPES.length);
  for (const type of TRUSTED_NATIVE_EVENT_TYPES) {
    assert.equal(classifyEventSource({ id: "evt_parity", type }), "native-opencode-event");
  }
  for (const type of KNOWN_EXTERNAL_EVENT_TYPES) {
    assert.equal(classifyEventSource({ id: "evt_parity", type }), "external-or-unverified");
  }
  assert.equal(
    TRUSTED_NATIVE_EVENT_TYPES.some((type) => KNOWN_EXTERNAL_EVENT_TYPES.includes(type)),
    false,
  );
  for (const constant of [TRUSTED_NATIVE_EVENT_TYPES, KNOWN_EXTERNAL_EVENT_TYPES, GATE_DECISION_KINDS]) {
    assert.equal(Object.isFrozen(constant), true);
  }
});

test("C0 fixture: trusted and unattested dedup keys use disjoint namespaces", () => {
  assert.equal(trustedDedupKey("evt_1"), "trusted:evt_1");
  assert.equal(unattestedDedupKey("evt_1"), "unattested:evt_1");
  assert.notEqual(trustedDedupKey("evt_1"), unattestedDedupKey("evt_1"));
  assert.notEqual(trustedDedupKey("a:b"), unattestedDedupKey("a:b"));
  assert.throws(() => trustedDedupKey(""), /eventID is required/);
  assert.throws(() => trustedDedupKey("   "), /eventID is required/);
  assert.throws(() => unattestedDedupKey(null), /eventID is required/);
});

test("C0 fixture: gate decisions never grant authority; stop mutation is none; rotation allow/stop variants", () => {
  for (const kind of GATE_DECISION_KINDS) {
    const decision = gateDecision(kind, { eventID: "evt_1" });
    assert.equal(decision.grantsAuthority, false);
    assert.equal(decision.kind, kind);
    assert.equal(decision.eventID, "evt_1");
    assert.equal(Object.isFrozen(decision), true);
    assert.equal(isFailClosedStop(decision), kind === "stop");
    if (kind === "stop") assert.equal(decision.mutation, MUTATION_NONE);
    else assert.equal("mutation" in decision, false);
  }
  const stopDecision = gateDecision("stop", { reason: "stale-owner" });
  assert.deepEqual(stopDecision, {
    kind: "stop",
    reason: "stale-owner",
    grantsAuthority: false,
    mutation: MUTATION_NONE,
  });
  assert.equal(Object.isFrozen(stopDecision), true);
  assert.equal(isFailClosedStop(stopDecision), true);
  assert.equal(isFailClosedStop({ kind: "stop", mutation: "archive" }), false);
  assert.throws(() => gateDecision("unknown-kind"), /unknown gate decision kind/);
  assert.throws(() => gateDecision("stop", { kind: "processed" }), /reserved key: kind/);
  assert.throws(() => gateDecision("processed", { grantsAuthority: true }), /reserved key: grantsAuthority/);
  assert.throws(() => gateDecision("processed", { mutation: "archive" }), /reserved key: mutation/);
  assert.throws(() => gateDecision("processed", { status: "stop" }), /reserved key: status/);
  assert.throws(() => gateDecision("processed", { status: "stop", mutation: "none" }), /reserved key/);
  assert.throws(() => gateDecision("observed", null), /gateDecision\.fields must be a plain object/);
  assert.throws(() => gateDecision("observed", []), /gateDecision\.fields must be a plain object/);
  assert.throws(() => gateDecision("observed", "fields"), /gateDecision\.fields must be a plain object/);
  assert.throws(() => gateDecision("observed", new Date()), /gateDecision\.fields must be a plain object/);
  const allowed = allowRotation({ sessionID: "ses_next0001" });
  assert.deepEqual(allowed, { status: "allow", grantsAuthority: false, intent: { sessionID: "ses_next0001" } });
  assert.equal(Object.isFrozen(allowed), true);
  assert.equal(Object.isFrozen(allowed.intent), true);
  assert.equal(allowed.grantsAuthority, false);
  assert.throws(() => allowRotation(null), /rotation intent is required/);
  assert.throws(() => allowRotation([]), /rotation intent is required/);
  assert.throws(() => allowRotation({}), /rotation intent is required/);
  assert.throws(() => allowRotation("intent"), /rotation intent is required/);
  assert.throws(() => allowRotation({ sessionID: undefined }), /rotation intent\.sessionID/);
  assert.throws(() => allowRotation({ sessionID: "bad" }), /rotation intent\.sessionID/);
  assert.deepEqual(stop("stale-owner"), { status: "stop", reason: "stale-owner", mutation: MUTATION_NONE });
});
