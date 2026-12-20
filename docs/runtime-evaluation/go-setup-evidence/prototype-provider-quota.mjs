// Provider quota + reset-time segment for the eval status line.
// Reads the active provider env only; never prints or persists credentials.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const stateDir = path.join(ROOT, '.state');
fs.mkdirSync(stateDir, { recursive: true });

const baseUrl = process.env.ANTHROPIC_BASE_URL || '';
const token = process.env.ANTHROPIC_AUTH_TOKEN || '';
let kind = 'none';
if (token.startsWith('sk-or-') || baseUrl.includes('openrouter.ai')) kind = 'openrouter-free';
else if (token && baseUrl.includes('opencode.ai')) kind = 'opencode-go';
if (kind === 'none') {
  console.log('');
  process.exit(0);
}

const TTL_MS = 30000;
const STALE_MS = 10 * 60 * 1000;
const cacheFile = path.join(stateDir, `quota-${kind}.json`);
let cached = null;
try {
  cached = JSON.parse(fs.readFileSync(cacheFile, 'utf8'));
  if (cached && cached.kind === kind && Date.now() - cached.ts < TTL_MS && typeof cached.text === 'string') {
    console.log(cached.text);
    process.exit(0);
  }
} catch {}

function fmtDuration(iso) {
  const delta = Date.parse(iso) - Date.now();
  if (!Number.isFinite(delta)) return '?';
  if (delta <= 0) return 'now';
  const mins = Math.floor(delta / 60000);
  const d = Math.floor(mins / 1440);
  const h = Math.floor((mins % 1440) / 60);
  const m = mins % 60;
  if (d > 0) return `${d}d${h}h`;
  if (h > 0) return `${h}h${m}m`;
  return `${m}m`;
}

async function getJson(url) {
  const res = await fetch(url, {
    headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' },
    signal: AbortSignal.timeout(3500),
  });
  if (!res.ok) throw new Error(`http ${res.status}`);
  return res.json();
}

function pct(window) {
  if (!window || typeof window.percent !== 'number') return null;
  return window.status === 'rate-limited' ? 100 : window.percent;
}

async function renderOpenCodeGo() {
  const data = await getJson('https://opencode.ai/zen/go/v1/usage');
  const u = data && data.usage;
  if (!u) throw new Error('invalid response');
  const parts = [];
  for (const [key, label] of [['rolling', '5h'], ['weekly', 'wk'], ['monthly', 'mo']]) {
    const w = u[key];
    const p = pct(w);
    if (p === null || typeof w.resetsAt !== 'string') throw new Error('invalid window');
    parts.push(`${label} ${p}% \u21bb${fmtDuration(w.resetsAt)}`);
  }
  return `Go ${parts.join(' | ')}`;
}

async function renderOpenRouterFree() {
  const data = await getJson('https://openrouter.ai/api/v1/key');
  const info = data && data.data && data.data.free_model_daily_requests;
  if (!info || typeof info.remaining !== 'number' || typeof info.limit !== 'number') {
    return 'OR free: daily quota n/a';
  }
  return `OR free: ${info.remaining}/${info.limit} req left today`;
}

try {
  const text = kind === 'opencode-go' ? await renderOpenCodeGo() : await renderOpenRouterFree();
  fs.writeFileSync(cacheFile, JSON.stringify({ kind, ts: Date.now(), text }), { mode: 0o600 });
  console.log(text);
} catch {
  if (cached && cached.kind === kind && typeof cached.text === 'string' && Date.now() - cached.ts < STALE_MS) {
    console.log(`~ ${cached.text}`);
  } else {
    console.log(kind === 'opencode-go' ? 'Go quota n/a' : 'OR free quota n/a');
  }
}
