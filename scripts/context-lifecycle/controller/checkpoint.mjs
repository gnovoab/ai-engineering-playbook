// Isolated context-lifecycle checkpoint delivery (OpenCode V2).
// Durable state is supplied by the caller from existing authoritative evidence.
// No daemon, polling loop, new storage, or persistent shared-runtime change.

import { createHash } from "node:crypto";

const MAX_DELIVERY_ATTEMPTS = 2;

export function checkpointMessageID(checkpointID) {
  if (typeof checkpointID !== "string" || checkpointID.length === 0) {
    throw new Error("checkpointID is required");
  }
  const digest = createHash("sha256").update(checkpointID).digest("hex").slice(0, 26);
  return `msg_${digest}`;
}

export function renderCheckpoint(checkpoint) {
  if (!checkpoint || typeof checkpoint !== "object") throw new Error("checkpoint is required");
  for (const field of ["checkpointID", "task", "owner", "session", "nextAction"]) {
    if (typeof checkpoint[field] !== "string" || checkpoint[field].length === 0) {
      throw new Error(`checkpoint.${field} is required`);
    }
  }
  const fields = [
    ["checkpointID", checkpoint.checkpointID],
    ["task", checkpoint.task],
    ["owner", checkpoint.owner],
    ["session", checkpoint.session],
    ["branch", checkpoint.branch],
    ["worktree", checkpoint.worktree],
    ["lastVerifiedSha", checkpoint.lastVerifiedSha],
    ["gate", checkpoint.gate],
    ["completed", checkpoint.completed],
    ["outstanding", checkpoint.outstanding],
    ["nextAction", checkpoint.nextAction],
    ["pr", checkpoint.pr],
    ["boardStatus", checkpoint.boardStatus],
    ["interruptionReason", checkpoint.interruptionReason],
    ["evidenceReferences", checkpoint.evidenceReferences],
  ];
  const lines = fields
    .filter(([, value]) => value !== undefined && value !== null && value !== "")
    .map(([key, value]) => `${key}: ${typeof value === "string" ? value : JSON.stringify(value)}`);
  const text = `CONTEXT_LIFECYCLE_CHECKPOINT\n${lines.join("\n")}`;
  return text.length <= 6000 ? text : `${text.slice(0, 5999)}…`;
}

export class IdempotentCheckpointDelivery {
  constructor({ transport, maxAttempts = MAX_DELIVERY_ATTEMPTS }) {
    if (!transport || typeof transport.sendPrompt !== "function") throw new Error("transport.sendPrompt is required");
    this.transport = transport;
    this.maxAttempts = Math.max(1, Math.min(Number.isInteger(maxAttempts) ? maxAttempts : MAX_DELIVERY_ATTEMPTS, 3));
    this.records = new Map();
  }

  async deliver({ checkpoint, sessionID }) {
    if (typeof sessionID !== "string" || !sessionID.startsWith("ses_")) throw new Error("exact sessionID is required");
    const messageID = checkpointMessageID(checkpoint.checkpointID);
    const prior = this.records.get(checkpoint.checkpointID);
    if (prior?.status === "delivered") return { ...prior, duplicateSuppressed: true };
    if (prior && prior.sessionID !== sessionID) throw new Error("checkpoint ownership conflict: prior session differs");
    let attempts = 0;
    let lastError;
    while (attempts < this.maxAttempts) {
      attempts += 1;
      try {
        const item = await this.transport.sendPrompt({
          sessionID,
          id: messageID,
          text: renderCheckpoint(checkpoint),
        });
        const record = { checkpointID: checkpoint.checkpointID, messageID, sessionID, status: "delivered", item, attempts };
        this.records.set(checkpoint.checkpointID, record);
        return record;
      } catch (error) {
        if (error?.code === "CONFLICT" || error?.name === "ConflictError") {
          this.records.set(checkpoint.checkpointID, {
            checkpointID: checkpoint.checkpointID,
            messageID,
            sessionID,
            status: "conflict",
            error: String(error?.message ?? error),
            attempts,
          });
          throw error;
        }
        lastError = error;
      }
    }
    const failed = {
      checkpointID: checkpoint.checkpointID,
      messageID,
      sessionID,
      status: "failed",
      error: String(lastError?.message ?? lastError),
      attempts,
    };
    this.records.set(checkpoint.checkpointID, failed);
    return failed;
  }
}
