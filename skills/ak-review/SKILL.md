---
name: ak-review
description: Unbiased code review. Spawns a subagent with no session context to review the diff and iterates on findings.
disable-model-invocation: true
---

> context isolation: subagent reviews diff without session context — judges code on its merits.

## step 1 — gather diff

```bash
git diff main...HEAD
git diff --name-only main...HEAD
git log --oneline main..HEAD
```

Save raw diff, file list, commit log for subagent prompt.

## step 2 — spawn unbiased review subagent

Use the Agent/Task tool with a **clean context window** — no ticket context, no implementation reasoning.

Read and embed into `{conventions}` (skip if loaded this session):
- `~/.claude/skills/ak-review/references/comment-tone.md`
- `~/.claude/references/graphql-collocation.md`
- `~/.claude/references/design-system-primitives.md`

Read `~/.claude/skills/ak-review/references/review-prompt.md` — fill `{diff}`, `{file_list}`, `{commit_log}`, `{conventions}`.

Do NOT include in the subagent prompt: ticket ID, implementation decisions, user's original request, anything that biases toward "this was right."

## step 3 — present findings and iterate

**`APPROVED`:** report "review passed" → go to step 4.

**`NEEDS_FIXES`:**
1. execute fix plan items in order
2. commit: `fix(review): <description>`
3. re-run steps 1-2 with a fresh subagent
4. max **2 iterations**. if still failing: present remaining issues, stop.

## step 4 — handoff

print `review done. run /ak-done when ready.`
