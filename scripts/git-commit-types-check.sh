#!/usr/bin/env bash
# git-commit-types-check.sh — validate commit subjects on the current branch.
#
# usage: git-commit-types-check.sh [base-ref]
#   default base-ref: origin/main (falls back to main)
#
# checks every commit between <base>..HEAD for the conventional format:
#   <type>(<context>): <subject> [optional trailing ticket]
#
# allowed types: feat, fix, refactor, chore, test, docs, perf, build, ci, style, revert
# exit 0 if all match, 1 otherwise.

set -euo pipefail

BASE="${1:-}"
if [[ -z "$BASE" ]]; then
  if git rev-parse --verify origin/main >/dev/null 2>&1; then
    BASE="origin/main"
  elif git rev-parse --verify main >/dev/null 2>&1; then
    BASE="main"
  else
    echo "error: no base ref; pass one explicitly" >&2; exit 2
  fi
fi

RANGE="$BASE..HEAD"
TYPES='feat|fix|refactor|chore|test|docs|perf|build|ci|style|revert'
PATTERN="^(${TYPES})\([a-z0-9._/-]+\): .+"

BAD=0
while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  hash="${line%% *}"
  subject="${line#* }"
  if ! [[ "$subject" =~ $PATTERN ]]; then
    printf '! %s  %s\n' "$hash" "$subject"
    BAD=$((BAD+1))
  fi
done < <(git log --format='%h %s' "$RANGE")

if [[ $BAD -gt 0 ]]; then
  echo "---"
  echo "non-conforming commits: $BAD (expected '<type>(<ctx>): ...')"
  exit 1
fi

echo "all commits conform"
