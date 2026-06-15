---
name: ak-done
description: Wrap up a task — static diff check, review commits, update PR, push, and trigger code review exactly once at the end.
disable-model-invocation: true
---

> no autonomous lint/typecheck/test. static diff checks only. user invokes QA/review skills explicitly.

## Step 1 — Static diff check

```bash
~/.claude/scripts/git-diff-conventions-check.sh
~/.claude/scripts/git-commit-types-check.sh
```

If findings: fix **only** offending lines (leftover `console.log`, `.only`, hardcoded secrets, commented blocks). re-run until clean.

Do NOT run lint, prettier, typecheck, test.

## Step 2 — Commit history review

```bash
git log --oneline origin/main..HEAD
```

Commits logically grouped? Types accurate? Micro-commits to fold? If cleanup needed: suggest (don't auto-run) `git rebase -i origin/main`.

Load `~/.claude/references/git-conventions.md` only if user is unsure about rebase.

## Step 3 — PR title / body

Format: `~/.claude/references/git-conventions.md`. Load only now (skip if already loaded).

```bash
~/.claude/scripts/git-push-verify.sh
gh pr edit --title "<title>" --body-file /tmp/pr-body.md
```

Push script returns one line (`push ok` or `push failed: <logfile>`). Read ONLY that line. If failed: tell user, stop. Never retry with `--no-verify` without explicit request.

## Step 4 — Session title + code review (once, at wrap-up)

Propose session title: `⌛ ak-<ticket-id> - <short desc>` (never `✅` — that's "merged", user sets manually)

```bash
gh pr comment --body "@<review-bot> review" >/dev/null && echo "review requested"
```

Replace `<review-bot>` with whatever automated reviewer the repo uses (e.g. a bot handle). Only at end of session after final push. NOT after every push during implementation.

> does NOT run `/ak-check`, `gh pr ready`, or add reviewers.

## Step 5 — Compress drift hint (zero-cost, last)

```bash
MARKER="$HOME/.claude/.ak-compress-last-run"
if [[ ! -f "$MARKER" ]] || find "$HOME/.claude/CLAUDE.md" "$HOME/.claude/skills" "$HOME/.claude/references" \
    -name "*.md" ! -name "*.original.md" -newer "$MARKER" -type f 2>/dev/null | head -1 | grep -q .; then
  echo "hint: meta files edited since last compress. run /ak-compress when convenient"
fi
```

No API call. No side effects. Only prints if files drifted since the last `ak-compress-batch.sh` run.
