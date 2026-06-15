---
name: ak-init
description: Set up the environment for a task. Model gate, worktree setup, branch, draft PR. Auto-chains into ak-implement after plan confirmation.
argument-hint: <ticket-id>
---

`$ARGUMENTS` = ticket ID (e.g. `PROJ-123`). Non-tracker tasks: run with a slug, skip the tracker steps.

> env setup and git scaffolding only. never edit source files. when done, print `next: run /ak-implement when ready`.
> images: text only. never fetch attachments.

## Step 0 — Model gate

```bash
~/.claude/scripts/ak-classify-effort.sh $ARGUMENTS
```

Output: `effort: low|medium|high`. No LLM call — heuristic only (estimate + title keywords + description length).

- **low** → cheaper/faster model: trivial fixes, renames, copy, chores
- **high** → most capable model: new features, cross-file refactors, architecture
- **medium** → ask user

If mismatch with current model:
```
model mismatch: task looks <low|high>, current model is <current>.
suggested: /model <smaller|larger>
STOP. switch model, then re-run /ak-init.
```

Do NOT proceed until model matches. For non-tracker tasks: skip script, classify manually from description.

> running a high-capability model on a trivial task wastes money. keep output minimal.

## Step 1 — Read ticket & propose plan

1. `~/.claude/scripts/linear-task-read.sh $ARGUMENTS`
2. Summarise scope in ≤5 bullets, wait for user ack.
3. If `Estimate: unset` and no subtasks: propose fibonacci (1/2/3/5/8), offer to set via `~/.claude/scripts/linear-estimate-set.sh $ARGUMENTS <n>`. skip on parent tickets.

## Step 2 — Worktree setup

```bash
~/.claude/scripts/ak-worktree-ensure.sh "$ARGUMENTS" "<short-desc>"
cd ".claude/worktrees/<ticket-lc>-<desc-lc>"
```

Script is idempotent: creates worktree if missing, renames branch to `ak/<ticket>-<desc>` (exact match check), copies `.env*` if missing, installs deps if no `node_modules`. No bash inline logic needed.

> Never symlink `node_modules` from the main repo (breaks sub-packages that resolve their own paths).

## Step 3 — Branch + draft PR

```bash
# write PR body to temp file (format: ~/.claude/references/git-conventions.md)
git push -u origin HEAD
gh pr create --draft --head "$(git rev-parse --abbrev-ref HEAD)" --base main \
  --title "<title>" --body-file /tmp/pr-body.md --assignee @me
```

Load `~/.claude/references/git-conventions.md` only now. **No review trigger here** — that belongs in `/ak-done`.

If push/PR creation fails, notify user and continue.

> If branch has no commits yet, `gh pr create` fails. defer PR creation to after first commit in ak-implement.

## Step 4 — Handoff

Propose session title: `🚧 ak-<ticket-id> - <short desc>`

Print: `setup done. proceeding to /ak-implement.` → auto-invoke `/ak-implement`.
