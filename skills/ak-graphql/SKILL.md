---
name: ak-graphql
description: Regenerate GraphQL types for a workspace after schema changes.
argument-hint: <workspace>
disable-model-invocation: true
---

Argument: workspace name (e.g. `web`). Defaults to `web`.

```bash
yarn workspace ${ARGUMENTS:-web} graphql-types
```

If it fails (backend unreachable): read `~/.claude/skills/ak-graphql/references/backend-recovery.md`. No manual type edits.

## After successful generation

> only stage generated type changes **directly used** in current work.
> restore unrelated backend type updates:
>
> ```bash
> git checkout main -- <path/to/generated-file>
> ```
