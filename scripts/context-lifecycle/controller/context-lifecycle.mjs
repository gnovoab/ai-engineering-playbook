// Isolated, dependency-free context-lifecycle safety controller (OpenCode V2).
// No daemon, polling loop, provider migration, or persistent shared-runtime change.
// Durable state is supplied by the caller from existing authoritative evidence.

import { createHash } from "node:crypto";

export const CONTROL_CLASSIFICATION = Object.freeze({
  technicallyEnforced: [
    "bounded-compaction-summary-hook (isolated plugin)",
    "failed-compaction event subscription and idempotent archive action (isolated plugin; live activation gated)",
    "prompt idempotency via stable message ID and native conflict handling",
    "exact-session-ID resolver validation (session API only; no title fallback)",
    "native event type allowlist and event-ID deduplication (isolated event gate)",
  ],
  procedural: [
    "proactive threshold checkpoint trigger (not implemented; no safe threshold rotation claimed)",
    "durable checkpoint authoring in existing authoritative evidence",
    "exclusive successor ownership and rotation gate in operational coordination",
    "context-aware dispatch bounds and bounded callback consolidation",
    "background-worker continuity verification and exact-ID attachment operation",
    "interrupted-transition reconciliation execution against authoritative state",
    "external approval/PR/CI/deployment event authority checks",
    "rollback execution and effective-runtime verification",
  ],
  notClaimed: [
    "complete proactive dispatch enforcement",
    "safe automatic threshold rotation",
    "automatic parent-coordinator recovery",
    "generic orchestrator or cross-process distributed lock",
    "authenticated native OpenCode source for external human/PR/CI/deployment events",
  ],
});

const DEFAULT_SUMMARY_MAX_CHARS = 2048;
const MAX_DELIVERY_ATTEMPTS = 2;

export function checkpointMessageID(checkpointID) {
  if (typeof checkpointID !== "string" || checkpointID.length === 0) {
    throw new Error("checkpointID is required");
  }
  const digest = createHash("sha256").update(checkpointID).digest("hex").slice(0, 26);
  return `msg_${digest}`;
}

export function buildBoundedCompactionResult(input = {}, options = {}) {
  const sessionID = typeof input.sessionID === "string" ? input.sessionID.slice(0, 80) : "unknown";
  const messageCount = Number.isInteger(input.messageCount) && input.messageCount >= 0 ? input.messageCount : 0;
  const checkpointRef =
    typeof input.checkpointRef === "string" && input.checkpointRef.length > 0
      ? input.checkpointRef.slice(0, 200)
      : "authoritative-evidence";
  const requestedMax = Number.isInteger(options.maxChars) ? options.maxChars : DEFAULT_SUMMARY_MAX_CHARS;
  const maxChars = Math.max(256, Math.min(requestedMax, 8192));
  const full = [
    "CONTEXT_LIFECYCLE_BOUNDED_SUMMARY",
    "Objective: Continue from the latest durable checkpoint and authoritative evidence.",
    "Requirements: Preserve native session history; bounded deterministic summary; no provider compaction call; no retry of failed compaction.",
    `Session: ${sessionID}`,
    `Messages summarized: ${messageCount}`,
    `Checkpoint: ${checkpointRef}`,
    "Next Move: Verify exact checkpoint reference, ownership fence, and authoritative state before resuming.",
  ].join("\n");
  const summary = full.length <= maxChars ? full : `${full.slice(0, maxChars - 1)}…`;
  return {
    summary,
    metadata: {
      contextLifecycle: {
        control: "bounded-compaction",
        providerCallSkipped: true,
        bounded: true,
        maxChars,
      },
    },
  };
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

export class CompactionFailureContainment {
  constructor({ adapter, mode = "observe", log = () => {} }) {
    if (!adapter || typeof adapter.getSession !== "function" || typeof adapter.archiveSession !== "function") {
      throw new Error("adapter.getSession and adapter.archiveSession are required");
    }
    this.adapter = adapter;
    this.mode = mode === "contain" ? "contain" : "observe";
    this.log = log;
    this.seenFailures = new Map();
    this.fencedSessions = new Map();
  }

  async handleFailedCompaction(event) {
    const sessionID = event?.data?.sessionID ?? event?.sessionID;
    const failureID = event?.id ?? event?.data?.inputID ?? `${sessionID}:${event?.created ?? "unknown"}`;
    if (typeof sessionID !== "string") return { action: "ignored", reason: "missing-session-id" };
    if (this.seenFailures.has(failureID)) return { action: "duplicate-ignored", sessionID, failureID };
    this.seenFailures.set(failureID, { sessionID, observedAt: Date.now() });
    if (this.fencedSessions.has(sessionID)) {
      this.log({ kind: "containment", action: "already-fenced", sessionID, failureID });
      return { action: "already-fenced", sessionID, failureID };
    }
    if (this.mode !== "contain") {
      this.fencedSessions.set(sessionID, { mode: "observe", failureID });
      this.log({ kind: "containment", action: "observed-no-mutation", sessionID, failureID });
      return { action: "observed-no-mutation", sessionID, failureID };
    }
    this.fencedSessions.set(sessionID, { mode: "contain", failureID });
    try {
      const session = await this.adapter.getSession(sessionID);
      if (session?.archived || session?.time?.archived) {
        const outcome = { action: "already-archived", sessionID, failureID };
        this.log({ kind: "containment", ...outcome });
        return outcome;
      }
      await this.adapter.archiveSession(sessionID);
      const outcome = { action: "fenced-and-archived", sessionID, failureID };
      this.log({ kind: "containment", ...outcome });
      return outcome;
    } catch (error) {
      const outcome = { action: "containment-failed", sessionID, failureID, error: String(error?.message ?? error) };
      this.log({ kind: "containment", ...outcome });
      return outcome;
    }
  }
}

export class ExclusiveOwnershipLedger {
  constructor() {
    this.owners = new Map();
    this.fenced = new Set();
  }

  fence(scope, sessionID, conditionID) {
    this.fenced.add(`${scope}:${sessionID}`);
    const current = this.owners.get(scope);
    if (current?.sessionID === sessionID) this.owners.delete(scope);
    return { scope, fencedSessionID: sessionID, conditionID };
  }

  claim(scope, sessionID, conditionID) {
    const current = this.owners.get(scope);
    if (current && current.sessionID !== sessionID && !this.fenced.has(`${scope}:${current.sessionID}`)) {
      throw new Error(`ownership conflict for ${scope}: active owner ${current.sessionID}`);
    }
    if (this.fenced.has(`${scope}:${sessionID}`)) throw new Error(`session ${sessionID} is fenced for ${scope}`);
    this.owners.set(scope, { sessionID, conditionID });
    return { scope, ownerSessionID: sessionID, conditionID };
  }

  assertCurrent(scope, sessionID, conditionID) {
    const current = this.owners.get(scope);
    if (!current || current.sessionID !== sessionID || current.conditionID !== conditionID) {
      throw new Error(`stale or superseded owner action for ${scope}`);
    }
    if (this.fenced.has(`${scope}:${sessionID}`)) throw new Error(`fenced owner ${sessionID} for ${scope}`);
    return true;
  }
}

export function planReconciliation({ record, observed }) {
  const stop = (reason) => ({ stop: reason, actions: [], evidence: {} });
  if (!record || typeof record !== "object") return stop("missing-transition-record");
  for (const field of ["conditionID", "checkpointID", "predecessorID", "title", "agent", "directory"]) {
    if (typeof record[field] !== "string" || record[field].length === 0) return stop(`invalid-record-${field}`);
  }
  const predecessor = observed?.predecessor;
  if (!predecessor || predecessor.id !== record.predecessorID) return stop("predecessor-identity-mismatch");
  if (predecessor.active || predecessor.pendingInput || predecessor.pendingPermissions) {
    return stop("predecessor-not-safe-to-rotate");
  }
  let successor = observed.successor ?? null;
  if (record.successorID && successor && successor.id !== record.successorID) return stop("successor-identity-mismatch");
  if (record.successorID && !successor) return stop("expected-successor-missing");
  if (!successor) {
    const candidates = (observed.successorCandidates ?? []).filter(
      (candidate) =>
        candidate.id !== predecessor.id &&
        !candidate.archived &&
        candidate.title === record.title &&
        candidate.agent === record.agent &&
        candidate.directory === record.directory,
    );
    if (candidates.length > 1) return stop("ambiguous-successor-candidates");
    if (candidates.length === 1) successor = candidates[0];
  }
  if (successor) {
    if (successor.id === predecessor.id) return stop("successor-equals-predecessor");
    if (
      successor.title !== record.title ||
      successor.agent !== record.agent ||
      successor.directory !== record.directory
    ) {
      return stop("successor-identity-mismatch");
    }
    if (successor.archived) return stop("successor-archived");
  }
  const actions = [];
  if (successor) {
    actions.push({
      type: record.successorID === successor.id ? "verify-successor" : "record-successor",
      sessionID: successor.id,
      conditionID: record.conditionID,
    });
  } else {
    if (record.status === "successor-creation-uncertain") return stop("successor-creation-uncertain");
    actions.push({
      type: "create-successor",
      title: record.title,
      agent: record.agent,
      directory: record.directory,
      conditionID: record.conditionID,
    });
  }
  const checkpoint = observed.checkpoint;
  if (checkpoint?.conflict) return stop("checkpoint-conflict");
  if (!checkpoint?.delivered) {
    actions.push({
      type: "deliver-checkpoint",
      checkpointID: record.checkpointID,
      messageID: checkpointMessageID(record.checkpointID),
      sessionID: successor?.id ?? "pending-successor",
      resume: false,
    });
  } else {
    actions.push({ type: "verify-checkpoint", messageID: checkpoint.messageID, checkpointID: record.checkpointID });
  }
  if (!predecessor.archived) {
    actions.push({ type: "archive-session", sessionID: predecessor.id, conditionID: record.conditionID });
  } else {
    actions.push({ type: "verify-archived", sessionID: predecessor.id });
  }
  const children = observed.children ?? [];
  const background = observed.backgroundWorkers ?? [];
  return {
    stop: null,
    actions,
    evidence: {
      preservedChildren: children.map((child) => child.id),
      preservedBackgroundWorkers: background.map((worker) => worker.id ?? worker.sessionID ?? worker.messageID ?? "unknown"),
      checkpointDeliveredOnce: Boolean(checkpoint?.delivered),
      predecessorArchived: Boolean(predecessor.archived),
    },
  };
}

export const NATIVE_EVENT_TYPES = Object.freeze([
  "session.compaction.failed",
  "session.compaction.started",
  "session.inbox.enqueued",
  "session.inbox.delivered",
  "session.archived",
  "session.execution.failed",
  "session.execution.succeeded",
]);

const EXTERNAL_EVENT_TYPES = new Set([
  "human.approval",
  "approval.granted",
  "pr.merged",
  "ci.completed",
  "ci.check.completed",
  "deployment.completed",
  "dependency.resolved",
  "product-qa.verdict",
]);

export function classifyEventSource(event) {
  if (!event || typeof event.type !== "string") return "invalid";
  if (EXTERNAL_EVENT_TYPES.has(event.type)) return "external-or-unverified";
  if (NATIVE_EVENT_TYPES.includes(event.type)) return "native-opencode-event";
  return "external-or-unverified";
}

export class NativeEventGate {
  constructor({ authoritative, onEvent = async () => ({ action: "observed" }) }) {
    if (!authoritative || typeof authoritative.reconcile !== "function") {
      throw new Error("authoritative.reconcile is required");
    }
    this.authoritative = authoritative;
    this.onEvent = onEvent;
    this.seenEventIDs = new Set();
    this.attempts = new Map();
  }

  async handle(event) {
    if (!event || typeof event.id !== "string" || typeof event.type !== "string") {
      return { action: "rejected-malformed", grantsAuthority: false };
    }
    if (this.seenEventIDs.has(event.id)) return { action: "duplicate-ignored", eventID: event.id, grantsAuthority: false };
    this.seenEventIDs.add(event.id);
    if (classifyEventSource(event) !== "native-opencode-event") {
      return { action: "ignored-untrusted-source", eventID: event.id, type: event.type, grantsAuthority: false };
    }
    const reconciled = await this.authoritative.reconcile(event);
    if (!reconciled?.valid) {
      return {
        action: "ignored-authoritative-mismatch",
        eventID: event.id,
        reason: reconciled?.reason ?? "not-valid",
        grantsAuthority: false,
      };
    }
    if (reconciled.currentOwner === false) {
      return { action: "rejected-not-current-owner", eventID: event.id, grantsAuthority: false };
    }
    const attempt = this.attempts.get(event.id) ?? 0;
    if (attempt >= 1) return { action: "failure-contained", eventID: event.id, reason: "bounded-retry-exhausted", grantsAuthority: false };
    this.attempts.set(event.id, attempt + 1);
    try {
      const result = await this.onEvent(event, reconciled);
      return { action: "processed", eventID: event.id, result, grantsAuthority: false };
    } catch (error) {
      return {
        action: "failure-contained",
        eventID: event.id,
        error: String(error?.message ?? error),
        grantsAuthority: false,
      };
    }
  }
}

export function buildRollbackPlan({ pluginConfigRef, sessions = [] }) {
  return {
    destructive: false,
    steps: [
      {
        action: "disable-isolated-plugin",
        reference: pluginConfigRef,
        approvalRequired: true,
        mutatesSharedRuntime: false,
      },
      {
        action: "preserve-sessions",
        sessionIDs: sessions.map((session) => session.id),
        delete: false,
        rewrite: false,
      },
      {
        action: "resume-manual-native-recovery",
        mode: "native-session-picker-exact-id",
        delete: false,
      },
    ],
  };
}
