// Isolated context-lifecycle compaction containment (OpenCode V2).
// No daemon, polling loop, provider migration, or persistent shared-runtime change.

const DEFAULT_SUMMARY_MAX_CHARS = 2048;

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
