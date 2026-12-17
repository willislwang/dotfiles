#!/usr/bin/env bash
# Checks a machine after install.sh has run on it.
# Each check fails if its command exits nonzero or prints anything.
set -u

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export DOTFILES
export PATH="$HOME/.local/bin:$PATH"
if [[ "$(uname -s)" == Darwin ]]; then
  export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
fi

status=0

check() {
  local name="$1"
  local output
  local exit_code
  shift

  output="$("$@" 2>&1)"
  exit_code=$?
  if [[ $exit_code -eq 0 && -z "$output" ]]; then
    printf 'ok   %s\n' "$name"
  else
    printf 'FAIL %s (exit %s)\n%s\n' "$name" "$exit_code" "$output"
    status=1
  fi
}

check "zsh starts without output" zsh -i -c true
check "oh-my-zsh auto-update is off" zsh -i -c '[[ "$(zstyle -L ":omz:update" mode)" == *disabled* ]] || echo "update mode is not disabled"'
check "Neovim starts without installing anything" nvim --headless "+qa"
check "Neovim opens Markdown without errors" bash -c 'file="$(mktemp).md"; printf "# Title\n" > "$file"; nvim --headless "$file" "+qa"; rm -f "$file"'
check "ripgrep is installed" bash -c 'command -v rg >/dev/null'
check "tmux loads its plugins through TPM" bash -c '
  tmux -L smoke -f "$HOME/.tmux.conf" new-session -d -s smoke || exit 1
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    keys="$(tmux -L smoke list-keys -T prefix C-s 2>&1)"
    [[ "$keys" == *resurrect* ]] && break
    sleep 0.5
  done
  tmux -L smoke kill-server
  [[ "$keys" == *resurrect* ]] || echo "tmux-resurrect did not bind prefix C-s: $keys"'
check "git aliases are included" bash -c '[[ "$(git config --get alias.s)" == status ]] || echo "alias.s is missing"'
check "agent instructions are linked" bash -c '
  for target in "$HOME/AGENTS.md" "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md"; do
    [[ "$(readlink "$target")" == "$DOTFILES/AGENTS.md" ]] || echo "$target is not linked"
  done'
check "each dotfiles hook is registered once" bash -c '
  jq -r --arg dir "$DOTFILES/agents/hooks/" "[.hooks[][] | .hooks[].command | select(contains(\$dir))] | group_by(.) | map(select(length > 1)) | .[][]" \
    "$HOME/.claude/settings.json" "$HOME/.codex/hooks.json"
  jq -e --arg dir "$DOTFILES/agents/hooks/" "[.hooks.SessionStart[]? | .hooks[].command | select(contains(\$dir))] | length == 1" "$HOME/.claude/settings.json" >/dev/null ||
    echo "status-loader is not registered for Claude Code"'
# The sample command is split so the GitHub rules hook does not flag shell commands that contain this file's text.
check "github-rules hook stops the first PR write" bash -c '
  command="gh pr cre""ate --title test"
  output="$(jq -n --arg command "$command" --arg session "smoke-$$" "{tool_name: \"Bash\", session_id: \$session, tool_input: {command: \$command}}" |
    bash "$DOTFILES/agents/hooks/github-rules.sh")"
  [[ "$output" == *deny* ]] || echo "hook allowed the write: $output"'
check "status-loader hook loads STATUS.md" bash -c '
  repo="$(mktemp -d)"
  git init --quiet "$repo" && mkdir "$repo/.status" && echo "smoke status" > "$repo/.status/STATUS.md"
  output="$(jq -n --arg cwd "$repo" "{cwd: \$cwd}" | bash "$DOTFILES/agents/hooks/status-loader.sh")"
  rm -rf "$repo"
  [[ "$(jq -r .hookSpecificOutput.additionalContext <<<"$output")" == *"smoke status"* ]] || echo "unexpected output: $output"'

if [[ "$(uname -s)" == Darwin ]]; then
  check "WezTerm is installed and configured" bash -c '
    [[ -d /Applications/WezTerm.app ]] || echo "WezTerm.app is missing"
    [[ "$(readlink "$HOME/.config/wezterm/wezterm.lua")" == "$DOTFILES/wezterm/wezterm.lua" ]] || echo "wezterm.lua is not linked"'
  check "Hack Nerd Font is installed" bash -c 'ls "$HOME"/Library/Fonts/HackNerdFont-Regular.ttf >/dev/null'
  check "yabai and skhd are installed" bash -c 'command -v yabai >/dev/null && command -v skhd >/dev/null'
fi

exit $status
