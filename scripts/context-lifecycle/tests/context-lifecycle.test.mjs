import test from "node:test";
import assert from "node:assert/strict";
import {
  CONTROL_CLASSIFICATION,
  ExclusiveOwnershipLedger,
  IdempotentCheckpointDelivery,
  NativeEventGate,
  buildBoundedCompactionResult,
  buildRollbackPlan,
  checkpointMessageID,
  classifyEventSource,
  planReconciliation,
  renderCheckpoint,
} from "../controller/context-lifecycle.mjs";

const PRED = "ses_d76d673f8ffek2YlhlzsncOdQk";
const SUCC = "ses_d715c9c37ffej4GTFwY3TWv3Jh";
const CHECKPOINT = {
  checkpointID: "casino-preview-20261219",
  task: "#187",
  owner: "project-coordinator",
  session: PRED,
  branch: "feature/preview",
  worktree: "/workspace/projects/online-casino",
  lastVerifiedSha: "eb399e3884ea829c2f9692bb65093668515977b5",
  gate: "preview",
  completed: "preview assessments",
  outstanding: "consolidate 46 preserved child results",
  nextAction: "verify live state and continue preview",
  pr: "#91, #93, #94",
  boardStatus: "board #3 preserved",
  interruptionReason: "compaction-template-failure",
  evidenceReferences: ["issue:187", "session:predecessor"],
};

function makeContainmentAdapter({ outcome = "failed", archived = false } = {}) {
  const state = {
    id: PRED,
    title: "CASINO",
    agent: "project-coordinator",
    location: { directory: "/workspace/projects/online-casino" },
    archived,
    outcome,
  };
  const calls = { get: 0, archive: 0 };
  return {
    state,
    calls,
    async getSession(sessionID) {
      calls.get += 1;
      assert.equal(sessionID, PRED);
      return { ...state, location: { ...state.location } };
    },
    async archiveSession(sessionID) {
      calls.archive += 1;
      assert.equal(sessionID, PRED);
      state.archived = true;
    },
  };
}

test("S5-1 bounded compaction hook is deterministic, bounded and never captures message content", async () => {
  const { CompactionFailureContainment } = await import("../controller/context-lifecycle.mjs");
  assert.equal(typeof CompactionFailureContainment, "function");
  const a = buildBoundedCompactionResult({ sessionID: PRED, messageCount: 12, checkpointRef: "issue:196" }, { maxChars: 400 });
  const b = buildBoundedCompactionResult({ sessionID: PRED, messageCount: 12, checkpointRef: "issue:196" }, { maxChars: 400 });
  assert.deepEqual(a, b);
  assert.ok(a.summary.length <= 400);
  assert.match(a.summary, /CONTEXT_LIFECYCLE_BOUNDED_SUMMARY/);
  assert.equal(a.metadata.contextLifecycle.providerCallSkipped, true);
});

test("S5-1 failed-compaction event containment archives once and never retries compaction", async () => {
  const { CompactionFailureContainment } = await import("../controller/context-lifecycle.mjs");
  const adapter = makeContainmentAdapter();
  const contained = new CompactionFailureContainment({ adapter, mode: "contain" });
  const first = await contained.handleFailedCompaction({
    id: "evt_casino_fail_1",
    type: "session.compaction.failed",
    data: { sessionID: PRED, inputID: "msg_casino_compact_1" },
  });
  assert.equal(first.action, "fenced-and-archived");
  assert.equal(adapter.calls.archive, 1);
  const second = await contained.handleFailedCompaction({
    id: "evt_casino_fail_2",
    type: "session.compaction.failed",
    data: { sessionID: PRED, inputID: "msg_casino_compact_2" },
  });
  assert.equal(second.action, "already-fenced");
  assert.equal(adapter.calls.archive, 1);
  const duplicate = await contained.handleFailedCompaction({
    id: "evt_casino_fail_1",
    type: "session.compaction.failed",
    data: { sessionID: PRED },
  });
  assert.equal(duplicate.action, "duplicate-ignored");
  assert.equal(adapter.calls.archive, 1);
  assert.equal(Object.hasOwn(adapter, "compact"), false);
  assert.equal(Object.hasOwn(adapter, "prompt"), false);
});

test("S5-1 observe mode is the safe default and performs no archive mutation", async () => {
  const { CompactionFailureContainment } = await import("../controller/context-lifecycle.mjs");
  const adapter = makeContainmentAdapter();
  const contained = new CompactionFailureContainment({ adapter });
  const result = await contained.handleFailedCompaction({
    id: "evt_observe_1",
    type: "session.compaction.failed",
    data: { sessionID: PRED },
  });
  assert.equal(result.action, "observed-no-mutation");
  assert.equal(adapter.calls.archive, 0);
});

test("P0-2/S5-3 checkpoint delivery is idempotent by checkpoint identity", async () => {
  const sent = [];
  const transport = {
    async sendPrompt(input) {
      sent.push(input);
      return { id: input.id, sessionID: input.sessionID };
    },
  };
  const delivery = new IdempotentCheckpointDelivery({ transport });
  const first = await delivery.deliver({ checkpoint: CHECKPOINT, sessionID: SUCC });
  const second = await delivery.deliver({ checkpoint: CHECKPOINT, sessionID: SUCC });
  assert.equal(first.status, "delivered");
  assert.equal(second.duplicateSuppressed, true);
  assert.equal(sent.length, 1);
  assert.equal(sent[0].id, checkpointMessageID(CHECKPOINT.checkpointID));
  assert.match(renderCheckpoint(CHECKPOINT), /interruptionReason: compaction-template-failure/);
});

test("P0-2 lost-response recovery retries the same message ID once without duplication", async () => {
  const accepted = new Map();
  let attempts = 0;
  const transport = {
    async sendPrompt(input) {
      attempts += 1;
      if (!accepted.has(input.id)) accepted.set(input.id, { id: input.id, sessionID: input.sessionID });
      if (attempts === 1) throw new Error("socket hang up after acceptance");
      return accepted.get(input.id);
    },
  };
  const delivery = new IdempotentCheckpointDelivery({ transport });
  const record = await delivery.deliver({ checkpoint: CHECKPOINT, sessionID: SUCC });
  assert.equal(record.status, "delivered");
  assert.equal(record.attempts, 2);
  assert.equal(accepted.size, 1);
});

test("P0-2 cross-session message-ID reuse is a conflict stop with no retry", async () => {
  let attempts = 0;
  const transport = {
    async sendPrompt() {
      attempts += 1;
      const error = new Error("Prompt message ID conflicts with an existing durable record");
      error.code = "CONFLICT";
      throw error;
    },
  };
  const delivery = new IdempotentCheckpointDelivery({ transport });
  await assert.rejects(() => delivery.deliver({ checkpoint: CHECKPOINT, sessionID: SUCC }), /conflicts/);
  assert.equal(attempts, 1);
  assert.equal(delivery.records.get(CHECKPOINT.checkpointID).status, "conflict");
});

test("S5-2 exclusive successor ownership and fencing reject stale or duplicate owners", () => {
  const ledger = new ExclusiveOwnershipLedger();
  ledger.claim("casino", PRED, "condition-1");
  ledger.fence("casino", PRED, "condition-1");
  ledger.claim("casino", SUCC, "condition-1");
  assert.equal(ledger.assertCurrent("casino", SUCC, "condition-1"), true);
  assert.throws(() => ledger.assertCurrent("casino", PRED, "condition-1"), /stale or superseded|fenced/);
  assert.throws(() => ledger.claim("casino", "ses_other", "condition-2"), /ownership conflict/);
});

test("P0-5 interrupted transition reconciliation completes each step once and preserves 46 CASINO children", () => {
  const children = Array.from({ length: 46 }, (_, index) => ({ id: `ses_child_${index + 1}` }));
  const record = {
    conditionID: "casino-rotation-1",
    checkpointID: CHECKPOINT.checkpointID,
    predecessorID: PRED,
    successorID: SUCC,
    title: "CASINO",
    agent: "project-coordinator",
    directory: "/workspace/projects/online-casino",
  };
  const baseObserved = {
    predecessor: { id: PRED, archived: false, active: false, pendingInput: false, pendingPermissions: false },
    successor: {
      id: SUCC,
      title: "CASINO",
      agent: "project-coordinator",
      directory: "/workspace/projects/online-casino",
      archived: false,
    },
    checkpoint: { delivered: false },
    children,
  };
  const plan = planReconciliation({ record, observed: baseObserved });
  assert.equal(plan.stop, null);
  assert.deepEqual(
    plan.actions.map((action) => action.type),
    ["verify-successor", "deliver-checkpoint", "archive-session"],
  );
  assert.equal(plan.actions.find((action) => action.type === "deliver-checkpoint").resume, false);
  assert.equal(plan.evidence.preservedChildren.length, 46);

  const after = planReconciliation({
    record,
    observed: {
      ...baseObserved,
      predecessor: { ...baseObserved.predecessor, archived: true },
      checkpoint: { delivered: true, messageID: checkpointMessageID(CHECKPOINT.checkpointID) },
    },
  });
  assert.equal(after.stop, null);
  assert.deepEqual(after.actions.map((action) => action.type), ["verify-successor", "verify-checkpoint", "verify-archived"]);
});

test("P0-5 ambiguous successor candidates or active predecessor stop without mutation", () => {
  const record = {
    conditionID: "condition-2",
    checkpointID: "cp-2",
    predecessorID: PRED,
    title: "FRAMEWORK",
    agent: "project-coordinator",
    directory: "/workspace/framework",
  };
  const observed = {
    predecessor: { id: PRED, archived: false, active: true, pendingInput: false, pendingPermissions: false },
    successor: null,
    checkpoint: { delivered: false },
  };
  assert.equal(planReconciliation({ record, observed }).stop, "predecessor-not-safe-to-rotate");
  const ambiguous = planReconciliation({
    record,
    observed: {
      ...observed,
      predecessor: { ...observed.predecessor, active: false },
      successorCandidates: [
        { id: "ses_a", title: "FRAMEWORK", agent: "project-coordinator", directory: "/workspace/framework", archived: false },
        { id: "ses_b", title: "FRAMEWORK", agent: "project-coordinator", directory: "/workspace/framework", archived: false },
      ],
    },
  });
  assert.equal(ambiguous.stop, "ambiguous-successor-candidates");
  assert.equal(ambiguous.actions.length, 0);
});

test("P0-3 background worker continuity preserves children and one synthetic result without redelivery", () => {
  const record = {
    conditionID: "framework-recovery-1",
    checkpointID: "framework-cp",
    predecessorID: PRED,
    successorID: SUCC,
    title: "FRAMEWORK",
    agent: "project-coordinator",
    directory: "/workspace/framework",
  };
  const plan = planReconciliation({
    record,
    observed: {
      predecessor: { id: PRED, archived: true, active: false, pendingInput: false, pendingPermissions: false },
      successor: {
        id: SUCC,
        title: "FRAMEWORK",
        agent: "project-coordinator",
        directory: "/workspace/framework",
        archived: false,
      },
      checkpoint: { delivered: true, messageID: "msg_devops_result_once" },
      children: [{ id: "ses_task_coordinator_child" }, { id: "ses_devops_child" }],
      backgroundWorkers: [{ id: "ses_devops_child", syntheticResultID: "msg_devops_result_once", state: "delivered" }],
    },
  });
  assert.equal(plan.stop, null);
  assert.equal(plan.actions.some((action) => action.type === "deliver-checkpoint"), false);
  assert.deepEqual(plan.evidence.preservedChildren, ["ses_task_coordinator_child", "ses_devops_child"]);
  assert.equal(plan.evidence.preservedBackgroundWorkers[0], "ses_devops_child");
});

test("S5-4 record classifies technical vs procedural controls and does not claim proactive rotation", () => {
  assert.ok(CONTROL_CLASSIFICATION.technicallyEnforced.length > 0);
  assert.ok(CONTROL_CLASSIFICATION.procedural.length > 0);
  assert.ok(CONTROL_CLASSIFICATION.notClaimed.includes("complete proactive dispatch enforcement"));
  assert.ok(CONTROL_CLASSIFICATION.notClaimed.includes("safe automatic threshold rotation"));
});

test("S5-5 rollback preparation preserves histories without deletion or shared-runtime mutation", () => {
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

test("E4-1 native event gate deduplicates, reconciles authoritative state and never grants authority", async () => {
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

test("E4-2 external approval/PR/CI/deployment events require an external authoritative source", async () => {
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
