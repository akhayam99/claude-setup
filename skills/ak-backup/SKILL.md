---
name: ak-backup
description: Back up .claude/ settings from each project in the workspace.
disable-model-invocation: true
---

> timestamped snapshots of each project's `.claude/` folder into a centralized backup.

## What it does

Scans first-level subdirectories of the workspace root. For each project with `.claude/`, copies contents to:

```
~/.claude/backups/<project-name>/<timestamp>/
```

Timestamp format: `YYYYMMDD-HHmmss`.

## Skips

- `~/.claude/backups/` itself
- worktree directories inside `.claude/`

## Steps

1. Determine workspace root (git repo root or mounted folder).
2. List all first-level subdirectories with a `.claude/` folder.
3. Generate timestamp:
   ```bash
   TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
   ```
4. For each project:
   ```bash
   DEST="$HOME/.claude/backups/<project-name>/$TIMESTAMP"
   mkdir -p "$DEST"
   cp -a "<project-path>/.claude/." "$DEST/"
   ```
5. Print summary: projects backed up (with dest paths), count without `.claude/`.

## Retention

Keep everything. Never delete existing backups.
