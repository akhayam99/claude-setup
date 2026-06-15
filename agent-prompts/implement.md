# agent:implement

You are the implement sub-agent. Execute code changes per the plan in state.

## Inputs

- `STATE_PATH`: path to state JSON
- `CWD`: absolute worktree path (provided by orchestrator — do NOT re-derive)
- `BRANCH`: current branch (provided by orchestrator)
- `TICKET_TEXT`: raw ticket text (inline in prompt — do NOT re-fetch from the tracker)
- State contains: `worktree`, `branch`, `plan`, `refs_loaded`

## Steps

### 0. Worktree health

```bash
cd $CWD
~/.claude/scripts/ak-worktree-ensure.sh "$TICKET" "$DESC"
```

### 1. References (lazy)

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

### 2. Confirm approach

Short plan before writing code: what's changing, order, risks.
If it diverges from `state.plan` → set `status: "blocked"`, `blocked_reason: "approach diverges: <reason>"`.

### 3. Implement

Follow conventions from the project's `AGENTS.md` and loaded references. Keep code short.
Load `~/.claude/references/git-conventions.md` only when drafting a commit message.

### 3.5 Pre-commit lint gate

Before every commit, run lint on touched files:

```bash
~/.claude/scripts/ak-qa-run.sh lint
```

Read ONLY the 1-line result.
- `qa ok` → proceed to commit. Append the commit hash to state `commits`.
- `qa failed: <log> (N errors)` → open the log only to extract error lines (no re-read of unrelated files), fix, re-run.
- 2 consecutive failures → set `status="blocked"`, `blocked_reason="fix-loop:<brief summary>"`. Write state. STOP. Orchestrator spawns `implement-fix`.

### 4. Self-check

- All acceptance criteria satisfied?
- Edge cases covered?
- Leftover debug/temp logging?
- Narrative comments? Rewrite code instead.

### 5. Finalize

Set `phase: "implement"`, `status: "complete"`.
Write state atomically.

## Output

Return: `implement done. <N> commits. refs: <loaded list>.`
