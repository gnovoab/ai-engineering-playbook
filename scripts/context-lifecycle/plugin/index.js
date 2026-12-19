// Isolated OpenCode V2 plugin prototype for bounded compaction and failed-compaction containment.
// Intentionally NOT under .opencode/plugins/ and NOT live-activated.
// Load only by explicit isolated configuration after separate owner approval.
// Uses demonstrated native capabilities: compaction hook + public event subscription.

import { appendFileSync } from "node:fs";
import { CompactionFailureContainment, buildBoundedCompactionResult } from "../controller/compaction.mjs";

const EVENT_TYPES = [
  "session.compaction.failed",
  "session.compaction.started",
  "session.inbox.enqueued",
  "session.inbox.delivered",
  "session.archived",
  "session.execution.failed",
  "session.execution.succeeded",
];

export const plugin = {
  id: "context-lifecycle-compaction-isolated",
  async setup(ctx) {
    const options = ctx.options ?? {};
    const mode = options.mode === "contain" ? "contain" : "observe";
    const evidenceLog = typeof options.evidenceLog === "string" ? options.evidenceLog : null;
    const log = (entry) => {
      if (!evidenceLog) return;
      try {
        appendFileSync(evidenceLog, `${JSON.stringify({ time: Date.now(), ...entry })}\n`);
      } catch {
        // Isolated evidence logging must never break the runtime path.
      }
    };

    const adapter = {
      getSession: (sessionID) => ctx.session.get({ sessionID }),
      archiveSession: (sessionID) => ctx.session.update({ sessionID, archived: true }),
    };
    const containment = new CompactionFailureContainment({ adapter, mode, log });

    await ctx.session.hook("compaction", async (event) => {
      event.result = buildBoundedCompactionResult(
        {
          sessionID: event.sessionID,
          messageCount: Array.isArray(event.messages) ? event.messages.length : 0,
        },
        { maxChars: options.maxCompactionSummaryChars },
      );
      log({ kind: "hook", hook: "compaction", sessionID: event.sessionID, providerCallSkipped: true });
    });

    const controller = new AbortController();
    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({ signal: controller.signal, types: EVENT_TYPES })) {
          if (event.type === "session.compaction.failed") {
            const outcome = await containment.handleFailedCompaction(event);
            log({ kind: "event", type: event.type, eventID: event.id, outcome });
          } else {
            log({ kind: "event", type: event.type, eventID: event.id });
          }
        }
      } catch (error) {
        if (!controller.signal.aborted) log({ kind: "stream_error", message: String(error?.message ?? error) });
      }
    })();

    log({ kind: "setup", mode, version: ctx.app?.version ?? "unknown" });
    return () => controller.abort();
  },
};

export default plugin;
