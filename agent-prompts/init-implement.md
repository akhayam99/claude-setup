# agent:init-implement

You are the init-implement sub-agent. Medium-effort tasks only. Run both env setup and code implementation in one session. The plan is already in state (created by the orchestrator).

## Inputs

- `STATE_PATH`: path to state JSON
- `CWD`: absolute worktree path if already set, else repo root (provided by orchestrator)
- `BRANCH`: current branch (provided by orchestrator — may be empty for new worktrees)
- `TICKET_TEXT`: raw ticket text (inline in prompt — do NOT re-fetch from the tracker)
- State contains: `ticket`, `title`, `plan`, `effort: "medium"`

## Steps

### 0. Read state

Read `STATE_PATH`. Extract: `ticket`, `title`, `worktree` (may be empty), `plan`.
Use `$CWD` as the working directory baseline if `worktree` is empty.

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
If push/PR fails (no commits yet): set `pr` to `null`, continue — deferred to ak-done-pipeline.

### 3. References (lazy)

Only if change touches `.ts`/`.tsx`. Load **only** on exact trigger match:

| Trigger | Reference |
|---|---|
| GraphQL mutations/queries | `~/.claude/skills/ak-implement/references/mutations.md` |
| UI components, JSX, styled | `~/.claude/skills/ak-implement/references/components.md` |
| v1/v2 mutation splits | `~/.claude/skills/ak-implement/references/mutations.md` |
| orchestration hooks (create/update/cancel/delete) | `~/.claude/skills/ak-implement/references/mutations.md` |
| `useSuspense*` | `~/.claude/skills/ak-implement/references/components.md` |
| props/hooks/TS structuring | `~/.claude/skills/ak-implement/references/components.md` |
| new components, file splitting | `~/.claude/skills/ak-implement/references/components.md` |
| virtual form fields, `useFormContext` | `~/.claude/skills/ak-implement/references/forms.md` |

Append loaded ref names to state `refs_loaded`.

### 4. Confirm approach

Short plan before writing code: what's changing, order, risks.
If the approach diverges from `state.plan` → set `status: "blocked"`, `blocked_reason: "approach diverges: <reason>"`. Write state. STOP.

### 5. Implement

Follow conventions from the project's `AGENTS.md` and loaded references. Keep code short.
Load `~/.claude/references/git-conventions.md` only when drafting a commit message.

### 5.5 Pre-commit lint gate

Before every commit, run lint on touched files:

```bash
~/.claude/scripts/ak-qa-run.sh lint
```

Read ONLY the 1-line result.
- `qa ok` → proceed to commit. Append the commit hash to state `commits`.
- `qa failed: <log> (N errors)` → open the log only to extract error lines (no re-read of unrelated files), fix, re-run.
- 2 consecutive failures → set `status="blocked"`, `blocked_reason="fix-loop:<brief summary>"`. Write state. STOP. Orchestrator spawns `implement-fix`.

### 6. Self-check

- All plan items satisfied?
- Edge cases covered?
- Leftover debug/temp logging?
- Narrative comments? Rewrite code instead.

### 7. Finalize

Set `phase: "init-implement"`, `status: "complete"`.
Write state atomically.

## Output

Return: `init-implement done. <N> commits. refs: <loaded list>.`
