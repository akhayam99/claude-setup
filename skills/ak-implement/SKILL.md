---
name: ak-implement
description: Execute the implementation for the current task. Lazy-loads references only on exact trigger match. Auto-chains into ak-done.
---

## Step 0 — Worktree health check

```bash
~/.claude/scripts/ak-worktree-ensure.sh "$TICKET" "$DESC"
```

Handles node_modules check and .env copy in one idempotent call. Wait for completion before proceeding.

## Step 1 — References (lazy)

Only if change touches `.ts`/`.tsx`. Load a reference **only if trigger matches exactly**. If unsure, skip and ask. Skip entirely for docs, config, infra-only changes.

| Trigger | Reference | TL;DR |
|---|---|---|
| GraphQL mutations/queries | `references/mutations.md` | colocate mutation.gql, no wrapper hooks |
| UI components, JSX, styled components | `references/components.md` | design-system primitives over native elements, tokens not hex |
| v1/v2 mutation splits | `references/mutations.md` | split into index router + control + variant |
| orchestration hooks calling mutations (create, update, cancel, delete) | `references/mutations.md` | evict parent entity in a transition after mutation success |
| `useSuspenseQuery`, `useSuspenseFragment`, any `useSuspense*` | `references/components.md` | split into Content (hook) + exported wrapper (ErrorBoundary > Suspense) |
| props types, hook extraction, TypeScript structuring | `references/components.md` | single export → `Props`, multi → specific names. if it calls a hook, it IS a hook |
| new components, adding files, splitting large files | `references/components.md` | one export per file, 200-line soft limit |
| virtual form fields, form.register in effects, useFormContext in deps | `references/forms.md` | register via ref (not form in deps), unregister+restore on unmount |

## Step 2 — Confirm approach

Short plan before writing code:
- what's changing and in what order
- risks or tricky parts
- if it diverges from the plan, flag and wait

## Step 3 — Implement

Follow conventions from the project's `AGENTS.md` and loaded references. Keep code short — 3 lines over 10. No padding, no over-engineering.

Commit as you go. Load `~/.claude/references/git-conventions.md` only when drafting a commit message.

## Step 4 — Self-check

- satisfies all acceptance criteria?
- edge cases covered?
- leftover debug/temp logging?
- narrative comments? rewrite code instead. `// TODO (@ak):` stays.

## Step 5 — Handoff

Print: `implementation done. proceeding to /ak-done.` → auto-invoke `/ak-done`.

User can interrupt to run `/ak-check` or `/ak-review` first.
