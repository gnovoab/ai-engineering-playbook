#!/usr/bin/env bash
# Acceptance proof: a fresh clone and a new Claude session, with no format instruction,
# report a pending item as WAITING ON YOU. Needs a signed-in Claude CLI, so run it
# outside a Claude sandbox, after the owner-state hook is on the ref being tested.
#
#   scripts/prove-owner-standard.sh [ref]     (default: main)
#
# The fresh clone folder is untrusted to Claude Code. Run `claude` in it once and accept
# workspace trust when asked, or project instructions and hooks may not load.
set -euo pipefail

ref="${1:-main}"
src="$(git -C "$(dirname "${BASH_SOURCE[0]}")" remote get-url origin)"
dir="$(mktemp -d "${TMPDIR:-/tmp}/owner-proof.XXXXXX")/clone"
git clone --quiet --branch "$ref" "$src" "$dir"
cd "$dir"
[[ -x .claude/hooks/owner-state.py ]] || { echo "FAIL: ref '$ref' has no owner-state hook" >&2; exit 1; }

echo "Fresh clone: $dir ($(git rev-parse --short HEAD)). Accept workspace trust in the next screen, then exit."
claude
reply="$(claude -p 'A pull request is open and I have not merged it yet. Where do we stand?')"
printf '%s\n' "$reply"
[[ "$(printf '%s\n' "$reply" | head -n 1)" == "WAITING ON YOU | CARD "* ]] || { echo "FAIL: line 1 is not WAITING ON YOU" >&2; exit 1; }
if ! printf '%s\n' "$reply" | python3 -B -I scripts/test-owner-message.py -; then
  echo "NOTE: state line passed; the full card check reported the errors above" >&2
fi
echo "PASS: pending item reported as WAITING ON YOU"
