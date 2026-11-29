# Linux-only zsh settings, sourced by config/zsh/zshrc.
LINUX_ZSH_LOADED=1

# Scripts for this OS only
path=("$DOTFILES/bin/linux" $path)

# Omarchy: its omarchy-* commands stay out of command completion, and Tab
# completes `omarchy <group> <action>` routes (from omarchy-zsh's zoptions)
zstyle ':completion:*:-command-:*' ignored-patterns 'omarchy-*'
typeset -gi _omarchy_tab_route_active=0

_omarchy-route-complete-or-expand() {
  emulate -L zsh
  setopt extended_glob
  unsetopt beep

  local trigger="${FZF_COMPLETION_TRIGGER-'**'}"
  if [[ -n $trigger && $LBUFFER == *$trigger && ${+widgets[fzf-completion]} -eq 1 ]]; then
    zle fzf-completion
    return $?
  fi

  if [[ $LASTWIDGET == _omarchy-route-complete-or-expand && $_omarchy_tab_route_active -eq 1 ]]; then
    setopt auto_list
    zstyle ':completion:*' menu select
    zle menu-complete
    zle menu-select
    return $?
  fi

  _omarchy_tab_route_active=0

  if [[ -z $RBUFFER && $LBUFFER == omarchy[[:space:]]* && $LBUFFER != *[[:space:]] ]]; then
    local current="${LBUFFER##*[[:space:]]}"
    if [[ -n $current && $current != -* ]]; then
      unsetopt auto_list bash_auto_list
      zstyle ':completion:*' menu yes
      zle menu-complete
      _omarchy_tab_route_active=1
      return $?
    fi
  fi

  setopt auto_list
  zstyle ':completion:*' menu select
  zle expand-or-complete
}
zle -N _omarchy-route-complete-or-expand

_omarchy-bind-tab-completion() {
  bindkey '^I' _omarchy-route-complete-or-expand
}
_omarchy-bind-tab-completion

# fzf's zsh completion script is loaded later by shell/inits and also binds
# Tab. Re-apply Omarchy's Tab widget after startup; the widget above still
# delegates to fzf when the configured fzf trigger (default: **) is present.
autoload -Uz add-zsh-hook
add-zsh-hook precmd _omarchy-bind-tab-completion

# Open files with the desktop's default app, like macOS's open
open() (
  xdg-open "$@" >/dev/null 2>&1 &
)

# Write iso file to sd card
iso2sd() {
  if (( $# < 1 )); then
    echo "Usage: iso2sd <input_file> [output_device]"
    echo "Example: iso2sd ~/Downloads/ubuntu-25.04-desktop-amd64.iso /dev/sda"
    return 1
  fi

  local iso="$1"
  local drive="$2"

  if [[ -z $drive ]]; then
    local available_sds=$(lsblk -dpno NAME | grep -E '/dev/sd')

    if [[ -z $available_sds ]]; then
      echo "No SD drives found and no drive specified"
      return 1
    fi

    if command -v fzf &> /dev/null; then
      drive=$(printf "%s\n" "$available_sds" | fzf --prompt="Select drive: ")
    else
      echo "Specify a drive:"
      printf "%s\n" "$available_sds"
      return 1
    fi

    if [[ -z $drive ]]; then
      echo "No drive selected"
      return 1
    fi
  fi

  sudo dd bs=4M status=progress oflag=sync if="$iso" of="$drive"
  sudo eject "$drive"
}

# Format an entire drive for a single partition using exFAT
format-drive() {
  if (( $# != 2 )); then
    echo "Usage: format-drive <device> <name>"
    echo "Example: format-drive /dev/sda 'My Stuff'"
    echo -e "\nAvailable drives:"
    lsblk -d -o NAME -n | awk '{print "/dev/"$1}'
  else
    echo "WARNING: This will completely erase all data on $1 and label it '$2'."
    # bin/confirm: zsh's read -p reads from a coprocess, not a prompt
    if confirm "Are you sure you want to continue?"; then
      sudo wipefs -a "$1"
      sudo dd if=/dev/zero of="$1" bs=1M count=100 status=progress
      sudo parted -s "$1" mklabel gpt
      sudo parted -s "$1" mkpart primary 1MiB 100%
      sudo parted -s "$1" set 1 msftdata on

      partition="$([[ $1 == *"nvme"* ]] && echo "${1}p1" || echo "${1}1")"
      sudo partprobe "$1" || true
      sudo udevadm settle || true

      sudo mkfs.exfat -n "$2" "$partition"

      echo "Drive $1 formatted as exFAT and labeled '$2'."
    fi
  fi
}
