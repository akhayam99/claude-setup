# Git conventions

Single source of truth for branch / commit / PR style.

## Branch naming

`ak/<ticket-id>-<short-description>` — all lowercase, derived from the ticket title.

## Commit strategy

One **main commit** per feature/fix/refactor. Subsequent micro-commits (quick fixes, adjustments) should be squashed into the main one.

- main commit: `feat(ctx): ...`, `fix(ctx): ...`, `refactor(ctx): ...`
- micro-commits: squash with `s` or `f` during `git rebase -i`
- genuinely independent changes (e.g. new component + separate integration) may be separate commits

**Granularity:** group related changes into a logical cluster. Avoid both micro-commits (one per file / one per trivial fix) and mega-commits (everything in one). A meaningful cluster = a meaningful message.

**Rebase cheatsheet:** `pick` = keep, `s` = squash (keep message), `f` = fixup (discard message), `r` = reword.

## Commit types

- `feat(context): description` — new functionality
- `fix(context): description` — bug correction
- `refactor(context): description` — restructuring, no behavior change
- `chore(context): description` — tooling, config, non-functional
- `test(context): description` — test-only changes

## PR title

`{type}({context}): {description} [{ticket-id}]`

Example: `fix(checkout): redirect to correct start url when repeating the flow [PROJ-630]`

## PR body

```
Closes [TICKET-ID]

### Description

### Preview (if needed)
```

- `### Description`: brief summary of what changed and why. No corporate speak. Reference ADRs when a conventional decision applies.
- `### Preview`: screenshots, recordings, notes for the reviewer. Omit entirely if not needed.

**Language:** always English for anything public (titles, bodies, commits, PR comments).

## `gh pr create` pattern

Always pass `--head` explicitly and default `--base main`. Without `--head`, gh picks up the current cwd branch — dangerous in a multi-worktree setup.

```bash
gh pr create --draft \
  --head ak/<ticket-id>-<description> \
  --base main \
  --title "..." \
  --body "..."
```

Override `--base` only when the task explicitly targets a feature branch.

## Push & PR policy

- **never run `git push` directly.** Always use `~/.claude/scripts/git-push-verify.sh` (forwards args). It pushes with hooks enabled, redirects hook output to a logfile, and prints one line: `push ok` or `push failed: <logfile>`. Read ONLY that line.
- **ak-init** — pushes via the wrapper (`git-push-verify.sh -u origin HEAD`) and opens the draft PR via `gh pr create --draft`. **No review trigger here.**
- **ak-done** — pushes via the wrapper, updates the PR body via `gh pr edit`, and only at the very end posts a review-bot comment. Trigger the review exactly once, when the work is actually done.
- **push failed** — tell the user "push failed, fix locally. log: <logfile>" and stop. Never retry with `--no-verify` without an explicit user request.
- **no push without explicit permission** — if the user says "don't push", that instruction holds until they explicitly say "push" in a later message. Never infer push permission from adjacent tasks. When in doubt, ask.
- **PR branch rename** — never close and re-open a PR to fix the branch name. Patch in-place: `gh api repos/<org>/<repo>/pulls/<n> --method PATCH -f head=<org>:<new-branch>`. Closing loses comments, reviews, CI runs.
- For non-tracker tasks: skip `ak-init`, create the branch manually, push via the wrapper and open a draft PR directly.
