import test from "node:test";
import assert from "node:assert/strict";
import {
  IdempotentCheckpointDelivery,
  checkpointMessageID,
  renderCheckpoint,
} from "../controller/checkpoint.mjs";

const PRED = "ses_d76d673f8ffek2YlhlzsncOdQk";
const SUCC = "ses_d715c9c37ffej4GTFwY3TWv3Jh";
const OTHER = "ses_other00000000000000000000000";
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

test("P0-2/S5-3 fixture: delivery helper deduplicates same checkpoint ID via same message ID and blocks cross-session replay; no live native transport verified", async () => {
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
  await assert.rejects(
    () => delivery.deliver({ checkpoint: CHECKPOINT, sessionID: OTHER }),
    /checkpoint ownership conflict/,
  );
  assert.equal(sent.length, 1);
});

test("P0-2 fixture: delivery helper retries same message ID once after injected transport error; no live native lost-response test", async () => {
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

test("P0-2 fixture: injected conflict is terminal and not retried", async () => {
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
  await assert.rejects(() => delivery.deliver({ checkpoint: CHECKPOINT, sessionID: SUCC }), /conflicts/);
  assert.equal(attempts, 1);
  assert.equal(delivery.records.get(CHECKPOINT.checkpointID).attempts, 1);
});

test("S5-3 fixture: exact session-ID pattern and deterministic validation fail before injected transport call", async () => {
  let attempts = 0;
  const delivery = new IdempotentCheckpointDelivery({
    transport: {
      async sendPrompt() {
        attempts += 1;
        return {};
      },
    },
  });
  await assert.rejects(
    () => delivery.deliver({ checkpoint: CHECKPOINT, sessionID: "CASINO" }),
    /exact native session ID/,
  );
  await assert.rejects(
    () => delivery.deliver({ checkpoint: CHECKPOINT, sessionID: "ses_bad-id" }),
    /exact native session ID/,
  );
  await assert.rejects(
    () => delivery.deliver({ checkpoint: { ...CHECKPOINT, nextAction: "" }, sessionID: SUCC }),
    /nextAction is required/,
  );
  assert.equal(attempts, 0);
});

test("S5-3 fixture: checkpoint rendering is bounded, deterministic and requires core fields", () => {
  assert.equal(renderCheckpoint(CHECKPOINT), renderCheckpoint(CHECKPOINT));
  assert.throws(() => renderCheckpoint({ ...CHECKPOINT, nextAction: "" }), /nextAction is required/);
  assert.ok(renderCheckpoint(CHECKPOINT).length <= 6000);
});

test("P0-2 fixture: injected repeated failure is bounded (3 attempts) without looping", async () => {
  let attempts = 0;
  const delivery = new IdempotentCheckpointDelivery({
    maxAttempts: 3,
    transport: {
      async sendPrompt() {
        attempts += 1;
        throw new Error("transport unavailable");
      },
    },
  });
  const record = await delivery.deliver({ checkpoint: CHECKPOINT, sessionID: SUCC });
  assert.equal(record.status, "failed");
  assert.equal(record.attempts, 3);
});
