#!/bin/bash
set -euo pipefail
# Launch the pinned Claude CLI for the read-only Jira entry with a rendered settings template.
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd -P)"
cd "$ROOT" || exit 1
if [[ ! "$ROOT" =~ ^/[A-Za-z0-9_./+@:\ -]+$ || "$ROOT" == */ ]]; then
  echo "Error: framework root contains characters that cannot be rendered safely into Claude settings." >&2
  exit 1
fi
CLAUDE=""
for candidate in "$HOME/.local/bin/claude" /usr/local/bin/claude /opt/homebrew/bin/claude; do
  [[ -x "$candidate" ]] && { CLAUDE="$candidate"; break; }
done
if [[ -z "$CLAUDE" ]]; then
  echo "Error: Claude CLI not found in fixed candidate paths." >&2
  exit 1
fi
TEMPLATE="$(cat "$HERE/settings.json")" || exit 1
if [[ "$TEMPLATE" != *"__FRAMEWORK_ROOT__"* ]]; then
  echo "Error: Claude settings template is missing __FRAMEWORK_ROOT__." >&2
  exit 1
fi
SETTINGS_TMP="$(umask 077 && mktemp "${TMPDIR:-/tmp}/claude-jira-settings.XXXXXX")"
printf '%s' "${TEMPLATE//__FRAMEWORK_ROOT__/$ROOT}" > "$SETTINGS_TMP"
ARGS=()
SETTINGS_SEEN=0
replace_next=0
for arg in "$@"; do
  if [[ $replace_next -eq 1 ]]; then
    ARGS+=("$SETTINGS_TMP")
    replace_next=0
    SETTINGS_SEEN=1
    continue
  fi
  if [[ "$arg" == "--settings" ]]; then
    ARGS+=("$arg")
    replace_next=1
  else
    ARGS+=("$arg")
  fi
done
if [[ $replace_next -eq 1 ]]; then
  echo "Error: --settings requires a path." >&2
  exit 1
fi
if [[ $SETTINGS_SEEN -ne 1 ]]; then
  echo "Error: --settings is required." >&2
  exit 1
fi
cleanup() {
  status=$?
  trap - EXIT
  rm -f "$SETTINGS_TMP"
  exit "$status"
}
trap cleanup EXIT
"$CLAUDE" "${ARGS[@]}"
