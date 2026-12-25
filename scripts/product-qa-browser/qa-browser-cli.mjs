#!/usr/bin/env node
// CLI executor for the unreviewed Product QA browser POC. No runtime registration.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { EVIDENCE_DIR, redactText } from './qa-browser-core.mjs';
import { runScenarioRequest } from './lib/run-scenario.mjs';
import { collectArtifactRecord } from './lib/artifact-record.mjs';

function usage() {
  return [
    'Usage:',
    '  qa-browser-cli.mjs run --scenario <file|-> [--allow-mutations] [--spki-sha256 <base64>]',
    '  qa-browser-cli.mjs artifact --repo <path> [--container <name>]... [--save]',
  ].join('\n');
}

function parse(argv) {
  const [cmd, ...rest] = argv;
  const out = { cmd, containers: [] };
  for (let i = 0; i < rest.length; i += 1) {
    const a = rest[i];
    if (a === '--scenario') out.scenario = rest[++i];
    else if (a === '--allow-mutations') out.allowMutations = true;
    else if (a === '--spki-sha256') out.spkiSha256 = rest[++i];
    else if (a === '--repo') out.repo = rest[++i];
    else if (a === '--container') out.containers.push(rest[++i]);
    else if (a === '--save') out.save = true;
    else throw new Error(`unknown argument: ${a}`);
  }
  return out;
}

async function main() {
  const args = parse(process.argv.slice(2));
  if (args.cmd === 'run') {
    if (!args.scenario) throw new Error('--scenario <file|-> is required');
    const raw = args.scenario === '-' ? readFileSync(0, 'utf8') : readFileSync(args.scenario, 'utf8');
    if (raw.length > 256 * 1024) throw new Error('scenario file exceeds 256 KiB');
    let parsed;
    try { parsed = JSON.parse(raw); } catch { throw new Error('scenario file is not valid JSON'); }
    const steps = Array.isArray(parsed) ? parsed : parsed?.scenario;
    const payload = { scenario: steps };
    if (args.allowMutations) payload.allowMutations = true;
    if (args.spkiSha256 !== undefined) payload.spkiSha256 = args.spkiSha256;
    if (!Array.isArray(parsed) && parsed && typeof parsed === 'object') {
      const extra = Object.keys(parsed).filter((k) => k !== 'scenario');
      if (extra.length) throw new Error(`unknown scenario file keys: ${extra.join(', ')}`);
    }
    const record = await runScenarioRequest(payload);
    process.stdout.write(JSON.stringify(record, null, 2) + '\n');
    if (!record.ok) process.exitCode = 1;
    return;
  }
  if (args.cmd === 'artifact') {
    if (!args.repo) throw new Error('--repo <path> is required');
    const record = collectArtifactRecord({ repo: args.repo, containers: args.containers });
    if (args.save) {
      mkdirSync(EVIDENCE_DIR, { recursive: true, mode: 0o700 });
      const stamp = new Date().toISOString().replace(/[-:.TZ]/g, '');
      const out = path.join(EVIDENCE_DIR, `artifact-${stamp}.json`);
      writeFileSync(out, JSON.stringify(record, null, 2) + '\n', { mode: 0o600 });
      record.savedTo = out;
    }
    process.stdout.write(JSON.stringify(record, null, 2) + '\n');
    return;
  }
  throw new Error(usage());
}

main().catch((err) => {
  process.stderr.write(`qa-browser-cli: ${redactText(String(err?.message ?? err), 500)}\n`);
  process.exitCode = 1;
});
