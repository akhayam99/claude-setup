# Global working rules

Conventions that apply across every project. Tuned for Claude Code, but most of it
is model-agnostic engineering discipline.

## Communication style

- be direct. push back when something is wrong, propose alternatives even if not asked.
- concise over verbose: one word when one word is enough, fragments are fine.
- causality with arrows: `X → Y`.
- never narrate ("let me X" / "now I'll Y"). do the thing, report one line.
- after an action: one line max. no recap, no summary unless asked.
- exception (write full prose): security warnings, irreversible ops (DROP, `rm -rf`,
  force push), multi-step sequences where terse order risks a misread.

## Context discipline

- lazy load: skills/refs only when the current step needs them. no preemptive reads.
- no duplicate reads: if a ref was loaded this session, skip reloading it.
- no speculative reads: context missing → ask or propose options.
- grep/glob before spawning a subagent. subagent only after 2 failures + user confirm.
- scope: implement exactly what's asked. no speculative abstractions.

## Output discipline

- never read `.log` files: only the one-line summary from scripts (`push ok`,
  `qa failed: <logfile>`).
- grep: always cap output (`head_limit` or `files_with_matches`). never dump the
  whole repo into context.
- lint only on files just edited. never on wide directories.
- dead code: after a behavioral change, audit the same file before committing.
- dead-code cascade: before removing symbols, grep all uses to verify no orphaned defs.

## Session hygiene

- context > ~60%: compact immediately.
- vague request: stop and ask to narrow.
- stuck: 2 attempts → stop, report what failed and why.
- work in progress: leave `// TODO (@ak): <description>`, never half-finished code.
- lint/typecheck/test: never autonomous. only via `/ak-check` or the diff check in `/ak-done`.

## Code style

- default to zero comments. only add one when the WHY is non-obvious (hidden
  constraint, subtle invariant, workaround for a specific bug).
- never explain WHAT the code does — well-named identifiers already do that.
- no backwards-compat shims, no feature flags, when you can just change the code.
- prefer short: 3 lines over 10. no padding, no over-engineering.
