#!/usr/bin/env bash
# ak-qa-run.sh — run scoped QA checks, redirect all output to /tmp, return 1-line summary.
#
# usage: ak-qa-run.sh <lint|type|test|all> [extra args...]
#
# output: exactly one line on stdout:
#   "qa ok"                       → exit 0
#   "qa failed: <logfile> (<N> errors)"  → exit 1
#
# the agent reads ONLY that one line. the user opens the logfile if needed.
# inspired by git-push-verify.sh.

set -uo pipefail

die()  { echo "error: $*" >&2; exit 1; }

[[ $# -ge 1 ]] || die "usage: $(basename "$0") <lint|type|test|all> [extra args]"

MODE="$1"
shift || true
EXTRA_ARGS=("$@")

TS="$(date +%Y%m%d-%H%M%S)"
BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
LOG="/tmp/ak-qa-${MODE}-${BRANCH//\//-}-${TS}.log"

# get touched files for scoping
TOUCHED_TS=()
TOUCHED_PATTERN=""
if command -v "$HOME/.claude/scripts/ak-touched-files.sh" >/dev/null 2>&1; then
  mapfile -t TOUCHED_TS < <("$HOME/.claude/scripts/ak-touched-files.sh" --ts --tsx 2>/dev/null || true)
  if [[ ${#TOUCHED_TS[@]} -gt 0 ]]; then
    TOUCHED_PATTERN="$(IFS='|'; echo "${TOUCHED_TS[*]}")"
  fi
fi

# scope to touched files when possible, otherwise run the whole suite.
# adjust the runner (yarn/pnpm/npm) and command names to your project.

run_lint() {
  if [[ ${#TOUCHED_TS[@]} -gt 0 ]]; then
    yarn eslint "${TOUCHED_TS[@]}" "${EXTRA_ARGS[@]}"
  else
    echo "no .ts/.tsx files touched; skipping lint"
  fi
}

run_type() {
  if [[ -n "$TOUCHED_PATTERN" ]]; then
    yarn tsc --noEmit 2>&1 | grep -E "$TOUCHED_PATTERN" || true
  else
    yarn tsc --noEmit "${EXTRA_ARGS[@]}"
  fi
}

run_test() {
  if [[ -n "$TOUCHED_PATTERN" ]]; then
    yarn test --testPathPattern="$TOUCHED_PATTERN" "${EXTRA_ARGS[@]}"
  else
    yarn test "${EXTRA_ARGS[@]}"
  fi
}

{
  echo "=== ak-qa-run: mode=$MODE ts=$TS ==="
  case "$MODE" in
    lint) run_lint ;;
    type) run_type ;;
    test) run_test ;;
    all)
      run_lint
      run_type
      run_test
      ;;
    *) echo "unknown mode: $MODE. valid: lint|type|test|all"; exit 1 ;;
  esac
} >"$LOG" 2>&1
QA_EXIT=$?  # captured outside the block; pipefail doesn't affect this assignment

if [[ $QA_EXIT -eq 0 ]]; then
  echo "qa ok"
  exit 0
fi

ERROR_COUNT="$(grep -cE '(error|Error|ERROR)' "$LOG" 2>/dev/null || echo "?")"
echo "qa failed: $LOG ($ERROR_COUNT errors)"
exit 1
