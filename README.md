# Dotfiles

Cross-platform dotfiles for macOS and Linux.

## Install

```bash
git clone https://github.com/willislwang/dotfiles.git ~/dotfiles
cd ~/dotfiles
bash install.sh
exec zsh
```

On a new Mac, the first `git` command asks to install the Xcode Command Line Tools.
Accept, wait for the install to finish, then run the commands above.
The install script installs Homebrew if it is missing, and the Homebrew installer asks for your password.

On Linux, the install script uses `apt-get`, `dnf`, `pacman`, `apk`, or `zypper`, and it needs `sudo` when packages are missing.

The install script will:
- Install Homebrew on macOS if it is missing.
- Install missing `git`, `curl`, `jq`, zsh, tmux, and ripgrep packages.
- Download a reviewed, checksum-verified Neovim release on Linux and install it under `~/.local/opt`, or install Neovim with Homebrew on macOS.
- Install Oh My Zsh, its plugins, base16-shell, and the tmux plugin manager at reviewed, pinned revisions.
- Install the tmux plugins and the Neovim plugins pinned in `lazy-lock.json`.
- Symlink the zsh, tmux, Neovim, and agent-instruction configs.
- Set up Claude Code and Codex the same way with `agents/install.sh`: register the hooks in `agents/hooks/manifest.json` with both, link the skills in `~/.agents/skills` into `~/.claude/skills`, and show skill descriptions in Codex.
- Back up an existing managed target as `<target>.backup-<timestamp>` before replacing it.
- Add the repository's Git aliases as a global `[include]` without overwriting existing Git configuration.
- On macOS, install WezTerm, Hack Nerd Font, yabai, and skhd, and link their configs.
- Apply the Tomorrow Night scheme to Windows Terminal when running under WSL2.

It ends with a list of the steps it cannot do for you, such as changing the login shell when `chsh` needs a password, or granting yabai and skhd Accessibility access.
Rerunning it is safe.

To update Oh My Zsh or another pinned dependency, change its revision at the top of `install.sh` and rerun it.
Oh My Zsh's own auto-update is turned off so it does not move away from the pin.

## Testing

`test/smoke.sh` checks a machine after an install: that zsh, Neovim, and tmux start cleanly with their plugins, and that the links and agent hooks work.
Run `bash agents/install.sh --check` to check just the agent setup.
It prints each difference it finds and exits nonzero on drift or a failed check.
When Codex is on PATH, the check uses Python 3 and the local Codex app server to verify hook trust, enabled state and skill loading.
Without Codex, it checks files and links only.
Updating an existing Codex config requires Python 3.11 or later to validate the rewrite before replacing the file.
Run `python3 -B -m unittest discover -s test -v` with Python 3.11+ and Codex installed for the isolated installer tests.

`test/docker.sh <image>` installs the repository twice in a fresh container, for example `ubuntu:24.04`, `fedora:41`, or `bash:3.2`, and then runs the smoke test there.
On a network that intercepts TLS, point `EXTRA_CA_CERT` at the interception certificate.
GitHub Actions runs the same tests on those images and on macOS for every push.

## Contents

| Directory | Config |
|-----------|--------|
| `zsh/` | `.zshrc` |
| `git/` | `.gitconfig` (aliases) |
| `tmux/` | `.tmux.conf` |
| `nvim/` | Lua-based `.config/nvim` |
| `wezterm/` | `wezterm.lua` (macOS only) |
| `yabai/` | `.yabairc`, `.skhdrc` (macOS only) |
| `agents/` | Shared agent rules, the hooks that load them, and `install.sh`, which sets up Claude Code and Codex |

## Neovim

On Linux, `bash install.sh --nvim` downloads Neovim v0.12.4 from its official release, verifies its SHA-256 checksum, installs it under `~/.local/opt/nvim-0.12.4`, and links `~/.local/bin/nvim` to it.
`~/.local/bin` is on the managed Zsh PATH on both macOS and Linux.
The Neovim configuration is linked from `nvim/.config/nvim` to `~/.config/nvim`.
The retired Vimscript configuration is retained at `nvim-archived/init.vim` and is not loaded by Neovim.

### Core Keymaps

Press Space and pause to see the available leader mappings in Which Key.

| Key | Action |
|-----|--------|
| `Space e`, `Ctrl-n` | Open the file explorer |
| `Space f`, `Ctrl-Space` | Find files |
| `Space s`, `Ctrl-g` | Search text with ripgrep |
| `Space b` | List open buffers |
| `Space n`, `Space p`, `Space d` | Next, previous, and close buffer |
| `Space g` | Open Neogit |

Text search requires `ripgrep`.
The complete installer installs it, or install it on Ubuntu with `sudo apt-get install ripgrep`.

<sub><sup>Ricardo @aeolyus is my inspiration thanks uwu</sub></sup>
