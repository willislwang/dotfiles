# Agent hooks

These hooks run in both Claude Code and Codex.
`manifest.json` lists them, and `../install.sh` registers each one with both agents: in `~/.claude/settings.json` for Claude Code, and under `[hooks]` in `~/.codex/config.toml` for Codex.
Isaac replaces `~/.codex/hooks.json` every time it launches Codex, so a hook registered there disappears.

## Verify an installation

Run `bash ~/dotfiles/agents/install.sh --check` from the workspace where you use Codex.
With Codex installed, the checker asks `codex app-server` for `hooks/list` and `skills/list`.
A hook must appear once, be enabled and have Codex's trust.
Review trust in `/hooks` if the checker reports a problem.
The installer leaves your trust decisions alone.

Omnigent gives sessions their own `CODEX_HOME`.
Use `CODEX_HOME="$HOME/.codex" bash ~/dotfiles/agents/install.sh` to update the persistent setup.
Run the check again in a fresh Omnigent session, since trust keys include the absolute config path.

When the workspace is the home directory, Codex can read both the session copy and `~/.codex/config.toml` as a project config.
The checker reports both registrations.
The status loader uses `once.sh` to load the file once per event even if Codex starts both handlers.
For resume and compaction, the status loader uses the transcript size to distinguish events when the transcript is available.

## Add or change a hook

1. Write the hook as a bash script in this directory that reads the hook payload as JSON on stdin, and make it work in both agents (see below).
2. Append an entry to `manifest.json` with the `event`, the `matcher`, the `script` file name, and the `timeout` in seconds.
   Codex records its trust in a hook by the hook's position among the hooks for the same event, so an entry inserted or moved earlier makes Codex distrust the hooks after it.
3. Run `bash ~/dotfiles/agents/install.sh` and do the steps it prints.
   After any new or changed hook, that includes trusting it in Codex: start Codex and approve it in `/hooks`.
   Codex skips an untrusted hook silently, also under `--yolo`.
4. Add a check to `test/smoke.sh` that pipes a sample payload into the script, like the checks for the other hooks, then run `bash ~/dotfiles/test/smoke.sh`.

Change the dotfiles hooks only through `manifest.json`; the installer reverts other edits to them.
`../install.sh --check` reports any other hook in `~/.claude/settings.json` or in Codex's `config.toml`, since the other agent lacks it.
A hook that belongs to one agent on purpose, such as one another tool installs, goes in `unshared.json` with its command prefix and the reason, and the check skips it.

## Work in both agents

- Payload: both agents send `session_id`, `cwd`, `hook_event_name` and `transcript_path`.
  PreToolUse adds `tool_name` and `tool_input`, and SessionStart adds `source`: `startup`, `resume`, `clear` or `compact`, plus `fork` in Codex.
- Tool names: the shell tool is `Bash`, with the command as a string in `tool_input.command`, and MCP tools are `mcp__<server>__<tool>` in both.
  Codex edits files with `apply_patch`, which also matches `Edit` and `Write`; its `tool_input.command` holds the patch text, in place of `file_path` and `content`.
  Codex has no Read, Grep, Glob, WebFetch or WebSearch tool calls for a hook to match.
- Matchers: a matcher made of letters, digits, `_` and `|` is a list of exact names in both.
  Anything else is a regular expression, which Codex does not anchor.
  Codex ignores the matcher on UserPromptSubmit and Stop.
- Output: `hookSpecificOutput.additionalContext` adds context on SessionStart, UserPromptSubmit, PreToolUse and PostToolUse in both.
  To block a tool call, return `permissionDecision: "deny"` with a `permissionDecisionReason`.
  Codex treats `"ask"` as a failed hook and runs the tool, so a guard denies in place of asking.
- Environment: Claude Code sets `CLAUDECODE` in a hook's environment and Codex does not, so a script that needs different behaviour per agent branches on it.
  `CLAUDE_ENV_FILE` and `CLAUDE_PROJECT_DIR` exist only in Claude Code.
- Timeouts: Codex caps SessionEnd hooks at 3 seconds.
