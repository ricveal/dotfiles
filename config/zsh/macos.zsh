# macOS-only zsh settings, sourced by config/zsh/zshrc.
MACOS_ZSH_LOADED=1

# Scripts for this OS only
path=("$DOTFILES/bin/macos" $path)

path=("$HOME/bin" $path)

export GPG_TTY=$(tty)

# Android development
export ANDROID_HOME=$HOME/Library/Android/sdk
path+=("$ANDROID_HOME/emulator" "$ANDROID_HOME/platform-tools")

# Go
export GOPATH=$HOME/golang
path+=("$GOPATH/bin")

# LM Studio CLI (lms)
path+=("$HOME/.lmstudio/bin")

# Opt out of Azure Functions Core Tools telemetry
export FUNCTIONS_CORE_TOOLS_TELEMETRY_OPTOUT=true
