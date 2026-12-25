import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { handleCall } from '../lib/mcp-handler.mjs';

const root = path.dirname(path.dirname(fileURLToPath(import.meta.url)));

function runMcp(messages) {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [path.join(root, 'qa-browser-mcp.mjs')], {
      stdio: ['pipe', 'pipe', 'pipe'],
    });
    let stdout = '';
    let stderr = '';
    child.stdout.on('data', (d) => { stdout += d.toString('utf8'); });
    child.stderr.on('data', (d) => { stderr += d.toString('utf8'); });
    child.on('error', reject);
    child.on('close', (code) => {
      try {
        const lines = stdout.split('\n').filter(Boolean).map((l) => JSON.parse(l));
        resolve({ code, lines, stderr });
      } catch (e) { reject(new Error(`invalid JSON output: ${e.message}\n${stdout}`)); }
    });
    for (const m of messages) child.stdin.write((m && m.raw !== undefined ? m.raw : JSON.stringify(m)) + '\n');
    child.stdin.end();
  });
}

test('stdio MCP initializes, lists tools, fails closed on invalid tool input and unknown methods', async () => {
  const res = await runMcp([
    { jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2025-03-26', capabilities: {}, clientInfo: { name: 'test', version: '1' } } },
    { jsonrpc: '2.0', method: 'notifications/initialized' },
    { jsonrpc: '2.0', id: 2, method: 'tools/list' },
    { jsonrpc: '2.0', id: 3, method: 'tools/call', params: { name: 'qa_run_scenario', arguments: { scenario: [{ op: 'open', url: 'https://evil.example/' }] } } },
    { jsonrpc: '2.0', id: 4, method: 'tools/call', params: { name: 'nope', arguments: {} } },
    { jsonrpc: '2.0', id: 5, method: 'tools/call', params: { name: 'qa_run_scenario', arguments: { scenario: [{ op: 'api', path: '/api/x', method: 'POST', body: {} }] } } },
    { jsonrpc: '2.0', id: 6, method: 'unknown/method' },
    { raw: 'not-json' },
  ]);
  assert.equal(res.code, 0);
  assert.equal(res.stderr, '');
  const byId = new Map(res.lines.filter((m) => m.id !== null && m.id !== undefined).map((m) => [m.id, m]));
  assert.equal(byId.get(1).result.protocolVersion, '2025-03-26');
  assert.equal(byId.get(1).result.serverInfo.name, 'qa-browser-executor');
  assert.ok(Array.isArray(byId.get(2).result.tools));
  assert.deepEqual(byId.get(2).result.tools.map((t) => t.name).sort(), ['qa_artifact_record', 'qa_run_scenario']);
  assert.equal(byId.get(3).result.isError, true);
  assert.match(byId.get(3).result.content[0].text, /origin not allowed/);
  assert.equal(byId.get(4).result.isError, true);
  assert.match(byId.get(4).result.content[0].text, /unknown tool/);
  assert.equal(byId.get(5).result.isError, true);
  assert.match(byId.get(5).result.content[0].text, /allowMutations/);
  assert.equal(byId.get(6).error.code, -32601);
  const parseErrors = res.lines.filter((m) => m.error?.code === -32700);
  assert.equal(parseErrors.length, 1);
});

test('MCP tool call reports isError true when BrowserSession returns ok:false and redacts error', async () => {
  const failed = await handleCall(
    { name: 'qa_run_scenario', arguments: { scenario: [{ op: 'wait', ms: 0 }] } },
    {
      runScenarioRequest: async () => ({ ok: false, error: 'scenario failed password=secret' }),
    },
  );
  assert.equal(failed.isError, true);
  assert.match(failed.content[0].text, /scenario failed/);
  assert.doesNotMatch(failed.content[0].text, /secret/);
  assert.match(failed.content[0].text, /<redacted>/);
  const succeeded = await handleCall(
    { name: 'qa_run_scenario', arguments: { scenario: [{ op: 'wait', ms: 0 }] } },
    {
      runScenarioRequest: async () => ({ ok: true, error: null }),
    },
  );
  assert.equal(succeeded.isError, false);
});
