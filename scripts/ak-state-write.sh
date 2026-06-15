#!/usr/bin/env bash
# ak-state-write.sh — atomic JSON state write for ak-go sub-agents.
#
# usage: echo '<json>' | ak-state-write.sh <state-file-path>
#   e.g. echo "$STATE_JSON" | ~/.claude/scripts/ak-state-write.sh ~/.claude/.ak-state/proj-123.json
#
# what it does:
#   1. reads JSON from stdin
#   2. validates with jq (fail-fast on malformed input)
#   3. writes atomically: .tmp → mv

set -euo pipefail

die()  { echo "error: $*" >&2; exit 1; }

[[ $# -eq 1 ]] || die "usage: $(basename "$0") <state-file-path>"

STATE_PATH="$1"
TMP_PATH="${STATE_PATH}.tmp"

# read stdin
JSON="$(cat)"
[[ -n "$JSON" ]] || die "empty input"

# validate
echo "$JSON" | jq . >/dev/null || die "invalid JSON"

# ensure dir exists
mkdir -p "$(dirname "$STATE_PATH")"

# atomic write
echo "$JSON" > "$TMP_PATH"
mv "$TMP_PATH" "$STATE_PATH"

echo "state written: $STATE_PATH"
