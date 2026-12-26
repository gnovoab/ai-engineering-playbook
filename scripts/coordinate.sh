#!/usr/bin/env bash
# Thin, tool-agnostic preflight launcher for the parent-only project-coordinator role.
# Read-only with respect to GitHub (`gh auth status` and `gh pr list` only). No secrets.

set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/coordinate.sh <project> [--cli <opencode|claude|codex|grok|agent|print>]

Starts a top-level project-coordinator session after running read-only preflight checks:
  1. Verifies the framework workspace root, `gh auth status`, and `projects/<project>/`
     (skipped when <project> is `workspace`).
  2. Prints open PRs and their full head SHAs for the target repo (`gh pr list`, read-only).
  3. Launches the selected (or auto-detected) AI CLI with a fixed bootstrap prompt,
     or prints the prompt with a clear message if no supported AI CLI is installed.

Options:
  --cli <tool>   Override CLI detection (or set COORDINATE_CLI env var).
                 Supported: opencode, claude, codex, grok, agent, print.
                 `claude` starts the native project-coordinator shim with the
                 framework settings and agents attached (see adapters/claude/).
  -h, --help     Show this help message.
EOF
}

if [[ $# -lt 1 ]]; then
  usage >&2
  exit 1
fi

PROJECT=""
CLI="${COORDINATE_CLI:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --cli)
      if [[ $# -lt 2 ]]; then
        echo "Error: --cli requires a value." >&2
        exit 1
      fi
      CLI="$2"
      shift 2
      ;;
    -*)
      echo "Error: unknown option '$1'." >&2
      usage >&2
      exit 1
      ;;
    *)
      if [[ -n "$PROJECT" ]]; then
        echo "Error: unexpected extra argument '$1'." >&2
        usage >&2
        exit 1
      fi
      PROJECT="$1"
      shift
      ;;
  esac
done

if [[ -z "$PROJECT" ]]; then
  echo "Error: <project> is required (use 'workspace' for framework work)." >&2
  usage >&2
  exit 1
fi

if [[ ! "$PROJECT" =~ ^[A-Za-z0-9._-]+$ || "$PROJECT" == "." || "$PROJECT" == ".." ]]; then
  echo "Error: invalid project name '$PROJECT'." >&2
  exit 1
fi

# (a) Verify workspace root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ ! -f "$ROOT_DIR/AGENTS.md" || ! -f "$ROOT_DIR/agents/meta/project-coordinator.md" ]]; then
  echo "Error: workspace root not found at '$ROOT_DIR' (missing AGENTS.md or agents/meta/project-coordinator.md)." >&2
  exit 1
fi

cd "$ROOT_DIR"

# (a) Verify gh CLI and authentication (read-only)
if ! command -v gh >/dev/null 2>&1; then
  echo "Error: GitHub CLI ('gh') is not installed or not on PATH." >&2
  exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  echo "Error: GitHub CLI is not authenticated. Run 'gh auth login' first." >&2
  exit 1
fi

# (a) Verify projects/<project>/ exists unless <project> is 'workspace'
if [[ "$PROJECT" == "workspace" ]]; then
  TARGET_DIR="$ROOT_DIR"
else
  TARGET_DIR="$ROOT_DIR/projects/$PROJECT"
  if [[ ! -d "$TARGET_DIR" ]]; then
    echo "Error: project directory '$TARGET_DIR' does not exist." >&2
    exit 1
  fi
  "$SCRIPT_DIR/validate-project.sh" "$TARGET_DIR"
fi

echo "==> Workspace root: $ROOT_DIR"
echo "==> Target project: $PROJECT ($TARGET_DIR)"
echo "==> GitHub auth:    OK"
echo

# (b) Print read-only gh pr list with head SHAs for the project repo
echo "==> Open PRs (read-only):"
if git -C "$TARGET_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
  && git -C "$TARGET_DIR" remote get-url origin >/dev/null 2>&1; then
  PR_OUTPUT="$(
    cd "$TARGET_DIR" && gh pr list --state open \
      --json number,title,headRefName,headRefOid,isDraft,url \
      --template '{{if eq (len .) 0}}  (no open PRs){{"\n"}}{{else}}{{range .}}  #{{.number}} {{if .isDraft}}[DRAFT] {{end}}{{.title}}
    branch:   {{.headRefName}}
    head SHA: {{.headRefOid}}
    url:      {{.url}}
{{end}}{{end}}'
  )" || PR_OUTPUT="  (unable to query open PRs for $TARGET_DIR)"
  printf '%s\n' "$PR_OUTPUT"
else
  echo "  (no git repository with an 'origin' remote found in $TARGET_DIR)"
fi
echo

# (c) Fixed bootstrap prompt for the top-level project-coordinator session
BOOTSTRAP_PROMPT="$(cat <<EOF
You are starting a top-level, parent-only Project Coordinator session for project '${PROJECT}' from workspace root '${ROOT_DIR}'.

Read AGENTS.md and agents/meta/project-coordinator.md in full and operate ONLY as project-coordinator.
- Never edit application code, tests, specs, ADRs, OpenAPI contracts, UI specs, or CI workflows.
- Never commit, push, create/delete branches, open/retarget/merge PRs, or self-approve.
- Never run gh mutations on gnovoab/ai-task-board directly; delegate all board reads and writes to task-coordinator.
- Pause at every human gate listed in agents/meta/project-coordinator.md.

Turn-1 action:
1. Ask task-coordinator for the '${PROJECT}' board status (In Progress, Blocked, and top Todo items).
2. Derive open PR check and SHA-bound approval state (read-only) from the open PR list printed by the launcher or from a designated shell-capable session; project-coordinator has no shell and does not run gh directly.
3. Present one concise "Status + Next Recommended Action" briefing to the code owner.
EOF
)"

# OpenCode bootstrap runs under the Software Factory read-only Coordinator restriction:
# no engineering/review dispatch and no task-coordinator delegation.
OPENCODE_BOOTSTRAP_PROMPT="$(cat <<EOF
You are starting a top-level, parent-only Project Coordinator session for project '${PROJECT}' from workspace root '${ROOT_DIR}'.

Read workflows/software-factory.md and follow it. The bootstrap restriction in .opencode/agents/project-coordinator.md applies: you are read-only.
- Do not implement, write records, pick up work, or dispatch engineering or review specialists.
- Never delegate to task-coordinator or use the previous operating model's task board.
- Your only authorised delegation is @requirements to the requirements subagent: pass the owner's whole message word for word and return its reply unaltered.
- Pause at every human decision reserved to the Business Owner.

Turn-1 action:
1. Read stations/requirements/output/progress.md and decisions.md when present and report where things stand from the records.
2. If the owner submitted a requirement, delegate it to requirements as instructed.
EOF
)"

# Resolve AI CLI (tool-agnostic)
if [[ -z "$CLI" ]]; then
  for candidate in opencode claude codex grok agent; do
    if command -v "$candidate" >/dev/null 2>&1; then
      CLI="$candidate"
      break
    fi
  done
fi

if [[ "$CLI" == "print" ]]; then
  echo "==> Bootstrap prompt (paste into your AI session):"
  echo "----------------------------------------------------------------"
  printf '%s\n' "$BOOTSTRAP_PROMPT"
  echo "----------------------------------------------------------------"
  exit 0
fi

if [[ -z "$CLI" ]]; then
  echo "No supported AI CLI found on PATH (checked: opencode, claude, codex, grok, agent)." >&2
  echo "Install one of those CLIs, set COORDINATE_CLI=<tool>, or paste the bootstrap prompt below into your IDE chat:" >&2
  echo
  echo "----------------------------------------------------------------"
  printf '%s\n' "$BOOTSTRAP_PROMPT"
  echo "----------------------------------------------------------------"
  exit 0
fi

case "$CLI" in
  opencode|claude|codex|grok|agent|print)
    ;;
  *)
    echo "Error: unsupported CLI '$CLI'. Supported values: opencode, claude, codex, grok, agent, print." >&2
    exit 1
    ;;
esac

if ! command -v "$CLI" >/dev/null 2>&1; then
  echo "Error: requested AI CLI '$CLI' is not installed or not on PATH." >&2
  echo "Install '$CLI', pass --cli print, or paste the bootstrap prompt below into your IDE chat:" >&2
  echo
  echo "----------------------------------------------------------------"
  printf '%s\n' "$BOOTSTRAP_PROMPT"
  echo "----------------------------------------------------------------"
  exit 1
fi

# Keep the main checkout current before the session reads it. Never blocks a launch:
# sync-main.sh only fast-forwards and prints a warning when it cannot.
"$SCRIPT_DIR/sync-main.sh" || true

if [[ "$CLI" == "claude" ]]; then
  if [[ -z "${HOME:-}" || ! -f "${HOME}/.claude/settings.json" ]]; then
    echo "Error: installed Claude machine-wide overlay is missing (~/.claude/settings.json); refusing to launch." >&2
    exit 1
  fi
  if [[ ! -f "$SCRIPT_DIR/validate-claude-machine-settings.py" ]] || ! command -v python3 >/dev/null 2>&1; then
    echo "Error: Claude machine-settings validator or python3 is missing; refusing to launch." >&2
    exit 1
  fi
  if ! python3 -B -I "$SCRIPT_DIR/validate-claude-machine-settings.py" --installed "${HOME}/.claude/settings.json" "$ROOT_DIR" >/dev/null 2>&1; then
    echo "Error: installed Claude machine-wide overlay failed validation; refusing to launch." >&2
    exit 1
  fi
fi

echo "==> Launching '$CLI' as project-coordinator for '$PROJECT'..."
case "$CLI" in
  opencode)
    # The full-screen TUI has no `--agent` flag; `opencode mini` is the
    # interactive entry point that accepts both --agent and --prompt.
    exec opencode mini --agent project-coordinator --prompt "$OPENCODE_BOOTSTRAP_PROMPT"
    ;;
  claude)
    # Runs from the framework root like every other CLI here, so shim pointers resolve.
    # Settings and agents travel with the launch because sessions started inside a nested
    # projects/* repository do not read the framework settings or discover its agents.
    # --agent selects the shim; no generic Claude session may act as coordinator.
    CLAUDE_SETTINGS="$(umask 077 && mktemp "${TMPDIR:-/tmp}/claude-settings.XXXXXX")"
    trap 'rm -f "$CLAUDE_SETTINGS"' EXIT
    "$SCRIPT_DIR/claude-settings.sh" "$ROOT_DIR" > "$CLAUDE_SETTINGS"
    claude --name "coordinator: ${PROJECT}" --agent project-coordinator --settings "$CLAUDE_SETTINGS" --add-dir="$ROOT_DIR" -- "$BOOTSTRAP_PROMPT"
    exit $?
    ;;
  codex)
    exec codex "$BOOTSTRAP_PROMPT"
    ;;
  grok)
    exec grok "$BOOTSTRAP_PROMPT"
    ;;
  agent)
    exec agent "$BOOTSTRAP_PROMPT"
    ;;
  *)
    echo "Error: unsupported CLI '$CLI'. Supported values: opencode, claude, codex, grok, agent, print." >&2
    exit 1
    ;;
esac
