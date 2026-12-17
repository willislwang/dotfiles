# Portable skills

Write personal skills for both Claude Code and Codex.
These rules sit on top of the `writing-for-agents` skill, which covers how to write the skill itself.

## Install

Install a personal skill as `~/.agents/skills/<name>`, either a directory or a symlink to one in a repository.
Codex reads `~/.agents/skills` itself.
Then run `bash ~/dotfiles/agents/install.sh`, which links the skill into `~/.claude/skills` for Claude Code.

## Frontmatter

- `name` matches the directory name and is at most 64 characters.
- `description` is required: Codex skips a skill without one.
  Codex fits all skills' descriptions into one budget and cuts long ones short, so put the trigger ("Use when ...") at the start.
- An explicit-only skill sets `disable-model-invocation: true` for Claude Code and ships `agents/openai.yaml` for Codex:

  ```yaml
  policy:
    allow_implicit_invocation: false
  ```

- Codex ignores the other Claude Code keys (`allowed-tools`, `argument-hint`, `model`, `effort`, `context`, `agent`, `hooks`), so the skill works without them.

## Body

- Name the action, and leave the tool to the agent that runs the skill:

  | Action | Claude Code | Codex |
  |---|---|---|
  | Ask the user | `AskUserQuestion` | a direct question |
  | Start a subagent | `Agent` | `spawn_agent` |
  | Message or wait for a subagent | `SendMessage`, task notifications | `send_input`, `wait_agent` |
  | Load another skill | `Skill`, `/<name>` | `$<name>`, or read its `SKILL.md` |
  | Track steps | task list | `update_plan` |
  | Edit a file | `Edit`, `Write` | `apply_patch` |

- Codex passes the body to the model as written, with no `$ARGUMENTS`, `$1` or `` !`command` `` substitution.
  Write "take the target from the user's request" or "run `command` and read its output" instead.
- Refer to bundled files by their path relative to the skill directory.
- Give background work a foreground path: Claude Code's background agents, `Monitor` and `ScheduleWakeup` have no Codex counterpart, so say what to run and wait for when they are missing.
- A skill that edits agent instructions edits `AGENTS.md`, which both agents read.

## Check

`bash ~/dotfiles/agents/install.sh --check` reports a personal skill that is missing from `~/.claude/skills`, lacks a description, has a name that differs from its directory, or sets `disable-model-invocation` without `agents/openai.yaml`.
The frontmatter checks skip skills installed by the `skills` CLI.
With Codex on PATH, the checker also verifies that Codex loads each skill in the shared and Claude Code skill directories, including upstream skills.
It compares resolved paths so aliases and symlinks count once.
