// Isolated native OpenCode event gate for E4 validation.
// No live activation, broker, daemon, polling loop, credential expansion, or persistent change.
// Events never grant scope, permissions, credentials, approval, or merge/release authority.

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
