#!/usr/bin/env bash
# linear-estimate-set.sh — set the estimate field of a linear issue.
#
# usage: linear-estimate-set.sh <ISSUE-ID> <points>
#   e.g. linear-estimate-set.sh PROJ-123 2
#
# auth: same as linear-task-read.sh (keychain `linear-cli` or ~/.claude/secrets/linear.token).

set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

[[ $# -eq 2 ]] || die "usage: $(basename "$0") <ISSUE-ID> <points>"

ID="$1"
POINTS="$2"

[[ "$POINTS" =~ ^[0-9]+$ ]] || die "points must be a non-negative integer"

TOKEN="$(security find-generic-password -s linear-cli -a "$USER" -w 2>/dev/null || true)"
if [[ -z "$TOKEN" && -r "$HOME/.claude/secrets/linear.token" ]]; then
  TOKEN="$(tr -d '[:space:]' < "$HOME/.claude/secrets/linear.token")"
fi
[[ -z "$TOKEN" ]] && die "no linear token found (see linear-task.sh header)"

command -v jq >/dev/null || die "jq not found (brew install jq)"

MUTATION='mutation($id: String!, $estimate: Int!) { issueUpdate(id: $id, input: { estimate: $estimate }) { success issue { identifier estimate } } }'
PAYLOAD="$(jq -n --arg q "$MUTATION" --arg id "$ID" --argjson e "$POINTS" '{query:$q, variables:{id:$id, estimate:$e}}')"

RESP="$(curl -sS -X POST https://api.linear.app/graphql \
  -H "Authorization: $TOKEN" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD")" || die "api call failed"

if echo "$RESP" | jq -e '.errors' >/dev/null 2>&1; then
  echo "$RESP" | jq -r '.errors[].message' >&2
  exit 1
fi

SUCCESS="$(echo "$RESP" | jq -r '.data.issueUpdate.success // false')"
[[ "$SUCCESS" == "true" ]] || die "update failed: $(echo "$RESP" | jq -c .)"

echo "$RESP" | jq -r '.data.issueUpdate.issue | "updated: \(.identifier) estimate=\(.estimate)"'
