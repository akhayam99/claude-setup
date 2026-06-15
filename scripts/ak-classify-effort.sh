#!/usr/bin/env bash
# ak-classify-effort.sh — classify a linear ticket as low/high effort without LLM.
#
# usage: ak-classify-effort.sh <ISSUE-ID>
#   e.g. ak-classify-effort.sh PROJ-123
#
# output: exactly one line on stdout:
#   "effort: low"     → haiku/sonnet task
#   "effort: high"    → opus task
#   "effort: medium"  → ambiguous, let user decide
#
# heuristic:
#   low  = estimate 1-2 AND title keyword ∈ (fix, chore, docs, typo, rename, update, bump)
#   high = estimate 5+  OR  title keyword ∈ (feat, feature, refactor, migrate, redesign, arch)
#         OR description length > 800 chars (long description → complex)
#   medium = everything else
#
# note: reads ticket via linear-task-read.sh. requires linear token in keychain or ~/.claude/secrets/linear.token.

set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

[[ $# -eq 1 ]] || die "usage: $(basename "$0") <ISSUE-ID>"

ISSUE_ID="$1"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# fetch ticket text
TICKET_TEXT="$("$SCRIPT_DIR/linear-task-read.sh" "$ISSUE_ID" 2>/dev/null)" \
  || die "could not fetch ticket $ISSUE_ID — check linear token"

# extract fields from ticket output format: "# Title\n\nEstimate: N\n\nDescription..."
TITLE="$(echo "$TICKET_TEXT" | head -1 | sed 's/^# //')"
ESTIMATE_LINE="$(echo "$TICKET_TEXT" | grep '^Estimate:' | head -1 || echo '')"
ESTIMATE="$(echo "$ESTIMATE_LINE" | sed 's/^Estimate: //' | tr -d '[:space:]')"
# everything after the estimate line is description
DESCRIPTION="$(echo "$TICKET_TEXT" | tail -n +4)"
DESC_LEN="${#DESCRIPTION}"

TITLE_LC="$(echo "$TITLE" | tr '[:upper:]' '[:lower:]')"

# keyword sets
LOW_KEYWORDS='fix|bug|chore|docs|doc|typo|rename|update|bump|reword|cleanup|hotfix|patch'
HIGH_KEYWORDS='feat|feature|refactor|migrate|migration|redesign|arch|architecture|new|implement|create|build'

# ── classification ────────────────────────────────────────────────────────────

# force high if description is long
if [[ "$DESC_LEN" -gt 800 ]]; then
  echo "effort: high"
  exit 0
fi

# numeric estimate: unset treated as unknown (medium fallback)
if [[ "$ESTIMATE" =~ ^[0-9]+$ ]]; then
  if [[ "$ESTIMATE" -ge 5 ]]; then
    echo "effort: high"
    exit 0
  fi
  if [[ "$ESTIMATE" -le 2 ]]; then
    # low estimate — still check title keywords to confirm
    if echo "$TITLE_LC" | grep -qE "($HIGH_KEYWORDS)"; then
      # low estimate but high-complexity keyword → medium
      echo "effort: medium"
      exit 0
    fi
    echo "effort: low"
    exit 0
  fi
  # estimate 3-4: check title keywords
fi

# title keyword matching (no estimate or estimate 3-4)
if echo "$TITLE_LC" | grep -qE "($HIGH_KEYWORDS)"; then
  echo "effort: high"
  exit 0
fi

if echo "$TITLE_LC" | grep -qE "($LOW_KEYWORDS)"; then
  echo "effort: low"
  exit 0
fi

echo "effort: medium"
exit 0
