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
} from "../contracts/core.mjs";

test("C0 fixture: shared result variants are immutable and stop is always mutation:'none'", () => {
  assert.deepEqual(verified("value"), { status: "verified", value: "value" });
  assert.deepEqual(absent("field"), { status: "absent", field: "field" });
  assert.deepEqual(mismatch("field", "expected", "actual"), { status: "mismatch", field: "field", expected: "expected", actual: "actual" });
  assert.deepEqual(unavailable("reason"), { status: "unavailable", reason: "reason" });
  assert.deepEqual(timeout("operation"), { status: "timeout", operation: "operation" });
  const stopped = stop("conflict");
  assert.deepEqual(stopped, { status: "stop", reason: "conflict", mutation: MUTATION_NONE });
  assert.equal(Object.isFrozen(stopped), true);
  assert.equal(isFailClosedStop(stopped), true);
  assert.equal(isFailClosedStop({ status: "stop", reason: "x", mutation: "archive" }), false);
  assert.throws(() => stop(""), /stop\.reason is required/);
});

test("C0 fixture: identity port and pure identity comparison return typed variants", async () => {
  const port = { async getExact() { return verified("ses_contract0001"); } };
  assert.equal(assertSessionIdentityPort(port), port);
  assert.throws(() => assertSessionIdentityPort({}), /SessionIdentityPort\.getExact/);
  const expected = { sessionID: "ses_contract0001", title: "FRAMEWORK", agent: "project-coordinator", workspace: "/workspace" };
  const observed = { sessionID: "ses_contract0001", title: "FRAMEWORK", agent: "project-coordinator", workspace: "/workspace" };
  assert.deepEqual(verifySessionIdentity(expected, observed), verified("ses_contract0001"));
  assert.deepEqual(verifySessionIdentity(expected, { ...observed, title: "OTHER" }), mismatch("title", "FRAMEWORK", "OTHER"));
  assert.deepEqual(verifySessionIdentity(expected, { ...observed, sessionID: undefined }), absent("sessionID"));
  assert.deepEqual(verifySessionIdentity(expected, null), absent("observed"));
  assert.deepEqual(verifySessionIdentity(null, observed), unavailable("expected-identity-missing"));
});

test("C0 fixture: trust classification separates trusted native, external-or-unverified, unknown-type and malformed", () => {
  assert.deepEqual(classifyEventTrust({ id: "evt_1", type: "session.compaction.started" }), {
    status: "trusted-native",
    eventID: "evt_1",
    type: "session.compaction.started",
  });
  assert.equal(classifyEventTrust({ id: "evt_2", type: "pr.merged" }).reason, "external-or-unverified");
  assert.equal(classifyEventTrust({ id: "evt_3", type: "session.future.event" }).reason, "unknown-type");
  assert.equal(classifyEventTrust({ type: "session.compaction.started" }).status, "malformed");
  assert.equal(classifyEventTrust({ id: "evt_4" }).status, "malformed");
  assert.equal(classifyEventTrust(null).status, "malformed");
});

test("C0 fixture: trusted and unattested dedup keys use disjoint namespaces", () => {
  assert.equal(trustedDedupKey("evt_1"), "trusted:evt_1");
  assert.equal(unattestedDedupKey("evt_1"), "unattested:evt_1");
  assert.notEqual(trustedDedupKey("evt_1"), unattestedDedupKey("evt_1"));
  assert.notEqual(trustedDedupKey("a:b"), unattestedDedupKey("a:b"));
  assert.throws(() => trustedDedupKey(""), /eventID is required/);
  assert.throws(() => unattestedDedupKey(null), /eventID is required/);
});

test("C0 fixture: gate decisions never grant authority; stop mutation is none; rotation allow/stop variants", () => {
  for (const kind of GATE_DECISION_KINDS) {
    const decision = gateDecision(kind, { eventID: "evt_1" });
    assert.equal(decision.grantsAuthority, false);
    assert.equal(decision.kind, kind);
    if (kind === "stop") assert.equal(decision.mutation, MUTATION_NONE);
  }
  assert.throws(() => gateDecision("unknown-kind"), /unknown gate decision kind/);
  assert.deepEqual(allowRotation({ sessionID: "ses_next0001" }), { status: "allow", intent: { sessionID: "ses_next0001" } });
  assert.throws(() => allowRotation(null), /rotation intent is required/);
  assert.deepEqual(stop("stale-owner"), { status: "stop", reason: "stale-owner", mutation: MUTATION_NONE });
});
