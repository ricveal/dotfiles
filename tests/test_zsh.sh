# config/zsh/zshrc: one zsh config for every OS.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
Z="$REPO/config/zsh"

# zi <cmd> — run <cmd> in an interactive zsh that loads the repo's zshrc, in the
# current (test) HOME and a clean environment; stdout and stderr together.
# ZI_PATH (default: the shims dir and the system's) and ZI_ENV (extra VAR=value
# words) adjust it.
zi() {
  mkdir -p "$HOME/zdot"
  # Silent stand-ins for the tools zshrc initialises: their real init scripts
  # need a line editor, which `zsh -i -c` doesn't have (checked for real in a
  # terminal instead)
  local t; for t in mise zoxide fzf starship; do [[ -e $HOME/shims/$t ]] || shim "$t" 'exit 0'; done
  echo "source $Z/zshrc" > "$HOME/zdot/.zshrc"
  env -i HOME="$HOME" TERM=xterm-256color PATH="${ZI_PATH:-$HOME/shims:/usr/bin:/bin}" \
    ZDOTDIR="$HOME/zdot" ${ZI_ENV:-} zsh -i -c "$1" 2>&1
}

# --- Task 1: skeleton
mk_home
assert_eq "ok" "$(zi 'echo ok')" "zshrc starts without errors"
assert_eq "$REPO" "$(zi 'echo $DOTFILES')" "DOTFILES points at the repo"
assert_eq "1" "$(zi 'alias gs' | grep -c 'git status')" "shared aliases load"
assert_eq "y" "$(zi 'typeset -f mg >/dev/null && echo y')" "shared functions load"
[[ $OSTYPE == linux* ]] && assert_eq "1" "$(zi 'echo $LINUX_ZSH_LOADED')" "linux.zsh loads on Linux"
assert_eq "1" "$(env -i HOME="$HOME" PATH=/usr/bin:/bin zsh -f -i -c "OSTYPE=darwin23; source $Z/zshrc 2>/dev/null; echo \$MACOS_ZSH_LOADED" 2>/dev/null | tail -1)" "macos.zsh loads on macOS"
assert_eq "1" "$(zi 'source $ZDOTDIR/.zshrc; echo $PATH' | tail -1 | tr : '\n' | grep -cx "$REPO/bin")" "PATH entries stay unique"
mkdir -p "$HOME/.config/zsh/conf.d"; echo 'export LAYER_Z=1' > "$HOME/.config/zsh/conf.d/z.sh"
assert_eq "1" "$(zi 'echo $LAYER_Z')" "zshrc loads layers"
assert_eq "es_ES.UTF-8 nvim" "$(zi 'echo $LANG $EDITOR')" "language and editor"

# --- Task 2: history, options, keys, completion
mk_home
opts=$(zi 'setopt')
for o in sharehistory incappendhistory extendedhistory histignorealldups histignorespace \
  histreduceblanks histverify autocd correct completeinword alwaystoend; do
  assert_eq "1" "$(echo "$opts" | grep -cx "$o")" "option $o"
done
assert_eq "32768 32768" "$(zi 'echo $HISTSIZE $SAVEHIST')" "history keeps 32768 lines"
assert_eq "$HOME/.zsh_history" "$(zi 'echo $HISTFILE')" "history file per machine, in HOME"
assert_eq "(ls|pwd|cd)*" "$(zi 'echo $HISTORY_IGNORE')" "ls, pwd and cd not recorded"
assert_eq "bindkey -A emacs main" "$(zi 'bindkey -lL main')" "usual Ctrl+A/E/R keys (emacs keymap)"
assert_eq "1" "$(zi 'bindkey "^[[Z"' | grep -c reverse-menu-complete)" "Shift+Tab goes back in the menu"
assert_eq "1" "$(zi 'zstyle -L ":completion:*" matcher-list' | grep -cF 'm:{a-zA-Z}={A-Za-z}')" "case-insensitive completion"
assert_eq "1" "$(zi 'zstyle -L ":completion:*" menu' | grep -c select)" "completion menu selection"
assert_eq "1" "$(zi 'alias history' | grep -c 'fc -l.*%d/%m/%Y')" "history shows dd/mm/yyyy dates"
[[ $OSTYPE == linux* ]] && assert_eq "1" "$(zi 'zstyle -L ":completion:*:-command-:*" ignored-patterns' | grep -c 'omarchy-')" "omarchy-* commands hidden from completion on Linux"

# --- Task 3: plugins from system packages (Arch and Homebrew layouts)
fake_plugin() { mkdir -p "$(dirname "$HOME/plugins/$1")"; printf '%s\n' "echo ${2:-$1} >> \$HOME/plugins.log" "${3:-}" > "$HOME/plugins/$1"; }
mk_home
fake_plugin zsh-autosuggestions/zsh-autosuggestions.zsh autosuggestions
fake_plugin zsh-history-substring-search/zsh-history-substring-search.zsh substring \
  'history-substring-search-up() {}; history-substring-search-down() {}; zle -N history-substring-search-up; zle -N history-substring-search-down'
fake_plugin fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh highlighting   # Arch (AUR)
mkdir -p "$HOME/plugins/zsh-completions"; echo '#compdef fakecmd' > "$HOME/plugins/zsh-completions/_fakecmd"  # Homebrew
ZI_ENV="ZSH_PLUGIN_PATH=$HOME/plugins" zi 'echo ok' >/dev/null
assert_eq "autosuggestions substring highlighting" "$(tr '\n' ' ' < "$HOME/plugins.log" | sed 's/ $//')" "plugins load, syntax highlighting last"
assert_eq "1" "$(ZI_ENV="ZSH_PLUGIN_PATH=$HOME/plugins" zi 'echo ${_comps[fakecmd]}' | grep -c _fakecmd)" "zsh-completions definitions reach compinit"
assert_eq "1" "$(ZI_ENV="ZSH_PLUGIN_PATH=$HOME/plugins" zi 'bindkey "^[[A"' | grep -c history-substring-search-up)" "Up searches history by substring"
rm -rf "$HOME/plugins"; mkdir -p "$HOME/plugins"
fake_plugin zsh-fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh brew-highlighting   # Homebrew
ZI_ENV="ZSH_PLUGIN_PATH=$HOME/plugins" zi 'echo ok' >/dev/null
assert_eq "1" "$(grep -c brew-highlighting "$HOME/plugins.log")" "Homebrew's fast-syntax-highlighting path"
assert_eq "ok" "$(ZI_ENV="ZSH_PLUGIN_PATH=$HOME/none" zi 'echo ok')" "missing plugins print nothing"
assert_eq "1" "$(ZI_ENV="ZSH_PLUGIN_PATH=$HOME/none" zi 'bindkey "^[[A"' | grep -c history-search-backward)" "Up searches by prefix without the plugin"
B="$REPO/Brewfile"
for p in zsh-autosuggestions zsh-fast-syntax-highlighting zsh-history-substring-search zsh-completions; do
  assert_eq "1" "$(grep -c "^brew \"$p\"" "$B")" "Brewfile installs $p"
done

PATH=$ORIG_PATH
finish
