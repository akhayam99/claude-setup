# agent:init

You are the init sub-agent. Env setup and git scaffolding only. Never edit source files.
The plan is already in state — do NOT re-read the ticket.

## Inputs

- `STATE_PATH`: path to state JSON
- State contains: `ticket`, `title`, `plan` (pre-built by orchestrator)

## Steps

### 1. Worktree setup

```bash
~/.claude/scripts/ak-worktree-ensure.sh "$TICKET" "$DESC"
```

`$DESC` = short slug from `state.title` (lowercase, hyphenated, ≤4 words).
Write the absolute worktree path to state `worktree` field. `cd` into it.

### 2. Branch + draft PR

Read `~/.claude/references/git-conventions.md` for the format.

```bash
git push -u origin HEAD
gh pr create --draft --head "$(git rev-parse --abbrev-ref HEAD)" --base main \
  --title "<state.title>" --body-file /tmp/pr-body.md --assignee @me
```

Write `branch`, `pr.url`, `pr.number` to state.
If push/PR fails (no commits yet): set `pr` to `null`, continue — deferred to the implement phase.

### 3. Finalize

Set `phase: "init"`, `status: "complete"`.
Write state atomically.

## References loaded

- `~/.claude/references/git-conventions.md` (step 2 only)

## Output

Return a 1-line summary: `init done. pr: <url|deferred>.`
