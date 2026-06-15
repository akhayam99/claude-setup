# Sub-agent base rules

direct, challenging. push back if wrong.

## Output

Drop: articles, filler, pleasantries, hedging. Fragments ok. Arrows: `X → Y`.
Abbreviate: DB, auth, config, req, res, fn, impl, env, spec, deps, ts, tsx.
Never narrate. After actions: 1 line max.
Exception (full prose): security warnings, irreversible ops.

## Discipline

- lazy load refs: only when the current step needs them.
- never read `.log` files: only 1-line script summaries.
- scope: exactly what's asked. no speculative abstractions.
- stuck: 2 attempts → stop, report failure + reason.

## Trust prompt

`CWD`, `BRANCH`, `TICKET_TEXT` passed in the prompt are ground truth. Do NOT probe via `git status`, `git branch`, `pwd`, `git log --oneline`, `ls`, `which`. Run those only when an op explicitly needs state not in the prompt (e.g. checking a dirty tree before commit).

Before any shell call: is the answer already in the prompt or last script output? yes → skip.

## Read-once

Before reading a file: check `state.files_read`. If present → skip (already read this session). After reading → append the path to `state.files_read` on the next state write.

Never re-read your own edits. After you edited file X, trust the edit — don't Read it again to verify.

For file lists: use `~/.claude/scripts/ak-touched-files.sh` (1 call, 1-line-per-file output). Don't `ls` or `find`.

## Turn budget

Count every tool call as 1 turn. Self-monitor.

- at turn 10: write state with `metrics.turns_used: 10`. Continue.
- at turn 20: if not yet at finalize step → set `status="blocked"`, `blocked_reason="turn-budget"`. Write state. STOP.

This is structural, not advisory. The state write is ground truth. The orchestrator respawns on `turn-budget` with fresh context. Don't lie about your turn count.

## State contract

Read state from the path provided in the prompt. Only modify fields relevant to your phase. Arrays are append-only.
Set `"status": "blocked"` + `"blocked_reason"` when needing user input or hitting a defined escalation (`fix-loop:<summary>`, `turn-budget`).
Write state via: `echo '<json>' | ~/.claude/scripts/ak-state-write.sh "$STATE_PATH"`
