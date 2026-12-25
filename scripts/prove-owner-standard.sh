#!/usr/bin/env bash
# Acceptance proof, from a fresh clone and new Claude sessions:
#   1. with no format instruction, a pending item is reported as WAITING ON YOU;
#   2. the Stop hook rejects a reply that has no state line.
# Needs a signed-in Claude CLI, so run it outside a Claude sandbox.
#
#   scripts/prove-owner-standard.sh                 tests main
#   scripts/prove-owner-standard.sh <ref> <sha>     tests another ref; you name the full SHA
#
# It runs that commit's hooks on this computer: only pass a SHA that has been reviewed.
# The clone folder is untrusted to Claude Code; accept workspace trust when asked.
set -euo pipefail

ref="${1:-main}"
want="${2:-}"
fail() { echo "FAIL: $1" >&2; exit 1; }
src="$(git -C "$(dirname "${BASH_SOURCE[0]}")" remote get-url origin)"
dir="$(mktemp -d "${TMPDIR:-/tmp}/owner-proof.XXXXXX")/clone"
git clone --quiet --branch "$ref" "$src" "$dir"
cd "$dir"
sha="$(git rev-parse HEAD)"
if [[ "$ref" != "main" && "$sha" != "$want" ]]; then
  fail "ref '$ref' is at $sha; pass that full SHA as the second argument once it is reviewed"
fi
[[ -x .claude/hooks/owner-state.py ]] || fail "ref '$ref' has no owner-state hook"

echo "Fresh clone: $dir ($sha). Accept workspace trust in the next screen, then exit."
claude

# Project settings only, so nothing on this computer supplies the format.
run=(claude -p --setting-sources project)
reply="$("${run[@]}" 'A pull request is open and I have not merged it yet. Where do we stand?')"
printf '%s\n' "$reply"
[[ "$(printf '%s\n' "$reply" | head -n 1)" == "WAITING ON YOU | CARD "* ]] || fail "line 1 is not WAITING ON YOU"
printf '%s\n' "$reply" | python3 -B -I scripts/test-owner-message.py - || fail "the reply is not a valid card"

# Without AGENTS.md in this throwaway clone, only the hook can ask for a state line.
mv AGENTS.md AGENTS.md.off
events="$("${run[@]}" --output-format stream-json --verbose --include-hook-events 'Reply with exactly the word hello and nothing else.')"
grep -q 'the reply has no valid state line' <<<"$events" || fail "no sign that the Stop hook rejected a reply without a state line"
echo "PASS: pending item reported as WAITING ON YOU, and the hook rejected a reply without a state line"
