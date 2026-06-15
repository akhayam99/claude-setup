# State Contract v1

File: `~/.claude/.ak-state/<ticket-id>.json`

## Schema

```json
{
  "v": 1,
  "ticket": "PROJ-123",
  "effort": "low|medium|high",
  "title": "short description from the tracker or user",
  "branch": "ak/proj-123-short-desc",
  "worktree": "/absolute/path/to/worktree",
  "pr": {
    "url": "https://github.com/org/repo/pull/123",
    "number": 123
  },
  "plan": ["step 1", "step 2"],
  "subtasks": [
    { "id": "PROJ-456", "title": "...", "state_path": "~/.claude/.ak-state/proj-456.json" }
  ],
  "refs_loaded": ["mutations", "components"],
  "files_read": ["src/foo.tsx"],
  "phase": "init|init-implement|implement|implement-fix|done",
  "status": "in_progress|blocked|complete|failed",
  "blocked_reason": "optional, set when status=blocked",
  "commits": ["abc1234"],
  "user_acks": {
    "plan": false,
    "estimate": null
  },
  "retries": {
    "init": 0,
    "init-implement": 0,
    "implement": 0,
    "implement-fix": 0,
    "done": 0
  },
  "metrics": {
    "agents_spawned": 0,
    "turns_used": 0,
    "started_at": "2026-01-01T00:00:00Z",
    "kb_per_phase": {
      "init": 0,
      "init-implement": 0,
      "implement": 0,
      "implement-fix": 0,
      "done": 0
    },
    "total_kb": 0
  }
}
```

## Rules

- Orchestrator creates the state file (including `plan` from preflight).
- Sub-agents read + update it (worktree, branch, pr, commits, refs_loaded, files_read, phase, status, metrics.turns_used).
- Arrays (`commits`, `refs_loaded`, `plan`, `files_read`, `subtasks`) are append-only.
- Write via `echo '<json>' | ~/.claude/scripts/ak-state-write.sh <file>` — validates + atomic write.
- `phase` + `status` drive orchestrator routing via `ak-route.sh`.
- `blocked_reason` set by an agent → orchestrator relays to user or dispatches on the value (see conventions below).
- `retries.<phase>` incremented by orchestrator after each retried spawn. Max 1 retry per phase. **Exception**: `blocked_reason=turn-budget` does NOT bump retries — that's rotation, not retry.
- `metrics.agents_spawned` incremented by orchestrator after every `Task` tool return (enforced in the ak-go routing loop).
- `metrics.turns_used` updated by the sub-agent at turn 10 and turn 20 (forced state write, see base.md turn budget rule).
- `metrics.kb_per_phase.<phase>` estimated by orchestrator after agent return (rough estimate from response size).
- `metrics.total_kb` = sum of all `kb_per_phase` values.
- After `ak-done-pipeline` completes: orchestrator moves the file to `.archive/`.
- Non-tracker tasks: use a slug as the ticket ID (e.g. `refactor-auth`).

## Parent mode (subtasks present)

- The parent state file has `subtasks: [{id, title, state_path}]` populated. `phase` stays `init` until all children archive.
- N child state files live alongside the parent, one per subtask. Each is standalone (own ticket, own plan, own phase).
- Orchestrator polls `ak-route.sh <child_path>` for each child. When all children → `archive`: parent → `done:complete` → `archive`.
- Children do NOT have a `subtasks` field (or it's empty).

## `blocked_reason` conventions

| value | meaning | route dispatch |
|---|---|---|
| `fix-loop:<summary>` | 2 consecutive lint/type failures after an edit | `spawn:implement-fix` (fresh session, findings-only) |
| `fix-loop-retry` | `implement-fix` itself failed to fix | relay to user |
| `turn-budget` | agent hit the turn cap (20) without finalizing | respawn same phase (no retry bump) |
| `approach diverges: <reason>` | plan conflict | relay to user |
| `push failed` / other | hard failure | relay to user |

Orchestrator dispatches in `ak-route.sh` by matching the `blocked_reason` prefix/value; unknown values → relay to user.

## Phase transitions

```
medium effort (single):
  init-implement:in_progress → init-implement:complete → script:done → archive

high effort (single):
  init:in_progress → init:complete → [ack:plan] → implement:in_progress → implement:complete → script:done → archive

parent ticket (N subtasks assigned to me):
  init:in_progress (parent) + N × init-implement:in_progress (children, parallel)
  → [ack:plan] for parent (covers all subtasks together)
  → N × init-implement:complete → N × script:done → N × archive
  → parent:done:complete → archive

implement-fix path:
  <any>:blocked (reason=fix-loop:*) → implement-fix:in_progress → implement-fix:complete → script:done → archive

turn-budget rotation:
  <phase>:blocked (reason=turn-budget) → respawn same phase:in_progress (fresh session, no retry bump)

any phase:
  * → blocked (needs user input, or fix-loop, or turn-budget)
  * → failed (hard stop)
```
