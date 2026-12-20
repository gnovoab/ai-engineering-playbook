// Status-line segment summarizing native Claude Code background sessions.
// Uses the documented `claude agents --json` scripting interface; read-only.
import { execFileSync } from 'node:child_process';
import os from 'node:os';
import path from 'node:path';

const claudeBin = process.env.CC_CLAUDE_BIN || path.join(os.homedir(), '.local', 'bin', 'claude');
let rows;
try {
  const out = execFileSync(claudeBin, ['agents', '--json'], {
    encoding: 'utf8',
    timeout: 4500,
    stdio: ['ignore', 'pipe', 'ignore'],
  });
  rows = JSON.parse(out);
} catch {
  console.log('Agents: n/a');
  process.exit(0);
}
if (!Array.isArray(rows)) {
  console.log('Agents: n/a');
  process.exit(0);
}
const bg = rows.filter((r) => r && r.kind === 'background');
const terminal = new Set(['done', 'completed', 'failed', 'stopped', 'cancelled', 'error', 'killed']);
const isActive = (r) => !terminal.has(String(r.state || '').toLowerCase());
const active = bg.filter(isActive);
const finished = bg.length - active.length;
if (bg.length === 0) {
  console.log('Agents: 0');
} else if (active.length === 0) {
  console.log(`Agents: 0 active | ${finished} done`);
} else {
  const now = Date.now();
  const parts = active.map((r) => {
    const state = r.waitingFor ? 'needs-input' : String(r.state || r.status || 'working');
    const secs = Math.max(0, Math.round((now - (Number(r.startedAt) || now)) / 1000));
    const elapsed = secs >= 60 ? `${Math.floor(secs / 60)}m${secs % 60}s` : `${secs}s`;
    return `${r.name || 'agent'}:${state} ${elapsed}`;
  });
  console.log(`Agents: ${parts.join(', ')} | ${finished} done`);
}
