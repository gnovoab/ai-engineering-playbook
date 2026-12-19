// Isolated context-lifecycle ownership fencing and interrupted-transition reconciliation.
// Durable transition records are supplied by the caller from existing authoritative evidence.
// No daemon, polling loop, new storage, or persistent shared-runtime change.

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
