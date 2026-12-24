// Pure, deterministic supervision decision contract for ONE runtime only.
// No clock, I/O, network, model calls, daemon, session creation or runtime wiring.
// Callers supply a JSON snapshot; the returned decision is frozen and stable.

import { createHash } from "node:crypto";

export const SUPERVISION_VERSION = 1;
export const RUNTIMES = Object.freeze(["opencode", "claude"]);
export const PRIORITIES = Object.freeze(["P0", "P1", "P2", "P3"]);
export const ACTIONS = Object.freeze(["none", "prompt_existing_session", "escalate_owner", "fail_closed"]);
export const CLASSIFICATIONS = Object.freeze([
  "active",
  "waiting_permission",
  "waiting_activity",
  "waiting_owner",
  "waiting_capacity",
  "waiting_dependency",
  "interrupted_unverified",
  "blocked",
  "idle_eligible",
  "no_eligible_work",
  "unavailable",
]);
export const OUTCOMES = Object.freeze(["none", "completed", "interrupted", "failed", "unverified", "unknown"]);
export const ATTEMPT_STATUSES = Object.freeze([
  "pending",
  "delivered",
  "completed",
  "escalated",
  "failed",
  "stale",
  "cancelled",
]);
export const MAX_ATTEMPTS = 2;
export const OBSERVATION_MAX_AGE_MS = 5 * 60 * 1000;

const RETRYABLE_STATUSES = new Set(["failed"]);
const STATUS_MAP = new Map([
  ["todo", "todo"],
  ["open", "todo"],
  ["ready", "todo"],
  ["not started", "todo"],
  ["not-started", "todo"],
  ["in progress", "in_progress"],
  ["in_progress", "in_progress"],
  ["in-progress", "in_progress"],
  ["blocked", "blocked"],
  ["done", "done"],
  ["resolved", "done"],
  ["closed", "done"],
  ["cancelled", "cancelled"],
  ["canceled", "cancelled"],
]);

function isObject(value) {
  if (value === null || typeof value !== "object" || Array.isArray(value)) return false;
  const prototype = Object.getPrototypeOf(value);
  return prototype === Object.prototype || prototype === null;
}

function isNonEmptyString(value) {
  return typeof value === "string" && value.trim().length > 0;
}

function digest(parts) {
  return createHash("sha256").update(parts.join("\u0000")).digest("hex").slice(0, 16);
}

function conditionIdFor(kind, runtime, sessionId, targetId) {
  return `cond_${digest(["supervision", "condition", kind, runtime, sessionId, targetId])}`;
}

function attemptIdFor(conditionId, attemptNumber) {
  return `att_${digest(["supervision", "attempt", conditionId, String(attemptNumber)])}`;
}

function dedupeKeyFor(conditionId, attemptNumber) {
  return `dedupe_${digest(["supervision", "dedupe", conditionId, String(attemptNumber)])}`;
}

function normalizePriority(value) {
  if (typeof value !== "string") return null;
  const normalized = value.trim().toUpperCase();
  return PRIORITIES.includes(normalized) ? normalized : null;
}

function normalizeStatus(value) {
  if (typeof value !== "string") return null;
  return STATUS_MAP.get(value.trim().toLowerCase().replace(/\s+/g, " ")) ?? null;
}

function isConflictReason(reason) {
  return typeof reason === "string" && (
    reason.includes("conflict") ||
    reason.startsWith("contradictory") ||
    reason === "ambiguous-session-pin" ||
    reason === "multiple-in-progress-items" ||
    reason === "duplicate-work-item" ||
    reason === "recovery-item-mismatch"
  );
}

function makeEvidenceSummary(fields, context) {
  const selected = context.selectedItem ?? null;
  const duplicate = Boolean(fields.deduplicated);
  const conflict = fields.action === "fail_closed" && isConflictReason(fields.reason);
  const attemptsUsed = fields.attemptsUsed ?? 0;
  return {
    idleReason: fields.classification,
    readyWorkAgeMs:
      selected?.readySince && Number.isFinite(context.nowMs)
        ? Math.max(0, context.nowMs - Date.parse(selected.readySince))
        : null,
    dispatchLatencyMs: selected?.dispatchLatencyMs ?? null,
    dependencyResumption: selected ? selected.dependencyResumed === true : false,
    duplicateOrConflict: duplicate || conflict,
    duplicate,
    conflict,
    retry: {
      attemptsUsed,
      attemptNumber: fields.attemptNumber ?? null,
      maxAttempts: MAX_ATTEMPTS,
      atBound: attemptsUsed >= MAX_ATTEMPTS,
    },
    readyWork: {
      count: context.readyCount ?? 0,
      queuedCount: context.queuedCount ?? 0,
      queueLimit: context.queueLimit ?? null,
    },
    blockedIsolation: { isolatedBlockedCount: context.blockedCount ?? 0 },
    ownerDecisionPending: Boolean(context.ownerDecisionPending),
    reconcileFromState: Boolean(context.reconcileFromState),
  };
}

function makeDecision(runtime, fields) {
  const action = fields.action;
  const context = fields.evidenceContext ?? {};
  const evidenceSummary = fields.evidenceSummary ?? makeEvidenceSummary(fields, context);
  return Object.freeze({
    version: SUPERVISION_VERSION,
    runtime: runtime ?? null,
    classification: fields.classification,
    action,
    reason: fields.reason,
    selectedItem: fields.selectedItem ?? null,
    target: fields.target ?? null,
    conditionId: fields.conditionId ?? null,
    attemptId: fields.attemptId ?? null,
    dedupeKey: fields.dedupeKey ?? null,
    attemptNumber: fields.attemptNumber ?? null,
    attemptsUsed: fields.attemptsUsed ?? 0,
    maxAttempts: MAX_ATTEMPTS,
    deduplicated: fields.deduplicated ?? false,
    failClosed: action === "fail_closed",
    failClosedReasons: fields.failClosedReasons ?? [],
    ownerEscalation: fields.ownerEscalation ?? null,
    nextStep: fields.nextStep ?? null,
    readyQueue: fields.readyQueue ?? [],
    exclusions: fields.exclusions ?? [],
    evidenceSummary,
    evaluatedAt: fields.evaluatedAt ?? null,
  });
}

export function failClosedDecision(reason, extra = {}) {
  if (!isNonEmptyString(reason)) throw new Error("failClosedDecision.reason is required");
  return makeDecision(extra.runtime ?? null, {
    classification: "unavailable",
    action: "fail_closed",
    reason,
    failClosedReasons: [reason],
    evaluatedAt: extra.evaluatedAt ?? null,
  });
}

function failClosed(runtime, reason, extra = {}) {
  return makeDecision(runtime ?? null, {
    ...extra,
    classification: "unavailable",
    action: "fail_closed",
    reason,
    failClosedReasons: [reason],
    evaluatedAt: extra.evaluatedAt ?? null,
  });
}

function runtimeConflicts(snapshot) {
  const foreign = (value) => isObject(value) && value.runtime !== undefined && value.runtime !== snapshot.runtime;
  return (
    snapshot.runtimes !== undefined ||
    ["coordinator", "pinnedIdentity"].some((key) => foreign(snapshot[key])) ||
    (isObject(snapshot.observation) &&
      (foreign(snapshot.observation.session) ||
        (Array.isArray(snapshot.observation.candidateSessions) &&
          snapshot.observation.candidateSessions.some((candidate) => foreign(candidate))))) ||
    (Array.isArray(snapshot.workItems) &&
      snapshot.workItems.some(
        (item) => isObject(item) && [item.owner, item.claim].some((party) => foreign(party)),
      )) ||
    (Array.isArray(snapshot.previousAttempts) &&
      snapshot.previousAttempts.some((attempt) => foreign(attempt)))
  );
}

function validateIdentity(value) {
  if (!isObject(value)) return null;
  for (const field of ["sessionId", "title", "agent", "workspace"]) {
    if (!isNonEmptyString(value[field])) return null;
  }
  return {
    sessionId: value.sessionId,
    title: value.title,
    agent: value.agent,
    workspace: value.workspace,
  };
}

function sameIdentity(left, right) {
  return (
    left.sessionId === right.sessionId &&
    left.title === right.title &&
    left.agent === right.agent &&
    left.workspace === right.workspace
  );
}

function evaluateAttempts(conditionId, previousAttempts) {
  const related = previousAttempts.filter((attempt) => attempt.conditionId === conditionId);
  const byAttemptNumber = new Map();
  for (const attempt of related) {
    if (Number.isInteger(attempt.attemptNumber)) {
      const seen = byAttemptNumber.get(attempt.attemptNumber);
      if (seen && seen.attemptId !== attempt.attemptId) return { state: "conflict" };
      byAttemptNumber.set(attempt.attemptNumber, attempt);
    }
  }
  const blocking = related.find((attempt) => !RETRYABLE_STATUSES.has(attempt.status));
  if (blocking) {
    const attemptNumber = Number.isInteger(blocking.attemptNumber) ? blocking.attemptNumber : related.length;
    return {
      state: "suppressed",
      existing: blocking,
      attemptNumber,
      attemptId: blocking.attemptId,
      dedupeKey: blocking.dedupeKey ?? dedupeKeyFor(conditionId, attemptNumber),
      attemptsUsed: related.length,
    };
  }
  if (related.length >= MAX_ATTEMPTS) {
    return { state: "exhausted", attemptsUsed: related.length };
  }
  const attemptNumber = related.length + 1;
  const attemptId = attemptIdFor(conditionId, attemptNumber);
  if (previousAttempts.some((attempt) => attempt.attemptId === attemptId)) return { state: "conflict" };
  return {
    state: "new",
    attemptNumber,
    attemptId,
    dedupeKey: dedupeKeyFor(conditionId, attemptNumber),
    attemptsUsed: related.length,
  };
}

function normalizePreviousAttempts(raw) {
  if (!Array.isArray(raw)) return null;
  const attempts = [];
  const seen = new Map();
  for (const candidate of raw) {
    if (!isObject(candidate)) return null;
    if (!isNonEmptyString(candidate.conditionId) || !isNonEmptyString(candidate.attemptId)) return null;
    if (!ATTEMPT_STATUSES.includes(candidate.status)) return null;
    if (candidate.attemptNumber !== undefined && (!Number.isInteger(candidate.attemptNumber) || candidate.attemptNumber < 1)) {
      return null;
    }
    if (candidate.dedupeKey !== undefined && !isNonEmptyString(candidate.dedupeKey)) return null;
    const prior = seen.get(candidate.attemptId);
    if (prior) {
      if (prior.conditionId !== candidate.conditionId || prior.status !== candidate.status) return null;
      continue;
    }
    const normalized = {
      conditionId: candidate.conditionId,
      attemptId: candidate.attemptId,
      status: candidate.status,
      attemptNumber: candidate.attemptNumber,
      dedupeKey: candidate.dedupeKey,
    };
    seen.set(normalized.attemptId, normalized);
    attempts.push(normalized);
  }
  return attempts;
}

function normalizeParty(party, runtime, pin, label) {
  if (party === undefined || party === null) return { ok: true, value: null };
  if (!isObject(party)) return { ok: false, reason: "invalid-work-item" };
  const out = {};
  if (party.runtime !== undefined) {
    if (party.runtime !== runtime) return { ok: false, reason: "cross-runtime-conflict" };
    out.runtime = party.runtime;
  }
  if (party.sessionId !== undefined) {
    if (!isNonEmptyString(party.sessionId)) return { ok: false, reason: "invalid-work-item" };
    if (party.sessionId !== pin.sessionId) return { ok: false, reason: "conflicting-ownership" };
    out.sessionId = party.sessionId;
  }
  if (party.agent !== undefined) {
    if (!isNonEmptyString(party.agent)) return { ok: false, reason: "invalid-work-item" };
    if (party.agent !== pin.agent) return { ok: false, reason: "conflicting-ownership" };
    out.agent = party.agent;
  }
  if (Object.keys(out).length === 0) return { ok: false, reason: `invalid-${label}` };
  return { ok: true, value: out };
}

function normalizeDependencies(raw, itemsById) {
  if (raw === undefined) return { ok: true, dependencies: [] };
  if (!Array.isArray(raw)) return { ok: false, reason: "invalid-work-item" };
  const dependencies = [];
  for (const dependency of raw) {
    if (typeof dependency === "string") {
      if (!isNonEmptyString(dependency)) return { ok: false, reason: "invalid-work-item" };
      const referenced = itemsById.get(dependency);
      dependencies.push({ id: dependency, resolved: Boolean(referenced && referenced.resolved === true) });
      continue;
    }
    if (!isObject(dependency) || !isNonEmptyString(dependency.id)) return { ok: false, reason: "invalid-work-item" };
    if (dependency.resolved !== undefined && typeof dependency.resolved !== "boolean") {
      return { ok: false, reason: "invalid-work-item" };
    }
    const referenced = itemsById.get(dependency.id);
    if (referenced && dependency.resolved !== undefined && dependency.resolved !== referenced.resolved) {
      return { ok: false, reason: "contradictory-work-item" };
    }
    dependencies.push({
      id: dependency.id,
      resolved: dependency.resolved === true || (dependency.resolved === undefined && referenced?.resolved === true),
    });
  }
  return { ok: true, dependencies };
}

function normalizeConditions(raw) {
  if (raw === undefined) return { ok: true, conditions: [] };
  if (!Array.isArray(raw)) return { ok: false, reason: "invalid-work-item" };
  const conditions = [];
  for (const condition of raw) {
    if (typeof condition === "string") {
      if (!isNonEmptyString(condition)) return { ok: false, reason: "invalid-work-item" };
      conditions.push({ id: condition, resolved: true });
      continue;
    }
    if (!isObject(condition) || !isNonEmptyString(condition.id)) return { ok: false, reason: "invalid-work-item" };
    if (condition.resolved !== undefined && typeof condition.resolved !== "boolean") {
      return { ok: false, reason: "invalid-work-item" };
    }
    conditions.push({ id: condition.id, resolved: condition.resolved === true });
  }
  return { ok: true, conditions };
}

function normalizeGate(raw, item) {
  const gate = raw === undefined || raw === null ? {} : raw;
  if (!isObject(gate)) return null;
  const title = gate.title ?? gate.question ?? `Owner decision required for ${item.id}`;
  if (!isNonEmptyString(title)) return null;
  const evidence = gate.evidence ?? [`work-item:${item.id}`];
  const options = gate.options ?? [];
  if (!Array.isArray(evidence) || !evidence.every(isNonEmptyString)) return null;
  if (!Array.isArray(options) || !options.every(isNonEmptyString)) return null;
  return {
    id: isNonEmptyString(gate.id) ? gate.id : item.id,
    title,
    evidence: [...evidence],
    options: [...options],
  };
}

function normalizeWorkItems(raw, runtime, pin, nowMs) {
  if (!Array.isArray(raw)) return { ok: false, reason: "malformed-work-items" };
  const items = [];
  const candidatesById = new Map();
  const itemsById = new Map();
  for (const candidate of raw) {
    if (!isObject(candidate) || !isNonEmptyString(candidate.id)) return { ok: false, reason: "invalid-work-item" };
    if (itemsById.has(candidate.id)) return { ok: false, reason: "duplicate-work-item" };
    const priority = normalizePriority(candidate.priority);
    if (!priority) return { ok: false, reason: "invalid-priority" };
    const status = normalizeStatus(candidate.status);
    if (!status) return { ok: false, reason: "invalid-work-status" };
    for (const booleanField of ["resolved", "blocked", "awaitingOwner", "dependencyResumed"]) {
      if (candidate[booleanField] !== undefined && typeof candidate[booleanField] !== "boolean") {
        return { ok: false, reason: "invalid-work-item" };
      }
    }
    if (candidate.readySince !== undefined) {
      if (!isNonEmptyString(candidate.readySince) || !Number.isFinite(Date.parse(candidate.readySince))) {
        return { ok: false, reason: "invalid-work-item" };
      }
      if (Date.parse(candidate.readySince) > nowMs) return { ok: false, reason: "contradictory-work-item" };
    }
    if (
      candidate.dispatchLatencyMs !== undefined &&
      (typeof candidate.dispatchLatencyMs !== "number" ||
        !Number.isFinite(candidate.dispatchLatencyMs) ||
        candidate.dispatchLatencyMs < 0)
    ) {
      return { ok: false, reason: "invalid-work-item" };
    }
    const owner = normalizeParty(candidate.owner, runtime, pin, "owner");
    if (!owner.ok) return { ok: false, reason: owner.reason };
    const claim = normalizeParty(candidate.claim, runtime, pin, "claim");
    if (!claim.ok) return { ok: false, reason: claim.reason };
    if (owner.value && claim.value) {
      if (
        (owner.value.sessionId && claim.value.sessionId && owner.value.sessionId !== claim.value.sessionId) ||
        (owner.value.agent && claim.value.agent && owner.value.agent !== claim.value.agent)
      ) {
        return { ok: false, reason: "conflicting-ownership" };
      }
    }
    const item = {
      id: candidate.id,
      priority,
      status,
      resolved: candidate.resolved === true,
      blocked: candidate.blocked === true,
      awaitingOwner: candidate.awaitingOwner === true,
      owner: owner.value,
      claim: claim.value,
      dependencies: [],
      conditions: [],
      gate: null,
      readySince: candidate.readySince ?? null,
      dispatchLatencyMs: candidate.dispatchLatencyMs ?? null,
      dependencyResumed: candidate.dependencyResumed === true,
    };
    if (item.resolved && item.status === "in_progress") return { ok: false, reason: "contradictory-work-item" };
    items.push(item);
    candidatesById.set(item.id, candidate);
    itemsById.set(item.id, item);
  }
  for (const item of items) {
    const candidate = candidatesById.get(item.id);
    const dependencies = normalizeDependencies(candidate.dependencies, itemsById);
    if (!dependencies.ok) return dependencies;
    item.dependencies = dependencies.dependencies;
    const conditions = normalizeConditions(candidate.conditions);
    if (!conditions.ok) return conditions;
    item.conditions = conditions.conditions;
    if (item.awaitingOwner) {
      item.gate = normalizeGate(candidate.ownerGate, item);
      if (!item.gate) return { ok: false, reason: "invalid-work-item" };
    }
  }
  return { ok: true, items, itemsById };
}

function normalizePolicy(raw) {
  if (raw === undefined || raw === null) {
    return { ok: true, value: { queueLimit: null, blockedIsolation: true, supplied: false } };
  }
  if (!isObject(raw)) return { ok: false };
  if (raw.blockedIsolation !== undefined && typeof raw.blockedIsolation !== "boolean") return { ok: false };
  const blockedIsolation = raw.blockedIsolation !== false;
  if (raw.wip === undefined) return { ok: true, value: { queueLimit: null, blockedIsolation, supplied: true } };
  if (!isObject(raw.wip)) return { ok: false };
  const maxConcurrent = raw.wip.maxConcurrent;
  const inFlight = raw.wip.inFlight ?? 0;
  const riskReserve = raw.wip.riskReserve ?? 0;
  const dependencyPenalty = raw.wip.dependencyPenalty ?? 0;
  const values = [maxConcurrent, inFlight, riskReserve, dependencyPenalty];
  if (!values.every((value) => Number.isInteger(value) && value >= 0)) return { ok: false };
  return {
    ok: true,
    value: {
      queueLimit: Math.max(0, maxConcurrent - inFlight - riskReserve - dependencyPenalty),
      blockedIsolation,
      supplied: true,
    },
  };
}

function exclusionReason(item) {
  if (item.resolved || item.status === "done" || item.status === "cancelled") {
    return item.resolved ? "resolved" : `status-${item.status}`;
  }
  if (item.status === "in_progress") return "in-progress-interrupted";
  if (item.status === "blocked" || item.blocked) return "blocked-isolated";
  if (item.awaitingOwner) return "awaiting-owner";
  const unresolvedDependency = item.dependencies.find((dependency) => dependency.resolved !== true);
  if (unresolvedDependency) return `dependency-unresolved:${unresolvedDependency.id}`;
  const unresolvedCondition = item.conditions.find((condition) => !condition.resolved);
  if (unresolvedCondition) return `condition-unresolved:${unresolvedCondition.id}`;
  return item.status === "todo" ? "eligible" : `status-${item.status}`;
}

function summarize(item) {
  return item ? { id: item.id, priority: item.priority, status: item.status } : null;
}

function compareItems(left, right) {
  const priorityDelta = PRIORITIES.indexOf(left.priority) - PRIORITIES.indexOf(right.priority);
  if (priorityDelta !== 0) return priorityDelta;
  if (left.id < right.id) return -1;
  if (left.id > right.id) return 1;
  return 0;
}

function targetFor(pin, runtime) {
  return {
    runtime,
    sessionId: pin.sessionId,
    title: pin.title,
    agent: pin.agent,
    workspace: pin.workspace,
  };
}

function ownerGatePayload(gate, conditionId, itemId) {
  return {
    conditionId,
    gateId: gate.id,
    itemId: itemId ?? null,
    title: gate.title,
    question: gate.title,
    evidence: gate.evidence,
    options: gate.options,
  };
}

function normalizePendingOwnerDecision(value) {
  if (value === undefined || value === null || value === false) return null;
  if (value === true) {
    return {
      id: "pending-owner-decision",
      title: "Owner decision required",
      evidence: ["observation.pendingOwnerDecision"],
      options: [],
    };
  }
  if (!isObject(value)) return undefined;
  const title = value.title ?? value.question ?? "Owner decision required";
  const evidence = value.evidence ?? ["observation.pendingOwnerDecision"];
  const options = value.options ?? [];
  const id = isNonEmptyString(value.id) ? value.id : isNonEmptyString(value.conditionId) ? value.conditionId : "pending-owner-decision";
  if (!isNonEmptyString(title)) return undefined;
  if (!Array.isArray(evidence) || !evidence.every(isNonEmptyString)) return undefined;
  if (!Array.isArray(options) || !options.every(isNonEmptyString)) return undefined;
  return { id, title, evidence: [...evidence], options: [...options] };
}

function normalizeRecovery(raw) {
  if (raw === undefined || raw === null) return { ok: true, value: null };
  if (!isObject(raw)) return { ok: false };
  for (const field of ["authorised", "interrupted"]) {
    if (raw[field] !== undefined && typeof raw[field] !== "boolean") return { ok: false };
  }
  for (const field of ["itemId", "checkpointId"]) {
    if (raw[field] !== undefined && !isNonEmptyString(raw[field])) return { ok: false };
  }
  return {
    ok: true,
    value: {
      authorised: raw.authorised === true,
      interrupted: raw.interrupted === true,
      itemId: raw.itemId ?? null,
      checkpointId: raw.checkpointId ?? null,
    },
  };
}

function makeAttemptDecision(runtime, base, attempt, actionInfo, evaluatedAt) {
  if (attempt.state === "conflict") {
    return failClosed(runtime, "contradictory-attempt-record", {
      readyQueue: base.readyQueue,
      exclusions: base.exclusions,
      evidenceContext: base.evidenceContext,
      evaluatedAt,
    });
  }
  if (attempt.state === "exhausted") {
    return failClosed(runtime, "attempt-budget-exhausted", {
      readyQueue: base.readyQueue,
      exclusions: base.exclusions,
      evidenceContext: base.evidenceContext,
      conditionId: actionInfo.conditionId,
      attemptsUsed: attempt.attemptsUsed,
      selectedItem: actionInfo.selectedItem ?? null,
      evaluatedAt,
    });
  }
  if (attempt.state === "suppressed") {
    return makeDecision(runtime, {
      ...base,
      action: "none",
      reason: "duplicate-attempt-suppressed",
      conditionId: actionInfo.conditionId,
      attemptId: attempt.attemptId,
      dedupeKey: attempt.dedupeKey,
      attemptNumber: attempt.attemptNumber,
      attemptsUsed: attempt.attemptsUsed,
      deduplicated: true,
      selectedItem: null,
      target: null,
      evidenceContext: { ...base.evidenceContext, selectedItem: null },
      evaluatedAt,
    });
  }
  return makeDecision(runtime, {
    ...base,
    ...actionInfo.actionFields,
    conditionId: actionInfo.conditionId,
    attemptId: attempt.attemptId,
    dedupeKey: attempt.dedupeKey,
    attemptNumber: attempt.attemptNumber,
    attemptsUsed: attempt.attemptsUsed,
    deduplicated: false,
    evaluatedAt,
  });
}

export function decideSupervision(snapshot) {
  if (!isObject(snapshot)) return failClosedDecision("malformed-snapshot");
  const runtime = snapshot.runtime;
  if (!RUNTIMES.includes(runtime)) {
    if (Array.isArray(runtime) || snapshot.runtimes !== undefined) return failClosedDecision("cross-runtime-conflict");
    return failClosedDecision("unsupported-runtime");
  }
  if (!isNonEmptyString(snapshot.now) || !Number.isFinite(Date.parse(snapshot.now))) {
    return failClosed(runtime, "invalid-now");
  }
  const nowMs = Date.parse(snapshot.now);
  const evaluatedAt = snapshot.now;
  if (runtimeConflicts(snapshot)) return failClosed(runtime, "cross-runtime-conflict", { evaluatedAt });

  const coordinator = validateIdentity(snapshot.coordinator);
  const pinnedIdentity = validateIdentity(snapshot.pinnedIdentity);
  if (!coordinator || !pinnedIdentity) return failClosed(runtime, "pin-identity-incomplete", { evaluatedAt });
  if (!sameIdentity(coordinator, pinnedIdentity)) return failClosed(runtime, "pin-identity-mismatch", { evaluatedAt });

  const observation = snapshot.observation;
  if (!isObject(observation)) return failClosed(runtime, "malformed-observation", { evaluatedAt });
  if (observation.serviceReachable !== true) return failClosed(runtime, "service-unreachable", { evaluatedAt });
  if (observation.sessionExists !== true) return failClosed(runtime, "session-missing", { evaluatedAt });

  const observed = validateIdentity(observation.session);
  if (!observed) return failClosed(runtime, "observed-identity-missing", { evaluatedAt });
  if (!sameIdentity(pinnedIdentity, observed)) return failClosed(runtime, "observed-identity-mismatch", { evaluatedAt });

  if (observation.candidateSessions !== undefined) {
    if (!Array.isArray(observation.candidateSessions)) {
      return failClosed(runtime, "malformed-observation", { evaluatedAt });
    }
    const matching = observation.candidateSessions.filter((candidate) => {
      const identity = validateIdentity(candidate);
      return identity && sameIdentity(pinnedIdentity, identity);
    });
    if (matching.length > 1) return failClosed(runtime, "ambiguous-session-pin", { evaluatedAt });
  }

  for (const booleanField of ["running", "busy"]) {
    if (typeof observation[booleanField] !== "boolean") {
      return failClosed(runtime, "malformed-observation", { evaluatedAt });
    }
  }
  if (observation.stateAvailable !== undefined && typeof observation.stateAvailable !== "boolean") {
    return failClosed(runtime, "malformed-observation", { evaluatedAt });
  }
  for (const countField of ["pendingPermissions", "inboxCount", "activeJobs"]) {
    const count = observation[countField];
    if (!Number.isInteger(count) || count < 0) return failClosed(runtime, "malformed-observation", { evaluatedAt });
  }
  const outcome = observation.outcome === undefined || observation.outcome === null ? "none" : observation.outcome;
  if (typeof outcome !== "string" || !OUTCOMES.includes(outcome)) {
    return failClosed(runtime, "invalid-outcome", { evaluatedAt });
  }
  if (!isNonEmptyString(observation.lastUpdated) || !Number.isFinite(Date.parse(observation.lastUpdated))) {
    return failClosed(runtime, "invalid-observation-timestamp", { evaluatedAt });
  }
  const updatedMs = Date.parse(observation.lastUpdated);
  if (updatedMs > nowMs) return failClosed(runtime, "observation-from-future", { evaluatedAt });
  if (nowMs - updatedMs > OBSERVATION_MAX_AGE_MS) return failClosed(runtime, "stale-observation", { evaluatedAt });

  const pendingOwnerDecision = normalizePendingOwnerDecision(observation.pendingOwnerDecision);
  if (pendingOwnerDecision === undefined) return failClosed(runtime, "malformed-observation", { evaluatedAt });

  const stateAvailable = observation.stateAvailable !== false;
  if (!stateAvailable && (observation.running || observation.busy || observation.activeJobs > 0)) {
    return failClosed(runtime, "contradictory-observation", { evaluatedAt });
  }
  const recovery = normalizeRecovery(observation.recovery);
  if (!recovery.ok) return failClosed(runtime, "invalid-recovery", { evaluatedAt });

  const normalizedItems = normalizeWorkItems(snapshot.workItems, runtime, pinnedIdentity, nowMs);
  if (!normalizedItems.ok) return failClosed(runtime, normalizedItems.reason, { evaluatedAt });
  const items = normalizedItems.items;
  const itemsById = normalizedItems.itemsById;
  const inProgressItems = items.filter((item) => item.status === "in_progress");
  if (inProgressItems.length > 1) return failClosed(runtime, "multiple-in-progress-items", { evaluatedAt });
  const inProgressItem = inProgressItems[0] ?? null;

  const previousAttempts = normalizePreviousAttempts(
    snapshot.previousAttempts === undefined ? [] : snapshot.previousAttempts,
  );
  if (!previousAttempts) return failClosed(runtime, "malformed-previous-attempts", { evaluatedAt });

  const policy = normalizePolicy(snapshot.policy);
  if (!policy.ok) return failClosed(runtime, "invalid-policy", { evaluatedAt });

  const sortedItems = [...items].sort(compareItems);
  const eligible = sortedItems.filter((item) => exclusionReason(item) === "eligible");
  const queueLimit = policy.value.queueLimit === null ? eligible.length : policy.value.queueLimit;
  const readyQueueItems = eligible.slice(0, queueLimit);
  const readyQueueIds = new Set(readyQueueItems.map((item) => item.id));
  const readyQueue = readyQueueItems.map(summarize);
  const exclusions = sortedItems
    .filter((item) => !readyQueueIds.has(item.id))
    .map((item) => {
      const reason = exclusionReason(item);
      return {
        ...summarize(item),
        reason: reason === "eligible" ? "capacity-limit" : reason,
      };
    });
  const blockedCount = items.filter(
    (item) => !item.resolved && (item.blocked || item.status === "blocked"),
  ).length;
  const awaitingItems = sortedItems.filter(
    (item) => item.awaitingOwner && !item.resolved && item.status !== "done" && item.status !== "cancelled",
  );
  const ownerDecisionPending = Boolean(pendingOwnerDecision || awaitingItems.length > 0);
  const target = targetFor(pinnedIdentity, runtime);

  const contextFor = (selectedItem, extra = {}) => ({
    selectedItem,
    readyCount: eligible.length,
    queuedCount: readyQueueItems.length,
    queueLimit: policy.value.queueLimit === null ? null : queueLimit,
    blockedCount,
    nowMs,
    ownerDecisionPending,
    reconcileFromState: extra.reconcileFromState ?? false,
  });
  const withContext = (fields, selectedItem = null, extra = {}) => ({
    ...fields,
    readyQueue,
    exclusions,
    evidenceContext: contextFor(selectedItem, extra),
  });

  const interruptedDecision = () => {
    const recoveryInfo = recovery.value;
    if (recoveryInfo?.authorised && inProgressItem && recoveryInfo.itemId && recoveryInfo.itemId !== inProgressItem.id) {
      return failClosed(runtime, "recovery-item-mismatch", {
        ...withContext({ classification: "unavailable", action: "fail_closed", reason: "recovery-item-mismatch" }),
        evaluatedAt,
      });
    }
    const candidateId = recoveryInfo?.itemId ?? inProgressItem?.id ?? null;
    const candidateItem = candidateId ? itemsById.get(candidateId) ?? null : null;
    const hasCheckpointEvidence =
      recoveryInfo?.authorised === true &&
      isNonEmptyString(recoveryInfo.checkpointId) &&
      isNonEmptyString(recoveryInfo.itemId);
    const interruptionEvidence =
      outcome === "interrupted" ||
      !stateAvailable ||
      recoveryInfo?.interrupted === true ||
      Boolean(inProgressItem);
    const canResume =
      hasCheckpointEvidence &&
      interruptionEvidence &&
      candidateItem &&
      !candidateItem.resolved &&
      candidateItem.blocked !== true &&
      candidateItem.awaitingOwner !== true &&
      !["done", "cancelled", "blocked"].includes(candidateItem.status);
    if (canResume) {
      const conditionId = conditionIdFor(
        "recovery-resume",
        runtime,
        pinnedIdentity.sessionId,
        `${candidateItem.id}:${recoveryInfo.checkpointId}`,
      );
      const attempt = evaluateAttempts(conditionId, previousAttempts);
      const base = withContext(
        {
          classification: "interrupted_unverified",
          action: "prompt_existing_session",
          reason: "bounded-resume-after-interruption",
          selectedItem: summarize(candidateItem),
          target,
        },
        candidateItem,
        { reconcileFromState: true },
      );
      return makeAttemptDecision(
        runtime,
        base,
        attempt,
        {
          conditionId,
          selectedItem: summarize(candidateItem),
          actionFields: {
            action: "prompt_existing_session",
            reason: "bounded-resume-after-interruption",
            selectedItem: summarize(candidateItem),
            target,
          },
        },
        evaluatedAt,
      );
    }
    const reason = !stateAvailable
      ? "runtime-state-unavailable"
      : recoveryInfo?.authorised && !hasCheckpointEvidence
        ? "recovery-evidence-incomplete"
        : "interrupted-unverified";
    return makeDecision(runtime, {
      ...withContext(
        { classification: "interrupted_unverified", action: "none", reason, nextStep: "reconcile-checkpoint-state" },
        null,
        { reconcileFromState: true },
      ),
      evaluatedAt,
    });
  };

  if (!stateAvailable) return interruptedDecision();

  if (observation.running) {
    return makeDecision(runtime, {
      ...withContext({ classification: "active", action: "none", reason: "session-running" }),
      evaluatedAt,
    });
  }

  if (observation.busy && observation.pendingPermissions === 0 && observation.activeJobs === 0 && observation.inboxCount === 0) {
    return makeDecision(runtime, {
      ...withContext({ classification: "active", action: "none", reason: "session-busy" }),
      evaluatedAt,
    });
  }
  if (observation.pendingPermissions > 0) {
    return makeDecision(runtime, {
      ...withContext({ classification: "waiting_permission", action: "none", reason: "pending-permissions" }),
      evaluatedAt,
    });
  }
  if (observation.activeJobs > 0) {
    return makeDecision(runtime, {
      ...withContext({ classification: "waiting_activity", action: "none", reason: "active-jobs" }),
      evaluatedAt,
    });
  }
  if (observation.inboxCount > 0) {
    return makeDecision(runtime, {
      ...withContext({ classification: "waiting_activity", action: "none", reason: "inbox-not-empty" }),
      evaluatedAt,
    });
  }

  const interruptedOutcome = ["interrupted", "failed", "unverified", "unknown"].includes(outcome);
  if (interruptedOutcome || inProgressItem) return interruptedDecision();

  if (eligible.length > 0 && readyQueueItems.length > 0) {
    const selected = readyQueueItems[0];
    const conditionId = conditionIdFor("prompt-existing", runtime, pinnedIdentity.sessionId, selected.id);
    const attempt = evaluateAttempts(conditionId, previousAttempts);
    const base = withContext(
      {
        classification: "idle_eligible",
        action: "prompt_existing_session",
        reason: "idle-eligible-work",
        selectedItem: summarize(selected),
        target,
      },
      selected,
    );
    return makeAttemptDecision(
      runtime,
      base,
      attempt,
      {
        conditionId,
        selectedItem: summarize(selected),
        actionFields: {
          action: "prompt_existing_session",
          reason: "idle-eligible-work",
          selectedItem: summarize(selected),
          target,
        },
      },
      evaluatedAt,
    );
  }

  if (eligible.length > 0 && readyQueueItems.length === 0) {
    return makeDecision(runtime, {
      ...withContext({ classification: "waiting_capacity", action: "none", reason: "wip-capacity-exhausted" }),
      evaluatedAt,
    });
  }

  const ownerGate = awaitingItems[0]?.gate ?? pendingOwnerDecision;
  if (ownerGate) {
    const gateItem = awaitingItems[0] ?? null;
    const gateKey = gateItem ? `item:${gateItem.id}` : `decision:${ownerGate.id}`;
    const conditionId = conditionIdFor("owner-gate", runtime, pinnedIdentity.sessionId, gateKey);
    const attempt = evaluateAttempts(conditionId, previousAttempts);
    const escalation = ownerGatePayload(ownerGate, conditionId, gateItem?.id ?? null);
    const base = withContext(
      {
        classification: "waiting_owner",
        action: "escalate_owner",
        reason: "owner-decision-required",
        selectedItem: summarize(gateItem),
        ownerEscalation: escalation,
      },
      gateItem,
    );
    if (attempt.state === "conflict") {
      return failClosed(runtime, "contradictory-attempt-record", {
        readyQueue,
        exclusions,
        evidenceContext: base.evidenceContext,
        evaluatedAt,
      });
    }
    if (attempt.state === "exhausted") {
      return failClosed(runtime, "attempt-budget-exhausted", {
        readyQueue,
        exclusions,
        evidenceContext: base.evidenceContext,
        conditionId,
        attemptsUsed: attempt.attemptsUsed,
        selectedItem: summarize(gateItem),
        evaluatedAt,
      });
    }
    if (attempt.state === "suppressed") {
      return makeDecision(runtime, {
        ...base,
        action: "none",
        reason: "owner-escalation-deduplicated",
        conditionId,
        attemptId: attempt.attemptId,
        dedupeKey: attempt.dedupeKey,
        attemptNumber: attempt.attemptNumber,
        attemptsUsed: attempt.attemptsUsed,
        deduplicated: true,
        evidenceContext: { ...base.evidenceContext, selectedItem: null },
        evaluatedAt,
      });
    }
    return makeDecision(runtime, {
      ...base,
      conditionId,
      attemptId: attempt.attemptId,
      dedupeKey: attempt.dedupeKey,
      attemptNumber: attempt.attemptNumber,
      attemptsUsed: attempt.attemptsUsed,
      evaluatedAt,
    });
  }

  if (items.some((item) => !item.resolved && (item.status === "blocked" || item.blocked))) {
    return makeDecision(runtime, {
      ...withContext({ classification: "blocked", action: "none", reason: "work-blocked" }),
      evaluatedAt,
    });
  }
  if (
    items.some(
      (item) =>
        !item.resolved &&
        item.status !== "done" &&
        item.status !== "cancelled" &&
        item.status !== "in_progress" &&
        (item.dependencies.some((dependency) => dependency.resolved !== true) ||
          item.conditions.some((condition) => !condition.resolved)),
    )
  ) {
    return makeDecision(runtime, {
      ...withContext({ classification: "waiting_dependency", action: "none", reason: "dependency-unresolved" }),
      evaluatedAt,
    });
  }
  return makeDecision(runtime, {
    ...withContext({ classification: "no_eligible_work", action: "none", reason: "no-eligible-work" }),
    evaluatedAt,
  });
}
