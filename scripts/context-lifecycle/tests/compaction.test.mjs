import test from "node:test";
import assert from "node:assert/strict";
import { CompactionFailureContainment, buildBoundedCompactionResult } from "../controller/compaction.mjs";
import plugin from "../plugin/index.js";

const PRED = "ses_d76d673f8ffek2YlhlzsncOdQk";

function makeAdapter({ archived = false } = {}) {
  const state = {
    id: PRED,
    title: "CASINO",
    agent: "project-coordinator",
    location: { directory: "/workspace/projects/online-casino" },
    archived,
    outcome: "failed",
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

test("S5-1 bounded compaction hook is deterministic, bounded and never captures message content", () => {
  const a = buildBoundedCompactionResult({ sessionID: PRED, messageCount: 12, checkpointRef: "issue:196" }, { maxChars: 400 });
  const b = buildBoundedCompactionResult({ sessionID: PRED, messageCount: 12, checkpointRef: "issue:196" }, { maxChars: 400 });
  assert.deepEqual(a, b);
  assert.ok(a.summary.length <= 400);
  assert.match(a.summary, /CONTEXT_LIFECYCLE_BOUNDED_SUMMARY/);
  assert.equal(a.metadata.contextLifecycle.providerCallSkipped, true);
});

test("S5-1 failed-compaction containment archives once and never retries compaction", async () => {
  const adapter = makeAdapter();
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
  const adapter = makeAdapter();
  const contained = new CompactionFailureContainment({ adapter });
  const result = await contained.handleFailedCompaction({
    id: "evt_observe_1",
    type: "session.compaction.failed",
    data: { sessionID: PRED },
  });
  assert.equal(result.action, "observed-no-mutation");
  assert.equal(adapter.calls.archive, 0);
});

test("S5-1 isolated plugin registers bounded compaction hook and contains failed event once", async () => {
  const adapter = makeAdapter();
  let compactionHook;
  const events = [
    { id: "evt_plugin_fail_1", type: "session.compaction.failed", data: { sessionID: PRED } },
    { id: "evt_plugin_fail_2", type: "session.compaction.failed", data: { sessionID: PRED } },
  ];
  const ctx = {
    options: { mode: "contain" },
    app: { version: "2.6.4" },
    session: {
      async hook(name, callback) {
        if (name === "compaction") compactionHook = callback;
      },
      get: (input) => adapter.getSession(input.sessionID),
      update: (input) => adapter.archiveSession(input.sessionID),
    },
    event: {
      async *subscribe() {
        for (const event of events) yield event;
      },
    },
  };
  const cleanup = await plugin.setup(ctx);
  const draft = { sessionID: PRED, messages: [{}, {}] };
  await compactionHook(draft);
  assert.ok(draft.result.summary.startsWith("CONTEXT_LIFECYCLE_BOUNDED_SUMMARY"));
  await new Promise((resolve) => setImmediate(resolve));
  assert.equal(adapter.calls.archive, 1);
  cleanup();
});
