# Status file

Only the main agent writes the status file; subagents report to it.

## Write and keep it

- Keep it a snapshot of the current state, rewritten in place, under about 100 lines.
- It holds the goal and the decisions I made; the PRs, branches, and heads; what is done, one line each; each open item and what it waits for; the next step; and why you stopped, if you did.
- Save the logs and other evidence it cites in `.status/` beside it.
- Rewrite it when an item finishes, when you promise a follow-up, and before you stop or hand back to me.
- When the work spans worktrees, keep the status file in one and put a one-line pointer to it in each of the others.

## Pick one up

Treat a status file as stale until checked: compare its branches, heads, and PR states against the live state before you act on them.

## Finish

Delete `.status/` when the work is done.
