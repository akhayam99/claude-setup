#!/usr/bin/env bash
# ak-touched-files.sh — list files changed vs main (or origin/main).
#
# usage: ak-touched-files.sh [--ts] [--tsx] [--exclude-generated] [base-ref]
#
# flags:
#   --ts                only .ts files
#   --tsx               only .tsx files
#   (both --ts --tsx)   .ts and .tsx files
#   --exclude-generated exclude files matching *__generated__* or *.generated.*
#
# default: all changed files (no filter)
# prints one path per line, relative to repo root.

set -euo pipefail

FILTER_TS=0
FILTER_TSX=0
EXCL_GEN=0
BASE=""

for arg in "$@"; do
  case "$arg" in
    --ts)                FILTER_TS=1 ;;
    --tsx)               FILTER_TSX=1 ;;
    --exclude-generated) EXCL_GEN=1 ;;
    --*)                 echo "unknown flag: $arg" >&2; exit 1 ;;
    *)                   BASE="$arg" ;;
  esac
done

if [[ -z "$BASE" ]]; then
  if git rev-parse --verify origin/main >/dev/null 2>&1; then
    BASE="origin/main"
  elif git rev-parse --verify main >/dev/null 2>&1; then
    BASE="main"
  else
    echo "error: no base ref found; pass one explicitly" >&2
    exit 1
  fi
fi

FILES="$(git diff --name-only "$BASE"...HEAD)"

# filter by extension
if [[ $FILTER_TS -eq 1 || $FILTER_TSX -eq 1 ]]; then
  EXT_PATTERN=""
  [[ $FILTER_TS -eq 1 ]]  && EXT_PATTERN="${EXT_PATTERN}${EXT_PATTERN:+|}\.ts$"
  [[ $FILTER_TSX -eq 1 ]] && EXT_PATTERN="${EXT_PATTERN}${EXT_PATTERN:+|}\.tsx$"
  FILES="$(echo "$FILES" | grep -E "$EXT_PATTERN" || true)"
fi

# exclude generated
if [[ $EXCL_GEN -eq 1 ]]; then
  FILES="$(echo "$FILES" | grep -vE '(__generated__|\.generated\.)' || true)"
fi

# output (skip empty lines)
echo "$FILES" | grep -v '^$' || true
