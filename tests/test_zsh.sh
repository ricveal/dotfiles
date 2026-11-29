# config/zsh/zshrc: one zsh config for every OS.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
Z="$REPO/config/zsh"
# The real starship, before any test shim stands in for it
STARSHIP_BIN=$(command -v starship)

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
assert_eq "$HOME/.config/eza" "$(zi 'echo $EZA_CONFIG_DIR')" "eza reads ~/.config/eza on every OS"
assert_eq "1" "$(zi 'alias gs' | grep -c 'git status')" "shared aliases load"
assert_eq "y" "$(zi 'typeset -f mg >/dev/null && echo y')" "shared functions load"
[[ $OSTYPE == linux* ]] && assert_eq "1" "$(zi 'echo $LINUX_ZSH_LOADED')" "linux.zsh loads on Linux"
assert_eq "1" "$(env -i HOME="$HOME" PATH=/usr/bin:/bin zsh -f -i -c "OSTYPE=darwin23; source $Z/zshrc 2>/dev/null; echo \$MACOS_ZSH_LOADED" 2>/dev/null | tail -1)" "macos.zsh loads on macOS"
assert_eq "1" "$(zi 'source $ZDOTDIR/.zshrc; echo $PATH' | tail -1 | tr : '\n' | grep -cx "$REPO/bin")" "PATH entries stay unique"
# Each OS adds its own scripts: bin/macos or bin/linux
case $OSTYPE in darwin*) own=macos other=linux ;; *) own=linux other=macos ;; esac
zpath=$(zi 'source $ZDOTDIR/.zshrc; echo $PATH' | tail -1 | tr : '\n')
assert_eq "1" "$(grep -cx "$REPO/bin/$own" <<< "$zpath")" "zsh puts bin/$own on PATH once"
assert_eq "0" "$(grep -cx "$REPO/bin/$other" <<< "$zpath")" "zsh leaves bin/$other off PATH"
mkdir -p "$HOME/.config/zsh/conf.d"; echo 'export LAYER_Z=1' > "$HOME/.config/zsh/conf.d/z.sh"
assert_eq "1" "$(zi 'echo $LAYER_Z')" "zshrc loads layers"
shim locale 'echo C; echo es_ES.utf8'
assert_eq "es_ES.UTF-8 nvim" "$(zi 'echo $LANG $EDITOR')" "Spanish locale and nvim"
assert_eq "nvim ansi" "$(zi 'echo $SUDO_EDITOR $BAT_THEME')" "sudoedit uses nvim and bat the terminal's colours"
shim locale 'echo C; echo en_US.utf8'
assert_eq "C.UTF-8" "$(ZI_ENV="LANG=C.UTF-8" zi 'echo $LANG')" "LANG left alone when es_ES isn't generated"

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
rm -rf "$HOME/plugins"; mkdir -p "$HOME/plugins"; : > "$HOME/plugins.log"
fake_plugin zsh-syntax-highlighting/zsh-syntax-highlighting.zsh zsh-highlighting   # Omarchy ships it
ZI_ENV="ZSH_PLUGIN_PATH=$HOME/plugins" zi 'echo ok' >/dev/null
assert_eq "zsh-highlighting" "$(cat "$HOME/plugins.log")" "zsh-syntax-highlighting when fast-syntax-highlighting is missing"
assert_eq "ok" "$(ZI_ENV="ZSH_PLUGIN_PATH=$HOME/none" zi 'echo ok')" "missing plugins print nothing"
assert_eq "1" "$(ZI_ENV="ZSH_PLUGIN_PATH=$HOME/none" zi 'bindkey "^[[A"' | grep -c history-search-backward)" "Up searches by prefix without the plugin"
B="$REPO/Brewfile"
for p in zsh-autosuggestions zsh-fast-syntax-highlighting zsh-history-substring-search zsh-completions; do
  assert_eq "1" "$(grep -c "^brew \"$p\"" "$B")" "Brewfile installs $p"
done

# --- Task 4: aliases and functions from omarchy-zsh, in the files bash shares
# sh_src <shell> <cmd> — <cmd> after sourcing the shared functions and aliases
sh_src() { env -i HOME="$HOME" PATH="$HOME/shims:/usr/bin:/bin" DOTFILES="$REPO" $1 -c "source $REPO/config/bash/functions; source $REPO/config/bash/aliases; $2" 2>&1; }
for SH in bash 'zsh -f'; do
  mk_home
  al() { sh_src "$SH" "alias $1" | sed -E "s/^(alias )?$1=//; s/^'(.*)'$/\\1/"; }
  assert_eq "opencode" "$(al c)" "c is opencode [$SH]"
  assert_eq "1" "$(al cx | grep -c '&& claude$')" "cx is claude with the user's settings [$SH]"
  assert_eq "tdl c|tdl cx|tdl c cx" "$(al ic)|$(al ix)|$(al icx)" "ic, ix and icx are tmux AI layouts [$SH]"
  assert_eq "docker|git|git commit -m|git commit -a -m|git commit -a --amend" "$(al d)|$(al g)|$(al gcm)|$(al gcam)|$(al gcad)" "d, g, gcm, gcam, gcad [$SH]"
  assert_eq "1" "$(al t | grep -c 'tmux attach || tmux new')" "t attaches to tmux or starts it [$SH]"
  assert_eq "cd ..|cd ../..|cd ../../.." "$(al ..)|$(al ...)|$(al ....)" ".., ... and .... [$SH]"
  assert_eq "1:1" "$(al ff | grep -c fzf):$(al eff | grep -c ff)" "ff and eff use fzf [$SH]"
  assert_eq "1" "$(al decompress | grep -c 'tar -xzf')" "decompress [$SH]"
  assert_eq "git add .|git diff" "$(al ga)|$(al gd)" "ga and gd stay git add and git diff [$SH]"
  for a in cy r; do assert_eq "" "$(sh_src "$SH" "alias $a 2>/dev/null")" "no $a alias [$SH]"; done
  for f in n sff compress fip dip lip tdl tds tdlm tsl gwa gwd; do
    assert_eq "y" "$(sh_src "$SH" "typeset -f $f >/dev/null && echo y")" "function $f [$SH]"
  done
  read -r sh_bin sh_flags <<< "$SH"
  assert_eq "" "$(env -i HOME="$HOME" PATH="$HOME/empty" DOTFILES="$REPO" "$(command -v "$sh_bin")" $sh_flags -c "source $REPO/config/bash/functions; source $REPO/config/bash/aliases; alias ls 2>/dev/null" 2>&1)" "ls works without eza [$SH]"
  shim eza 'exit 0'; shim bat 'exit 0'
  assert_eq "eza -lh --group-directories-first --icons=auto" "$(al ls)" "ls with eza [$SH]"
  assert_eq "eza --tree --level=2 --long --icons --git" "$(al lt)" "lt is a tree with eza [$SH]"
  assert_eq "bat" "$(al cat)" "cat is bat [$SH]"
  # gwd asks before removing a worktree: answering no removes nothing
  shim confirm 'exit 1'; shim git 'echo "git $*" >> "$HOME/git.log"'
  mkdir -p "$HOME/proj--feat" && (cd "$HOME/proj--feat" && sh_src "$SH" "PATH=\$HOME/shims:\$PATH; gwd" >/dev/null </dev/null)
  assert_eq "absent" "$([ -e "$HOME/git.log" ] && echo present || echo absent)" "gwd asks with confirm [$SH]"
done
assert_eq "0" "$(grep -v '^ *#' "$REPO/config/bash/functions" | grep -c 'find.*-printf')" "sff avoids find -printf (BSD find on macOS)"
mk_home; mkdir -p "$HOME/d" && cd "$HOME/d" && echo a > old && sleep 1 && echo b > new
shim ff 'head -1'; shim scp 'echo "scp $*" > "$HOME/scp.log"'
sh_src bash "PATH=\$HOME/shims:\$PATH; unalias ff 2>/dev/null; cd $HOME/d; sff host:/tmp/" >/dev/null
assert_eq "scp ./new host:/tmp/" "$(cat "$HOME/scp.log" 2>/dev/null)" "sff offers the newest file first"
cd "$REPO" || exit 1
M="$REPO/config/bash/macos"
assert_eq "0" "$(grep -cE "lsd|^alias (cat|ls|lt)=" "$M/aliases")" "macOS aliases leave ls, lt and cat to the shared ones"
assert_eq "0" "$(grep -cE 'zsh-update-theme|omz_update' "$M/functions")" "no oh-my-zsh helpers"
assert_eq "1:0" "$(grep -c '^brew "eza"' "$REPO/Brewfile"):$(grep -c '^brew "lsd"' "$REPO/Brewfile")" "Brewfile has eza, not lsd"
mk_home
[[ $OSTYPE == linux* ]] && assert_eq "y:y" "$(zi 'typeset -f open >/dev/null && echo y'):$(zi 'typeset -f format-drive >/dev/null && echo y')" "open and format-drive on Linux"
if [[ $OSTYPE == linux* ]]; then
  # format-drive asks first: yes runs the (fake) sudo commands, no runs none
  shim sudo 'echo "sudo $*" >> "$HOME/sudo.log"'
  # confirm as a function: zshrc puts dotfiles/bin ahead of the shims
  zi 'confirm() { return 0; }; format-drive /dev/sdz label' </dev/null >/dev/null
  assert_eq "1" "$(grep -c 'wipefs -a /dev/sdz' "$HOME/sudo.log" 2>/dev/null)" "format-drive runs after a yes"
  rm -f "$HOME/sudo.log"; zi 'confirm() { return 1; }; format-drive /dev/sdz label' </dev/null >/dev/null
  assert_eq "absent" "$([ -e "$HOME/sudo.log" ] && echo present || echo absent)" "format-drive stops after a no"
fi
assert_eq "1" "$(zi 'alias cd' | grep -c zd)" "zsh cd goes through zoxide"
assert_eq "" "$(sh_src bash 'alias cd 2>/dev/null')" "bash keeps the plain cd"

# --- Task 5: starship with what spaceship showed on macOS
ST="$REPO/config/starship.toml"
if [[ -n $STARSHIP_BIN ]]; then
  mk_home
  # print-config, without its comment lines
  sc() { STARSHIP_CONFIG="$ST" "$STARSHIP_BIN" print-config "$@" 2>/dev/null | grep -v '^#'; }
  assert_eq "" "$(STARSHIP_CONFIG="$ST" "$STARSHIP_BIN" print-config 2>&1 >/dev/null)" "starship reads the config without errors"
  fmt=$(sc format)
  for m in directory git_branch git_status package nodejs python rust java golang cmd_duration battery jobs status 'custom.npmrc' character; do
    assert_eq "1" "$(echo "$fmt" | grep -cE "\\\$\{?$m\}?")" "prompt shows $m"
  done
  assert_eq "1" "$(sc package.format | grep -cF -- '-> ')" "package version after '-> '"
  assert_eq "20" "$(sc battery.display | grep -oE 'threshold = [0-9]+' | grep -oE '[0-9]+')" "battery shown below 20%"
  for m in azure kubernetes docker_context; do
    assert_eq "true" "$(sc "$m.disabled" | grep -oE 'true|false' | head -1)" "$m hidden"
  done
  assert_eq "1" "$(sc custom.npmrc | grep -c '^command = "npmrc-profile"')" "npmrc segment runs npmrc-profile"
fi
mk_home
mkdir -p "$HOME/work"; touch "$HOME/work/.npmrc" "$HOME/.npmrc"
assert_eq "work" "$(NPM_CONFIG_USERCONFIG=$HOME/work/.npmrc "$REPO/bin/npmrc-profile")" "npmrc-profile names the active profile"
NPM_CONFIG_USERCONFIG=$HOME/.npmrc "$REPO/bin/npmrc-profile" >/dev/null; rc=$?
assert_eq "1:" "$rc:$(NPM_CONFIG_USERCONFIG=$HOME/.npmrc "$REPO/bin/npmrc-profile")" "npmrc-profile is silent for the default ~/.npmrc"
assert_eq "1" "$(env -u NPM_CONFIG_USERCONFIG "$REPO/bin/npmrc-profile" >/dev/null; echo $?)" "npmrc-profile is silent without a profile"
assert_eq "1" "$(grep -c 'starship init zsh' "$Z/zshrc")" "zshrc starts starship"
assert_eq "absent" "$([ -e "$REPO/spaceship" ] && echo present || echo absent)" "spaceship retired"

# --- Review follow-ups
# Fake tmux: logs its calls, and prints a new pane id when asked for one
TMUX_SHIM='echo "tmux $*" >> "$HOME/tmux.log"; case "$*" in *"-P -F"*) n=$(($(cat "$HOME/n" 2>/dev/null || echo 0) + 1)); echo $n > "$HOME/n"; echo "%$n";; esac'
for SH in bash 'zsh -f'; do
  mk_home; shim tmux "$TMUX_SHIM"
  sh_src "$SH" "TMUX=x TMUX_PANE=%0 EDITOR=nvim; tdl c" >/dev/null
  assert_eq "tmux select-pane -t %0" "$(grep 'select-pane' "$HOME/tmux.log")" "tdl focuses the editor pane [$SH]"
  mk_home; shim tmux "$TMUX_SHIM"
  sh_src "$SH" "TMUX=x TMUX_PANE=%0; tsl 3 htop" >/dev/null
  assert_eq "0" "$(grep -cE '(select-layout|select-pane) -t +(tiled)?$' "$HOME/tmux.log")" "tsl names its panes [$SH]"
  assert_eq "1" "$(grep -c 'select-pane -t %0$' "$HOME/tmux.log")" "tsl focuses the first pane [$SH]"
done
for SH in bash 'zsh -f'; do
  mk_home; mkdir -p "$HOME/d/sub" && cd "$HOME/d" || exit 1
  shim ff 'head -1'; shim scp 'echo "scp $*" > "$HOME/scp.log"'
  sh_src "$SH" "PATH=\$HOME/shims:\$PATH; unalias ff 2>/dev/null; cd $HOME/d; sff host:/tmp/" >/dev/null
  assert_eq "absent" "$([ -e "$HOME/scp.log" ] && echo present || echo absent)" "sff with no files sends nothing [$SH]"
done
cd "$REPO" || exit 1
assert_eq "1" "$(grep -c '^path=("$HOME/bin" $path)' "$Z/macos.zsh")" "~/bin goes first on macOS"
assert_eq "1" "$(grep -c 'alias cx=.*claude$\|alias cx=.*claude'"'"'$' "$REPO/config/bash/aliases")" "cx starts claude with the user's settings"
assert_eq "0" "$(grep -c 'bypassPermissions' "$REPO/config/bash/aliases")" "no alias skips permission prompts"
if [[ -n $STARSHIP_BIN ]]; then
  mk_home; mkdir -p "$HOME/js" "$HOME/bin2"; touch "$HOME/js/index.js"
  printf '#!/bin/sh\necho perfil\n' > "$HOME/bin2/npmrc-profile"; chmod +x "$HOME/bin2/npmrc-profile"
  assert_eq "(perfil)" "$(cd "$HOME/js" && PATH=$HOME/bin2:$PATH STARSHIP_CONFIG=$ST "$STARSHIP_BIN" module custom.npmrc 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g; s/ *$//')" "npmrc segment in a folder with only a .js file"
  assert_eq "1" "$(STARSHIP_CONFIG=$ST "$STARSHIP_BIN" print-config git_branch.format 2>/dev/null | grep -v '^#' | grep -cF '\)')" "git branch closes its own bracket"
fi
# A layer's fpath entries get completions: compinit runs after the layers
mk_home; mkdir -p "$HOME/.config/zsh/conf.d" "$HOME/lfp"; echo '#compdef layercmd' > "$HOME/lfp/_layercmd"
echo 'fpath=("$HOME/lfp" $fpath)' > "$HOME/.config/zsh/conf.d/fp.zsh"
assert_eq "1" "$(zi 'echo ${_comps[layercmd]}' | grep -c _layercmd)" "completions from a layer's fpath"
# omarchy-zsh extras
mk_home
opts=$(zi 'setopt')
for o in extendedglob interactivecomments chaselinks nohashcmds nohashdirs nobeep; do
  assert_eq "1" "$(echo "$opts" | grep -cx "$o")" "option $o"
done
shim bat 'exit 0'
assert_eq "-c|1" "$(zi 'echo $MANROFFOPT')|$(zi 'echo $MANPAGER' | grep -c 'bat -l man')" "man pages coloured with bat"
shim fzf 'exit 0'
for k in '^[^F' '^[^L' '^[^V'; do
  assert_eq "1" "$(zi "bindkey '$k'" | grep -cE 'fzf-(file|git-log|variables)-widget')" "fzf widget on Ctrl+Alt+${k: -1}"
done

PATH=$ORIG_PATH
finish
