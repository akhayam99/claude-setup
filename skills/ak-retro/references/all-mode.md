# ak-retro — mode: all (cross-session consolidation)

Batch scan across sessions. Clean up memory files, remove stale entries, rebuild the index.

## Phase 1 — Orientation

1. Derive the project slug from `pwd`: strip the leading `$HOME/` and replace `/` with `-`.
2. Set the memory path: `MEMORY_DIR=~/.claude/projects/<slug>/memory/`
3. Read all files in `MEMORY_DIR` (`MEMORY.md`, all `*.md`, `last_dream.md` if present).

## Phase 2 — Gather signal

1. List transcripts: `~/.claude/projects/<slug>/*.jsonl`
2. Filter: if `last_dream.md` exists → sessions after that date. Otherwise → 10 most recent.
3. Scan for high-signal moments:
   - **corrections**: "no", "don't", "stop", "instead", "actually", "wait" + redirect
   - **explicit saves**: "remember", "save this", "note that"
   - **recurring patterns** across sessions
   - **architectural decisions**

## Phase 3 — Consolidation

For each memory file:
- **merge** new signals into the appropriate sections
- **fix dates**: relative → absolute ("yesterday" → actual date)
- **remove contradictions**: newer correction wins
- **remove stale**: deleted files, fixed bugs, reversed decisions, expired experiments
- **merge overlaps**: keep the more specific/recent one

## Phase 4 — Prune and index

1. Rebuild `MEMORY.md`: remove dead links, add new files, reorder by frequency, keep under 200 lines.
2. Write `last_dream.md`: `last dream: <YYYY-MM-DD>`

## Safety

- Write only to `MEMORY_DIR` — never touch source code, skills, or CLAUDE.md
- Empty memory file → ask before deleting
- No sessions found → say so and stop
