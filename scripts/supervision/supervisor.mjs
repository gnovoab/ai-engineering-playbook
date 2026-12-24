// Pure, deterministic, runtime-neutral supervision contract for ONE runtime.
// Reuses context-lifecycle identity and ownership contracts; no clock, I/O,
// network, model calls, daemon, session creation, runtime wiring or activation.

import { createHash } from "node:crypto";
import { verifySessionIdentity } from "../context-lifecycle/contracts/core.mjs";
import { ExclusiveOwnershipLedger } from "../context-lifecycle/controller/reconciliation.mjs";

export const SNAPSHOT_SCHEMA = 1;
export const SUPERVISION_VERSION = 1;
export const RUNTIMES = Object.freeze(["opencode", "claude"]);
export const PRIORITIES = Object.freeze(["P0", "P1", "P2", "P3"]);
export const ACTIONS = Object.freeze(["none", "prompt_existing_session", "escalate_owner", "fail_closed"]);
export const CLASSIFICATIONS = Object.freeze([
  "active", "waiting_permission", "waiting_activity", "waiting_owner", "waiting_capacity",
  "waiting_dependency", "interrupted_unverified", "blocked", "idle_eligible",
  "no_eligible_work", "unavailable",
]);
export const OUTCOMES = Object.freeze(["none", "completed", "interrupted", "failed", "unverified", "unknown"]);
export const ATTEMPT_STATUSES = Object.freeze([
  "pending", "delivered", "completed", "escalated", "failed", "stale", "cancelled",
]);
export const MAX_ATTEMPTS = 2;
export const OBSERVATION_MAX_AGE_MS = 5 * 60 * 1000;
export const BOARD_SNAPSHOT_STALE_MS = 900 * 1000;

const STATUS_MAP = new Map([
  ["todo", "todo"], ["open", "todo"], ["ready", "todo"], ["not started", "todo"], ["not-started", "todo"],
  ["in progress", "in_progress"], ["in_progress", "in_progress"], ["in-progress", "in_progress"],
  ["blocked", "blocked"], ["done", "done"], ["resolved", "done"], ["closed", "done"],
  ["cancelled", "cancelled"], ["canceled", "cancelled"],
]);
const CONFLICT_REASONS = new Set([
  "ambiguous-session-pin", "duplicate-work-item",
  "recovery-item-mismatch", "conflicting-ownership", "cross-runtime-conflict",
  "contradictory-observation", "contradictory-work-item", "contradictory-attempt-record",
]);

const isObject = (value) => value !== null && typeof value === "object" && !Array.isArray(value);
const isString = (value) => typeof value === "string" && value.trim().length > 0;
const digest = (parts) => createHash("sha256").update(parts.join("\u0000")).digest("hex").slice(0, 16);
const conditionIdFor = (kind, runtime, sessionId, target) =>
  `cond_${digest(["supervision", "condition", kind, runtime, sessionId, target])}`;
const attemptIdFor = (conditionId, number) => `att_${digest(["supervision", "attempt", conditionId, String(number)])}`;
const dedupeKeyFor = (conditionId, number) => `dedupe_${digest(["supervision", "dedupe", conditionId, String(number)])}`;

function isConflictReason(reason) {
  return CONFLICT_REASONS.has(reason) || (typeof reason === "string" && (
    reason.includes("conflict") || reason.startsWith("contradictory") || reason.startsWith("conflicting-")
  ));
}

function normalizePriority(value) {
  const normalized = typeof value === "string" ? value.trim().toUpperCase() : "";
  return PRIORITIES.includes(normalized) ? normalized : null;
}

function normalizeStatus(value) {
  return typeof value === "string" ? STATUS_MAP.get(value.trim().toLowerCase().replace(/\s+/g, " ")) ?? null : null;
}

// Existing context-lifecycle identity contract uses sessionID/directory; map at boundary.
function identityFields(value) {
  if (!isObject(value)) return null;
  if (!["sessionId", "title", "agent", "workspace"].every((field) => isString(value[field]))) return null;
  return { sessionId: value.sessionId, title: value.title, agent: value.agent, workspace: value.workspace };
}

function sameIdentity(expected, observed) {
  const toCore = (id) => ({ sessionID: id.sessionId, title: id.title, agent: id.agent, directory: id.workspace });
  return verifySessionIdentity(toCore(expected), toCore(observed)).status === "verified";
}

function makeEvidenceSummary(fields, context) {
  const selected = context.selectedItem ?? null;
  const duplicate = Boolean(fields.deduplicated);
  const conflict = fields.action === "fail_closed" && isConflictReason(fields.reason);
  const attemptsUsed = fields.attemptsUsed ?? 0;
  return {
    idleReason: fields.classification,
    readyWorkAgeMs: selected?.readySince && Number.isFinite(context.nowMs)
      ? Math.max(0, context.nowMs - Date.parse(selected.readySince)) : null,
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
    interruptedInProgressCount: context.inProgressCount ?? 0,
    ownerDecisionPending: Boolean(context.ownerDecisionPending),
    boardSnapshotReadAgeMs: Number.isFinite(context.boardSnapshotReadMs) && Number.isFinite(context.nowMs)
      ? Math.max(0, context.nowMs - context.boardSnapshotReadMs) : null,
    reconcileFromState: Boolean(context.reconcileFromState),
  };
}

function makeDecision(runtime, fields) {
  return Object.freeze({
    version: SUPERVISION_VERSION,
    runtime: runtime ?? null,
    classification: fields.classification,
    action: fields.action,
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
    failClosed: fields.action === "fail_closed",
    failClosedReasons: fields.failClosedReasons ?? [],
    ownerEscalation: fields.ownerEscalation ?? null,
    nextStep: fields.nextStep ?? null,
    readyQueue: fields.readyQueue ?? [],
    exclusions: fields.exclusions ?? [],
    evidenceSummary: fields.evidenceSummary ?? makeEvidenceSummary(fields, fields.evidenceContext ?? {}),
    evaluatedAt: fields.evaluatedAt ?? null,
  });
}

export function failClosedDecision(reason, extra = {}) {
  if (!isString(reason)) throw new Error("failClosedDecision.reason is required");
  return makeDecision(extra.runtime ?? null, {
    classification: "unavailable", action: "fail_closed", reason,
    failClosedReasons: [reason], evaluatedAt: extra.evaluatedAt ?? null,
  });
}

function failClosed(runtime, reason, extra = {}) {
  return makeDecision(runtime ?? null, {
    ...extra, classification: "unavailable", action: "fail_closed", reason,
    failClosedReasons: [reason], evaluatedAt: extra.evaluatedAt ?? null,
  });
}

function runtimeConflicts(snapshot) {
  const foreign = (value) => isObject(value) && value.runtime !== undefined && value.runtime !== snapshot.runtime;
  return snapshot.runtimes !== undefined ||
    ["coordinator", "pinnedIdentity"].some((key) => foreign(snapshot[key])) ||
    (isObject(snapshot.observation) && (foreign(snapshot.observation.session) ||
      (Array.isArray(snapshot.observation.candidateSessions) &&
        snapshot.observation.candidateSessions.some((candidate) => foreign(candidate))))) ||
    (Array.isArray(snapshot.workItems) && snapshot.workItems.some(
      (item) => isObject(item) && [item.owner, item.claim].some((party) => foreign(party)))) ||
    (Array.isArray(snapshot.previousAttempts) && snapshot.previousAttempts.some((attempt) => foreign(attempt)));
}

function normalizeBoardSnapshot(raw, nowMs) {
  if (raw === undefined || raw === null) return { ok: true, value: null };
  if (!isObject(raw) || raw.schema !== SNAPSHOT_SCHEMA || !isString(raw.shape) ||
    !Number.isInteger(raw.read_at) || raw.read_at < 0 || typeof raw.complete !== "boolean") {
    return { ok: false, reason: raw?.schema !== undefined && raw.schema !== SNAPSHOT_SCHEMA
      ? "unsupported-board-snapshot-schema" : "invalid-board-snapshot" };
  }
  if (!raw.complete) return { ok: false, reason: "incomplete-board-snapshot" };
  const readMs = raw.read_at * 1000;
  if (readMs > nowMs) return { ok: false, reason: "board-snapshot-from-future" };
  if (nowMs - readMs > BOARD_SNAPSHOT_STALE_MS) return { ok: false, reason: "stale-board-snapshot" };
  return { ok: true, value: { schema: raw.schema, shape: raw.shape, read_at: raw.read_at, readMs } };
}

function evaluateAttempts(conditionId, previousAttempts) {
  const related = previousAttempts.filter((attempt) => attempt.conditionId === conditionId);
  const byNumber = new Map();
  for (const attempt of related) {
    if (!Number.isInteger(attempt.attemptNumber)) continue;
    const seen = byNumber.get(attempt.attemptNumber);
    if (seen && seen.attemptId !== attempt.attemptId) return { state: "conflict" };
    byNumber.set(attempt.attemptNumber, attempt);
  }
  const blocking = related.find((attempt) => attempt.status !== "failed");
  if (blocking) {
    const number = Number.isInteger(blocking.attemptNumber) ? blocking.attemptNumber : related.length;
    return {
      state: "suppressed", attemptNumber: number, attemptId: blocking.attemptId,
      dedupeKey: blocking.dedupeKey ?? dedupeKeyFor(conditionId, number), attemptsUsed: related.length,
    };
  }
  if (related.length >= MAX_ATTEMPTS) return { state: "exhausted", attemptsUsed: related.length };
  const attemptNumber = related.length + 1;
  const attemptId = attemptIdFor(conditionId, attemptNumber);
  if (previousAttempts.some((attempt) => attempt.attemptId === attemptId)) return { state: "conflict" };
  return { state: "new", attemptNumber, attemptId, dedupeKey: dedupeKeyFor(conditionId, attemptNumber), attemptsUsed: related.length };
}

function normalizePreviousAttempts(raw) {
  if (!Array.isArray(raw)) return null;
  const attempts = [];
  const seen = new Map();
  for (const candidate of raw) {
    if (!isObject(candidate) || !isString(candidate.conditionId) || !isString(candidate.attemptId) ||
      !ATTEMPT_STATUSES.includes(candidate.status)) return null;
    if (candidate.attemptNumber !== undefined && (!Number.isInteger(candidate.attemptNumber) || candidate.attemptNumber < 1)) return null;
    if (candidate.dedupeKey !== undefined && !isString(candidate.dedupeKey)) return null;
    const prior = seen.get(candidate.attemptId);
    if (prior) {
      if (prior.conditionId !== candidate.conditionId || prior.status !== candidate.status) return null;
      continue;
    }
    const normalized = {
      conditionId: candidate.conditionId, attemptId: candidate.attemptId, status: candidate.status,
      attemptNumber: candidate.attemptNumber, dedupeKey: candidate.dedupeKey,
    };
    seen.set(normalized.attemptId, normalized);
    attempts.push(normalized);
  }
  return attempts;
}

function normalizeParty(party, runtime, label) {
  if (party === undefined || party === null) return { ok: true, value: null };
  if (!isObject(party)) return { ok: false, reason: "invalid-work-item" };
  const out = {};
  if (party.runtime !== undefined) {
    if (party.runtime !== runtime) return { ok: false, reason: "cross-runtime-conflict" };
    out.runtime = party.runtime;
  }
  for (const field of ["sessionId", "agent"]) {
    if (party[field] !== undefined) {
      if (!isString(party[field])) return { ok: false, reason: "invalid-work-item" };
      out[field] = party[field];
    }
  }
  return Object.keys(out).length ? { ok: true, value: out } : { ok: false, reason: `invalid-${label}` };
}

function normalizeDependencies(raw, itemsById) {
  if (raw === undefined) return { ok: true, value: [] };
  if (!Array.isArray(raw)) return { ok: false, reason: "invalid-work-item" };
  const out = [];
  for (const dependency of raw) {
    if (typeof dependency === "string") {
      if (!isString(dependency)) return { ok: false, reason: "invalid-work-item" };
      out.push({ id: dependency, resolved: itemsById.get(dependency)?.resolved === true });
      continue;
    }
    if (!isObject(dependency) || !isString(dependency.id)) return { ok: false, reason: "invalid-work-item" };
    if (dependency.resolved !== undefined && typeof dependency.resolved !== "boolean") return { ok: false, reason: "invalid-work-item" };
    const referenced = itemsById.get(dependency.id);
    if (referenced && dependency.resolved !== undefined && dependency.resolved !== referenced.resolved) {
      return { ok: false, reason: "contradictory-work-item" };
    }
    out.push({ id: dependency.id, resolved: dependency.resolved === true || (dependency.resolved === undefined && referenced?.resolved === true) });
  }
  return { ok: true, value: out };
}

function normalizeConditions(raw) {
  if (raw === undefined) return { ok: true, value: [] };
  if (!Array.isArray(raw)) return { ok: false, reason: "invalid-work-item" };
  const out = [];
  for (const condition of raw) {
    if (typeof condition === "string") {
      if (!isString(condition)) return { ok: false, reason: "invalid-work-item" };
      out.push({ id: condition, resolved: true });
      continue;
    }
    if (!isObject(condition) || !isString(condition.id)) return { ok: false, reason: "invalid-work-item" };
    if (condition.resolved !== undefined && typeof condition.resolved !== "boolean") return { ok: false, reason: "invalid-work-item" };
    out.push({ id: condition.id, resolved: condition.resolved === true });
  }
  return { ok: true, value: out };
}

function normalizeGate(raw, item) {
  const gate = raw === undefined || raw === null ? {} : raw;
  if (!isObject(gate)) return null;
  const title = gate.title ?? gate.question ?? `Owner decision required for ${item.id}`;
  const evidence = gate.evidence ?? [`work-item:${item.id}`];
  const options = gate.options ?? [];
  if (!isString(title) || !Array.isArray(evidence) || !evidence.every(isString) ||
    !Array.isArray(options) || !options.every(isString)) return null;
  return { id: isString(gate.id) ? gate.id : item.id, title, evidence: [...evidence], options: [...options] };
}

function checkOwnership(items, pin) {
  // Reuse the existing lifecycle exclusive-ownership ledger per item scope; pure local instance.
  const ledger = new ExclusiveOwnershipLedger();
  for (const item of items) {
    const parties = [item.owner, item.claim].filter(Boolean);
    for (const party of parties) {
      if (party.agent !== undefined && party.agent !== pin.agent) return "conflicting-ownership";
      try {
        ledger.claim(item.id, party.sessionId ?? pin.sessionId, "snapshot");
      } catch {
        return "conflicting-ownership";
      }
    }
    if (parties.length) {
      try {
        ledger.assertCurrent(item.id, pin.sessionId, "snapshot");
      } catch {
        return "conflicting-ownership";
      }
    }
  }
  return null;
}

function normalizeWorkItems(raw, runtime, pin, nowMs) {
  if (!Array.isArray(raw)) return { ok: false, reason: "malformed-work-items" };
  const items = [];
  const candidatesById = new Map();
  const itemsById = new Map();
  for (const candidate of raw) {
    if (!isObject(candidate) || !isString(candidate.id) || itemsById.has(candidate.id)) {
      return { ok: false, reason: "invalid-work-item" };
    }
    const priority = normalizePriority(candidate.priority);
    if (!priority) return { ok: false, reason: "invalid-priority" };
    const status = normalizeStatus(candidate.status);
    if (!status) return { ok: false, reason: "invalid-work-status" };
    for (const field of ["resolved", "blocked", "awaitingOwner", "dependencyResumed"]) {
      if (candidate[field] !== undefined && typeof candidate[field] !== "boolean") return { ok: false, reason: "invalid-work-item" };
    }
    if (candidate.readySince !== undefined) {
      if (!isString(candidate.readySince) || !Number.isFinite(Date.parse(candidate.readySince))) return { ok: false, reason: "invalid-work-item" };
      if (Date.parse(candidate.readySince) > nowMs) return { ok: false, reason: "contradictory-work-item" };
    }
    if (candidate.dispatchLatencyMs !== undefined &&
      (typeof candidate.dispatchLatencyMs !== "number" || !Number.isFinite(candidate.dispatchLatencyMs) || candidate.dispatchLatencyMs < 0)) {
      return { ok: false, reason: "invalid-work-item" };
    }
    const owner = normalizeParty(candidate.owner, runtime, "owner");
    if (!owner.ok) return owner;
    const claim = normalizeParty(candidate.claim, runtime, "claim");
    if (!claim.ok) return claim;
    const item = {
      id: candidate.id, priority, status, owner: owner.value, claim: claim.value,
      resolved: candidate.resolved === true, blocked: candidate.blocked === true,
      awaitingOwner: candidate.awaitingOwner === true, dependencies: [], conditions: [], gate: null,
      readySince: candidate.readySince ?? null, dispatchLatencyMs: candidate.dispatchLatencyMs ?? null,
      dependencyResumed: candidate.dependencyResumed === true,
    };
    if (item.resolved && item.status === "in_progress") return { ok: false, reason: "contradictory-work-item" };
    items.push(item);
    candidatesById.set(item.id, candidate);
    itemsById.set(item.id, item);
  }
  const ownershipConflict = checkOwnership(items, pin);
  if (ownershipConflict) return { ok: false, reason: ownershipConflict };
  for (const item of items) {
    const candidate = candidatesById.get(item.id);
    const dependencies = normalizeDependencies(candidate.dependencies, itemsById);
    if (!dependencies.ok) return dependencies;
    item.dependencies = dependencies.value;
    const conditions = normalizeConditions(candidate.conditions);
    if (!conditions.ok) return conditions;
    item.conditions = conditions.value;
    if (item.awaitingOwner) {
      item.gate = normalizeGate(candidate.ownerGate, item);
      if (!item.gate) return { ok: false, reason: "invalid-work-item" };
    }
  }
  return { ok: true, items, itemsById };
}

function normalizePolicy(raw) {
  if (raw === undefined || raw === null) return { ok: true, value: { queueLimit: null, blockedIsolation: true } };
  if (!isObject(raw)) return { ok: false };
  if (raw.blockedIsolation !== undefined && typeof raw.blockedIsolation !== "boolean") return { ok: false };
  const blockedIsolation = raw.blockedIsolation !== false;
  if (raw.wip === undefined) return { ok: true, value: { queueLimit: null, blockedIsolation } };
  if (!isObject(raw.wip)) return { ok: false };
  const maxConcurrent = raw.wip.maxConcurrent;
  const inFlight = raw.wip.inFlight ?? 0;
  const riskReserve = raw.wip.riskReserve ?? 0;
  const dependencyPenalty = raw.wip.dependencyPenalty ?? 0;
  if (![maxConcurrent, inFlight, riskReserve, dependencyPenalty].every((n) => Number.isInteger(n) && n >= 0)) return { ok: false };
  return { ok: true, value: { queueLimit: Math.max(0, maxConcurrent - inFlight - riskReserve - dependencyPenalty), blockedIsolation } };
}

function exclusionReason(item) {
  if (item.resolved || item.status === "done" || item.status === "cancelled") return item.resolved ? "resolved" : `status-${item.status}`;
  if (item.status === "in_progress") return "in-progress-interrupted";
  if (item.status === "blocked" || item.blocked) return "blocked-isolated";
  if (item.awaitingOwner) return "awaiting-owner";
  const dependency = item.dependencies.find((entry) => entry.resolved !== true);
  if (dependency) return `dependency-unresolved:${dependency.id}`;
  const condition = item.conditions.find((entry) => !entry.resolved);
  if (condition) return `condition-unresolved:${condition.id}`;
  return item.status === "todo" ? "eligible" : `status-${item.status}`;
}

const summarize = (item) => (item ? { id: item.id, priority: item.priority, status: item.status } : null);
function compareItems(left, right) {
  return PRIORITIES.indexOf(left.priority) - PRIORITIES.indexOf(right.priority) ||
    (left.id < right.id ? -1 : left.id > right.id ? 1 : 0);
}

function pendingOwnerGate(value) {
  if (value === undefined || value === null || value === false) return null;
  if (value === true) {
    return { id: "pending-owner-decision", title: "Owner decision required", evidence: ["observation.pendingOwnerDecision"], options: [] };
  }
  if (!isObject(value)) return undefined;
  const title = value.title ?? value.question ?? "Owner decision required";
  const evidence = value.evidence ?? ["observation.pendingOwnerDecision"];
  const options = value.options ?? [];
  const id = isString(value.id) ? value.id : isString(value.conditionId) ? value.conditionId : "pending-owner-decision";
  if (!isString(title) || !Array.isArray(evidence) || !evidence.every(isString) ||
    !Array.isArray(options) || !options.every(isString)) return undefined;
  return { id, title, evidence: [...evidence], options: [...options] };
}

function normalizeRecovery(raw) {
  if (raw === undefined || raw === null) return { ok: true, value: null };
  if (!isObject(raw)) return { ok: false };
  for (const field of ["authorised", "interrupted"]) {
    if (raw[field] !== undefined && typeof raw[field] !== "boolean") return { ok: false };
  }
  for (const field of ["itemId", "checkpointId"]) {
    if (raw[field] !== undefined && !isString(raw[field])) return { ok: false };
  }
  return { ok: true, value: { authorised: raw.authorised === true, interrupted: raw.interrupted === true, itemId: raw.itemId ?? null, checkpointId: raw.checkpointId ?? null } };
}

function makeAttemptDecision(runtime, base, attempt, conditionId, actionFields, evaluatedAt) {
  const shared = { readyQueue: base.readyQueue, exclusions: base.exclusions, evidenceContext: base.evidenceContext };
  if (attempt.state === "conflict") return failClosed(runtime, "contradictory-attempt-record", { ...shared, evaluatedAt });
  if (attempt.state === "exhausted") {
    return failClosed(runtime, "attempt-budget-exhausted", {
      ...shared, conditionId, attemptsUsed: attempt.attemptsUsed, selectedItem: actionFields.selectedItem ?? null, evaluatedAt,
    });
  }
  if (attempt.state === "suppressed") {
    return makeDecision(runtime, {
      ...base, action: "none", reason: "duplicate-attempt-suppressed", conditionId,
      attemptId: attempt.attemptId, dedupeKey: attempt.dedupeKey, attemptNumber: attempt.attemptNumber,
      attemptsUsed: attempt.attemptsUsed, deduplicated: true, selectedItem: null, target: null,
      evidenceContext: { ...base.evidenceContext, selectedItem: null }, evaluatedAt,
    });
  }
  return makeDecision(runtime, {
    ...base, ...actionFields, conditionId, attemptId: attempt.attemptId, dedupeKey: attempt.dedupeKey,
    attemptNumber: attempt.attemptNumber, attemptsUsed: attempt.attemptsUsed, deduplicated: false, evaluatedAt,
  });
}

export function decideSupervision(snapshot) {
  if (!isObject(snapshot)) return failClosedDecision("malformed-snapshot");
  if (snapshot.schema !== SNAPSHOT_SCHEMA) return failClosedDecision("unsupported-snapshot-schema");
  const runtime = snapshot.runtime;
  if (!RUNTIMES.includes(runtime)) {
    return failClosedDecision(Array.isArray(runtime) || snapshot.runtimes !== undefined ? "cross-runtime-conflict" : "unsupported-runtime");
  }
  if (!isString(snapshot.now) || !Number.isFinite(Date.parse(snapshot.now))) return failClosed(runtime, "invalid-now");
  const nowMs = Date.parse(snapshot.now);
  const evaluatedAt = snapshot.now;
  if (runtimeConflicts(snapshot)) return failClosed(runtime, "cross-runtime-conflict", { evaluatedAt });

  const coordinator = identityFields(snapshot.coordinator);
  const pinnedIdentity = identityFields(snapshot.pinnedIdentity);
  if (!coordinator || !pinnedIdentity) return failClosed(runtime, "pin-identity-incomplete", { evaluatedAt });
  if (!sameIdentity(pinnedIdentity, coordinator)) return failClosed(runtime, "pin-identity-mismatch", { evaluatedAt });

  const observation = snapshot.observation;
  if (!isObject(observation)) return failClosed(runtime, "malformed-observation", { evaluatedAt });
  if (observation.serviceReachable !== true) return failClosed(runtime, "service-unreachable", { evaluatedAt });
  if (observation.sessionExists !== true) return failClosed(runtime, "session-missing", { evaluatedAt });
  const observed = identityFields(observation.session);
  if (!observed) return failClosed(runtime, "observed-identity-missing", { evaluatedAt });
  if (!sameIdentity(pinnedIdentity, observed)) return failClosed(runtime, "observed-identity-mismatch", { evaluatedAt });
  if (observation.candidateSessions !== undefined) {
    if (!Array.isArray(observation.candidateSessions)) return failClosed(runtime, "malformed-observation", { evaluatedAt });
    const matches = observation.candidateSessions.filter((candidate) => {
      const id = identityFields(candidate);
      return id && sameIdentity(pinnedIdentity, id);
    });
    if (matches.length > 1) return failClosed(runtime, "ambiguous-session-pin", { evaluatedAt });
  }
  for (const field of ["running", "busy"]) {
    if (typeof observation[field] !== "boolean") return failClosed(runtime, "malformed-observation", { evaluatedAt });
  }
  if (observation.stateAvailable !== undefined && typeof observation.stateAvailable !== "boolean") {
    return failClosed(runtime, "malformed-observation", { evaluatedAt });
  }
  for (const field of ["pendingPermissions", "inboxCount", "activeJobs"]) {
    if (!Number.isInteger(observation[field]) || observation[field] < 0) return failClosed(runtime, "malformed-observation", { evaluatedAt });
  }
  const outcome = observation.outcome == null ? "none" : observation.outcome;
  if (typeof outcome !== "string" || !OUTCOMES.includes(outcome)) return failClosed(runtime, "invalid-outcome", { evaluatedAt });
  if (!isString(observation.lastUpdated) || !Number.isFinite(Date.parse(observation.lastUpdated))) {
    return failClosed(runtime, "invalid-observation-timestamp", { evaluatedAt });
  }
  const updatedMs = Date.parse(observation.lastUpdated);
  if (updatedMs > nowMs) return failClosed(runtime, "observation-from-future", { evaluatedAt });
  if (nowMs - updatedMs > OBSERVATION_MAX_AGE_MS) return failClosed(runtime, "stale-observation", { evaluatedAt });

  const ownerGateInput = pendingOwnerGate(observation.pendingOwnerDecision);
  if (ownerGateInput === undefined) return failClosed(runtime, "malformed-observation", { evaluatedAt });
  const stateAvailable = observation.stateAvailable !== false;
  if (!stateAvailable && (observation.running || observation.busy || observation.activeJobs > 0)) {
    return failClosed(runtime, "contradictory-observation", { evaluatedAt });
  }
  const recovery = normalizeRecovery(observation.recovery);
  if (!recovery.ok) return failClosed(runtime, "invalid-recovery", { evaluatedAt });
  const boardSnapshot = normalizeBoardSnapshot(snapshot.boardSnapshot, nowMs);
  if (!boardSnapshot.ok) return failClosed(runtime, boardSnapshot.reason, { evaluatedAt });

  const normalized = normalizeWorkItems(snapshot.workItems, runtime, pinnedIdentity, nowMs);
  if (!normalized.ok) return failClosed(runtime, normalized.reason, { evaluatedAt });
  const { items, itemsById } = normalized;
  const sortedItems = [...items].sort(compareItems);
  const inProgressItems = sortedItems.filter((item) => item.status === "in_progress");
  const previousAttempts = normalizePreviousAttempts(snapshot.previousAttempts === undefined ? [] : snapshot.previousAttempts);
  if (!previousAttempts) return failClosed(runtime, "malformed-previous-attempts", { evaluatedAt });
  const policy = normalizePolicy(snapshot.policy);
  if (!policy.ok) return failClosed(runtime, "invalid-policy", { evaluatedAt });

  const eligible = sortedItems.filter((item) => exclusionReason(item) === "eligible");
  const queueLimit = policy.value.queueLimit === null ? eligible.length : policy.value.queueLimit;
  const readyQueueItems = eligible.slice(0, queueLimit);
  const readyIds = new Set(readyQueueItems.map((item) => item.id));
  const readyQueue = readyQueueItems.map(summarize);
  const exclusions = sortedItems.filter((item) => !readyIds.has(item.id)).map((item) => {
    const reason = exclusionReason(item);
    return { ...summarize(item), reason: reason === "eligible" ? "capacity-limit" : reason };
  });
  const blockedCount = items.filter((item) => !item.resolved && (item.blocked || item.status === "blocked")).length;
  const awaitingItems = sortedItems.filter((item) =>
    item.awaitingOwner && !item.resolved && item.status !== "done" && item.status !== "cancelled");
  const ownerDecisionPending = Boolean(ownerGateInput || awaitingItems.length > 0);
  const target = { runtime, sessionId: pinnedIdentity.sessionId, title: pinnedIdentity.title, agent: pinnedIdentity.agent, workspace: pinnedIdentity.workspace };
  const evidenceContext = (selectedItem, extra = {}) => ({
    selectedItem, readyCount: eligible.length, queuedCount: readyQueueItems.length,
    queueLimit: policy.value.queueLimit === null ? null : queueLimit, blockedCount, nowMs,
    inProgressCount: inProgressItems.length, ownerDecisionPending,
    boardSnapshotReadMs: boardSnapshot.value?.readMs ?? null,
    reconcileFromState: Boolean(extra.reconcileFromState),
  });
  const withContext = (fields, selectedItem = null, extra = {}) => ({
    ...fields, readyQueue, exclusions, evidenceContext: evidenceContext(selectedItem, extra),
  });

  const promptEligible = (round) => {
    const selected = readyQueueItems[0];
    const conditionId = conditionIdFor("prompt-existing", runtime, pinnedIdentity.sessionId, selected.id);
    const attempt = evaluateAttempts(conditionId, previousAttempts);
    const fields = round === "interrupted"
      ? { classification: "interrupted_unverified", action: "prompt_existing_session", reason: "interrupted-with-eligible-work", nextStep: "reconcile-checkpoint-state" }
      : { classification: "idle_eligible", action: "prompt_existing_session", reason: "idle-eligible-work" };
    const base = withContext({ ...fields, selectedItem: summarize(selected), target }, selected, { reconcileFromState: round === "interrupted" });
    return makeAttemptDecision(runtime, base, attempt, conditionId, {
      action: "prompt_existing_session", reason: fields.reason, selectedItem: summarize(selected), target,
    }, evaluatedAt);
  };

  const interruptedDecision = ({ allowEligible }) => {
    const recoveryInfo = recovery.value;
    const inProgressIds = new Set(inProgressItems.map((item) => item.id));
    if (recoveryInfo?.authorised && inProgressIds.size > 0 && recoveryInfo.itemId && !inProgressIds.has(recoveryInfo.itemId)) {
      return failClosed(runtime, "recovery-item-mismatch", {
        ...withContext({ classification: "unavailable", action: "fail_closed", reason: "recovery-item-mismatch" }),
        evaluatedAt,
      });
    }
    const candidate = recoveryInfo?.itemId ? itemsById.get(recoveryInfo.itemId) ?? null : inProgressItems[0] ?? null;
    const hasCheckpoint = recoveryInfo?.authorised === true && isString(recoveryInfo.checkpointId) && isString(recoveryInfo.itemId);
    const evidence = outcome === "interrupted" || !stateAvailable || recoveryInfo?.interrupted === true || inProgressItems.length > 0;
    const canResume = hasCheckpoint && evidence && candidate && !candidate.resolved && !candidate.blocked &&
      candidate.awaitingOwner !== true && !["done", "cancelled", "blocked"].includes(candidate.status);
    if (canResume) {
      const conditionId = conditionIdFor("recovery-resume", runtime, pinnedIdentity.sessionId, `${candidate.id}:${recoveryInfo.checkpointId}`);
      const attempt = evaluateAttempts(conditionId, previousAttempts);
      const base = withContext({
        classification: "interrupted_unverified", action: "prompt_existing_session",
        reason: "bounded-resume-after-interruption", nextStep: "reconcile-checkpoint-state",
        selectedItem: summarize(candidate), target,
      }, candidate, { reconcileFromState: true });
      return makeAttemptDecision(runtime, base, attempt, conditionId, {
        action: "prompt_existing_session", reason: "bounded-resume-after-interruption", selectedItem: summarize(candidate), target,
      }, evaluatedAt);
    }
    if (allowEligible && eligible.length > 0 && readyQueueItems.length > 0) return promptEligible("interrupted");
    const reason = !stateAvailable ? "runtime-state-unavailable"
      : allowEligible && eligible.length > 0 ? "wip-capacity-exhausted"
      : recoveryInfo?.authorised && !hasCheckpoint ? "recovery-evidence-incomplete"
      : "interrupted-unverified";
    return makeDecision(runtime, {
      ...withContext({ classification: "interrupted_unverified", action: "none", reason, nextStep: "reconcile-checkpoint-state" }, null, { reconcileFromState: true }),
      evaluatedAt,
    });
  };

  if (!stateAvailable) return interruptedDecision({ allowEligible: false });
  if (observation.running) {
    return makeDecision(runtime, { ...withContext({ classification: "active", action: "none", reason: "session-running" }), evaluatedAt });
  }
  if (observation.busy && observation.pendingPermissions === 0 && observation.activeJobs === 0 && observation.inboxCount === 0) {
    return makeDecision(runtime, { ...withContext({ classification: "active", action: "none", reason: "session-busy" }), evaluatedAt });
  }
  if (observation.pendingPermissions > 0) {
    return makeDecision(runtime, { ...withContext({ classification: "waiting_permission", action: "none", reason: "pending-permissions" }), evaluatedAt });
  }
  if (observation.activeJobs > 0) {
    return makeDecision(runtime, { ...withContext({ classification: "waiting_activity", action: "none", reason: "active-jobs" }), evaluatedAt });
  }
  if (observation.inboxCount > 0) {
    return makeDecision(runtime, { ...withContext({ classification: "waiting_activity", action: "none", reason: "inbox-not-empty" }), evaluatedAt });
  }
  const interruptedOutcome = ["interrupted", "failed", "unverified", "unknown"].includes(outcome);
  if (interruptedOutcome || inProgressItems.length > 0) return interruptedDecision({ allowEligible: true });
  if (eligible.length > 0 && readyQueueItems.length > 0) return promptEligible("idle");
  if (eligible.length > 0) {
    return makeDecision(runtime, { ...withContext({ classification: "waiting_capacity", action: "none", reason: "wip-capacity-exhausted" }), evaluatedAt });
  }

  const awaitingGate = awaitingItems[0]?.gate ?? ownerGateInput;
  if (awaitingGate) {
    const gateItem = awaitingItems[0] ?? null;
    const key = gateItem ? `item:${gateItem.id}` : `decision:${awaitingGate.id}`;
    const conditionId = conditionIdFor("owner-gate", runtime, pinnedIdentity.sessionId, key);
    const attempt = evaluateAttempts(conditionId, previousAttempts);
    const escalation = {
      conditionId, gateId: awaitingGate.id, itemId: gateItem?.id ?? null,
      title: awaitingGate.title, question: awaitingGate.title,
      evidence: awaitingGate.evidence, options: awaitingGate.options,
    };
    const base = withContext({
      classification: "waiting_owner", action: "escalate_owner", reason: "owner-decision-required",
      selectedItem: summarize(gateItem), ownerEscalation: escalation,
    }, gateItem);
    if (attempt.state === "conflict") {
      return failClosed(runtime, "contradictory-attempt-record", { readyQueue, exclusions, evidenceContext: base.evidenceContext, evaluatedAt });
    }
    if (attempt.state === "exhausted") {
      return failClosed(runtime, "attempt-budget-exhausted", {
        readyQueue, exclusions, evidenceContext: base.evidenceContext,
        conditionId, attemptsUsed: attempt.attemptsUsed, selectedItem: summarize(gateItem), evaluatedAt,
      });
    }
    if (attempt.state === "suppressed") {
      return makeDecision(runtime, {
        ...base, action: "none", reason: "owner-escalation-deduplicated", conditionId,
        attemptId: attempt.attemptId, dedupeKey: attempt.dedupeKey, attemptNumber: attempt.attemptNumber,
        attemptsUsed: attempt.attemptsUsed, deduplicated: true,
        evidenceContext: { ...base.evidenceContext, selectedItem: null }, evaluatedAt,
      });
    }
    return makeDecision(runtime, {
      ...base, conditionId, attemptId: attempt.attemptId, dedupeKey: attempt.dedupeKey,
      attemptNumber: attempt.attemptNumber, attemptsUsed: attempt.attemptsUsed, evaluatedAt,
    });
  }
  if (items.some((item) => !item.resolved && (item.status === "blocked" || item.blocked))) {
    return makeDecision(runtime, { ...withContext({ classification: "blocked", action: "none", reason: "work-blocked" }), evaluatedAt });
  }
  if (items.some((item) => !item.resolved && !["done", "cancelled", "in_progress"].includes(item.status) &&
    (item.dependencies.some((dependency) => dependency.resolved !== true) || item.conditions.some((condition) => !condition.resolved)))) {
    return makeDecision(runtime, { ...withContext({ classification: "waiting_dependency", action: "none", reason: "dependency-unresolved" }), evaluatedAt });
  }
  return makeDecision(runtime, { ...withContext({ classification: "no_eligible_work", action: "none", reason: "no-eligible-work" }), evaluatedAt });
}
