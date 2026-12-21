#!/usr/bin/env bash
# Claude Code status line: role/session, profile, model, workspace+branch, context, 5h/7d capacity
# with reset times, PR + CI aggregate (pass/fail/pending/none) for the branch (cached 120 s, read-only gh). Reads session JSON on stdin.
# Never prints prompts, credentials or file content; always exits 0.
IN="$(cat)"; j() { printf '%s' "$IN" | jq -r "$1" 2>/dev/null; }
SESSION="$(j '.session_name // "unnamed"')"; AGENT="$(j '.agent.name // empty')"; MODEL="$(j '.model.display_name // "?"')"
DIR="$(j '.workspace.current_dir // .cwd // empty')"; CTX="$(j '(.context_window.used_percentage // 0)|floor')"
H5="$(j '.rate_limits.five_hour.used_percentage // empty|floor')"; H5R="$(j '.rate_limits.five_hour.resets_at // empty')"
D7="$(j '.rate_limits.seven_day.used_percentage // empty|floor')"; D7R="$(j '.rate_limits.seven_day.resets_at // empty')"
PROFILE="$(cat "${CLAUDE_PROFILE_STATE:-$HOME/.claude/gnovoa-profile}" 2>/dev/null || echo claude-pro-eval)"
BR="$(git -C "$DIR" branch --show-current 2>/dev/null)"; WT="$(j '.workspace.git_worktree // empty')"
rt() { [ -n "$1" ] && date -u -r "$1" +%H:%MZ 2>/dev/null; }
PR=""
if [ -n "$BR" ] && [ -n "$DIR" ] && command -v gh >/dev/null 2>&1; then
  C="${TMPDIR:-/tmp}/claude-sl-$(printf '%s' "$DIR:$BR" | shasum | cut -c1-12)"
  if [ ! -f "$C" ] || [ $(( $(date +%s) - $(stat -f %m "$C" 2>/dev/null || echo 0) )) -gt 120 ]; then
    (cd "$DIR" && timeout 5 gh pr view --json number,state,statusCheckRollup --jq '"#\(.number) \(.state|ascii_downcase) ci:" + (((.statusCheckRollup // [])) as $c | if ($c|length)==0 then "none" elif any($c[]; (.conclusion // .state // "") | IN("FAILURE","ERROR","TIMED_OUT","CANCELLED","STARTUP_FAILURE","ACTION_REQUIRED")) then "fail" elif any($c[]; ((.status // "COMPLETED") != "COMPLETED") or ((.state // "") | IN("PENDING","EXPECTED"))) then "pending" else "pass" end)' 2>/dev/null) > "$C.t" && mv "$C.t" "$C" || : > "$C"
  fi
  PR="$(cat "$C" 2>/dev/null)"
fi
printf '\033[36m%s\033[0m%s | %s | %s | %s%s%s | ctx %s%% | 5h %s%%→%s 7d %s%%→%s\n' \
  "$SESSION" "${AGENT:+ @$AGENT}" "$PROFILE" "$MODEL" "$(basename "${DIR:-?}")" "${BR:+ ($BR)}" "${PR:+ PR $PR}" "$CTX" \
  "${H5:-?}" "$(rt "$H5R")" "${D7:-?}" "$(rt "$D7R")"
exit 0
