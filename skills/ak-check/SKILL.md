---
name: ak-check
description: Quality checks (local QA) or CI results (remote). Auto-detects mode from git state. Override with /ak-check qa or /ak-check ci.
argument-hint: "[qa|ci]"
disable-model-invocation: true
---

## Mode detection (auto)

If `$ARGUMENTS` is empty, detect from git state:

```bash
git status --short  # any uncommitted or unpushed changes → qa mode
gh pr list --head "$(git rev-parse --abbrev-ref HEAD)" --state open --json url --jq '.[0].url // empty'
```

- unpushed commits or no PR exists → **qa mode**
- PR exists and branch is pushed → **ci mode**
- user passes `qa` or `ci` → override

---

## Mode: `qa` — local checks

### Step 1 — Get touched files

```bash
~/.claude/scripts/ak-touched-files.sh          # all changed files
~/.claude/scripts/ak-touched-files.sh --ts --tsx  # .ts/.tsx only
~/.claude/scripts/ak-touched-files.sh --ts --tsx --exclude-generated  # skip generated
```

### Step 2 — Run checks

```bash
~/.claude/scripts/ak-qa-run.sh lint   # → "qa ok" or "qa failed: <logfile> (<N> errors)"
~/.claude/scripts/ak-qa-run.sh type
~/.claude/scripts/ak-qa-run.sh test
```

Read ONLY the 1-line result. Never open the logfile unless user asks. If failed: report `qa failed: <logfile>` and stop.

### Step 3 — Generated types

If branch has changes to generated files (e.g. `__generated__/`): keep only changes directly related to current task. Restore unrelated updates:

```bash
git checkout main -- <path/to/generated-file>
```

### Step 4 — Report

All clean: print `qa passed.` and stop.
Failures: list which check failed + logfile path.

Suspense check (load only if touched files contain `useSuspense*`):
→ `~/.claude/skills/ak-check/references/suspense-check.md`

---

## Mode: `ci` — remote CI results

```bash
gh pr checks            # one line per check: name, status, conclusion
gh run watch --exit-status  # block until the latest run completes
```

For a failing run, scope to the failed step only — never dump the full log:

```bash
gh run view --log-failed
```

Read ONLY the summary. Never open full CI logs unless user asks.

If all green: print `ci passed.` and stop.
If failures: list the failing checks.
