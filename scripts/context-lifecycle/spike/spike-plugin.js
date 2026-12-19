import { appendFileSync } from "node:fs";
const logPath = globalThis.process["env"].SPIKE_LOG;
function log(obj) { appendFileSync(logPath, JSON.stringify(obj) + "\n"); }
export default {
  id: "s1-context-lifecycle-spike",
  async setup(ctx) {
    log({ kind: "setup", version: ctx.app?.version, directory: ctx.location?.directory });
    await ctx.session.hook("compaction", async (event) => {
      log({ kind: "hook", hook: "compaction", sessionID: event.sessionID, agent: event.agent, model: event.model, messages: Array.isArray(event.messages) ? event.messages.length : null, hadResult: event.result !== undefined });
      event.result = { summary: "S1_BOUNDED_COMPACTION_SUMMARY\nObjective: spike checkpoint retention.\nEvidence references: preserved session history; no provider call." };
    });
    await ctx.session.hook("context", async (event) => {
      log({ kind: "hook", hook: "context", sessionID: event.sessionID, agent: event.agent, model: event.model, messages: Array.isArray(event.messages) ? event.messages.length : null });
    });
    await ctx.session.hook("retry", async (event) => {
      log({ kind: "hook", hook: "retry", sessionID: event.sessionID, error: event.error, attempt: event.attempt, decision: event.decision });
    });
    await ctx.session.hook("experimental.step", async (event) => {
      log({ kind: "hook", hook: "experimental.step", sessionID: event.sessionID, first: event.first, messages: Array.isArray(event.messages) ? event.messages.length : null });
    });
    await ctx.session.hook("experimental.idle", async (event) => {
      log({ kind: "hook", hook: "experimental.idle", sessionID: event.sessionID, background: event.background?.length ?? null });
    });
    await ctx.tool.hook("execute.before", async (event) => {
      log({ kind: "hook", hook: "tool.execute.before", tool: event.tool, sessionID: event.sessionID });
    });
    const controller = new AbortController();
    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({
          signal: controller.signal,
          types: ["session.created","session.updated","session.archived","session.unarchived","session.inbox.enqueued","session.inbox.delivered","session.compaction.started","session.compaction.delta","session.compaction.ended","session.compaction.failed","session.idle","session.status","session.execution.started","session.execution.succeeded","session.execution.failed","permission.asked"]
        })) {
          log({ kind: "stream", type: event.type, id: event.id, created: event.created, data: event.data });
        }
      } catch (error) {
        if (!controller.signal.aborted) log({ kind: "stream_error", message: String(error) });
      }
    })();
    log({ kind: "subscribed" });
    return () => { controller.abort(); log({ kind: "cleanup" }); };
  }
};
