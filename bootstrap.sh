#!/usr/bin/env bash
#
# Set up a new Mac (Apple Silicon, macOS 26+). Run once:
#
#   curl -fsSL https://raw.githubusercontent.com/ricveal/dotfiles/main/bootstrap.sh | bash
#
# Interactive: asks for the admin password, waits while you add the SSH key to
# GitHub and log in to the App Store, and runs `gh auth login`.

set -euo pipefail

DOTFILES="${HOME}/dotfiles"
ZSH_CUSTOM="${HOME}/.oh-my-zsh/custom"

step() { printf '\n==> %s\n' "$1"; }
pause() { printf '%s Press <ENTER> to continue.' "$1"; read -r _ </dev/tty; }

# Ask for the admin password upfront and keep sudo alive until the script ends
sudo -v
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

###############################################################################
# 1. Homebrew                                                                 #
###############################################################################

step "Installing Homebrew"
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "${HOME}/.zprofile"
eval "$(/opt/homebrew/bin/brew shellenv)"

###############################################################################
# 2. SSH key and dotfiles                                                     #
###############################################################################

# The key must be on GitHub before cloning over SSH
step "SSH key"
mkdir -p "${HOME}/.ssh"
if [[ ! -f "${HOME}/.ssh/id_ed25519" ]]; then
  ssh-keygen -t ed25519 -f "${HOME}/.ssh/id_ed25519"
fi
cat "${HOME}/.ssh/id_ed25519.pub"
pause "Add the key above to GitHub (Settings → SSH keys)."

step "Cloning dotfiles"
mkdir -p "${HOME}/code"
git clone git@github.com:ricveal/dotfiles.git "${DOTFILES}"

###############################################################################
# 3. Apps                                                                     #
###############################################################################

step "Installing Rosetta"
softwareupdate --install-rosetta --agree-to-license

# mas needs an App Store session for the `mas` entries in the Brewfile
open -a "App Store"
pause "Log in to the App Store."

step "Installing Brewfile packages"
# One failed entry (e.g. an App Store app not on this Apple ID) must not stop the setup
brew bundle --file "${DOTFILES}/Brewfile" || echo "Some Brewfile entries failed: re-run 'brew bundle' later."

###############################################################################
# 4. Shell                                                                    #
###############################################################################

step "Installing oh-my-zsh, plugins and theme"
RUNZSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended

# Plugins listed in config/bash/macos/rc that oh-my-zsh doesn't ship
git clone https://github.com/zdharma-continuum/fast-syntax-highlighting.git "${ZSH_CUSTOM}/plugins/fast-syntax-highlighting"
git clone https://github.com/zsh-users/zsh-autosuggestions.git "${ZSH_CUSTOM}/plugins/zsh-autosuggestions"
git clone https://github.com/zsh-users/zsh-completions.git "${ZSH_CUSTOM}/plugins/zsh-completions"
git clone https://github.com/unixorn/git-extra-commands.git "${ZSH_CUSTOM}/plugins/git-extra-commands"
git clone https://github.com/zsh-users/zsh-history-substring-search "${ZSH_CUSTOM}/plugins/zsh-history-substring-search"

git clone --depth=1 https://github.com/spaceship-prompt/spaceship-prompt.git "${ZSH_CUSTOM}/themes/spaceship"
ln -s "${ZSH_CUSTOM}/themes/spaceship/spaceship.zsh-theme" "${ZSH_CUSTOM}/themes/spaceship.zsh-theme"

touch "${HOME}/.hushlogin"

###############################################################################
# 5. Config links                                                             #
###############################################################################

step "Linking config files"
# Extension points for extra config layers
mkdir -p "${HOME}/.config/zsh/conf.d" "${HOME}/.config/brewfiles" "${HOME}/.ssh/config.d"
rm -f "${HOME}/.zshrc"
ln -s "${HOME}/dotfiles/config/bash/macos/rc" "${HOME}/.zshrc"
ln -s "${HOME}/dotfiles/config/git/.gitconfig" "${HOME}/.gitconfig"
ln -s "${HOME}/dotfiles/scripts" "${HOME}/scripts"
ln -s "${HOME}/dotfiles/config/.curlrc" "${HOME}/.curlrc"
ln -s "${HOME}/dotfiles/config/.ripgreprc" "${HOME}/.ripgreprc"
mkdir -p "${HOME}/.config/tmux"
ln -s "${HOME}/dotfiles/config/tmux/tmux.conf" "${HOME}/.config/tmux/tmux.conf"
ln -s "${HOME}/dotfiles/config/ghostty" "${HOME}/.config/ghostty"
ln -s "${HOME}/dotfiles/config/wezterm" "${HOME}/.config/wezterm"
ln -s "${HOME}/dotfiles/config/mise" "${HOME}/.config/mise"
ln -s "${HOME}/dotfiles/config/nvim" "${HOME}/.config/nvim"
ln -s "${HOME}/dotfiles/config/aerospace" "${HOME}/.config/aerospace"
ln -s "${HOME}/dotfiles/config/karabiner.edn" "${HOME}/.config/karabiner.edn"
ln -s "${HOME}/dotfiles/config/ssh/config" "${HOME}/.ssh/config"

# Ghostty reads this macOS-only path after ~/.config/ghostty: settings that differ
# on macOS (font-size counts 72 points per inch there, 96 on Linux)
GHOSTTY_MACOS="${HOME}/Library/Application Support/com.mitchellh.ghostty"
mkdir -p "${GHOSTTY_MACOS}"
ln -s "${HOME}/dotfiles/config/ghostty/mac" "${GHOSTTY_MACOS}/config"

# App configs inside folders the apps create on first launch
VSCODE_USER="${HOME}/Library/Application Support/Code/User"
mkdir -p "${VSCODE_USER}" "${HOME}/.config/opencode"
ln -s "${HOME}/dotfiles/config/vscode/settings.json" "${VSCODE_USER}/settings.json"
ln -s "${HOME}/dotfiles/config/vscode/keybindings.json" "${VSCODE_USER}/keybindings.json"
ln -s "${HOME}/dotfiles/config/vscode/snippets" "${VSCODE_USER}/snippets"
ln -s "${HOME}/dotfiles/config/opencode/opencode.json" "${HOME}/.config/opencode/opencode.json"
ln -s "${HOME}/dotfiles/config/opencode/tui.json" "${HOME}/.config/opencode/tui.json"
# OpenCode 2 reads its theme from cli.json; tui.json is for version 1
ln -s "${HOME}/dotfiles/config/opencode/cli.json" "${HOME}/.config/opencode/cli.json"

# Claude Code: generic rules and settings (each dotfiles layer adds its own rules)
mkdir -p "${HOME}/.claude/rules" "${HOME}/.claude/themes"
ln -s "${HOME}/dotfiles/config/claude/rules/general.md" "${HOME}/.claude/rules/general.md"
ln -s "${HOME}/dotfiles/config/claude/settings.json" "${HOME}/.claude/settings.json"
ln -s "${HOME}/dotfiles/config/claude/themes/tokyonight.json" "${HOME}/.claude/themes/tokyonight.json"

###############################################################################
# 6. Tools                                                                    #
###############################################################################

step "tmux plugin manager"
git clone https://github.com/tmux-plugins/tpm "${HOME}/.tmux/plugins/tpm"

step "mise runtimes"
mise install

# goku watches ~/.config/karabiner.edn and writes into the selected profile of
# karabiner.json, which doesn't exist until Karabiner-Elements first runs
step "Karabiner (goku)"
mkdir -p "${HOME}/.config/karabiner"
echo '{"profiles": [{"name": "Default", "selected": true}]}' > "${HOME}/.config/karabiner/karabiner.json"
brew services start goku
goku

step "GitHub CLI"
# Under `curl | bash` stdin is the script, so prompts must read the terminal
# SSH protocol: HTTPS would add a credential helper to the symlinked .gitconfig
gh auth login -p ssh </dev/tty
gh extension install mislav/gh-branch
gh extension install davidraviv/gh-clean-branches
gh extension install kawarimidoll/gh-graph
gh extension install vilmibm/gh-user-status

###############################################################################
# 7. macOS preferences and wrap-up                                            #
###############################################################################

step "macOS preferences"
"${DOTFILES}/macos-defaults.sh"

# A dead wallpaper URL or a denied Finder automation prompt must not hide the checklist
source "${DOTFILES}/wallpaper.sh" || echo "Wallpaper not set: run wallpaper.sh later."

cat <<'EOF'

Done. Manual steps left:
  - Log out and back in so every preference applies
  - System Settings → Screen Saver: pick a built-in saver
  - System Settings → Lock Screen: confirm the saver starts after 5 minutes
  - Install apps not in the Brewfile: AutoFirma, Configurador FNMT
  - Alfred → Settings → Advanced → Set preferences folder: ~/dotfiles/config/alfred
    (reinstall the workflows listed in its third-party-workflows.md)
  - Clone any extra dotfiles layers and run their install.sh
  - Log in to everything (1Password first)
EOF
