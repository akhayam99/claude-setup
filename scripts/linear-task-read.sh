#!/usr/bin/env bash
# linear-task-read.sh — fetch title + description + estimate of a linear issue.
#
# usage:
#   linear-task-read.sh <ISSUE-ID>                  → text output (title, estimate, description)
#   linear-task-read.sh --subtasks-mine <ISSUE-ID>  → JSON {parent, subtasks[]} if subtasks assigned to me exist, else text fallback
#
# setup (once):
#   security add-generic-password -s linear-cli -a "$USER" -w "<linear-personal-api-key>"
# generate key at: linear → settings → api → personal api keys
#
# fallback token file (if keychain not used): ~/.claude/secrets/linear.token (chmod 600)

set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

SUBTASKS_MINE=0
ID=""
for arg in "$@"; do
  case "$arg" in
    --subtasks-mine) SUBTASKS_MINE=1 ;;
    --*)             die "unknown flag: $arg" ;;
    *)               ID="$arg" ;;
  esac
done

[[ -n "$ID" ]] || die "usage: $(basename "$0") [--subtasks-mine] <ISSUE-ID>"

TOKEN="$(security find-generic-password -s linear-cli -a "$USER" -w 2>/dev/null || true)"
if [[ -z "$TOKEN" && -r "$HOME/.claude/secrets/linear.token" ]]; then
  TOKEN="$(tr -d '[:space:]' < "$HOME/.claude/secrets/linear.token")"
fi

if [[ -z "$TOKEN" ]]; then
  cat >&2 <<EOF
error: no linear token found.

setup via keychain (recommended):
  security add-generic-password -s linear-cli -a "\$USER" -w "<token>"

or file fallback:
  mkdir -p ~/.claude/secrets && chmod 700 ~/.claude/secrets
  echo "<token>" > ~/.claude/secrets/linear.token && chmod 600 ~/.claude/secrets/linear.token

get a personal api key at: linear → settings → api → personal api keys
EOF
  exit 1
fi

command -v jq >/dev/null || die "jq not found (brew install jq)"

# ── shared: fetch parent + children (+ viewer if filter needed) ──────────────
if [[ $SUBTASKS_MINE -eq 1 ]]; then
  QUERY='query($id: String!) {
    viewer { id }
    issue(id: $id) {
      identifier title description estimate
      children {
        nodes {
          identifier title description
          assignee { id }
        }
      }
    }
  }'
else
  QUERY='query($id: String!) { issue(id: $id) { title description estimate } }'
fi

PAYLOAD="$(jq -n --arg q "$QUERY" --arg id "$ID" '{query:$q, variables:{id:$id}}')"

RESP="$(curl -sS -X POST https://api.linear.app/graphql \
  -H "Authorization: $TOKEN" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD")" || die "api call failed"

if echo "$RESP" | jq -e '.errors' >/dev/null 2>&1; then
  echo "$RESP" | jq -r '.errors[].message' >&2
  exit 1
fi

ISSUE="$(echo "$RESP" | jq -r '.data.issue')"
[[ "$ISSUE" == "null" || -z "$ISSUE" ]] && die "issue not found: $ID"

# ── --subtasks-mine branch ────────────────────────────────────────────────────
if [[ $SUBTASKS_MINE -eq 1 ]]; then
  VIEWER_ID="$(echo "$RESP" | jq -r '.data.viewer.id')"

  MINE_JSON="$(echo "$RESP" | jq --arg me "$VIEWER_ID" '
    .data.issue as $p |
    [ $p.children.nodes[] | select(.assignee.id == $me) ] as $mine |
    {
      parent: { id: $p.identifier, title: $p.title, description: ($p.description // "") },
      subtasks: [ $mine[] | { id: .identifier, title: .title, description: (.description // "") } ]
    }
  ')"

  COUNT="$(echo "$MINE_JSON" | jq '.subtasks | length')"

  if [[ "$COUNT" -gt 0 ]]; then
    echo "$MINE_JSON"
    exit 0
  fi
  # no subtasks assigned to me → fall through to text output for the parent itself
fi

# ── default: text output ──────────────────────────────────────────────────────
TITLE="$(echo "$RESP" | jq -r '.data.issue.title')"
DESC="$(echo "$RESP" | jq -r '.data.issue.description // ""')"
ESTIMATE="$(echo "$RESP" | jq -r '.data.issue.estimate // "unset"')"

printf '# %s\n\nEstimate: %s\n\n%s\n' "$TITLE" "$ESTIMATE" "$DESC"
