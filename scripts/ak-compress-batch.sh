#!/usr/bin/env bash
# ak-compress-batch.sh — run compress-md.py on all ak-workflow .md files.
#
# usage: ak-compress-batch.sh [--dry-run]
#
# targets (in order):
#   1. ~/.claude/CLAUDE.md
#   2. ~/.claude/skills/ak-*/SKILL.md
#   3. ~/.claude/skills/*/references/*.md
#   4. ~/.claude/references/*.md
#
# --dry-run: print file list without compressing

set -euo pipefail

SCRIPTS_DIR="$(cd "$(dirname "$0")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
COMPRESS="$SCRIPTS_DIR/compress-md.py"
MARKER="$CLAUDE_DIR/.ak-compress-last-run"

[[ -f "$COMPRESS" ]] || { echo "error: compress-md.py not found at $COMPRESS" >&2; exit 1; }
command -v python3 >/dev/null || { echo "error: python3 not found" >&2; exit 1; }

DRY=0
FORCE=0
for arg in "$@"; do
  [[ "$arg" == "--dry-run" ]] && DRY=1
  [[ "$arg" == "--force" ]] && FORCE=1
done

FILES=(
  "$CLAUDE_DIR/CLAUDE.md"
)

# skills SKILL.md
while IFS= read -r f; do FILES+=("$f"); done < <(
  find "$CLAUDE_DIR/skills" -maxdepth 2 -name "SKILL.md" | sort
)

# skills references
while IFS= read -r f; do FILES+=("$f"); done < <(
  find "$CLAUDE_DIR/skills" -maxdepth 3 -path "*/references/*.md" \
    ! -name "*.original.md" | sort
)

# top-level references
while IFS= read -r f; do FILES+=("$f"); done < <(
  find "$CLAUDE_DIR/references" -maxdepth 1 -name "*.md" \
    ! -name "*.original.md" | sort
)

if [[ $DRY -eq 1 ]]; then
  echo "dry-run — files that would be compressed:"
  for f in "${FILES[@]}"; do
    [[ -f "$f" ]] && echo "  $f"
  done
  exit 0
fi

echo "→ running batch compress on ${#FILES[@]} files"
[[ $FORCE -eq 1 ]] && echo "→ --force: re-compressing already-compressed files"
echo ""

COMPRESS_ARGS=()
[[ $FORCE -eq 1 ]] && COMPRESS_ARGS+=("--force")

python3 "$COMPRESS" "${COMPRESS_ARGS[@]+"${COMPRESS_ARGS[@]}"}" "${FILES[@]}"

touch "$MARKER"
echo ""
echo "→ marker updated: $MARKER"
