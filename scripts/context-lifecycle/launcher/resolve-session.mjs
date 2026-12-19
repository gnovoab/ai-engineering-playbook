#!/usr/bin/env node
// Exact-session-ID resolver for native attachment. Read-only: never creates, prompts,
// archives, or lists sessions by title. Outputs verified identity and native attach args.

import { execFile } from "node:child_process";
import { promisify } from "node:util";

const execFileAsync = promisify(execFile);
export const SESSION_ID_PATTERN = /^ses_[A-Za-z0-9]+$/;

export function assertExactSessionID(sessionID) {
  if (typeof sessionID !== "string" || !SESSION_ID_PATTERN.test(sessionID)) {
    throw new Error("exact native session ID (ses_...) is required; title-only resolution is refused");
  }
  return sessionID;
}

export function resolveExactSession({ session, expected }) {
  const sessionID = assertExactSessionID(expected?.sessionID);
  if (!session || typeof session !== "object") throw new Error("session lookup returned no record");
  if (session.id !== sessionID) throw new Error(`session identity mismatch: expected ${sessionID}, got ${session.id}`);
  if (typeof expected.title !== "string" || session.title !== expected.title) {
    throw new Error(`session title mismatch: expected ${JSON.stringify(expected.title)}, got ${JSON.stringify(session.title)}`);
  }
  if (expected.agent && session.agent !== expected.agent) {
    throw new Error(`session agent mismatch: expected ${expected.agent}, got ${session.agent}`);
  }
  const directory = session.location?.directory ?? session.directory;
  if (expected.directory && directory !== expected.directory) {
    throw new Error(`session workspace mismatch: expected ${expected.directory}, got ${directory}`);
  }
  if (expected.archived !== undefined && Boolean(session.archived) !== Boolean(expected.archived)) {
    throw new Error(`session archived state mismatch: expected ${expected.archived}`);
  }
  return {
    verified: true,
    sessionID,
    title: session.title,
    agent: session.agent,
    directory,
    attach: {
      mode: "manual-native-session-picker-exact-id",
      sessionID,
      cliArgs: ["--session", sessionID],
      autoAttach: false,
      note: "Verify identity and attach manually through the native session picker or CLI; resolver performs no mutation.",
    },
  };
}

export async function fetchSessionByExactID({ sessionID, expected = {}, getSession }) {
  const id = assertExactSessionID(sessionID);
  if (typeof getSession !== "function") throw new Error("getSession function is required");
  const session = await getSession(id);
  return resolveExactSession({ session, expected: { ...expected, sessionID: id } });
}

async function defaultGetSession(sessionID) {
  const { stdout } = await execFileAsync("opencode", ["api", "get", `/api/session/${sessionID}`], {
    maxBuffer: 1024 * 1024,
  });
  const parsed = JSON.parse(stdout);
  return parsed?.data ?? parsed;
}

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--session-id") out.sessionID = argv[++i];
    else if (arg === "--expect-title") out.title = argv[++i];
    else if (arg === "--expect-agent") out.agent = argv[++i];
    else if (arg === "--expect-directory") out.directory = argv[++i];
    else if (arg === "--json") out.json = true;
    else if (arg === "--help" || arg === "-h") out.help = true;
    else throw new Error(`unknown argument: ${arg}`);
  }
  return out;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) {
    console.log(
      "Usage: resolve-session.mjs --session-id ses_... --expect-title TITLE [--expect-agent AGENT] [--expect-directory PATH] [--json]",
    );
    return;
  }
  if (!args.sessionID || !args.title) throw new Error("--session-id and --expect-title are required (no title-only lookup)");
  const result = await fetchSessionByExactID({
    sessionID: args.sessionID,
    expected: { title: args.title, agent: args.agent, directory: args.directory },
    getSession: defaultGetSession,
  });
  if (args.json) console.log(JSON.stringify(result, null, 2));
  else {
    console.log(`verified ${result.sessionID} | title=${result.title} | agent=${result.agent} | directory=${result.directory}`);
    console.log(`attach manually: opencode --session ${result.sessionID} (native picker exact-ID verification required)`);
  }
}

if (import.meta.url === `file://${process.argv[1]}`) {
  main().catch((error) => {
    console.error(`error: ${error?.message ?? error}`);
    process.exitCode = 1;
  });
}
