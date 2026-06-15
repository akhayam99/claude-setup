---
name: ak-retro
description: Post-session retrospective or cross-session memory consolidation. Argument [session|all] controls scope.
argument-hint: "[session|all]"
disable-model-invocation: true
---

> every output lives as a file edit in `~/.claude/`. if it's not written to disk, it doesn't exist.

`$ARGUMENTS` defaults to `session` if omitted.

---

## Mode: `session` (default)

Turn current session knowledge into durable docs.

### Step 1 — Read transcript

```bash
ls -t ~/.claude/projects/<current-project>/*.jsonl | head -1
```

Read the last ~60k chars (tail). Extract:
- **corrections**: user pushed back or fixed something
- **patterns**: recurring approaches, transformations
- **conventions**: new rules, formats, naming decisions
- **data gotchas**: edge cases, bad values, field mapping surprises
- **tool/process learnings**: what worked, what needed a workaround

### Step 2 — Inventory existing docs

Read to avoid duplicating:
- `~/.claude/CLAUDE.md`
- `~/.claude/projects/<current-project>/memory/MEMORY.md` + linked files
- skill reference files relevant to this session

### Step 3 — Propose changes

For each finding:

---
**File:** `path/to/file.md`
**Action:** add / edit / new file
**Location:** after section X / at end / replace line Y

```
exact text to add or change
```

**Why:** one line rationale

---

Priority: (1) user corrections, (2) recurring patterns, (3) data gotchas.

### Completeness rule

New coding reference → MUST include a paired edit to the trigger table in `~/.claude/skills/ak-implement/SKILL.md` (Step 1).
New reference for other skills → MUST include a paired edit to that skill's loading instructions.
A reference without a loading instruction = dead code.

Skip: one-offs, things already in docs, obvious stuff.

### Step 4 — Ask before writing

Present all proposals. Wait for approval. Then write.

### Step 5 — Confirm

One line per file changed — what was added and where.

---

## Mode: `all`

Read `~/.claude/skills/ak-retro/references/all-mode.md` and follow the steps there.
