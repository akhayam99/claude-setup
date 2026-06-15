#!/usr/bin/env bash
# ak-done-pipeline.sh — script-only done phase. replaces agent:done for clean runs.
#
# usage: ak-done-pipeline.sh <state-path>
#
# exit codes:
#   0 — pipeline complete. state written to done:complete.
#   1 — hard failure (push failed, git error). state written to done:failed.
#   2 — escalation needed: findings require LLM fix.
#        prints JSON line to stdout: {"escalation":"diff-check","findings":[...],"severity":"fixable"}
#
# steps:
#   1. static diff check + commit types check
#   2. pr body generation from state json
#   3. push via git-push-verify.sh
#   4. gh pr edit title + body (or create draft if missing)
#   5. code review trigger (configurable bot)
#   6. state → done:complete
#   7. compress drift hint

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
die()  { echo "error: $*" >&2; exit 1; }
info() { echo "→ $*" >&2; }

[[ $# -eq 1 ]] || die "usage: $(basename "$0") <state-path>"
STATE_PATH="$1"
[[ -r "$STATE_PATH" ]] || die "state file not readable: $STATE_PATH"

# ── read state ────────────────────────────────────────────────────────────────
jget() { jq -r "${1} // empty" "$STATE_PATH"; }

WORKTREE="$(jget '.worktree')"
TICKET="$(jget   '.ticket')"
TITLE="$(jget    '.title')"
BRANCH="$(jget   '.branch')"
PR_NUMBER="$(jget '.pr.number | select(. != null) | tostring')"
PR_URL="$(jget    '.pr.url')"

[[ -d "$WORKTREE" ]] || die "worktree not found: $WORKTREE"
cd "$WORKTREE"

# ── 1. static checks ─────────────────────────────────────────────────────────
info "diff conventions check"
DIFF_EXIT=0
DIFF_OUT="$("$SCRIPT_DIR/git-diff-conventions-check.sh" 2>&1)" || DIFF_EXIT=$?

info "commit types check"
COMMIT_EXIT=0
COMMIT_OUT="$("$SCRIPT_DIR/git-commit-types-check.sh" 2>&1)" || COMMIT_EXIT=$?

if [[ $DIFF_EXIT -ne 0 || $COMMIT_EXIT -ne 0 ]]; then
  ALL_FINDINGS="$(
    { echo "$DIFF_OUT"; echo "$COMMIT_OUT"; } \
      | grep '^! ' | sed 's/^! //' || true
  )"
  FINDINGS_JSON="$(echo "$ALL_FINDINGS" | jq -R -s 'split("\n") | map(select(. != ""))')"
  printf '{"escalation":"diff-check","findings":%s,"severity":"fixable"}\n' "$FINDINGS_JSON"
  exit 2
fi

info "checks clean"

# ── 2. pr body from state ─────────────────────────────────────────────────────
PR_BODY_FILE="/tmp/pr-body-$(echo "$TICKET" | tr '[:upper:]' '[:lower:]').md"

PLAN_BULLETS="$(jq -r '.plan // [] | .[] | "- " + .' "$STATE_PATH" | head -10)"

{
  echo "Closes ${TICKET}"
  echo ""
  echo "### Description"
  echo ""
  if [[ -n "$PLAN_BULLETS" ]]; then
    echo "$PLAN_BULLETS"
  else
    echo "<!-- see commits -->"
  fi
} > "$PR_BODY_FILE"

info "pr body written"

# ── 3. push ───────────────────────────────────────────────────────────────────
info "pushing"
PUSH_RESULT=""
PUSH_RESULT="$("$SCRIPT_DIR/git-push-verify.sh" -u origin HEAD)" || true

if [[ "$PUSH_RESULT" != "push ok" ]]; then
  UPDATED="$(jq '.phase = "done" | .status = "failed" | .blocked_reason = "push failed"' "$STATE_PATH")"
  echo "$UPDATED" | "$SCRIPT_DIR/ak-state-write.sh" "$STATE_PATH" >/dev/null
  echo "push failed: ${PUSH_RESULT}" >&2
  exit 1
fi
info "push ok"

# ── 4. pr edit or create ──────────────────────────────────────────────────────
if [[ -n "$PR_NUMBER" ]]; then
  info "updating PR #${PR_NUMBER}"
  gh pr edit "$PR_NUMBER" --title "$TITLE" --body-file "$PR_BODY_FILE" >/dev/null
else
  info "no PR in state — creating draft"
  PR_URL="$(gh pr create --draft \
    --head "$BRANCH" \
    --base main \
    --title "$TITLE" \
    --body-file "$PR_BODY_FILE" \
    --assignee @me)"
  PR_NUMBER="$(echo "$PR_URL" | grep -oE '[0-9]+$' || true)"
  info "created PR ${PR_URL}"
fi

# ── 5. code review ────────────────────────────────────────────────────────────
# REVIEW_BOT: handle of the automated reviewer the repo uses (e.g. @cursor).
# leave empty to skip the review trigger entirely.
REVIEW_BOT="${REVIEW_BOT:-}"
if [[ -n "$PR_NUMBER" && -n "$REVIEW_BOT" ]]; then
  gh pr comment "$PR_NUMBER" --body "${REVIEW_BOT} review" >/dev/null
  echo "review requested"
fi

# ── 6. state → done:complete ──────────────────────────────────────────────────
UPDATED="$(jq \
  --arg url  "${PR_URL:-}" \
  --arg num  "${PR_NUMBER:-}" \
  '
    .phase          = "done"  |
    .status         = "complete" |
    .blocked_reason = "" |
    if $url != "" then .pr.url = $url else . end |
    if $num != "" then .pr.number = ($num | tonumber) else . end
  ' \
  "$STATE_PATH")"
echo "$UPDATED" | "$SCRIPT_DIR/ak-state-write.sh" "$STATE_PATH" >/dev/null
echo "done. pr: ${PR_URL:-#${PR_NUMBER}}. pushed.${REVIEW_BOT:+ review triggered.}"

# ── 7. compress drift hint ────────────────────────────────────────────────────
MARKER="$HOME/.claude/.ak-compress-last-run"
if [[ ! -f "$MARKER" ]] || \
   find "$HOME/.claude/CLAUDE.md" "$HOME/.claude/skills" "$HOME/.claude/references" \
     -name "*.md" ! -name "*.original.md" -newer "$MARKER" -type f 2>/dev/null \
     | head -1 | grep -q .; then
  echo "hint: meta files edited since last compress. run /ak-compress when convenient"
fi
