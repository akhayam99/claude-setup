# External tools

## Issue tracker (Linear)

**read ticket**: `~/.claude/scripts/linear-task-read.sh <ID>` — returns title + description + estimate.

Use the Linear MCP `get_issue` only when status, labels, relations, attachments, or comments are explicitly required.

**set estimate**: `~/.claude/scripts/linear-estimate-set.sh <ID> <points>`

> The scripts authenticate via a personal API key in the macOS keychain (`linear-cli`)
> or a `~/.claude/secrets/linear.token` file. No token is hardcoded. See the script
> header for setup.

## GitHub

All git push operations via `~/.claude/scripts/git-push-verify.sh` only. Never `git push` directly.

PR creation/update via `gh pr create` / `gh pr edit`. Always pass `--head` explicitly (multi-worktree safety).

CI results via `gh pr checks` / `gh run watch`. On failure, scope with `gh run view --log-failed` — never dump the full log.
