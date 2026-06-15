---
name: ak-go
description: Sub-agent orchestrator for medium/high tasks. Routes init → implement → done through isolated agents with shared state on disk. Native parent-ticket support via --subtasks-mine.
argument-hint: <ticket-id> [--dry-run]
---

`$TICKET` = ticket ID from `$ARGUMENTS` (strip `--dry-run` flag if present).
Non-tracker tasks: use a slug (e.g. `refactor-auth`). Skip Step 0.5 for non-tracker.

> orchestrator only. no source edits, no reasoning about implementation. routing + state + user interaction.

## Turn budget (HARD LIMIT)

| effort | max turns to first spawn | max total turns |
|--------|--------------------------|-----------------|
| medium | 5                        | 10              |
| high   | 8                        | 15              |
| parent | 10                       | 20              |

count every assistant message as 1 turn. self-monitor.

if turn count exceeds "max turns to first spawn" without having spawned:
STOP. print `orchestrator exceeded turn budget (T<N>). spawned: 0. debug manually.`

## Orchestrator read ban

after writing state in Step 0, the orchestrator MUST NOT:
- read source files (grep, cat, Read tool, shell cat/head/tail)
- run shell commands beyond `ak-*` scripts, `ak-route.sh`, `linear-task-read.sh`
- reason about implementation details

all file discovery, code reading, and implementation logic belongs in sub-agent prompts.
if info is needed for the plan: infer from ticket text or ask the user. never open files.

## Step 0 — Preflight (effort classify)

```bash
EFFORT="$(~/.claude/scripts/ak-classify-effort.sh $TICKET)"
```

- **low** → print `low effort task. use /ak-init instead.` STOP.
- **medium/high** → continue.

If state file exists (`~/.claude/.ak-state/<ticket-lc>.json`): read it, skip to routing.

## Step 0.5 — Parent ticket detection (tracker only)

```bash
LINEAR_RESP="$(~/.claude/scripts/linear-task-read.sh --subtasks-mine $TICKET)"
```

Script output shape:
- `subtasks` present and non-empty → **JSON** `{parent: {id, title, description}, subtasks: [{id, title, description}]}` → **parent mode**
- no subtasks assigned to me → text (title + estimate + description) as before → **single-ticket mode**

Detect via `echo "$LINEAR_RESP" | jq -e '.subtasks | length > 0' >/dev/null 2>&1`.

Single tracker call. Do NOT re-read per subtask.

### Parent mode

Write 1 parent state file:

```json
{
  "v": 1, "ticket": "$TICKET", "effort": "<effort>",
  "title": "<parent.title>",
  "branch": "", "worktree": "", "pr": null,
  "plan": ["<subtask 1 title>", "<subtask 2 title>", ...],
  "subtasks": [
    { "id": "<child.id>", "title": "<child.title>", "state_path": "~/.claude/.ak-state/<child-lc>.json" }
  ],
  "ticket_text": "<parent.description, trimmed>",
  "refs_loaded": [],
  "files_read": [],
  "phase": "init",
  "status": "in_progress",
  "blocked_reason": "",
  "commits": [],
  "user_acks": { "plan": false, "estimate": null },
  "retries": { "init": 0, "init-implement": 0, "implement": 0, "implement-fix": 0, "done": 0 },
  "metrics": { "agents_spawned": 0, "turns_used": 0, "started_at": "<ISO>", "kb_per_phase": {}, "total_kb": 0 }
}
```

Write N child state files (one per subtask). Each child:
- `ticket = <child.id>`
- `effort = medium` (parent-mode subtasks auto-classified as medium → single `init-implement` spawn; override to high by title keyword if `HIGH_KEYWORDS` matches)
- `title = <child.title>`, `plan = [<child.description lines as ≤5 bullets>]`
- `phase = init-implement`, `status = in_progress`, `user_acks.plan = true` (auto-approved by parent ack)
- `ticket_text = <child.description>`

Present consolidated plan to user:
```
parent: <parent.title>
subtasks (N):
  1. <sub1.id>: <sub1.title>
  2. <sub2.id>: <sub2.title>
  ...
ack all together? y/n
```

On ack: set parent `user_acks.plan = true`, write state, proceed to parallel spawn (Step 2 parent branch).

### Single-ticket mode

Create plan (≤5 bullets) from ticket text. Write initial state:

```bash
STATE_PATH="$HOME/.claude/.ak-state/$(echo "$TICKET" | tr '[:upper:]' '[:lower:]').json"
```

```json
{
  "v": 1, "ticket": "$TICKET", "effort": "<effort>",
  "title": "<from ticket>",
  "branch": "", "worktree": "", "pr": null,
  "plan": ["<bullet 1>", ...],
  "subtasks": [],
  "ticket_text": "<raw output of linear-task-read.sh>",
  "refs_loaded": [],
  "files_read": [],
  "phase": "<init-implement|init>",
  "status": "in_progress",
  "blocked_reason": "",
  "commits": [],
  "user_acks": { "plan": <true|false>, "estimate": null },
  "retries": { "init": 0, "init-implement": 0, "implement": 0, "implement-fix": 0, "done": 0 },
  "metrics": { "agents_spawned": 0, "turns_used": 0, "started_at": "<ISO>", "kb_per_phase": {}, "total_kb": 0 }
}
```

- **medium effort**: `phase: "init-implement"`, `user_acks.plan: true` (auto-approve)
- **high effort**: `phase: "init"`, `user_acks.plan: false`

**--dry-run**: after writing state(s), print plan + projected agent count + cost tier (`low/med/high`). Do NOT spawn agents. STOP.

## Step 1 — Prompt assembly (read once, cache)

**Cache these once per session in local vars. Never re-cat on subsequent spawns:**

```bash
BASE_PROMPT="$(cat ~/.claude/agent-prompts/base.md)"
INIT_PROMPT="$(cat ~/.claude/agent-prompts/init.md)"
INIT_IMPL_PROMPT="$(cat ~/.claude/agent-prompts/init-implement.md)"
IMPL_PROMPT="$(cat ~/.claude/agent-prompts/implement.md)"
IMPL_FIX_PROMPT="$(cat ~/.claude/agent-prompts/implement-fix.md)"
```

For each spawn, assemble prompt from cached vars:
1. `$BASE_PROMPT`
2. phase-specific prompt from cache (`$INIT_PROMPT`, `$INIT_IMPL_PROMPT`, `$IMPL_PROMPT`, `$IMPL_FIX_PROMPT`)
3. inline state JSON (full contents of `STATE_PATH` at spawn time)
4. `STATE_PATH=<path>`
5. `CWD=<state.worktree if set, else repo root>`
6. `BRANCH=<state.branch>`
7. plan bullets (repeated from state for emphasis)
8. `TICKET_TEXT=<raw ticket text captured in Step 0.5>`
9. For `implement-fix`: `ESCALATION_JSON=<findings parsed from blocked_reason>`

Do NOT re-read files between agents. Assembled prompt is the sub-agent's complete context.

## Step 2 — Routing loop

### Single-ticket mode

```bash
ACTION="$(~/.claude/scripts/ak-route.sh "$STATE_PATH")"
```

| action | do |
|---|---|
| `spawn:<phase>` | **pre-spawn checkpoint** → assemble prompt (Step 1) → spawn via Task tool. after return: **always** re-read state, **increment `metrics.agents_spawned`** (even on blocked), check retries (max 1 per phase, except `turn-budget` which does NOT bump retries). |
| `ack:plan` | read `state.plan`, present to user, wait. on ack: set `user_acks.plan: true`, write state, re-route. |
| `script:done` | run `~/.claude/scripts/ak-done-pipeline.sh "$STATE_PATH"`. exit 0 → re-route. exit 1 → relay failure. exit 2 → parse escalation JSON, spawn minimal done-fix agent with ONLY findings as context. |
| `relay:blocked:<reason>` | show reason to user, wait for response, update state, re-route. |
| `archive` | `mv "$STATE_PATH" ~/.claude/.ak-state/.archive/`. print `task complete.` |
| `error:<msg>` | print failure, STOP. |

### Parent mode

After `user_acks.plan = true` on parent state:

1. spawn N `init-implement` sub-agents **in parallel** (single assistant message, N Task tool calls). Each spawn uses its own child `STATE_PATH`.
2. after all N return: re-read each child state. Increment parent `metrics.agents_spawned += N`.
3. for each child: run `ak-route.sh <child_state>` → handle action (`script:done`, `ack:plan` shouldn't happen — pre-approved, `relay:blocked` → surface to user, etc.).
4. when all children reach `archive`: set parent `phase=done, status=complete`. Run `ak-route.sh <parent_state>` → `archive`.
5. if any child returns `blocked` with `turn-budget` or `fix-loop` → let `ak-route.sh` dispatch (respawn or implement-fix). Orchestrator handles those in the same loop.

### Pre-spawn checkpoint

before every `spawn:*`:
1. compact — compresses history, resets cache accumulation (skip in parent mode between sibling spawns — they're parallel, not sequential)
2. re-read `$STATE_PATH` (only read allowed post-Step 0)
3. re-assemble full prompt from cached vars + current state
4. spawn via Task tool

### Metrics enforcement (post-spawn, every time)

after every Task return, regardless of status:

```bash
CURRENT_SPAWNED="$(jq '.metrics.agents_spawned' "$STATE_PATH")"
NEW_SPAWNED=$((CURRENT_SPAWNED + 1))
jq ".metrics.agents_spawned = $NEW_SPAWNED" "$STATE_PATH" | ~/.claude/scripts/ak-state-write.sh "$STATE_PATH"
```

Do this BEFORE re-reading state for route decision. If skipped → metrics stay 0.

### Retry vs rotation

- `status=blocked, blocked_reason=turn-budget` → respawn same phase, **do NOT increment `retries.<phase>`**. This is session rotation, not failure retry.
- `status=blocked, blocked_reason=fix-loop:*` → route dispatches `spawn:implement-fix`. Bump `retries.implement-fix` on return (max 1).
- other `blocked` → relay, wait for user.

## Error handling

- state file unchanged after agent returns → `agent:<phase> failed. state unchanged. debug manually.`
- invalid JSON → `state corrupted. manual recovery: <STATE_PATH>`
- `done-pipeline` exit 2 → spawn done-fix with findings only (not full done.md prompt)
- `implement-fix` returns `blocked=fix-loop-retry` → relay to user, STOP.

## User interaction

- **high effort only**: after `init:complete` → present plan, wait for ack. not needed for medium (auto-approved in preflight).
- **parent mode**: single consolidated ack for all subtasks. no per-subtask ack.
- **blocked (non-fix-loop, non-turn-budget)**: relay reason, wait, update state, re-route.
- **never** interrupt an agent mid-execution.

Propose session title:
- single: `⌛ ak-$TICKET - <state.title>`
- parent: `⌛ ak-$TICKET (N subtasks) - <parent.title>`
