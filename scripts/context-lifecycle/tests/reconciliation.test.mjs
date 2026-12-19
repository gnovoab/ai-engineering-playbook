import test from "node:test";
import assert from "node:assert/strict";
import { ExclusiveOwnershipLedger, planReconciliation } from "../controller/reconciliation.mjs";

const PRED = "ses_d76d673f8ffek2YlhlzsncOdQk";
const SUCC = "ses_d715c9c37ffej4GTFwY3TWv3Jh";
const CHECKPOINT_ID = "casino-preview-20261219";

test("S5-2 fixture: ownership ledger rejects stale/duplicate owners in-process; cross-process fencing unverified", () => {
  const ledger = new ExclusiveOwnershipLedger();
  ledger.claim("casino", PRED, "condition-1");
  ledger.fence("casino", PRED, "condition-1");
  ledger.claim("casino", SUCC, "condition-1");
  assert.equal(ledger.assertCurrent("casino", SUCC, "condition-1"), true);
  assert.throws(() => ledger.assertCurrent("casino", PRED, "condition-1"), /stale or superseded|fenced/);
  assert.throws(() => ledger.claim("casino", "ses_other", "condition-2"), /ownership conflict/);
});

test("P0-5 fixture: reconciliation plan returns verify/deliver/archive actions and preserves synthetic 46-child IDs; no live recovery verified", () => {
  const children = Array.from({ length: 46 }, (_, index) => ({ id: `ses_child_${index + 1}` }));
  const record = {
    conditionID: "casino-rotation-1",
    checkpointID: CHECKPOINT_ID,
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
      checkpoint: { delivered: true, messageID: "msg_checkpoint_once" },
    },
  });
  assert.equal(after.stop, null);
  assert.deepEqual(after.actions.map((action) => action.type), ["verify-successor", "verify-checkpoint", "verify-archived"]);
});

test("P0-5 fixture: ambiguous successor candidates or active predecessor stop without planned mutation", () => {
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

test("P0-3 fixture: reconciliation plan suppresses checkpoint redelivery when metadata marked delivered; no live background continuity verified", () => {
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
