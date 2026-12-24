import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import {
  ACTIONS,
  ATTEMPT_STATUSES,
  BOARD_SNAPSHOT_STALE_MS,
  CLASSIFICATIONS,
  MAX_ATTEMPTS,
  OBSERVATION_MAX_AGE_MS,
  PRIORITIES,
  RUNTIMES,
  SNAPSHOT_SCHEMA,
  decideSupervision,
  failClosedDecision,
} from "./supervisor.mjs";

const NOW = "2026-12-24T12:00:00.000Z";
const OBSERVED_AT = "2026-12-24T11:59:30.000Z";
const PIN = Object.freeze({
  runtime: "opencode",
  sessionId: "ses_supervisorPinned0001",
  title: "FRAMEWORK",
  agent: "project-coordinator",
  workspace: "/workspace/ai-engineering-playbook",
});
const CLI = fileURLToPath(new URL("./supervisor-cli.mjs", import.meta.url));

function workItem(overrides = {}) {
  return {
    id: "issue-228",
    priority: "P0",
    status: "Todo",
    resolved: false,
    blocked: false,
    awaitingOwner: false,
    dependencies: [],
    conditions: [],
    owner: null,
    claim: null,
    ...overrides,
  };
}

function snapshot({
  runtime = PIN.runtime,
  coordinator = PIN,
  pinnedIdentity = PIN,
  observation = {},
  workItems = [workItem()],
  previousAttempts = [],
  now = NOW,
  extra = {},
} = {}) {
  return {
    schema: SNAPSHOT_SCHEMA,
    runtime,
    coordinator: { ...coordinator },
    pinnedIdentity: { ...pinnedIdentity },
    observation: {
      serviceReachable: true,
      sessionExists: true,
      session: { ...PIN },
      running: false,
      busy: false,
      outcome: "none",
      pendingPermissions: 0,
      inboxCount: 0,
      activeJobs: 0,
      lastUpdated: OBSERVED_AT,
      pendingOwnerDecision: false,
      ...observation,
    },
    workItems,
    previousAttempts,
    now,
    ...extra,
  };
}

test("idle coordinator with eligible P0 work prompts the pinned existing session only", () => {
  const decision = decideSupervision(snapshot());
  assert.equal(decision.action, "prompt_existing_session");
  assert.equal(decision.classification, "idle_eligible");
  assert.equal(decision.reason, "idle-eligible-work");
  assert.deepEqual(decision.selectedItem, { id: "issue-228", priority: "P0", status: "todo" });
  assert.deepEqual(decision.target, { ...PIN });
  assert.match(decision.conditionId, /^cond_[a-f0-9]{16}$/);
  assert.match(decision.attemptId, /^att_[a-f0-9]{16}$/);
  assert.match(decision.dedupeKey, /^dedupe_[a-f0-9]{16}$/);
  assert.equal(decision.attemptNumber, 1);
  assert.equal(decision.attemptsUsed, 0);
  assert.equal(decision.maxAttempts, MAX_ATTEMPTS);
  assert.equal(decision.deduplicated, false);
  assert.equal(decision.failClosed, false);
  assert.deepEqual(decision.failClosedReasons, []);
  assert.equal(decision.ownerEscalation, null);
  assert.equal(decision.evaluatedAt, NOW);
  assert.equal(Object.isFrozen(decision), true);
  assert.equal(ACTIONS.includes(decision.action), true);
});

test("priority ordering is P0<P1<P2<P3 then stable id; no new session fields are emitted", () => {
  const decision = decideSupervision(
    snapshot({
      workItems: [
        workItem({ id: "issue-b", priority: "P1" }),
        workItem({ id: "issue-z", priority: "P0" }),
        workItem({ id: "issue-a", priority: "P0" }),
        workItem({ id: "issue-c", priority: "P2" }),
      ],
    }),
  );
  assert.equal(decision.action, "prompt_existing_session");
  assert.equal(decision.selectedItem.id, "issue-a");
  assert.equal(decision.target.sessionId, PIN.sessionId);
  assert.equal("createSession" in decision, false);
  assert.equal("newSession" in decision, false);
  for (const priority of PRIORITIES) {
    const next = decideSupervision(snapshot({ workItems: [workItem({ id: `x-${priority}`, priority })] }));
    assert.equal(next.classification, "idle_eligible");
  }
});

test("running or busy session is active and never woken", () => {
  for (const observation of [{ running: true }, { busy: true }]) {
    const decision = decideSupervision(snapshot({ observation }));
    assert.equal(decision.action, "none");
    assert.equal(decision.classification, "active");
    assert.equal(decision.target, null);
    assert.equal(decision.conditionId, null);
  }
});

test("board In Progress with idle session is interrupted/unverified, not active and not prompted", () => {
  const decision = decideSupervision(
    snapshot({
      observation: { running: false, busy: false, outcome: "none" },
      workItems: [
        workItem({
          id: "issue-228",
          status: "In Progress",
          claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent },
        }),
      ],
    }),
  );
  assert.equal(decision.classification, "interrupted_unverified");
  assert.equal(decision.action, "none");
  assert.equal(decision.reason, "interrupted-unverified");
  assert.equal(decision.nextStep, "reconcile-checkpoint-state");
  assert.equal(decision.target, null);
  assert.equal(decision.selectedItem, null);
});

test("blocked high-priority item does not prevent unrelated eligible work selection", () => {
  const decision = decideSupervision(
    snapshot({
      workItems: [
        workItem({ id: "issue-001", priority: "P0", status: "Blocked", blocked: true }),
        workItem({ id: "issue-900", priority: "P2", status: "Todo" }),
      ],
    }),
  );
  assert.equal(decision.action, "prompt_existing_session");
  assert.equal(decision.classification, "idle_eligible");
  assert.equal(decision.selectedItem.id, "issue-900");
  const onlyBlocked = decideSupervision(
    snapshot({ workItems: [workItem({ id: "issue-001", status: "Blocked", blocked: true })] }),
  );
  assert.equal(onlyBlocked.action, "none");
  assert.equal(onlyBlocked.classification, "blocked");
});

test("dependency must be authoritatively resolved before the item is eligible", () => {
  const unresolved = decideSupervision(
    snapshot({
      workItems: [
        workItem({ id: "issue-dependent", dependencies: [{ id: "issue-prereq", resolved: false }] }),
      ],
    }),
  );
  assert.equal(unresolved.action, "none");
  assert.equal(unresolved.classification, "waiting_dependency");
  assert.equal(unresolved.reason, "dependency-unresolved");
  const missingReference = decideSupervision(
    snapshot({ workItems: [workItem({ id: "issue-dependent", dependencies: ["issue-missing"] })] }),
  );
  assert.equal(missingReference.action, "none");
  assert.equal(missingReference.classification, "waiting_dependency");
  const resolvedByItem = decideSupervision(
    snapshot({
      workItems: [
        workItem({ id: "issue-prereq", resolved: true, status: "Done" }),
        workItem({ id: "issue-dependent", dependencies: ["issue-prereq"] }),
      ],
    }),
  );
  assert.equal(resolvedByItem.action, "prompt_existing_session");
  assert.equal(resolvedByItem.selectedItem.id, "issue-dependent");
  const resolvedExplicit = decideSupervision(
    snapshot({
      workItems: [workItem({ id: "issue-dependent", dependencies: [{ id: "issue-prereq", resolved: true }] })],
    }),
  );
  assert.equal(resolvedExplicit.action, "prompt_existing_session");
});

test("duplicate or stale attempt replay never duplicates the prompt", () => {
  const base = snapshot();
  const first = decideSupervision(base);
  for (const status of ["pending", "delivered", "completed", "stale", "cancelled"]) {
    const replay = decideSupervision(
      snapshot({
        previousAttempts: [
          {
            conditionId: first.conditionId,
            attemptId: first.attemptId,
            dedupeKey: first.dedupeKey,
            attemptNumber: first.attemptNumber,
            status,
          },
        ],
      }),
    );
    assert.equal(replay.action, "none");
    assert.equal(replay.classification, "idle_eligible");
    assert.equal(replay.reason, "duplicate-attempt-suppressed");
    assert.equal(replay.deduplicated, true);
    assert.equal(replay.conditionId, first.conditionId);
    assert.equal(replay.attemptId, first.attemptId);
    assert.equal(replay.dedupeKey, first.dedupeKey);
    assert.equal(replay.target, null);
    assert.equal(replay.failClosed, false);
  }
  assert.equal(ATTEMPT_STATUSES.includes("stale"), true);
});

test("attempts are bounded to max 2; failed attempt may retry once, then fail closed", () => {
  const first = decideSupervision(snapshot());
  const oneFailed = decideSupervision(
    snapshot({
      previousAttempts: [
        {
          conditionId: first.conditionId,
          attemptId: first.attemptId,
          dedupeKey: first.dedupeKey,
          attemptNumber: first.attemptNumber,
          status: "failed",
        },
      ],
    }),
  );
  assert.equal(oneFailed.action, "prompt_existing_session");
  assert.equal(oneFailed.attemptNumber, 2);
  assert.notEqual(oneFailed.attemptId, first.attemptId);
  assert.notEqual(oneFailed.dedupeKey, first.dedupeKey);
  const twoFailed = decideSupervision(
    snapshot({
      previousAttempts: [
        {
          conditionId: first.conditionId,
          attemptId: first.attemptId,
          attemptNumber: 1,
          status: "failed",
        },
        {
          conditionId: first.conditionId,
          attemptId: oneFailed.attemptId,
          attemptNumber: 2,
          status: "failed",
        },
      ],
    }),
  );
  assert.equal(twoFailed.action, "fail_closed");
  assert.equal(twoFailed.classification, "unavailable");
  assert.equal(twoFailed.reason, "attempt-budget-exhausted");
  assert.equal(twoFailed.failClosed, true);
  assert.deepEqual(twoFailed.failClosedReasons, ["attempt-budget-exhausted"]);
  assert.equal(twoFailed.maxAttempts, 2);
  assert.equal(twoFailed.attemptsUsed, 2);
});

test("conflicting ownership or claim fails closed", () => {
  const foreignSession = decideSupervision(
    snapshot({
      workItems: [
        workItem({ claim: { runtime: PIN.runtime, sessionId: "ses_otherSession0001", agent: PIN.agent } }),
      ],
    }),
  );
  assert.equal(foreignSession.action, "fail_closed");
  assert.equal(foreignSession.classification, "unavailable");
  assert.equal(foreignSession.reason, "conflicting-ownership");
  assert.equal(foreignSession.failClosed, true);
  const foreignAgent = decideSupervision(
    snapshot({ workItems: [workItem({ owner: { runtime: PIN.runtime, agent: "platform-operator" } })] }),
  );
  assert.equal(foreignAgent.action, "fail_closed");
  assert.equal(foreignAgent.reason, "conflicting-ownership");
  const mismatchedPair = decideSupervision(
    snapshot({
      workItems: [
        workItem({
          owner: { runtime: PIN.runtime, sessionId: PIN.sessionId },
          claim: { runtime: PIN.runtime, sessionId: "ses_otherSession0002" },
        }),
      ],
    }),
  );
  assert.equal(mismatchedPair.action, "fail_closed");
});

test("pending permissions, inbox or active jobs prevent wake and classify waiting", () => {
  const permission = decideSupervision(snapshot({ observation: { pendingPermissions: 1 } }));
  assert.equal(permission.action, "none");
  assert.equal(permission.classification, "waiting_permission");
  assert.equal(permission.target, null);
  const jobs = decideSupervision(snapshot({ observation: { activeJobs: 1 } }));
  assert.equal(jobs.action, "none");
  assert.equal(jobs.classification, "waiting_activity");
  assert.equal(jobs.reason, "active-jobs");
  const inbox = decideSupervision(snapshot({ observation: { inboxCount: 1 } }));
  assert.equal(inbox.action, "none");
  assert.equal(inbox.classification, "waiting_activity");
  assert.equal(inbox.reason, "inbox-not-empty");
  const busyWaiting = decideSupervision(snapshot({ observation: { busy: true, pendingPermissions: 1 } }));
  assert.equal(busyWaiting.action, "none");
  assert.equal(busyWaiting.classification, "waiting_permission");
});

test("genuine owner decision gate yields one deduped escalation with evidence and options", () => {
  const gateItem = workItem({
    id: "issue-owner-gate",
    awaitingOwner: true,
    ownerGate: {
      id: "owner-gate-1",
      question: "Choose rollout option",
      evidence: ["issue-owner-gate", "check-123"],
      options: ["option-a", "option-b"],
    },
  });
  const first = decideSupervision(snapshot({ workItems: [gateItem] }));
  assert.equal(first.action, "escalate_owner");
  assert.equal(first.classification, "waiting_owner");
  assert.equal(first.reason, "owner-decision-required");
  assert.equal(first.target, null);
  assert.equal(first.selectedItem.id, "issue-owner-gate");
  assert.deepEqual(first.ownerEscalation.evidence, ["issue-owner-gate", "check-123"]);
  assert.deepEqual(first.ownerEscalation.options, ["option-a", "option-b"]);
  assert.match(first.conditionId, /^cond_[a-f0-9]{16}$/);
  assert.equal(first.attemptNumber, 1);
  const replay = decideSupervision(
    snapshot({
      workItems: [gateItem],
      previousAttempts: [
        {
          conditionId: first.conditionId,
          attemptId: first.attemptId,
          dedupeKey: first.dedupeKey,
          attemptNumber: first.attemptNumber,
          status: "escalated",
        },
      ],
    }),
  );
  assert.equal(replay.action, "none");
  assert.equal(replay.classification, "waiting_owner");
  assert.equal(replay.reason, "owner-escalation-deduplicated");
  assert.equal(replay.deduplicated, true);
  const runtimeGate = decideSupervision(
    snapshot({
      workItems: [],
      observation: {
        pendingOwnerDecision: {
          id: "decision-1",
          title: "Approve scope",
          evidence: ["issue-228"],
          options: ["approve", "hold"],
        },
      },
    }),
  );
  assert.equal(runtimeGate.action, "escalate_owner");
  assert.equal(runtimeGate.ownerEscalation.title, "Approve scope");
  assert.deepEqual(runtimeGate.ownerEscalation.options, ["approve", "hold"]);
});

test("owner decision gate does not suppress unrelated eligible work", () => {
  const awaiting = workItem({
    id: "issue-001",
    priority: "P0",
    awaitingOwner: true,
    ownerGate: { id: "gate-1", question: "Choose path", evidence: ["issue-001"], options: ["a", "b"] },
  });
  const eligible = workItem({ id: "issue-700", priority: "P2" });
  const decision = decideSupervision(snapshot({ workItems: [awaiting, eligible] }));
  assert.equal(decision.action, "prompt_existing_session");
  assert.equal(decision.classification, "idle_eligible");
  assert.equal(decision.selectedItem.id, "issue-700");
  assert.equal(decision.failClosed, false);
  assert.deepEqual(decision.readyQueue.map((item) => item.id), ["issue-700"]);
  assert.deepEqual(
    decision.exclusions.map((item) => ({ id: item.id, reason: item.reason })),
    [{ id: "issue-001", reason: "awaiting-owner" }],
  );
  assert.equal(decision.evidenceSummary.ownerDecisionPending, true);
  const runtimePending = decideSupervision(
    snapshot({
      workItems: [eligible],
      observation: { pendingOwnerDecision: { id: "decision-2", title: "Approve", evidence: ["x"], options: ["y"] } },
    }),
  );
  assert.equal(runtimePending.action, "prompt_existing_session");
  assert.equal(runtimePending.selectedItem.id, "issue-700");
});

test("ready-work queue ordering adapts to supplied capacity, dependency and risk inputs without fixed caps", () => {
  const items = [
    workItem({ id: "issue-03", priority: "P2" }),
    workItem({ id: "issue-02", priority: "P0" }),
    workItem({ id: "issue-01", priority: "P0" }),
    workItem({ id: "issue-04", priority: "P3" }),
    workItem({ id: "issue-05", priority: "P1" }),
    workItem({ id: "issue-06", priority: "P0", status: "Blocked", blocked: true }),
    workItem({ id: "issue-07", priority: "P0", awaitingOwner: true }),
    workItem({ id: "issue-08", priority: "P0", dependencies: [{ id: "issue-99", resolved: false }] }),
    workItem({ id: "issue-09", priority: "P0", status: "Done", resolved: true }),
  ];
  const unlimited = decideSupervision(snapshot({ workItems: items }));
  assert.equal(unlimited.action, "prompt_existing_session");
  assert.equal(unlimited.selectedItem.id, "issue-01");
  assert.deepEqual(
    unlimited.readyQueue.map((item) => item.id),
    ["issue-01", "issue-02", "issue-05", "issue-03", "issue-04"],
  );
  const exclusionReasons = Object.fromEntries(unlimited.exclusions.map((item) => [item.id, item.reason]));
  assert.equal(exclusionReasons["issue-06"], "blocked-isolated");
  assert.equal(exclusionReasons["issue-07"], "awaiting-owner");
  assert.equal(exclusionReasons["issue-08"], "dependency-unresolved:issue-99");
  assert.equal(exclusionReasons["issue-09"], "resolved");
  assert.equal(unlimited.evidenceSummary.readyWork.count, 5);
  assert.equal(unlimited.evidenceSummary.readyWork.queuedCount, 5);
  assert.equal(unlimited.evidenceSummary.readyWork.queueLimit, null);
  assert.equal(unlimited.evidenceSummary.blockedIsolation.isolatedBlockedCount, 1);

  const constrained = decideSupervision(
    snapshot({
      workItems: items,
      extra: { policy: { blockedIsolation: true, wip: { maxConcurrent: 6, inFlight: 1, riskReserve: 1, dependencyPenalty: 1 } } },
    }),
  );
  assert.equal(constrained.action, "prompt_existing_session");
  assert.deepEqual(constrained.readyQueue.map((item) => item.id), ["issue-01", "issue-02", "issue-05"]);
  assert.equal(constrained.evidenceSummary.readyWork.count, 5);
  assert.equal(constrained.evidenceSummary.readyWork.queuedCount, 3);
  assert.equal(constrained.evidenceSummary.readyWork.queueLimit, 3);
  const overflow = constrained.exclusions.filter((item) => item.reason === "capacity-limit");
  assert.deepEqual(overflow.map((item) => item.id), ["issue-03", "issue-04"]);

  const noCapacity = decideSupervision(
    snapshot({ workItems: items, extra: { policy: { wip: { maxConcurrent: 1, inFlight: 1 } } } }),
  );
  assert.equal(noCapacity.action, "none");
  assert.equal(noCapacity.classification, "waiting_capacity");
  assert.equal(noCapacity.reason, "wip-capacity-exhausted");
  assert.equal(noCapacity.failClosed, false);
  assert.deepEqual(noCapacity.readyQueue, []);
  assert.equal(noCapacity.evidenceSummary.readyWork.queueLimit, 0);

  const invalidPolicy = decideSupervision(
    snapshot({ workItems: items, extra: { policy: { wip: { maxConcurrent: -1 } } } }),
  );
  assert.equal(invalidPolicy.action, "fail_closed");
  assert.equal(invalidPolicy.reason, "invalid-policy");
});

test("legitimate inactivity is classified as a correct outcome, not failure", () => {
  const noWork = decideSupervision(
    snapshot({ workItems: [workItem({ id: "issue-done", status: "Done", resolved: true })] }),
  );
  assert.equal(noWork.action, "none");
  assert.equal(noWork.classification, "no_eligible_work");
  assert.equal(noWork.failClosed, false);
  assert.deepEqual(noWork.failClosedReasons, []);
  assert.equal(noWork.evidenceSummary.idleReason, "no_eligible_work");

  const blocked = decideSupervision(snapshot({ workItems: [workItem({ status: "Blocked", blocked: true })] }));
  assert.equal(blocked.classification, "blocked");
  assert.equal(blocked.action, "none");
  assert.equal(blocked.failClosed, false);

  const dependency = decideSupervision(
    snapshot({ workItems: [workItem({ dependencies: [{ id: "issue-dep", resolved: false }] })] }),
  );
  assert.equal(dependency.classification, "waiting_dependency");
  assert.equal(dependency.action, "none");
  assert.equal(dependency.failClosed, false);

  const owner = decideSupervision(snapshot({ workItems: [workItem({ awaitingOwner: true })] }));
  assert.equal(owner.classification, "waiting_owner");
  assert.equal(owner.action, "escalate_owner");
  assert.equal(owner.failClosed, false);

  const constraint = decideSupervision(
    snapshot({ extra: { policy: { wip: { maxConcurrent: 0 } } } }),
  );
  assert.equal(constraint.classification, "waiting_capacity");
  assert.equal(constraint.action, "none");
  assert.equal(constraint.failClosed, false);
});

test("missed-event stale snapshot fails closed; reconciled checkpoint state allows one bounded resume", () => {
  const stale = decideSupervision(
    snapshot({
      now: "2026-12-24T12:10:00.000Z",
      workItems: [
        workItem({
          id: "issue-228",
          status: "In Progress",
          claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent },
        }),
      ],
    }),
  );
  assert.equal(stale.action, "fail_closed");
  assert.equal(stale.reason, "stale-observation");
  assert.equal(stale.failClosed, true);
  assert.equal(stale.target, null);
  assert.equal(stale.evidenceSummary.reconcileFromState, false);

  const recovered = decideSupervision(
    snapshot({
      observation: {
        outcome: "interrupted",
        recovery: { authorised: true, interrupted: true, itemId: "issue-228", checkpointId: "cp-228-stale" },
      },
      workItems: [
        workItem({
          id: "issue-228",
          status: "In Progress",
          claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent },
        }),
      ],
    }),
  );
  assert.equal(recovered.classification, "interrupted_unverified");
  assert.equal(recovered.action, "prompt_existing_session");
  assert.equal(recovered.reason, "bounded-resume-after-interruption");
  assert.equal(recovered.target.sessionId, PIN.sessionId);
  assert.equal(recovered.evidenceSummary.reconcileFromState, true);
  const replay = decideSupervision(
    snapshot({
      observation: {
        outcome: "interrupted",
        recovery: { authorised: true, interrupted: true, itemId: "issue-228", checkpointId: "cp-228-stale" },
      },
      workItems: [
        workItem({
          id: "issue-228",
          status: "In Progress",
          claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent },
        }),
      ],
      previousAttempts: [
        {
          conditionId: recovered.conditionId,
          attemptId: recovered.attemptId,
          dedupeKey: recovered.dedupeKey,
          attemptNumber: recovered.attemptNumber,
          status: "pending",
        },
      ],
    }),
  );
  assert.equal(replay.action, "none");
  assert.equal(replay.deduplicated, true);
  assert.equal(replay.evidenceSummary.duplicate, true);
});

test("structured evidence summary exposes input-derived age, latency, resumption, conflict and retry bounds", () => {
  const decision = decideSupervision(
    snapshot({
      workItems: [
        workItem({
          id: "issue-228",
          readySince: "2026-12-24T11:57:00.000Z",
          dispatchLatencyMs: 4200,
          dependencyResumed: true,
          dependencies: [{ id: "issue-dep", resolved: true }],
        }),
      ],
    }),
  );
  assert.equal(decision.action, "prompt_existing_session");
  assert.equal(decision.evidenceSummary.idleReason, "idle_eligible");
  assert.equal(decision.evidenceSummary.readyWorkAgeMs, 180000);
  assert.equal(decision.evidenceSummary.dispatchLatencyMs, 4200);
  assert.equal(decision.evidenceSummary.dependencyResumption, true);
  assert.equal(decision.evidenceSummary.duplicateOrConflict, false);
  assert.deepEqual(decision.evidenceSummary.retry, {
    attemptsUsed: 0,
    attemptNumber: 1,
    maxAttempts: MAX_ATTEMPTS,
    atBound: false,
  });
  assert.equal(decision.evidenceSummary.readyWork.count, 1);
  assert.equal(decision.evidenceSummary.readyWork.queuedCount, 1);
  assert.equal(decision.evidenceSummary.ownerDecisionPending, false);
  const conflict = decideSupervision(
    snapshot({ workItems: [workItem({ claim: { runtime: PIN.runtime, sessionId: "ses_other0001" } })] }),
  );
  assert.equal(conflict.evidenceSummary.conflict, true);
  assert.equal(conflict.evidenceSummary.duplicateOrConflict, true);
});

test("multiple in-progress items never fail closed on a running session and parallel work stays active", () => {
  const parallel = [
    workItem({ id: "issue-201", status: "In Progress", claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent } }),
    workItem({ id: "issue-202", status: "In Progress", claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent } }),
  ];
  for (const observation of [{ running: true }, { busy: true }]) {
    const decision = decideSupervision(snapshot({ observation, workItems: parallel }));
    assert.equal(decision.action, "none");
    assert.equal(decision.classification, "active");
    assert.equal(decision.failClosed, false);
    assert.equal(decision.evidenceSummary.interruptedInProgressCount, 2);
  }
  const idle = decideSupervision(snapshot({ workItems: parallel }));
  assert.equal(idle.action, "none");
  assert.equal(idle.classification, "interrupted_unverified");
  assert.equal(idle.failClosed, false);
  assert.equal(idle.evidenceSummary.interruptedInProgressCount, 2);
  const foreignClaim = decideSupervision(
    snapshot({
      workItems: [
        workItem({ id: "issue-201", status: "In Progress", claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent } }),
        workItem({ id: "issue-203", status: "In Progress", claim: { runtime: PIN.runtime, sessionId: "ses_otherParallel0001", agent: PIN.agent } }),
      ],
    }),
  );
  assert.equal(foreignClaim.action, "fail_closed");
  assert.equal(foreignClaim.reason, "conflicting-ownership");
});

test("idle stale in-progress items remain interrupted while unrelated eligible work is progressed", () => {
  const staleParallel = [
    workItem({ id: "issue-201", status: "In Progress", claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent } }),
    workItem({ id: "issue-202", status: "In Progress", claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent } }),
    workItem({ id: "issue-300", priority: "P1", status: "Todo" }),
  ];
  const decision = decideSupervision(snapshot({ workItems: staleParallel }));
  assert.equal(decision.classification, "interrupted_unverified");
  assert.equal(decision.action, "prompt_existing_session");
  assert.equal(decision.reason, "interrupted-with-eligible-work");
  assert.equal(decision.selectedItem.id, "issue-300");
  assert.equal(decision.target.sessionId, PIN.sessionId);
  assert.equal(decision.failClosed, false);
  assert.equal(decision.evidenceSummary.reconcileFromState, true);
  assert.equal(decision.evidenceSummary.interruptedInProgressCount, 2);
  assert.deepEqual(decision.readyQueue.map((item) => item.id), ["issue-300"]);
  const exclusions = Object.fromEntries(decision.exclusions.map((item) => [item.id, item.reason]));
  assert.equal(exclusions["issue-201"], "in-progress-interrupted");
  assert.equal(exclusions["issue-202"], "in-progress-interrupted");
  const replay = decideSupervision(
    snapshot({
      workItems: staleParallel,
      previousAttempts: [{
        conditionId: decision.conditionId,
        attemptId: decision.attemptId,
        dedupeKey: decision.dedupeKey,
        attemptNumber: decision.attemptNumber,
        status: "pending",
      }],
    }),
  );
  assert.equal(replay.classification, "interrupted_unverified");
  assert.equal(replay.action, "none");
  assert.equal(replay.deduplicated, true);
});

test("runtime-neutral snapshot schema and shared BOARD snapshot metadata align", () => {
  for (const bad of [undefined, 2, "1"]) {
    const sample = snapshot();
    if (bad === undefined) delete sample.schema;
    else sample.schema = bad;
    const decision = decideSupervision(sample);
    assert.equal(decision.action, "fail_closed");
    assert.equal(decision.reason, "unsupported-snapshot-schema");
  }
  const nowSeconds = Math.floor(Date.parse(NOW) / 1000);
  const valid = decideSupervision(
    snapshot({
      extra: {
        boardSnapshot: {
          schema: SNAPSHOT_SCHEMA,
          shape: "sha256:fixture",
          read_at: nowSeconds - 60,
          complete: true,
        },
      },
    }),
  );
  assert.equal(valid.action, "prompt_existing_session");
  assert.equal(valid.evidenceSummary.boardSnapshotReadAgeMs, 60000);
  for (const [boardSnapshot, reason] of [
    [{ schema: SNAPSHOT_SCHEMA, shape: "sha256:fixture", read_at: nowSeconds - 60, complete: false }, "incomplete-board-snapshot"],
    [{ schema: 2, shape: "sha256:fixture", read_at: nowSeconds - 60, complete: true }, "unsupported-board-snapshot-schema"],
    [{ schema: SNAPSHOT_SCHEMA, shape: "sha256:fixture", read_at: nowSeconds - Math.ceil(BOARD_SNAPSHOT_STALE_MS / 1000) - 1, complete: true }, "stale-board-snapshot"],
    [{ schema: SNAPSHOT_SCHEMA, shape: "sha256:fixture", read_at: nowSeconds + 5, complete: true }, "board-snapshot-from-future"],
    [{ schema: SNAPSHOT_SCHEMA, shape: "", read_at: nowSeconds - 60, complete: true }, "invalid-board-snapshot"],
  ]) {
    const decision = decideSupervision(snapshot({ extra: { boardSnapshot } }));
    assert.equal(decision.action, "fail_closed");
    assert.equal(decision.reason, reason);
  }
});

test("service unreachable or missing session fails closed with no model call", () => {
  for (const [observation, reason] of [
    [{ serviceReachable: false }, "service-unreachable"],
    [{ sessionExists: false }, "session-missing"],
  ]) {
    const decision = decideSupervision(snapshot({ observation }));
    assert.equal(decision.action, "fail_closed");
    assert.equal(decision.classification, "unavailable");
    assert.equal(decision.reason, reason);
    assert.equal(decision.target, null);
    assert.equal(decision.failClosed, true);
    assert.deepEqual(decision.failClosedReasons, [reason]);
  }
});

test("pin identity must match exactly and unambiguously across coordinator, pin and observation", () => {
  const titleMismatch = decideSupervision(
    snapshot({ observation: { session: { ...PIN, title: "OTHER" } } }),
  );
  assert.equal(titleMismatch.action, "fail_closed");
  assert.equal(titleMismatch.reason, "observed-identity-mismatch");
  const coordinatorMismatch = decideSupervision(
    snapshot({ coordinator: { ...PIN, workspace: "/workspace/elsewhere" } }),
  );
  assert.equal(coordinatorMismatch.action, "fail_closed");
  assert.equal(coordinatorMismatch.reason, "pin-identity-mismatch");
  const incompletePin = decideSupervision(snapshot({ pinnedIdentity: { ...PIN, sessionId: "" } }));
  assert.equal(incompletePin.action, "fail_closed");
  assert.equal(incompletePin.reason, "pin-identity-incomplete");
  const missingObserved = decideSupervision(snapshot({ observation: { session: null } }));
  assert.equal(missingObserved.action, "fail_closed");
  assert.equal(missingObserved.reason, "observed-identity-missing");
  const ambiguous = decideSupervision(
    snapshot({
      observation: {
        candidateSessions: [{ ...PIN }, { ...PIN }],
      },
    }),
  );
  assert.equal(ambiguous.action, "fail_closed");
  assert.equal(ambiguous.reason, "ambiguous-session-pin");
});

test("stale or contradictory observation fails closed", () => {
  const stale = decideSupervision(
    snapshot({ now: new Date(Date.parse(OBSERVED_AT) + OBSERVATION_MAX_AGE_MS + 1).toISOString() }),
  );
  assert.equal(stale.action, "fail_closed");
  assert.equal(stale.reason, "stale-observation");
  const future = decideSupervision(
    snapshot({ observation: { lastUpdated: "2026-12-24T12:00:01.000Z" } }),
  );
  assert.equal(future.action, "fail_closed");
  assert.equal(future.reason, "observation-from-future");
  const contradictory = decideSupervision(
    snapshot({ observation: { stateAvailable: false, running: true } }),
  );
  assert.equal(contradictory.action, "fail_closed");
  assert.equal(contradictory.reason, "contradictory-observation");
  const malformed = decideSupervision(snapshot({ observation: { pendingPermissions: -1 } }));
  assert.equal(malformed.action, "fail_closed");
  assert.equal(malformed.reason, "malformed-observation");
});

test("restart/recovery: unavailable state is interrupted/unverified, authorised evidence allows one bounded resume", () => {
  const unavailable = decideSupervision(
    snapshot({
      observation: { stateAvailable: false, outcome: "none" },
      workItems: [
        workItem({
          id: "issue-228",
          status: "In Progress",
          claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent },
        }),
      ],
    }),
  );
  assert.equal(unavailable.classification, "interrupted_unverified");
  assert.equal(unavailable.action, "none");
  assert.equal(unavailable.reason, "runtime-state-unavailable");
  assert.equal(unavailable.target, null);

  const resumeSnapshot = snapshot({
    observation: {
      stateAvailable: false,
      outcome: "interrupted",
      recovery: { authorised: true, itemId: "issue-228", checkpointId: "cp-228-1" },
    },
    workItems: [
      workItem({
        id: "issue-228",
        status: "In Progress",
        claim: { runtime: PIN.runtime, sessionId: PIN.sessionId, agent: PIN.agent },
      }),
    ],
  });
  const resume = decideSupervision(resumeSnapshot);
  assert.equal(resume.classification, "interrupted_unverified");
  assert.equal(resume.action, "prompt_existing_session");
  assert.equal(resume.reason, "bounded-resume-after-interruption");
  assert.equal(resume.target.sessionId, PIN.sessionId);
  assert.equal(resume.selectedItem.id, "issue-228");
  assert.equal(resume.attemptNumber, 1);
  const replay = decideSupervision(
    snapshot({
      observation: resumeSnapshot.observation,
      workItems: resumeSnapshot.workItems,
      previousAttempts: [
        {
          conditionId: resume.conditionId,
          attemptId: resume.attemptId,
          dedupeKey: resume.dedupeKey,
          attemptNumber: resume.attemptNumber,
          status: "pending",
        },
      ],
    }),
  );
  assert.equal(replay.action, "none");
  assert.equal(replay.classification, "interrupted_unverified");
  assert.equal(replay.deduplicated, true);
  const unauthorised = decideSupervision(
    snapshot({
      observation: { stateAvailable: false, outcome: "interrupted" },
      workItems: [
        workItem({
          id: "issue-228",
          status: "In Progress",
          claim: { runtime: PIN.runtime, sessionId: PIN.sessionId },
        }),
      ],
    }),
  );
  assert.equal(unauthorised.action, "none");
  assert.equal(unauthorised.classification, "interrupted_unverified");
});

test("cross-runtime or mixed identity is rejected and never targets another runtime", () => {
  const mixedPin = decideSupervision(snapshot({ pinnedIdentity: { ...PIN, runtime: "claude" } }));
  assert.equal(mixedPin.action, "fail_closed");
  assert.equal(mixedPin.reason, "cross-runtime-conflict");
  assert.equal(mixedPin.target, null);
  const mixedSession = decideSupervision(
    snapshot({ observation: { session: { ...PIN, runtime: "claude" } } }),
  );
  assert.equal(mixedSession.action, "fail_closed");
  assert.equal(mixedSession.reason, "cross-runtime-conflict");
  const mixedClaim = decideSupervision(
    snapshot({
      workItems: [
        workItem({ claim: { runtime: "claude", sessionId: PIN.sessionId, agent: PIN.agent } }),
      ],
    }),
  );
  assert.equal(mixedClaim.action, "fail_closed");
  assert.equal(mixedClaim.reason, "cross-runtime-conflict");
  const unsupported = decideSupervision({ ...snapshot(), runtime: "cursor" });
  assert.equal(unsupported.action, "fail_closed");
  assert.equal(unsupported.reason, "unsupported-runtime");
  const multiple = decideSupervision({ ...snapshot(), runtimes: ["opencode", "claude"] });
  assert.equal(multiple.action, "fail_closed");
  assert.equal(multiple.reason, "cross-runtime-conflict");
  const claude = decideSupervision({
    ...snapshot(),
    runtime: "claude",
    coordinator: { ...PIN, runtime: "claude" },
    pinnedIdentity: { ...PIN, runtime: "claude" },
    observation: {
      serviceReachable: true,
      sessionExists: true,
      session: { ...PIN, runtime: "claude" },
      running: false,
      busy: false,
      outcome: "none",
      pendingPermissions: 0,
      inboxCount: 0,
      activeJobs: 0,
      lastUpdated: OBSERVED_AT,
      pendingOwnerDecision: false,
    },
  });
  assert.equal(claude.action, "prompt_existing_session");
  assert.equal(claude.runtime, "claude");
  assert.equal(claude.target.runtime, "claude");
});

test("no eligible work is classified without a wake", () => {
  const done = decideSupervision(
    snapshot({ workItems: [workItem({ id: "issue-done", status: "Done", resolved: true })] }),
  );
  assert.equal(done.action, "none");
  assert.equal(done.classification, "no_eligible_work");
  const empty = decideSupervision(snapshot({ workItems: [] }));
  assert.equal(empty.action, "none");
  assert.equal(empty.classification, "no_eligible_work");
  assert.equal(RUNTIMES.length, 2);
  assert.equal(CLASSIFICATIONS.includes(done.classification), true);
});

test("pure function is deterministic, freezes output and does not mutate the input snapshot", () => {
  const input = snapshot();
  const before = JSON.stringify(input);
  const first = decideSupervision(input);
  const second = decideSupervision(input);
  assert.deepEqual(first, second);
  assert.equal(JSON.stringify(input), before);
  assert.equal(Object.isFrozen(first), true);
  const malformed = decideSupervision(null);
  assert.equal(malformed.action, "fail_closed");
  assert.equal(malformed.reason, "malformed-snapshot");
  const helper = failClosedDecision("invalid-json", { runtime: "opencode" });
  assert.equal(helper.action, "fail_closed");
  assert.equal(helper.failClosed, true);
});

test("CLI smoke: stdin snapshot, file snapshot and invalid JSON produce deterministic JSON decisions", () => {
  const input = snapshot();
  const viaStdin = spawnSync(process.execPath, [CLI], {
    input: JSON.stringify(input),
    encoding: "utf8",
  });
  assert.equal(viaStdin.status, 0);
  assert.deepEqual(JSON.parse(viaStdin.stdout), decideSupervision(input));

  const dir = mkdtempSync(join(tmpdir(), "supervision-cli-"));
  try {
    const file = join(dir, "snapshot.json");
    writeFileSync(file, JSON.stringify(input));
    const viaFile = spawnSync(process.execPath, [CLI, file], { encoding: "utf8" });
    assert.equal(viaFile.status, 0);
    assert.deepEqual(JSON.parse(viaFile.stdout), decideSupervision(input));
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }

  const invalid = spawnSync(process.execPath, [CLI], { input: "{not-json", encoding: "utf8" });
  assert.equal(invalid.status, 1);
  const parsed = JSON.parse(invalid.stdout);
  assert.equal(parsed.action, "fail_closed");
  assert.equal(parsed.reason, "invalid-json");
  assert.equal(parsed.failClosed, true);
});
