#!/usr/bin/env node
// Minimal stdio MCP server exposing the unreviewed Product QA browser POC and artifact record.
// No runtime registration/config change is made by this file. Newline-delimited JSON-RPC 2.0.
import readline from 'node:readline';
import { redactText } from './qa-browser-core.mjs';
import { runScenarioRequest } from './lib/run-scenario.mjs';
import { collectArtifactRecord } from './lib/artifact-record.mjs';

const TOOLS = [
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

function send(msg) {
  process.stdout.write(JSON.stringify(msg) + '\n');
}

function reply(id, result) {
  send({ jsonrpc: '2.0', id, result });
}

function failRpc(id, code, message) {
  send({ jsonrpc: '2.0', id: id ?? null, error: { code, message: redactText(String(message), 500) } });
}

async function handleCall(params) {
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
    return { content: [{ type: 'text', text: JSON.stringify(record) }], isError: false };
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

let chain = Promise.resolve();
const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });

rl.on('line', (line) => {
  if (!line.trim()) return;
  chain = chain.then(async () => {
    let msg;
    try { msg = JSON.parse(line); } catch { failRpc(null, -32700, 'parse error'); return; }
    if (!msg || typeof msg !== 'object' || msg.jsonrpc !== '2.0') {
      failRpc(msg?.id, -32600, 'invalid request');
      return;
    }
    const isNotification = msg.id === undefined;
    try {
      if (msg.method === 'initialize') {
        if (isNotification) return;
        const requested = typeof msg.params?.protocolVersion === 'string' ? msg.params.protocolVersion : '2024-11-05';
        reply(msg.id, {
          protocolVersion: requested,
          capabilities: { tools: {} },
          serverInfo: { name: 'qa-browser-executor', version: '0.1.0' },
        });
        return;
      }
      if (msg.method === 'notifications/initialized') return;
      if (msg.method === 'tools/list') {
        if (isNotification) return;
        reply(msg.id, { tools: TOOLS });
        return;
      }
      if (msg.method === 'tools/call') {
        if (isNotification) return;
        try {
          reply(msg.id, await handleCall(msg.params));
        } catch (err) {
          reply(msg.id, {
            content: [{ type: 'text', text: JSON.stringify({ ok: false, error: redactText(String(err?.message ?? err), 500) }) }],
            isError: true,
          });
        }
        return;
      }
      if (msg.method === 'ping') {
        if (!isNotification) reply(msg.id, {});
        return;
      }
      if (!isNotification) failRpc(msg.id, -32601, `method not found: ${String(msg.method)}`);
    } catch (err) {
      if (!isNotification) failRpc(msg.id, -32603, String(err?.message ?? err));
    }
  }).catch((err) => {
    process.stderr.write(`qa-browser-mcp: ${redactText(String(err?.message ?? err), 500)}\n`);
  });
});

rl.on('close', () => {
  // Let already-received requests finish and flush before closing stdio.
  const keepAlive = setInterval(() => {}, 1000);
  chain.finally(() => {
    clearInterval(keepAlive);
    process.exit(0);
  });
});
