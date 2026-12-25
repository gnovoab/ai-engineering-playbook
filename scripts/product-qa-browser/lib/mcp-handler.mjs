// MCP tool-call handling with injectable dependencies for deterministic fail-closed tests.
import { redactText } from '../qa-browser-core.mjs';
import { runScenarioRequest as defaultRunScenarioRequest } from './run-scenario.mjs';
import { collectArtifactRecord as defaultCollectArtifactRecord } from './artifact-record.mjs';

export const TOOLS = [
  {
    name: 'qa_run_scenario',
    description: 'Run one bounded, single-origin QA browser scenario against https://127.0.0.1:14280. State-changing API methods require allowMutations=true. Unreviewed POC; writes evidence only under the fixed evidence directory.',
    inputSchema: {
      type: 'object',
      additionalProperties: false,
      required: ['scenario'],
      properties: {
        scenario: { type: 'array', items: { type: 'object' }, minItems: 1, maxItems: 80 },
        allowMutations: { type: 'boolean' },
        spkiSha256: { type: 'string' },
      },
    },
  },
  {
    name: 'qa_artifact_record',
    description: 'Read-only record of running git SHA and container image digests using fixed commands (no shell, no writes).',
    inputSchema: {
      type: 'object',
      additionalProperties: false,
      required: ['repo'],
      properties: {
        repo: { type: 'string' },
        containers: { type: 'array', items: { type: 'string' }, maxItems: 20 },
      },
    },
  },
];

export async function handleCall(params, deps = {}) {
  const runScenarioRequest = deps.runScenarioRequest ?? defaultRunScenarioRequest;
  const collectArtifactRecord = deps.collectArtifactRecord ?? defaultCollectArtifactRecord;
  const name = params?.name;
  const args = params?.arguments ?? {};
  if (name === 'qa_run_scenario') {
    if (!args || typeof args !== 'object' || Array.isArray(args)) throw new Error('arguments must be an object');
    const allowed = new Set(['scenario', 'allowMutations', 'spkiSha256']);
    const extra = Object.keys(args).filter((k) => !allowed.has(k));
    if (extra.length) throw new Error(`unknown arguments: ${extra.join(', ')}`);
    const record = await runScenarioRequest({
      scenario: args.scenario,
      ...(args.allowMutations !== undefined ? { allowMutations: args.allowMutations } : {}),
      ...(args.spkiSha256 !== undefined ? { spkiSha256: args.spkiSha256 } : {}),
    });
    const failed = record?.ok === false;
    if (!failed) return { content: [{ type: 'text', text: JSON.stringify(record) }], isError: false };
    const safeRecord = {
      ...(record && typeof record === 'object' ? record : {}),
      error: redactText(String(record?.error ?? 'scenario failed'), 500),
    };
    return { content: [{ type: 'text', text: JSON.stringify(safeRecord) }], isError: true };
  }
  if (name === 'qa_artifact_record') {
    if (!args || typeof args !== 'object' || Array.isArray(args)) throw new Error('arguments must be an object');
    const extra = Object.keys(args).filter((k) => !['repo', 'containers'].includes(k));
    if (extra.length) throw new Error(`unknown arguments: ${extra.join(', ')}`);
    const record = collectArtifactRecord({ repo: args.repo, containers: args.containers ?? [] });
    return { content: [{ type: 'text', text: JSON.stringify(record) }], isError: false };
  }
  throw new Error(`unknown tool: ${String(name)}`);
}
