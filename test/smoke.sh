#!/usr/bin/env bash
# Checks a machine after install.sh has run on it.
# Each check fails if its command exits nonzero or prints anything.
set -u

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export PATH="$HOME/.local/bin:$PATH"
if [[ "$(uname -s)" == Darwin ]]; then
  export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
fi

status=0
output=""

# Prints the result of one check, given its exit code and output.
# A check fails if it exited nonzero or printed anything.
report() {
  local exit_code="$1"
  local name="$2"
  local output="$3"

  if [[ $exit_code -eq 0 && -z "$output" ]]; then
    printf 'ok   %s\n' "$name"
  else
    printf 'FAIL %s (exit %s)\n%s\n' "$name" "$exit_code" "$output"
    status=1
  fi
}

omz_auto_update_is_off() {
  local mode
  mode="$(zsh -i -c 'zstyle -L :omz:update mode')"
  [[ "$mode" == *disabled* ]] || echo "oh-my-zsh update mode is not disabled: $mode"
}

neovim_opens_markdown() {
  local file
  file="$(mktemp).md"
  printf '# Title\n' > "$file"
  nvim --headless "$file" "+qa"
  rm -f "$file"
}

ripgrep_is_installed() {
  command -v rg >/dev/null || echo "rg is not on PATH"
}

tmux_loads_plugins() {
  local keys=""
  local attempt

  tmux -L smoke -f "$HOME/.tmux.conf" new-session -d -s smoke || return 1
  # TPM binds the plugin keys in the background, so wait up to 10 seconds for them.
  for attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    keys="$(tmux -L smoke list-keys -T prefix C-s 2>&1)"
    [[ "$keys" == *resurrect* ]] && break
    sleep 0.5
  done
  tmux -L smoke kill-server
  [[ "$keys" == *resurrect* ]] || echo "tmux-resurrect did not bind prefix C-s after $attempt tries: $keys"
}

git_aliases_are_included() {
  [[ "$(git config --get alias.s)" == status ]] || echo "alias.s is missing"
}

agent_instructions_are_linked() {
  local target
  for target in "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md"; do
    [[ "$(readlink "$target")" == "$DOTFILES/AGENTS.md" ]] || echo "$target is not linked"
  done
  [[ "$(readlink "$HOME/AGENTS.md")" != "$DOTFILES/AGENTS.md" ]] || echo "$HOME/AGENTS.md still links to AGENTS.md, so Claude Code loads it twice"
}

# Prints each way the hooks, skills and Codex settings differ between the two agents and this repository.
agents_match_dotfiles() {
  bash "$DOTFILES/agents/install.sh" --check
}

humanize_doc_reminder_hook_adds_context() {
  local output

  output="$(jq -n '{tool_name: "mcp__google__docs_document_create_from_markdown", session_id: "smoke", tool_input: {}}' |
    bash "$DOTFILES/agents/hooks/humanize-doc-reminder.sh")"
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *humanizer:humanize* ]] || echo "unexpected output: $output"
}

github_rules_hook_stops_first_pr_write() {
  local command
  local output

  # The sample command is split so the GitHub rules hook does not flag shell commands that contain this file's text.
  command="gh pr cre""ate --title test"
  output="$(jq -n --arg command "$command" --arg session "smoke-$$" \
    '{tool_name: "Bash", session_id: $session, tool_input: {command: $command}}' |
    bash "$DOTFILES/agents/hooks/github-rules.sh")"
  [[ "$output" == *deny* ]] || echo "hook allowed the write: $output"
}

status_loader_hook_loads_status_file() {
  local repo
  local output

  repo="$(mktemp -d)"
  git init --quiet "$repo"
  mkdir "$repo/.status"
  echo "smoke status" > "$repo/.status/STATUS.md"
  output="$(jq -n --arg cwd "$repo" '{cwd: $cwd}' | bash "$DOTFILES/agents/hooks/status-loader.sh")"
  rm -rf "$repo"
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *"smoke status"* ]] || echo "unexpected output: $output"
}

wezterm_is_configured() {
  [[ -d /Applications/WezTerm.app ]] || echo "WezTerm.app is missing"
  [[ "$(readlink "$HOME/.config/wezterm/wezterm.lua")" == "$DOTFILES/wezterm/wezterm.lua" ]] || echo "wezterm.lua is not linked"
}

nerd_font_is_installed() {
  [[ -e "$HOME/Library/Fonts/HackNerdFont-Regular.ttf" ]] || echo "HackNerdFont-Regular.ttf is not in ~/Library/Fonts"
}

window_manager_is_installed() {
  command -v yabai >/dev/null || echo "yabai is not on PATH"
  command -v skhd >/dev/null || echo "skhd is not on PATH"
}

output="$(zsh -i -c true 2>&1)"; report $? "zsh starts without output" "$output"
output="$(omz_auto_update_is_off 2>&1)"; report $? "oh-my-zsh auto-update is off" "$output"
output="$(nvim --headless "+qa" 2>&1)"; report $? "Neovim starts without installing anything" "$output"
output="$(neovim_opens_markdown 2>&1)"; report $? "Neovim opens Markdown without errors" "$output"
output="$(ripgrep_is_installed 2>&1)"; report $? "ripgrep is installed" "$output"
output="$(tmux_loads_plugins 2>&1)"; report $? "tmux loads its plugins through TPM" "$output"
output="$(git_aliases_are_included 2>&1)"; report $? "git aliases are included" "$output"
output="$(agent_instructions_are_linked 2>&1)"; report $? "agent instructions are linked" "$output"
output="$(agents_match_dotfiles 2>&1)"; report $? "Claude Code and Codex have the dotfiles hooks, skills and settings" "$output"
output="$(github_rules_hook_stops_first_pr_write 2>&1)"; report $? "github-rules hook stops the first PR write" "$output"
output="$(status_loader_hook_loads_status_file 2>&1)"; report $? "status-loader hook loads STATUS.md" "$output"
output="$(humanize_doc_reminder_hook_adds_context 2>&1)"; report $? "humanize-doc-reminder hook adds its reminder" "$output"

if [[ "$(uname -s)" == Darwin ]]; then
  output="$(wezterm_is_configured 2>&1)"; report $? "WezTerm is installed and configured" "$output"
  output="$(nerd_font_is_installed 2>&1)"; report $? "Hack Nerd Font is installed" "$output"
  output="$(window_manager_is_installed 2>&1)"; report $? "yabai and skhd are installed" "$output"
fi

exit $status
