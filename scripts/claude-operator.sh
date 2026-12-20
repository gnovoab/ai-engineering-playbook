#!/usr/bin/env bash
# Operator launcher for named Claude Code sessions. Merges the validated framework settings with
# an operator overlay (status line, notification hook, Accept Edits + sandbox auto-allow, and
# narrowly scoped read-only GitHub query rules; defect #229 Claude-runtime resolution), writes it
# 0600 to a temp file, validates security invariants, and starts the named session from the
# framework root. Usage:
#   scripts/claude-operator.sh [--dry-run] TOOLING|FRAMEWORK
# TOOLING   -> platform-operator (global runtime role; not a coordinator)
# FRAMEWORK -> project-coordinator; refused while .claude/activation != coordinator=enabled.
# Nothing here changes credentials, plans, billing or activation.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
JQ=""
for candidate in /usr/bin/jq /usr/local/bin/jq /opt/homebrew/bin/jq; do
  [[ -x "$candidate" ]] && { JQ="$candidate"; break; }
done
[[ -n "$JQ" ]] || { echo "Error: jq not found in fixed binary allowlist." >&2; exit 1; }
DRY=0
NAME=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      [[ $DRY -eq 0 ]] || { echo "Error: duplicate --dry-run." >&2; exit 1; }
      DRY=1; shift ;;
    TOOLING|FRAMEWORK)
      [[ -z "$NAME" ]] || { echo "Error: role already given." >&2; exit 1; }
      NAME="$1"; shift ;;
    *) echo "Usage: $0 [--dry-run] TOOLING|FRAMEWORK" >&2; exit 1 ;;
  esac
done
[[ -n "$NAME" ]] || { echo "Usage: $0 [--dry-run] TOOLING|FRAMEWORK" >&2; exit 1; }
case "$NAME" in
  TOOLING) AGENT=platform-operator ;;
  FRAMEWORK)
    AGENT=project-coordinator
    [[ "$(cat "$ROOT/.claude/activation" 2>/dev/null)" == "coordinator=enabled" ]] || { echo "Error: coordinator activation is disabled (.claude/activation); not launching FRAMEWORK." >&2; exit 1; } ;;
esac

OVERLAY="$("$JQ" -n --arg sl "$ROOT/scripts/claude-statusline.sh" --arg nt "$ROOT/scripts/claude-notify.sh" \
  '{
    statusLine:{type:"command",command:$sl,refreshInterval:60},
    hooks:{Notification:[{matcher:"permission_prompt|elicitation_dialog|idle_prompt",hooks:[{type:"command",command:$nt,timeout:10}]}]},
    permissions:{
      defaultMode:"acceptEdits",
      allow:[
        "Bash(gh pr view:*)",
        "Bash(gh pr list:*)",
        "Bash(gh pr diff:*)",
        "Bash(gh pr checks:*)",
        "Bash(gh issue view:*)",
        "Bash(gh issue list:*)",
        "Bash(gh run view:*)",
        "Bash(gh repo view:*)"
      ]
    },
    sandbox:{autoAllowBashIfSandboxed:true}
  }')"

BASE_JSON="$("$ROOT/scripts/claude-settings.sh" "$ROOT")"
TMP="$(mktemp "${TMPDIR:-/tmp}/claude-op-settings.XXXXXX")"
chmod 600 "$TMP"
trap 'rm -f "$TMP"' EXIT

printf '%s' "$BASE_JSON" | "$JQ" --argjson o "$OVERLAY" '
  .permissions = ((.permissions // {}) + $o.permissions)
  | .sandbox = ((.sandbox // {}) + $o.sandbox)
  | .statusLine = $o.statusLine
  | .hooks = ((.hooks // {}) + $o.hooks)
' > "$TMP"

# Security invariants: canonical deny/network/filesystem/sandbox/model/env/hooks preserved;
# only Accept Edits, sandbox auto-allow and the exact narrow read-only GitHub allowlist added.
if ! "$JQ" -e --argjson b "$BASE_JSON" --arg sl "$ROOT/scripts/claude-statusline.sh" '
  . as $m
  | .model == "sonnet"
    and .env == {"CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH":"1"}
    and .permissions.disableBypassPermissionsMode == "disable"
    and .permissions.defaultMode == "acceptEdits"
    and .permissions.deny == $b.permissions.deny
    and (.permissions.deny | type == "array" and length >= 20)
    and (.permissions.deny | index("Agent(general-purpose)") != null)
    and (.permissions.deny | index("Agent(Explore)") != null)
    and (.permissions.deny | index("Agent(Plan)") != null)
    and (.permissions.deny | index("Bash(gh pr merge:*)") != null)
    and (.permissions.deny | index("Bash(git push --force:*)") != null)
    and (.permissions.deny | index("Bash(git push -f:*)") != null)
    and (.permissions.deny | index("Bash(git push origin main:*)") != null)
    and (.permissions.deny | index("Bash(git push origin +main:*)") != null)
    and (.permissions.deny | index("Bash(gh api -X PUT:*)") != null)
    and (.permissions.deny | index("Bash(gh api --method PUT:*)") != null)
    and (.permissions.deny | index("Read(**/.env)") != null)
    and (.permissions.deny | index("Read(**/*.pem)") != null)
    and (.permissions.deny | index("Read(**/*.key)") != null)
    and (.permissions.deny | index("Read(**/credentials.json)") != null)
    and .sandbox.enabled == true
    and .sandbox.failIfUnavailable == true
    and .sandbox.allowUnsandboxedCommands == false
    and .sandbox.enableWeakerNetworkIsolation == true
    and .sandbox.autoAllowBashIfSandboxed == true
    and .sandbox.network == {"allowedDomains":["github.com","api.github.com"]}
    and .sandbox.filesystem == $b.sandbox.filesystem
    and (.sandbox.filesystem.denyWrite | length >= 3)
    and (.sandbox.filesystem.denyRead | length >= 10)
    and .statusLine.type == "command"
    and .statusLine.command == $sl
    and .hooks.Notification != null
    and ((.enabledPlugins // null) == null)
    and (.permissions.allow | type == "array")
    and (.permissions.allow | length == 8)
    and ([.permissions.allow[] | test("^Bash\\(gh (pr view|pr list|pr diff|pr checks|issue view|issue list|run view|repo view):\\*\\)$")] | all)
' "$TMP" >/dev/null; then
  echo "Error: merged operator settings failed security validation; refusing to launch." >&2
  exit 1
fi
if ! "$JQ" -e --argjson b "$BASE_JSON" '
  . as $m
  | (($b.hooks // {}) | keys) as $hk
  | [$hk[] | select(. != "Notification") | . as $k | ($b.hooks[$k] == $m.hooks[$k])] | all
' "$TMP" >/dev/null; then
  echo "Error: operator merge did not preserve base hooks; refusing to launch." >&2
  exit 1
fi

if [[ $DRY -eq 1 ]]; then
  "$JQ" -c '{model,default_mode:.permissions.defaultMode,allow_count:(.permissions.allow|length),auto_allow:.sandbox.autoAllowBashIfSandboxed,statusLine:.statusLine.command,hooks:(.hooks|keys),deny_count:(.permissions.deny|length)}' "$TMP"
  echo "would run: claude --agent $AGENT --name $NAME --settings <tmp> --add-dir $ROOT"
  exit 0
fi

CLAUDE_BIN="$HOME/.local/bin/claude"
[[ -x "$CLAUDE_BIN" ]] || { echo "Error: Claude CLI not found at $CLAUDE_BIN." >&2; exit 1; }
cd "$ROOT"
printf '\033]0;%s (Claude)\007' "$NAME"
"$CLAUDE_BIN" --agent "$AGENT" --name "$NAME" --settings "$TMP" --add-dir "$ROOT"
