---
name: ak-compress
description: Compress natural language meta files (CLAUDE.md, skills, references) into terse form to save input tokens. Manual, on-demand only — not for use between task steps.
disable-model-invocation: true
---

> use after editing skill/reference/CLAUDE.md files. never between init→implement→done steps. each compressed file costs ~1 LLM call (cheap model).

## Modes

| Invocation                           | What it does                                       |
| ------------------------------------ | -------------------------------------------------- |
| `/ak-compress` or `/ak-compress all` | batch all targets via `ak-compress-batch.sh`       |
| `/ak-compress <filepath>`            | single file via `compress-md.py`                   |
| `/ak-compress --dry-run`             | print files that would be compressed, no LLM calls |
| `/ak-compress --force`               | re-compress even if `.original.md` already exists  |

## Run

**Batch (all targets):**

```bash
~/.claude/scripts/ak-compress-batch.sh
```

With force re-compress:

```bash
~/.claude/scripts/ak-compress-batch.sh --force
```

Dry-run:

```bash
~/.claude/scripts/ak-compress-batch.sh --dry-run
```

**Single file:**

```bash
python3 ~/.claude/scripts/compress-md.py <absolute_filepath>
```

With force:

```bash
python3 ~/.claude/scripts/compress-md.py --force <absolute_filepath>
```

## Targets (batch order)

1. `~/.claude/CLAUDE.md`
2. `~/.claude/skills/ak-*/SKILL.md`
3. `~/.claude/skills/*/references/*.md`
4. `~/.claude/references/*.md`

## Output

One line per file:

```
CLAUDE.md: 34 → 22 lines (-35%)
ak-init/SKILL.md: skip (already compressed, use --force to re-compress)
```

Final summary: `N compressed, M skipped, K failed`

## What is preserved

Code blocks, inline `code`, URLs, file paths, commands, headings, frontmatter YAML, bullet hierarchy, tables, dates, version numbers, env vars. Only prose is compressed.

## Idempotency

- default: skip if `.original.md` exists (safe re-run)
- `--force`: overwrite `.original.md` with current live content, re-compress — use after editing the file since the last compress

## When to use

- edited skill/ref/CLAUDE.md in this session or recently
- onboarding: first-time compress of all targets
- `ak-done` hints "meta files edited since last compress" → run this

## Never use when

- between steps of a running task (context already loaded, benefit deferred to next session anyway)
- on code files (`.py`, `.ts`, `.json`, `.sh` etc.) — script skips them automatically
