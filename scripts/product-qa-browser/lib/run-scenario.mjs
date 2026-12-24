// Shared validated scenario runner for CLI and stdio MCP executor.
import {
  BrowserSession, LIMITS, createMutationAuthorization, validateScenarioSteps, withTimeout,
} from '../qa-browser-core.mjs';

export async function runScenarioRequest(args, deps = {}) {
  if (!args || typeof args !== 'object' || Array.isArray(args)) throw new Error('arguments must be an object');
  const allowedKeys = new Set(['scenario', 'steps', 'allowMutations', 'spkiSha256']);
  for (const k of Object.keys(args)) {
    if (!allowedKeys.has(k)) throw new Error(`unknown argument: ${k}`);
  }
  const steps = args.scenario ?? args.steps;
  const allowMutations = args.allowMutations === true;
  if (args.allowMutations !== undefined && typeof args.allowMutations !== 'boolean') {
    throw new Error('allowMutations must be a boolean');
  }
  const spkiSha256 = args.spkiSha256;
  validateScenarioSteps(steps, { allowMutations });
  const Session = deps.BrowserSession ?? BrowserSession;
  const sessionOptions = {};
  if (spkiSha256 !== undefined) sessionOptions.spkiSha256 = spkiSha256;
  if (allowMutations) {
    sessionOptions.mutationAuthorization = createMutationAuthorization({
      authorizedBy: deps.authorizedBy ?? 'cli-or-mcp-explicit-allowMutations',
      reason: 'explicit authorised synthetic-environment mutation session',
    });
  }
  const session = new Session(sessionOptions);
  try {
    return await withTimeout(
      session.runScenario(steps, { allowMutations }),
      LIMITS.maxRuntimeMs + 30_000,
      'scenario',
    );
  } catch (err) {
    try { await session.close(); } catch { /* ignore */ }
    throw err;
  }
}
