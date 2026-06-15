#!/usr/bin/env bash
# git-push-verify.sh — push with hooks enabled; return a one-line result.
#
# usage: git-push-verify.sh [git push args...]
#   e.g. git-push-verify.sh -u origin HEAD
#        git-push-verify.sh --force-with-lease
#
# behavior:
#   - runs `git push "$@"` with all hooks enabled (no --no-verify)
#   - redirects stdout+stderr (knip, typecheck, lint, test, prettier, etc.)
#     to /tmp/ak-push-<branch>-<timestamp>.log
#   - prints exactly one line on stdout:
#       "push ok"                     → exit 0
#       "push failed: <logfile>"      → exit 1
#
# the agent should read ONLY that one line. The user opens the logfile
# manually if they want the full output.

set -uo pipefail

BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
TS="$(date +%Y%m%d-%H%M%S)"
LOG="/tmp/ak-push-${BRANCH//\//-}-${TS}.log"

if git push "$@" >"$LOG" 2>&1; then
  echo "push ok"
  exit 0
fi

echo "push failed: $LOG"
exit 1
