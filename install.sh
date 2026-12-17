#!/usr/bin/env bash
# Installs these dotfiles on macOS or Linux.
# Rerunning it is safe: it skips what is already in place and backs up anything it replaces.
set -Eeuo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Update these intentionally after reviewing upstream changes.
HOMEBREW_INSTALLER_REVISION="d8ffea0653ca1f246393a66aeea69383e61ebdeb"
OH_MY_ZSH_REVISION="0912e05c0589d26ea20d79555487900880aad4d5"
ZSH_AUTOSUGGESTIONS_REVISION="85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5"
ZSH_SYNTAX_HIGHLIGHTING_REVISION="1d85c692615a25fe2293bdd44b34c217d5d2bf04"
BASE16_SHELL_REVISION="5c54546e8d349819bdc2854143b815842dee042d"
TPM_REVISION="e261deb1b47614eed3400089ce7197dc68acc4eb"
NEOVIM_VERSION="0.12.4"
NEOVIM_LINUX_X86_64_SHA256="012bf3fcac5ade43914df3f174668bf64d05e049a4f032a388c027b1ebd78628"
NEOVIM_LINUX_ARM64_SHA256="ceb7e88c6b681f0515d135dcdfad54f5eb4373b25ce6172197cd9a69c758063f"

# Manual steps, printed when the install finishes.
next_steps=("Start a new shell: exec zsh")

fail() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

on_error() {
  printf 'Error: installation failed on line %s: %s\n' "$1" "$2" >&2
}
trap 'on_error "$LINENO" "$BASH_COMMAND"' ERR

step() {
  printf '==> %s\n' "$*"
}

case "$(uname -s)" in
  Darwin) OS="macos" ;;
  Linux) OS="linux" ;;
  *) fail "unsupported OS: $(uname -s)" ;;
esac

# The Linux Neovim install links its binary here, and later steps run it.
export PATH="$HOME/.local/bin:$PATH"

run_as_root() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  else
    command -v sudo &>/dev/null || fail "sudo is required to install packages"
    sudo "$@"
  fi
}

package_lists_refreshed=false

install_packages() {
  if [[ "$OS" == "macos" ]]; then
    brew install "$@"
    return
  fi

  if command -v apt-get &>/dev/null; then
    # A fresh system can have empty package lists, so refresh them before the first install.
    if [[ "$package_lists_refreshed" == false ]]; then
      run_as_root apt-get update
      package_lists_refreshed=true
    fi
    run_as_root apt-get install -y "$@"
  elif command -v dnf &>/dev/null; then
    run_as_root dnf install -y "$@"
  elif command -v pacman &>/dev/null; then
    run_as_root pacman -S --needed --noconfirm "$@"
  elif command -v apk &>/dev/null; then
    run_as_root apk add "$@"
  elif command -v zypper &>/dev/null; then
    run_as_root zypper --non-interactive install "$@"
  else
    fail "no supported package manager found; install manually: $*"
  fi
}

ensure_command() {
  local command_name="$1"
  local package_name="$2"

  command -v "$command_name" &>/dev/null || install_packages "$package_name"
  command -v "$command_name" &>/dev/null || fail "$command_name was not installed"
}

# Adds an installed Homebrew to PATH. A new shell only has it there once a shell profile sets it up.
load_homebrew() {
  local brew_bin

  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x "$brew_bin" ]]; then
      eval "$("$brew_bin" shellenv)"
      return 0
    fi
  done
  return 1
}

ensure_homebrew() {
  command -v brew &>/dev/null && return
  load_homebrew && return

  local installer

  step "Installing Homebrew..."
  installer="$(curl --fail --silent --show-error --location \
    "https://raw.githubusercontent.com/Homebrew/install/$HOMEBREW_INSTALLER_REVISION/install.sh")" ||
    fail "could not download the Homebrew installer"
  # The installer also installs the Xcode Command Line Tools, which provide git and make.
  /bin/bash -c "$installer"
  load_homebrew || fail "Homebrew was installed, but brew is not in /opt/homebrew or /usr/local"
}

ensure_command_line_tools() {
  xcode-select -p &>/dev/null && return

  xcode-select --install || true
  fail "the Xcode Command Line Tools are missing; finish the install that just opened, then rerun this script"
}

# Skips the cask when any of the given paths exists.
# Homebrew refuses to install over files it did not put there.
ensure_cask() {
  local cask="$1"
  local installed_path
  shift

  for installed_path in "$@"; do
    [[ -e "$installed_path" ]] && return
  done
  brew list --cask "$cask" &>/dev/null || brew install --cask "$cask"
}

backup_existing_target() {
  local target="$1"
  local backup
  local suffix=1

  [[ -e "$target" || -L "$target" ]] || return 0

  backup="${target}.backup-$(date +%Y%m%d%H%M%S)"
  while [[ -e "$backup" || -L "$backup" ]]; do
    backup="${target}.backup-$(date +%Y%m%d%H%M%S)-${suffix}"
    ((++suffix))
  done

  printf '==> Backing up %s to %s\n' "$target" "$backup"
  mv "$target" "$backup"
}

link_file() {
  local source="$1"
  local target="$2"

  [[ -e "$source" ]] || fail "source does not exist: $source"
  mkdir -p "$(dirname "$target")"
  if [[ -L "$target" && "$(readlink "$target")" == "$source" ]]; then
    return
  fi

  backup_existing_target "$target"
  ln -s "$source" "$target"
}

install_pinned_repo() {
  local repository="$1"
  local revision="$2"
  local destination="$3"

  if [[ -e "$destination" && ! -d "$destination" ]]; then
    fail "repository destination is not a directory: $destination"
  fi

  if [[ ! -d "$destination" ]]; then
    mkdir -p "$(dirname "$destination")"
    git init --quiet "$destination"
    git -C "$destination" remote add origin "$repository"
  elif ! git -C "$destination" rev-parse --is-inside-work-tree &>/dev/null; then
    fail "repository destination is not a Git repository: $destination"
  fi

  if [[ "$(git -C "$destination" rev-parse --verify --quiet HEAD || true)" == "$revision" ]]; then
    return
  fi
  git -C "$destination" fetch --quiet --depth=1 origin "$revision"
  git -C "$destination" checkout --quiet --detach FETCH_HEAD
  [[ "$(git -C "$destination" rev-parse HEAD)" == "$revision" ]] || fail "could not verify $repository revision"
}

install_neovim() {
  # The release binaries need glibc, so musl systems such as Alpine use their own package.
  if [[ "$OS" == "macos" || -e "/lib/ld-musl-$(uname -m).so.1" ]]; then
    ensure_command nvim neovim
    return
  fi

  local architecture
  local asset
  local checksum
  local install_dir="$HOME/.local/opt/nvim-$NEOVIM_VERSION"

  case "$(uname -m)" in
    x86_64) architecture="x86_64" ;;
    aarch64|arm64) architecture="arm64" ;;
    *) fail "unsupported Linux architecture for Neovim: $(uname -m)" ;;
  esac

  asset="nvim-linux-$architecture"
  if [[ "$architecture" == "x86_64" ]]; then
    checksum="$NEOVIM_LINUX_X86_64_SHA256"
  else
    checksum="$NEOVIM_LINUX_ARM64_SHA256"
  fi

  if [[ ! -x "$install_dir/bin/nvim" ]]; then
    ensure_command tar tar
    ensure_command sha256sum coreutils

    (
      local archive
      local extraction_dir
      archive="$(mktemp)"
      extraction_dir="$(mktemp -d)"
      trap 'rm -rf "$archive" "$extraction_dir"' EXIT

      step "Downloading Neovim v$NEOVIM_VERSION..."
      curl --fail --silent --show-error --location --retry 3 --output "$archive" \
        "https://github.com/neovim/neovim/releases/download/v$NEOVIM_VERSION/$asset.tar.gz"
      printf '%s  %s\n' "$checksum" "$archive" | sha256sum --check --status || fail "Neovim checksum verification failed"
      tar -C "$extraction_dir" -xzf "$archive"
      [[ -x "$extraction_dir/$asset/bin/nvim" ]] || fail "Neovim archive did not contain nvim"

      mkdir -p "$(dirname "$install_dir")"
      backup_existing_target "$install_dir"
      mv "$extraction_dir/$asset" "$install_dir"
    )
  fi

  link_file "$install_dir/bin/nvim" "$HOME/.local/bin/nvim"
}

# Installs the plugins pinned in lazy-lock.json, so the first launch does not stop to download them.
install_neovim_plugins() {
  local log
  log="$(mktemp)"

  # Neovim exits 0 even when a plugin fails to install, so check the result through lazy.nvim.
  if ! nvim --headless \
    "+Lazy! install" \
    "+lua local missing = vim.tbl_filter(function(p) return not p._.installed end, require('lazy').plugins()); if #missing > 0 then io.stderr:write('missing plugins: ' .. table.concat(vim.tbl_map(function(p) return p.name end, missing), ', ') .. '\n'); vim.cmd('cquit') end" \
    "+qa" >"$log" 2>&1; then
    tail -n 40 "$log" >&2
    rm -f "$log"
    fail "Neovim plugins did not install"
  fi
  rm -f "$log"
}

login_shell() {
  local account

  if [[ "$OS" == "linux" ]]; then
    account="$(getent passwd "$(id -u)")" || fail "could not determine the configured login shell"
    printf '%s\n' "${account##*:}"
  else
    account="$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null)" || fail "could not determine the configured login shell"
    printf '%s\n' "${account#UserShell: }"
  fi
}

set_login_shell() {
  local zsh_path
  local current_shell
  local shell
  local shell_is_allowed=false

  # macOS ships zsh as its default shell, so keep it even when Homebrew has another zsh on PATH.
  if [[ "$OS" == "macos" ]]; then
    zsh_path="/bin/zsh"
  else
    zsh_path="$(command -v zsh)"
  fi
  current_shell="$(login_shell)"
  [[ "$current_shell" == "$zsh_path" ]] && return

  if [[ -f /etc/shells ]]; then
    while IFS= read -r shell; do
      [[ "$shell" == "$zsh_path" ]] && shell_is_allowed=true
    done < /etc/shells
    if [[ "$shell_is_allowed" == false ]]; then
      next_steps+=("Add $zsh_path to /etc/shells, then make it your login shell: chsh -s $zsh_path")
      return
    fi
  fi

  # chsh asks for a password, which needs a terminal.
  if [[ -t 0 ]]; then
    step "Setting zsh as default shell..."
    chsh -s "$zsh_path" && return
  fi
  next_steps+=("Make zsh your login shell: chsh -s $zsh_path")
}

# Adds a hook to an agent's hook config, replacing any earlier entry for the same command.
# The rest of the file is left alone.
register_hook() {
  local config="$1"
  local event="$2"
  local matcher="$3"
  local command="$4"
  local timeout="$5"
  local tmp

  mkdir -p "$(dirname "$config")"
  [[ -s "$config" ]] || echo '{}' > "$config"
  tmp="$(mktemp)"
  jq --arg event "$event" --arg matcher "$matcher" --arg command "$command" --argjson timeout "$timeout" '
    .hooks[$event] = (
      [(.hooks[$event] // [])[] | select(any(.hooks[]?; .command == $command) | not)]
      + [{matcher: $matcher, hooks: [{type: "command", command: $command, timeout: $timeout}]}]
    )
  ' "$config" > "$tmp"
  cat "$tmp" > "$config"
  rm -f "$tmp"
}

configure_windows_terminal() {
  local terminal_settings
  local settings
  local tomorrow_night

  shopt -s nullglob
  terminal_settings=(/mnt/c/Users/*/AppData/Local/Packages/Microsoft.WindowsTerminal_*/LocalState/settings.json)
  shopt -u nullglob
  settings="${terminal_settings[0]:-}"
  [[ -n "$settings" ]] || return 0

  step "Configuring Windows Terminal..."
  tomorrow_night='{
    "name": "Tomorrow Night",
    "background": "#1D1F21", "foreground": "#C5C8C6",
    "cursorColor": "#C5C8C6", "selectionBackground": "#373B41",
    "black": "#1D1F21", "red": "#CC6666", "green": "#B5BD68",
    "yellow": "#F0C674", "blue": "#81A2BE", "purple": "#B294BB",
    "cyan": "#8ABEB7", "white": "#C5C8C6",
    "brightBlack": "#969896", "brightRed": "#CC6666", "brightGreen": "#B5BD68",
    "brightYellow": "#F0C674", "brightBlue": "#81A2BE", "brightPurple": "#B294BB",
    "brightCyan": "#8ABEB7", "brightWhite": "#FFFFFF"
  }'
  jq --argjson scheme "$tomorrow_night" '
    .schemes = ((.schemes // []) | map(select(.name != "Tomorrow Night")) + [$scheme]) |
    .profiles.defaults.colorScheme = "Tomorrow Night"
  ' "$settings" > "$settings.tmp" && mv "$settings.tmp" "$settings"
}

install_macos_apps() {
  local window_manager_configs_changed=false

  step "Installing WezTerm and Hack Nerd Font..."
  ensure_cask wezterm /Applications/WezTerm.app
  ensure_cask font-hack-nerd-font "$HOME"/Library/Fonts/HackNerdFont*.ttf /Library/Fonts/HackNerdFont*.ttf
  link_file "$DOTFILES/wezterm/wezterm.lua" "$HOME/.config/wezterm/wezterm.lua"

  step "Installing yabai and skhd..."
  ensure_command yabai koekeishiya/formulae/yabai
  ensure_command skhd koekeishiya/formulae/skhd
  if [[ "$(readlink "$HOME/.yabairc" || true)" != "$DOTFILES/yabai/.yabairc" ||
    "$(readlink "$HOME/.skhdrc" || true)" != "$DOTFILES/yabai/.skhdrc" ]]; then
    window_manager_configs_changed=true
  fi
  link_file "$DOTFILES/yabai/.yabairc" "$HOME/.yabairc"
  link_file "$DOTFILES/yabai/.skhdrc" "$HOME/.skhdrc"

  if pgrep -x yabai &>/dev/null && pgrep -x skhd &>/dev/null; then
    if [[ "$window_manager_configs_changed" == true ]]; then
      next_steps+=("Load the new window manager configs: yabai --restart-service && skhd --restart-service")
    fi
  else
    next_steps+=("Start the window manager: yabai --start-service && skhd --start-service, then allow both under System Settings > Privacy & Security > Accessibility")
    next_steps+=("For space switching, which .yabairc loads with 'sudo yabai --load-sa', set up yabai's scripting addition: https://github.com/koekeishiya/yabai/wiki/Installing-yabai-(latest-release)#configure-scripting-addition")
  fi
}

if [[ $# -gt 0 ]]; then
  case "$1" in
    --nvim)
      [[ $# -eq 1 ]] || fail "usage: $0 --nvim"
      step "Detected OS: $OS"
      [[ "$OS" == "macos" ]] && ensure_homebrew
      ensure_command curl curl
      install_neovim
      exit 0
      ;;
    *) fail "usage: $0 [--nvim]" ;;
  esac
fi

step "Detected OS: $OS"

if [[ "$OS" == "macos" ]]; then
  ensure_homebrew
  ensure_command_line_tools
fi

ensure_command git git
ensure_command curl curl
ensure_command jq jq

step "Installing zsh, oh-my-zsh, and plugins..."
ensure_command zsh zsh
install_pinned_repo "https://github.com/ohmyzsh/ohmyzsh.git" "$OH_MY_ZSH_REVISION" "$HOME/.oh-my-zsh"
ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"
install_pinned_repo "https://github.com/zsh-users/zsh-autosuggestions.git" "$ZSH_AUTOSUGGESTIONS_REVISION" "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
install_pinned_repo "https://github.com/zsh-users/zsh-syntax-highlighting.git" "$ZSH_SYNTAX_HIGHLIGHTING_REVISION" "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
install_pinned_repo "https://github.com/tinted-theming/base16-shell.git" "$BASE16_SHELL_REVISION" "$HOME/.config/base16-shell"
link_file "$DOTFILES/zsh/.zshrc" "$HOME/.zshrc"
set_login_shell

step "Installing tmux and its plugins..."
ensure_command tmux tmux
link_file "$DOTFILES/tmux/.tmux.conf" "$HOME/.tmux.conf"
install_pinned_repo "https://github.com/tmux-plugins/tpm.git" "$TPM_REVISION" "$HOME/.tmux/plugins/tpm"
"$HOME/.tmux/plugins/tpm/bin/install_plugins" || fail "tmux plugins did not install"

step "Installing Neovim and its plugins..."
install_neovim
ensure_command rg ripgrep
link_file "$DOTFILES/nvim/.config/nvim" "$HOME/.config/nvim"
install_neovim_plugins

step "Adding git aliases..."
GIT_CONFIG="$DOTFILES/git/.gitconfig"
git_include_exists=false
while IFS= read -r include; do
  [[ "$include" == "$GIT_CONFIG" ]] && git_include_exists=true
done < <(git config --global --get-all include.path 2>/dev/null || true)
if [[ "$git_include_exists" == false ]]; then
  git config --global --add include.path "$GIT_CONFIG"
fi

step "Linking agent instructions and hooks..."
if [[ "$DOTFILES" != "$HOME/dotfiles" ]]; then
  next_steps+=("Move this repository to ~/dotfiles and rerun install.sh: AGENTS.md and the agent hooks point there")
fi
link_file "$DOTFILES/AGENTS.md" "$HOME/AGENTS.md"
link_file "$DOTFILES/AGENTS.md" "$HOME/.claude/CLAUDE.md"
link_file "$DOTFILES/AGENTS.md" "$HOME/.codex/AGENTS.md"
GITHUB_RULES_HOOK="bash $DOTFILES/agents/hooks/github-rules.sh"
STATUS_LOADER_HOOK="bash $DOTFILES/agents/hooks/status-loader.sh"
register_hook "$HOME/.claude/settings.json" PreToolUse 'Bash|mcp__.*github.*' "$GITHUB_RULES_HOOK" 5
register_hook "$HOME/.claude/settings.json" SessionStart 'startup|resume|clear|compact' "$STATUS_LOADER_HOOK" 10
register_hook "$HOME/.codex/hooks.json" PreToolUse '^Bash$|[Gg]it[Hh]ub' "$GITHUB_RULES_HOOK" 5

if [[ "$OS" == "macos" ]]; then
  install_macos_apps
fi

if grep -qi microsoft /proc/version 2>/dev/null; then
  configure_windows_terminal
fi

printf '\nDone. Next steps:\n'
for next_step in "${next_steps[@]}"; do
  printf '  - %s\n' "$next_step"
done
