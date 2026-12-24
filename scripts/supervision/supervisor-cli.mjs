// Deterministic JSON-in / JSON-out supervision CLI.
// Reads one runtime snapshot from a file argument or stdin and prints the pure decision.
// No network, model calls, runtime CLI invocation, session creation or configuration reads.

import { readFileSync } from "node:fs";
import { decideSupervision, failClosedDecision } from "./supervisor.mjs";

function evaluateInput() {
  let raw;
  try {
    raw = readFileSync(process.argv[2] ?? 0, "utf8");
  } catch {
    return { decision: failClosedDecision("snapshot-read-error"), exitCode: 1 };
  }
  let snapshot;
  try {
    snapshot = JSON.parse(raw);
  } catch {
    return { decision: failClosedDecision("invalid-json"), exitCode: 1 };
  }
  return { decision: decideSupervision(snapshot), exitCode: 0 };
}

const { decision, exitCode } = evaluateInput();
process.stdout.write(`${JSON.stringify(decision, null, 2)}\n`);
process.exitCode = exitCode;
