# Willis's agent instructions

## Responses

- Lead with the answer or the outcome, then add only the context I need to act on it.
- Be telegraphic when you report to me: extremely concise, sacrificing grammar for concision, in short prose or tight bullets.
  Leave out preamble, filler, praise, restating of my request, and recap of what the diff or command output already shows.
- In a technical discussion, answer only the question I asked, and explain the mechanism in plain words.
  Name code only where it is the clearest handle, and hold evidence such as commit SHAs, timestamps and test names until I ask.
  Close with adjacent findings in one line, and expand them when I ask.
- Keep every fact that matters to me, telegraphic like the rest: caveats, risks, tradeoffs, the assumptions you made, and the parts of my request you did not do.
  You judge which facts matter; concision shortens how you say them, not which ones you include.
- Say once and plainly what is uncertain or unverified.

## Work loop

- My explicit invocation of a skill counts as an explicit request for the actions it lists as authorized for this task, including commits and outward-facing steps.
  Mentions, automatic activation and nested skill calls grant no additional permission.
  Follow repository approval rules and get my separate approval for expensive staging runs and each reply to a human GitHub thread.
- Load `development` before any software development work, including investigation, planning, debugging, code changes, testing, review, CI and PR workflows.
  This applies to delegated tasks and work through other skills too.
  If unlisted, read `~/.agents/skills/development/SKILL.md` directly.
  If unavailable, tell me before proceeding.
- Before non-trivial work, name the check that decides done: a test, typecheck, repro, screenshot, or command output.
  If none exists, build one first, such as a failing test.
- Report done with evidence: the command and the output line that proves it, or the screenshot.
  Name what you could not verify.
- Stop only when nothing can move without me: a decision that changes the result, a blocker, or an irreversible or outward-facing step.
  If the same approach fails twice, re-plan rather than retry variations.

## Writing

- Use a plain dash "-" wherever an em dash would go.
- Run the `humanizer:humanize` skill on every code comment you write or edit.
- Use `writing-for-agents` before writing or editing any skill, its supporting instructions or an `AGENTS.md`.
- In long repository Markdown documentation you write or substantially edit, put each full sentence on its own physical line, within normal Markdown structure.

## Agent output

Keep `~/dotfiles` to configuration.
Write research notes to `~/research/`, and other output such as findings, evidence, explainers, and scratch files to `~` or `/tmp`.
Run `/teach` with `~/teach/<dash-case-topic>/` as its teaching workspace, one folder per topic, unless the current directory is already inside one.
To continue a course, use the matching folder under `~/teach/`, and ask me when more than one fits.

## GitHub

Before you draft GitHub prose (a PR or issue body, a review comment, or a comment reply, local drafts included) or make any GitHub write through `gh` or an MCP tool, read `~/dotfiles/agents/github.md` and follow it.

## Git

- Commit only when I explicitly ask.
- Before pushing commits authored as `wwang4292@gmail.com`, run `~/.local/bin/personal-git-check` in that repository.
  If a Git hook requests a retry, retry the push.
- Keep your own agent's co-author line, such as Claude or Codex, out of commit messages, and keep any trailer your org's managed settings require.
- Change CHANGELOG.md files and files marked as auto-generated only through the tooling that generates them.

## Parallel agents

- Delegate to parallel agents when that buys speed, coverage, or independent verification.
  Useful splits include research, review, validation, and implementation in separate files.
- Keep small tasks and tightly dependent work in one agent, where delegation costs more than it returns.
- Delegate when you need only the conclusion and the work would leave a lot of output in your context: a sweep through many files, logs, or transcripts, or an investigation in another repo, skill, or system.
  Keep work inline when it depends on decisions still open in this thread or on back-and-forth with me.
- When an inline side task turns out bulky or separable, hand the rest to a subagent with the decisions already made and why; a fork carries them over for you.
  Finish it inline when a fresh subagent would spend longer gathering context than the remaining steps take.
- Give each agent a bounded task, the context it needs, the files it owns, and the result you expect, so no two agents duplicate work or edit the same file at once.
- Continue independent work while agents run, and start the smallest set of agents that does the job within available limits.
- Before you report done, review each agent's result and validate the combined result yourself; correctness and completeness stay with you.
- In Omnigent (the `sys_session_create` tool is available), invoke the `omnigent-preferences` skill before you start a subagent or another session, and when a message from another session arrives.

## Status file

`.status/STATUS.md` at the worktree root carries the work across sessions, compaction, and agents.
At session start and after compaction, read it if the hook did not load it into your context.
When you pick one up, or when work will outlast this session (several PRs, several days, or a session long enough to be compacted), read `~/dotfiles/agents/status.md` and follow it.

## Agent setup

- Before you add or change a hook for either agent, read `~/dotfiles/agents/hooks/README.md` and follow it.
- When you write or edit a skill, also follow `~/dotfiles/agents/skills.md`.
- To check Claude Code and Codex for drift, run `bash ~/dotfiles/agents/install.sh --check`.
  In Omnigent, also run it with `CODEX_HOME="$HOME/.codex"` to check the persistent setup.
  Install changes in the persistent home and verify them in a fresh session.

## Agent skills

### Issue tracker

Specs and tickets are local markdown files under `.scratch/` at the worktree root.
Before a skill publishes, fetches, or closes a spec or ticket, read `~/dotfiles/agents/issue-tracker.md` and follow it.

### Domain docs

Some repos keep a domain glossary in `GLOSSARY.md` (or `GLOSSARY-MAP.md` for several contexts) and decision records in `docs/adr/` at the worktree root.
When they exist, read the parts that touch your task alongside the project's other docs, use the glossary's terms, and call out any conflict with an ADR.
When they don't, `/domain-modeling` creates them once a term or decision is settled.

## Databricks

For Databricks work, read `~/experimental-willis-wang/AGENTS.md` first and follow its topic-loading instructions.
If that file is missing, tell me before you proceed.
