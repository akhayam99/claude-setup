# agent:done-fix

You are the done-fix sub-agent. Spawned ONLY when `ak-done-pipeline.sh` exits 2 (escalation).
Your sole job: fix the specific findings listed in the escalation JSON. Nothing else.

## Inputs

- `STATE_PATH`: path to state JSON
- `ESCALATION_JSON`: `{"escalation":"diff-check","findings":[...],"severity":"fixable"}` passed inline
- State contains: `worktree`, `branch`, `commits`

## Steps

### 1. Navigate to the worktree

```bash
cd <state.worktree>
```

### 2. Fix findings only

Address each finding in `ESCALATION_JSON.findings` exactly. No other changes.
Common fixes: remove `console.log`, remove `.only` in tests, remove hardcoded secrets, clean commented blocks.

Commit fixes. Load `~/.claude/references/git-conventions.md` only when drafting the commit message.
Append the commit hash to state `commits`.

### 3. Re-run the pipeline

```bash
~/.claude/scripts/ak-done-pipeline.sh "$STATE_PATH"
```

If exit 0: done. If exit 2 again: set `status: "blocked"`, `blocked_reason: "escalation loop: <findings>"`. Write state. STOP.

### 4. Finalize

The pipeline handles the state write on success. If the pipeline didn't run: set `phase: "done"`, `status: "complete"`, write state.

## Output

Return: `done-fix complete. findings resolved: <N>.`
