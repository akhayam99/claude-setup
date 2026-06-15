#!/usr/bin/env bash
# git-diff-conventions-check.sh — static checks on the current diff vs base branch.
#
# usage: git-diff-conventions-check.sh [base-ref]
#   default base-ref: origin/main (falls back to main)
#
# does NOT run lint/typecheck/test. only pattern matches on the diff text to
# catch obvious regressions: console.log, TODO markers, .only in tests, etc.
# exit code 1 if any finding; 0 if clean.

set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

BASE="${1:-}"
if [[ -z "$BASE" ]]; then
  if git rev-parse --verify origin/main >/dev/null 2>&1; then
    BASE="origin/main"
  elif git rev-parse --verify main >/dev/null 2>&1; then
    BASE="main"
  else
    die "no base ref; pass one explicitly"
  fi
fi

DIFF="$(git diff "$BASE"...HEAD --unified=0 --no-color)"
[[ -n "$DIFF" ]] || { echo "diff empty vs $BASE"; exit 0; }

FINDINGS=0
report() {
  FINDINGS=$((FINDINGS+1))
  printf '! %s\n' "$1"
}

# changed files in the diff (added lines only)
ADDED_LINES="$(printf '%s\n' "$DIFF" | grep -E '^\+' | grep -vE '^\+\+\+' || true)"

# 1. leftover debug
if printf '%s\n' "$ADDED_LINES" | grep -qE 'console\.(log|debug)'; then
  report "console.log/debug added — remove before merge"
fi
if printf '%s\n' "$ADDED_LINES" | grep -qE '(^|[[:space:]])debugger([[:space:]]|;|$)'; then
  report "debugger statement added"
fi

# 2. test-only markers
if printf '%s\n' "$ADDED_LINES" | grep -qE '\b(describe|it|test)\.only\b'; then
  report ".only in tests — will skip other tests in CI"
fi
if printf '%s\n' "$ADDED_LINES" | grep -qE '\b(describe|it|test)\.skip\b'; then
  report ".skip in tests — intentional? otherwise remove"
fi

# 3. TODO/FIXME markers introduced by this branch
if printf '%s\n' "$ADDED_LINES" | grep -qiE '(TODO|FIXME|XXX)([: ]|$)'; then
  report "TODO/FIXME added — ensure it has an owner or ticket"
fi

# 4. hardcoded secrets (naive, covers common leaks)
if printf '%s\n' "$ADDED_LINES" | grep -qE 'ghp_[A-Za-z0-9]{20,}'; then
  report "GitHub token-like string added"
fi
if printf '%s\n' "$ADDED_LINES" | grep -qE 'sk-[A-Za-z0-9]{20,}'; then
  report "API key-like string (sk-…) added"
fi

# 5. commented-out code blocks (heuristic: 3+ consecutive // comment lines added)
if printf '%s\n' "$ADDED_LINES" | awk '/^\+[[:space:]]*\/\//{c++; if(c>=3){found=1; exit}} !/^\+[[:space:]]*\/\//{c=0} END{exit found?0:1}'; then
  report "large block of commented-out code added"
fi

if [[ $FINDINGS -eq 0 ]]; then
  echo "diff clean vs $BASE"
  exit 0
fi

echo "---"
echo "findings: $FINDINGS"
exit 1
