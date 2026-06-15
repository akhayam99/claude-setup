#!/usr/bin/env bash
# ak-route.sh — stateless routing for ak-go orchestrator.
#
# usage: ak-route.sh <state-path>
#
# prints exactly one line:
#   spawn:init              — start init agent (high effort, env setup only)
#   spawn:init-implement    — start merged init+implement agent (medium effort)
#   spawn:implement         — start implement agent
#   spawn:implement-fix     — start findings-only fix agent (fix-loop escalation)
#   ack:plan                — present plan to user, wait for ack
#   script:done             — run ak-done-pipeline.sh (no LLM needed)
#   archive                 — task complete, archive state file
#   relay:blocked:<reason>  — relay blocked_reason to user
#   error:<reason>          — hard failure, stop

set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

[[ $# -eq 1 ]] || die "usage: $(basename "$0") <state-path>"

STATE_PATH="$1"
[[ -r "$STATE_PATH" ]] || die "state file not readable: $STATE_PATH"

jget() { jq -r "${1} // empty" "$STATE_PATH"; }

PHASE="$(jget  '.phase')"
STATUS="$(jget '.status')"
PLAN_ACK="$(jget '.user_acks.plan')"
BLOCKED="$(jget '.blocked_reason')"

# ── blocked / failed dispatch ─────────────────────────────────────────────────
# blocked_reason conventions (see state-schema.md):
#   fix-loop[:<summary>]  → spawn:implement-fix (fresh findings-only subagent)
#   turn-budget           → respawn same phase (rotation, no retry bump)
#   other                 → relay to user
case "$STATUS" in
  failed)
    echo "error:${BLOCKED}"
    exit 0
    ;;
  blocked)
    case "$BLOCKED" in
      fix-loop|fix-loop:*)
        echo "spawn:implement-fix"
        ;;
      turn-budget)
        case "$PHASE" in
          init)           echo "spawn:init" ;;
          init-implement) echo "spawn:init-implement" ;;
          implement)      echo "spawn:implement" ;;
          implement-fix)  echo "spawn:implement-fix" ;;
          *)              echo "error:turn-budget in unknown phase ${PHASE}" ;;
        esac
        ;;
      *)
        echo "relay:blocked:${BLOCKED}"
        ;;
    esac
    exit 0
    ;;
esac

case "${PHASE}:${STATUS}" in
  # ── high-effort path (3 agents + script) ──────────────────────────────────
  init:in_progress)
    echo "spawn:init"
    ;;
  init:complete)
    if [[ "$PLAN_ACK" == "true" ]]; then
      echo "spawn:implement"
    else
      echo "ack:plan"
    fi
    ;;
  implement:in_progress)
    echo "spawn:implement"
    ;;
  implement:complete)
    echo "script:done"
    ;;

  # ── medium-effort path (1 agent + script) ──────────────────────────────────
  init-implement:in_progress)
    echo "spawn:init-implement"
    ;;
  init-implement:complete)
    echo "script:done"
    ;;

  # ── implement-fix path (lint/type fix-loop escalation) ─────────────────────
  implement-fix:in_progress)
    echo "spawn:implement-fix"
    ;;
  implement-fix:complete)
    echo "script:done"
    ;;

  # ── done phase (script handles it; agent only if escalation) ───────────────
  done:in_progress)
    echo "script:done"
    ;;
  done:complete)
    echo "archive"
    ;;

  *)
    echo "error:unknown state ${PHASE}:${STATUS}"
    ;;
esac
