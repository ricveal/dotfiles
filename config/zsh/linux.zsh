# Linux-only zsh settings, sourced by config/zsh/zshrc.
LINUX_ZSH_LOADED=1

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
