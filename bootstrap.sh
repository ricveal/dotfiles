#!/usr/bin/env bash
#
# Set up a new machine: a Mac (Apple Silicon, macOS 26+) or an Omarchy (Arch
# Linux) install. Run once:
#
#   curl -fsSL https://raw.githubusercontent.com/ricveal/dotfiles/main/bootstrap.sh | bash
#
# Interactive: asks for the admin password, waits while you add the SSH key to
# GitHub (and, on macOS, log in to the App Store), and runs `gh auth login`.

set -euo pipefail

DOTFILES="${HOME}/dotfiles"
OS="$(uname -s)"

step() { printf '\n==> %s\n' "$1"; }
pause() { printf '%s Press <ENTER> to continue.' "$1"; read -r _ </dev/tty; }

# Ask for the admin password upfront and keep sudo alive until the script ends
sudo -v
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

###############################################################################
# 1. Homebrew (macOS; Omarchy already has pacman, yay and git)                #
###############################################################################

if [[ "$OS" == Darwin ]]; then
  step "Installing Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "${HOME}/.zprofile"
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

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

if [[ "$OS" == Darwin ]]; then
  step "Installing Rosetta"
  softwareupdate --install-rosetta --agree-to-license

  # mas needs an App Store session for the `mas` entries in the Brewfile
  open -a "App Store"
  pause "Log in to the App Store."

  step "Installing Brewfile packages"
  # One failed entry (e.g. an App Store app not on this Apple ID) must not stop the setup
  brew bundle --file "${DOTFILES}/Brewfile" || echo "Some Brewfile entries failed: re-run 'brew bundle' later."
else
  step "Installing Archfile packages"
  # Also the Brewfile's VS Code extensions. A failed AUR build must not stop the setup
  "${DOTFILES}/bin/linux/pkg-install" || echo "Some packages failed: re-run pkg-install later."
fi

###############################################################################
# 4. Config links                                                             #
###############################################################################

step "Linking config files"
"${DOTFILES}/bin/dotfiles-link"

###############################################################################
# 5. Shell                                                                    #
###############################################################################

# zsh plugins and starship come from the Brewfile or the Archfile;
# config/zsh/zshrc loads them
if [[ "$OS" == Darwin ]]; then
  touch "${HOME}/.hushlogin"
else
  # Omarchy logs in with bash; its environment also reaches zsh login shells
  # (/etc/profile.d) and the Hyprland session (uwsm)
  step "zsh as the login shell"
  # sudo is already authorized: chsh would prompt on stdin, which is this script
  sudo chsh -s "$(command -v zsh)" "$USER"
  omarchy default terminal ghostty
fi

###############################################################################
# 6. Tools                                                                    #
###############################################################################

step "tmux plugin manager"
[[ -d "${HOME}/.tmux/plugins/tpm" ]] || git clone https://github.com/tmux-plugins/tpm "${HOME}/.tmux/plugins/tpm"

step "mise runtimes"
mise install

if [[ "$OS" == Darwin ]]; then
  # goku watches ~/.config/karabiner.edn and writes into the selected profile of
  # karabiner.json, which doesn't exist until Karabiner-Elements first runs
  step "Karabiner (goku)"
  mkdir -p "${HOME}/.config/karabiner"
  echo '{"profiles": [{"name": "Default", "selected": true}]}' > "${HOME}/.config/karabiner/karabiner.json"
  brew services start goku
  goku
fi

step "GitHub CLI"
# Under `curl | bash` stdin is the script, so prompts must read the terminal
# SSH protocol: HTTPS would add a credential helper to the symlinked .gitconfig
gh auth login -p ssh </dev/tty
gh extension install mislav/gh-branch
gh extension install davidraviv/gh-clean-branches
gh extension install kawarimidoll/gh-graph
gh extension install vilmibm/gh-user-status

step "Agent skills"
"${DOTFILES}/bin/skills-sync" || echo "Some skills failed: re-run skills-sync later."

# The plannotator plugin calls this CLI; the script also adds its skills
# and opencode commands
step "Plannotator CLI"
curl -fsSL https://plannotator.ai/install.sh | bash || echo "Plannotator failed: re-run its install script later."

if [[ "$OS" != Darwin ]]; then
  # The Inbox in its own window. Its port changes, so the launcher reads it;
  # the URL here only names the window class (the port is left out of it)
  step "Plannotator Inbox launcher"
  omarchy webapp install "Plannotator Inbox" http://localhost \
    https://raw.githubusercontent.com/backnotprop/plannotator/main/packages/inbox/assets/tab-icon/face-256.png \
    "${DOTFILES}/bin/linux/plannotator-inbox-app" || echo "Inbox launcher failed: re-run omarchy webapp install later."
fi

step "Claude Code plugins"
"${DOTFILES}/bin/claude-plugins" || echo "Some plugins failed: re-run claude-plugins later."

if [[ "$OS" != Darwin ]]; then
  # The linked configs were reviewed against today's Omarchy defaults
  step "Omarchy drift baseline"
  "${DOTFILES}/bin/linux/omarchy-drift" --reviewed
fi

###############################################################################
# 7. OS preferences and wrap-up                                               #
###############################################################################

if [[ "$OS" == Darwin ]]; then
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
  - Turn on the Plannotator Inbox: plannotator inbox --open
  - Log in to everything (1Password first)
EOF
else
  cat <<'EOF'

Done. Manual steps left:
  - Log out and back in so zsh becomes the login shell
  - Clone any extra dotfiles layers and run their install.sh, then pkg-install
    for their packages
  - Set ~/.config/hypr/monitors.lua for this machine's displays
  - Turn on the Plannotator Inbox: plannotator inbox --open
  - Log in to everything (1Password first)
EOF
fi
