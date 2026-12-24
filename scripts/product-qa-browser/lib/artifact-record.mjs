// Read-only artifact record: running git SHA and container image digests.
// Uses fixed argument arrays (no shell). Never writes to the repository or containers.
import { execFileSync } from 'node:child_process';
import { realpathSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import path from 'node:path';

const CONTAINER_NAME_RE = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$/;

function defaultExec(cmd, args, opts = {}) {
  return execFileSync(cmd, args, {
    encoding: 'utf8',
    timeout: opts.timeout ?? 10_000,
    maxBuffer: 1024 * 1024,
    env: opts.env ?? process.env,
    stdio: ['ignore', 'pipe', 'pipe'],
  }).trim();
}

function sanitizedGitEnv() {
  const env = {
    PATH: process.env.PATH ?? '/usr/bin:/bin',
    HOME: process.env.HOME ?? '',
    LANG: 'C',
    LC_ALL: 'C',
    GIT_OPTIONAL_LOCKS: '0',
    GIT_TERMINAL_PROMPT: '0',
    GIT_PAGER: 'cat',
    GIT_CONFIG_NOSYSTEM: '1',
    GIT_CONFIG_GLOBAL: process.platform === 'win32' ? 'NUL' : '/dev/null',
  };
  return env;
}

function sanitizedDockerEnv(dockerHost) {
  const env = {
    PATH: process.env.PATH ?? '/usr/bin:/bin',
    LANG: 'C',
    LC_ALL: 'C',
  };
  if (process.env.HOME) env.HOME = process.env.HOME;
  if (process.env.TMPDIR) env.TMPDIR = process.env.TMPDIR;
  if (dockerHost) env.DOCKER_HOST = dockerHost;
  return env;
}

function resolveRepo(repo) {
  if (typeof repo !== 'string' || repo.length === 0 || repo.length > 4096 || /[\0\r\n]/.test(repo)) {
    throw new Error('repo must be a non-empty single-line path');
  }
  const real = realpathSync(repo);
  if (!statSync(real).isDirectory()) throw new Error('repo path is not a directory');
  return real;
}

export function collectArtifactRecord({
  repo,
  containers = [],
  dockerHost = process.env.QA_DOCKER_HOST || null,
  exec = defaultExec,
} = {}) {
  const repoReal = resolveRepo(repo);
  if (!Array.isArray(containers) || containers.length > 20) throw new Error('containers must be a list of at most 20 names');
  for (const name of containers) {
    if (typeof name !== 'string' || !CONTAINER_NAME_RE.test(name)) throw new Error(`invalid container name: ${String(name)}`);
  }
  const uniqueContainers = [...new Set(containers)];

  const gitEnv = sanitizedGitEnv();
  let head;
  try {
    head = exec('git', ['--no-optional-locks', '-C', repoReal, 'rev-parse', 'HEAD'], { timeout: 10_000, env: gitEnv });
  } catch {
    throw new Error('git HEAD unavailable for repository');
  }
  if (!/^[0-9a-f]{40,64}$/.test(head)) throw new Error('git HEAD returned an unexpected value');
  let dirty = null;
  try {
    dirty = exec('git', ['--no-optional-locks', '-C', repoReal, 'status', '--porcelain'], { timeout: 10_000, env: gitEnv }).length > 0;
  } catch {
    dirty = null;
  }

  const dockerEnv = sanitizedDockerEnv(dockerHost);
  const containerRecords = [];
  for (const name of uniqueContainers) {
    const rec = { name, status: null, imageRef: null, imageId: null, repoDigests: [] };
    try {
      const inspectArgs = ['inspect', '--format', '{{.Name}}\t{{.Config.Image}}\t{{.Image}}\t{{.State.Status}}', name];
      const line = exec('docker', dockerHost ? ['--host', dockerHost, ...inspectArgs] : inspectArgs, { timeout: 10_000, env: dockerEnv });
      const [rawName, imageRef, imageId, status] = line.split('\t');
      rec.name = String(rawName || name).replace(/^\//, '');
      rec.imageRef = imageRef || null;
      rec.imageId = imageId || null;
      rec.status = status || null;
      if (imageId) {
        try {
          const digests = exec('docker', dockerHost
            ? ['--host', dockerHost, 'image', 'inspect', '--format', '{{json .RepoDigests}}', imageId]
            : ['image', 'inspect', '--format', '{{json .RepoDigests}}', imageId], { timeout: 10_000, env: dockerEnv });
          const parsed = JSON.parse(digests || '[]');
          rec.repoDigests = Array.isArray(parsed) ? parsed.filter((d) => typeof d === 'string').slice(0, 20) : [];
        } catch {
          rec.repoDigests = [];
          rec.repoDigestsError = 'unavailable';
        }
      }
    } catch {
      rec.error = 'container unavailable';
    }
    containerRecords.push(rec);
  }

  const home = homedir();
  const safeRepoPath = repoReal.startsWith(home + path.sep) ? `~${repoReal.slice(home.length)}` : repoReal;
  return {
    schema: 'qa-artifact-record/v1',
    collectedAt: new Date().toISOString(),
    repo: { path: safeRepoPath, head, dirty },
    containers: containerRecords,
  };
}
