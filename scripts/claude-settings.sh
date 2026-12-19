#!/usr/bin/env bash
# Prints .claude/settings.json for one framework root, replacing __FRAMEWORK_ROOT__ with the
# absolute root so path rules anchor at the framework (`Edit(//<root>/...)`) even when the file
# is loaded with `--settings` from a temporary directory. Refuses roots that could corrupt JSON.
set -euo pipefail

ROOT="${1:-}"
SAFE_ROOT='^/[A-Za-z0-9_./+@: -]+$'
if [[ -z "$ROOT" || ! "$ROOT" =~ $SAFE_ROOT || "$ROOT" == */ ]]; then
  echo "Error: framework root must be an absolute path without quotes, backslashes, '&', or control characters." >&2
  exit 1
fi
TEMPLATE="$(cat "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../.claude/settings.json")"
printf '%s\n' "${TEMPLATE//__FRAMEWORK_ROOT__/$ROOT}"
