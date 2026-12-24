#!/usr/bin/env node
// Minimal stdio MCP server exposing the unreviewed Product QA browser POC and artifact record.
// No runtime registration/config change is made by this file. Newline-delimited JSON-RPC 2.0.
import readline from 'node:readline';
import { redactText } from './qa-browser-core.mjs';
import { TOOLS, handleCall } from './lib/mcp-handler.mjs';

function send(msg) {
  process.stdout.write(JSON.stringify(msg) + '\n');
}

function reply(id, result) {
  send({ jsonrpc: '2.0', id, result });
}

function failRpc(id, code, message) {
  send({ jsonrpc: '2.0', id: id ?? null, error: { code, message: redactText(String(message), 500) } });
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
