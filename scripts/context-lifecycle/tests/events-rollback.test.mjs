import test from "node:test";
import assert from "node:assert/strict";
import { NativeEventGate, classifyEventSource } from "../controller/events.mjs";
import { CONTROL_CLASSIFICATION, buildRollbackPlan } from "../controller/rollback.mjs";

const PRED = "ses_d76d673f8ffek2YlhlzsncOdQk";
const SUCC = "ses_d715c9c37ffej4GTFwY3TWv3Jh";

test("E4-1 fixture: event gate deduplicates by event ID, calls injected authoritative reconcile, and never grants authority", async () => {
  let calls = 0;
  const gate = new NativeEventGate({
    authoritative: {
      async reconcile(event) {
        calls += 1;
        return { valid: event.data.sessionID === PRED, currentOwner: true };
      },
    },
    async onEvent() {
      return { action: "record-containment" };
    },
  });
  const event = {
    id: "evt_native_1",
    type: "session.compaction.failed",
    data: { sessionID: PRED, inputID: "msg_1" },
  };
  const first = await gate.handle(event);
  const duplicate = await gate.handle(event);
  assert.equal(first.action, "processed");
  assert.equal(first.grantsAuthority, false);
  assert.equal(duplicate.action, "duplicate-ignored");
  assert.equal(calls, 1);
  const forged = await gate.handle({
    id: "evt_forged_2",
    type: "session.compaction.failed",
    data: { sessionID: "ses_other" },
  });
  assert.equal(forged.action, "ignored-authoritative-mismatch");
  assert.equal(forged.grantsAuthority, false);
});

test("E4-2 fixture: external event types are classified unverified and ignored; no authenticated external ingestion implemented", async () => {
  for (const type of ["approval.granted", "pr.merged", "ci.completed", "deployment.completed", "product-qa.verdict"]) {
    assert.equal(classifyEventSource({ id: "e", type }), "external-or-unverified");
  }
  let called = false;
  const gate = new NativeEventGate({
    authoritative: { async reconcile() { return { valid: true, currentOwner: true }; } },
    async onEvent() { called = true; },
  });
  const result = await gate.handle({ id: "evt_ext_1", type: "approval.granted", data: { approval: true } });
  assert.equal(result.action, "ignored-untrusted-source");
  assert.equal(result.grantsAuthority, false);
  assert.equal(called, false);
});

test("E4-1 fixture: handler failure is contained without retry and duplicate event ignored", async () => {
  let calls = 0;
  const gate = new NativeEventGate({
    authoritative: { async reconcile() { return { valid: true, currentOwner: true }; } },
    async onEvent() {
      calls += 1;
      throw new Error("handler failed");
    },
  });
  const first = await gate.handle({ id: "evt_fail_1", type: "session.archived", data: { sessionID: PRED } });
  assert.equal(first.action, "failure-contained");
  assert.equal(calls, 1);
  const second = await gate.handle({ id: "evt_fail_1", type: "session.archived", data: { sessionID: PRED } });
  assert.equal(second.action, "duplicate-ignored");
  assert.equal(calls, 1);
});

test("S5-4 fixture: control classification lists technical/procedural controls and not-claimed items", () => {
  assert.ok(CONTROL_CLASSIFICATION.technicallyEnforced.length > 0);
  assert.ok(CONTROL_CLASSIFICATION.procedural.length > 0);
  assert.ok(CONTROL_CLASSIFICATION.notClaimed.includes("complete proactive dispatch enforcement"));
  assert.ok(CONTROL_CLASSIFICATION.notClaimed.includes("safe automatic threshold rotation"));
});

test("S5-5 fixture: rollback plan declares non-destructive steps and session IDs; effective disablement/execution unverified", () => {
  const plan = buildRollbackPlan({
    pluginConfigRef: "scripts/context-lifecycle/plugin",
    sessions: [{ id: PRED }, { id: SUCC }],
  });
  assert.equal(plan.destructive, false);
  assert.equal(JSON.stringify(plan).includes('"delete":true'), false);
  const preserve = plan.steps.find((step) => step.action === "preserve-sessions");
  assert.deepEqual(preserve.sessionIDs, [PRED, SUCC]);
  assert.equal(preserve.delete, false);
});
