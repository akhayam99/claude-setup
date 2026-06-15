#!/usr/bin/env bash
# ak-worktree-ensure.sh — idempotent worktree setup for a ticket.
#
# usage: ak-worktree-ensure.sh <ticket-id> <short-description>
#   e.g. ak-worktree-ensure.sh PROJ-123 "fix-redirect-url"
#
# what it does:
#   1. creates the worktree if it doesn't exist
#   2. renames the branch to ak/<ticket-lc>-<desc-lc> if it doesn't already match EXACTLY
#   3. copies .env* files from main repo if any are missing in the worktree
#   4. installs deps (pnpm/yarn/npm, auto-detected) if node_modules is missing
#
# fixes:
#   bug 1 — branch not renamed when worktree reuses an old ak/* branch
#   bug 2 — .env files not copied if node_modules already present

set -euo pipefail

die()  { echo "error: $*" >&2; exit 1; }
info() { echo "→ $*"; }

[[ $# -ge 1 ]] || die "usage: $(basename "$0") <ticket-id> [short-description]"

TICKET="$1"
DESC="${2:-}"

slug() {
  echo "$1" \
    | tr '[:upper:]' '[:lower:]' \
    | tr -c 'a-z0-9' '-' \
    | sed -E 's/-+/-/g; s/^-//; s/-$//'
}

TICKET_LC="$(slug "$TICKET")"
DESC_LC="$(slug "$DESC")"
EXPECTED_BRANCH="ak/${TICKET_LC}${DESC_LC:+-${DESC_LC}}"

# resolve main repo root (must be run from inside a repo)
MAIN_REPO="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repo"

WORKTREE_BASE="$MAIN_REPO/.claude/worktrees"
WORKTREE="$WORKTREE_BASE/$TICKET_LC${DESC_LC:+-${DESC_LC}}"

# ── step 1: create worktree if missing ──────────────────────────────────────

if [[ ! -d "$WORKTREE" ]]; then
  mkdir -p "$WORKTREE_BASE"
  info "creating worktree at $WORKTREE"
  git worktree add "$WORKTREE" -b "$EXPECTED_BRANCH" || {
    # branch may already exist (e.g. remote); try without -b
    git worktree add "$WORKTREE" "$EXPECTED_BRANCH" 2>/dev/null || \
    git worktree add "$WORKTREE" -b "$EXPECTED_BRANCH" origin/main
  }
else
  info "worktree exists: $WORKTREE"
fi

# ── step 2: branch rename (fix bug 1) ───────────────────────────────────────

cd "$WORKTREE"
CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"

if [[ "$CURRENT_BRANCH" != "$EXPECTED_BRANCH" ]]; then
  info "renaming branch: $CURRENT_BRANCH → $EXPECTED_BRANCH"
  git branch -m "$CURRENT_BRANCH" "$EXPECTED_BRANCH"
else
  info "branch ok: $CURRENT_BRANCH"
fi

# ── step 3: .env copy if missing (fix bug 2) ────────────────────────────────

GIT_COMMON_DIR="$(git rev-parse --git-common-dir)"
GIT_COMMON_DIR="$(cd "$GIT_COMMON_DIR" && pwd)"
MAIN_REPO_ABS="$(dirname "$GIT_COMMON_DIR")"

env_missing() {
  # true (0) if the worktree has no .env* at its root
  local found
  found=$(find "$WORKTREE" -maxdepth 1 -name ".env*" 2>/dev/null | wc -l || echo 0)
  [[ "$found" -eq 0 ]]
}

if env_missing; then
  info ".env files missing — copying from main repo"
  for f in "$MAIN_REPO_ABS"/.env*; do
    [[ -e "$f" ]] || continue
    cp "$f" "$WORKTREE/"
    info "  copied $(basename "$f")"
  done
else
  info ".env files ok"
fi

# ── step 4: deps install if node_modules missing ────────────────────────────

if [[ -f "$WORKTREE/package.json" && ! -d "$WORKTREE/node_modules" ]]; then
  info "node_modules missing — installing deps"
  cd "$WORKTREE"
  if [[ -f pnpm-lock.yaml ]];   then pnpm install
  elif [[ -f yarn.lock ]];      then yarn install
  else                               npm install
  fi
else
  info "node_modules ok"
fi

info "worktree ready: $WORKTREE (branch: $EXPECTED_BRANCH)"
