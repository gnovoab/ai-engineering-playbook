// Isolated context-lifecycle control classification and non-destructive rollback preparation.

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
