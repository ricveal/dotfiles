# Fixes from the config review: shell helpers, rc, git aliases, ports, tmux.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
F="$REPO/config/bash/functions"
A="$REPO/config/bash/aliases"
MRC="$REPO/config/bash/macos/rc"

# --- shell helpers, in bash and zsh
for SH in bash 'zsh -f'; do
  mk_home; cd "$HOME" || exit 1
  mkdir existing
  assert_eq "alive" "$($SH -c "source $F; mg existing 2>/dev/null; echo alive")" "mg on an existing dir keeps the shell [$SH]"
  assert_eq "$HOME/new" "$($SH -c "source $F; mg new; pwd")" "mg creates and enters [$SH]"

  shim curl 'echo "$@"'
  assert_eq "https://wttr.in/Madrid?lang=es" "$($SH -c "source $F; weather Madrid")" "weather sends a clean URL [$SH]"

  mkdir proj && cd proj && git init -q && cd "$HOME" || exit 1
  shim git 'echo "$@"'
  assert_eq "archive --format=zip -o proj.zip HEAD" "$($SH -c "cd proj; source $F; source $A; repo_archive")" "repo_archive names the zip after the current dir [$SH]"
done
PATH=$ORIG_PATH

# Linux bash: the shared aliases are valid there
assert_eq "0" "$(grep -cE '\$\{=|~/.zshrc|ls --tree' "$A")" "shared aliases have no zsh- or lsd-only lines"
assert_eq "0" "$(grep -cE '^(plugins=|HIST_STAMPS)' "$REPO/config/bash/rc")" "linux rc has no oh-my-zsh settings"

# --- macOS rc
assert_eq "1" "$(grep -c '^export EDITOR="nvim"$' "$MRC")" "EDITOR is nvim"
assert_eq "0" "$(grep -c 'compinit' "$MRC")" "compinit left to oh-my-zsh"
assert_eq "0" "$(sed -n '/^plugins=(/,/)/p' "$MRC" | tr ' ' '\n' | grep -cxE 'git|poetry')" "no git or poetry oh-my-zsh plugin"
assert_eq "1" "$(grep -c 'source <(fzf --zsh)' "$MRC")" "fzf key bindings loaded"
assert_eq "0" "$(grep -cE 'JAVA_HOME|\.rd/bin|/usr/local/sbin|tools/bin|/tools$' "$MRC")" "no dead PATH or JAVA_HOME entries"
assert_eq "1" "$(grep -c '^export FUNCTIONS_CORE_TOOLS_TELEMETRY_OPTOUT=true' "$MRC")" "telemetry opt-out exported"

# --- git branch aliases
mk_home; cd "$HOME" || exit 1
git init -q repo && cd repo && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
GIT_CONFIG_GLOBAL="$REPO/config/git/.gitconfig" git feature login >/dev/null 2>&1
assert_eq "feature/login" "$(git branch --show-current)" "git feature <name> creates feature/<name>"
cd "$HOME" || exit 1

# --- ports: only the process listening on exactly that port
mk_home
shim lsof 'echo "$@" > "$HOME/lsof.args"; echo 4242'
assert_eq "4242" "$("$REPO/bin/wtfport" 80 2>/dev/null)" "wtfport prints the pid"
assert_eq "-ti tcp:80 -sTCP:LISTEN" "$(cat "$HOME/lsof.args")" "wtfport asks lsof for that port only"
PATH=$ORIG_PATH

# --- tmux
T="$REPO/config/tmux/tmux.conf"
assert_eq "0" "$(grep -c xclip "$T")" "tmux copy doesn't use xclip"
assert_eq "1" "$(grep -c '^bind C-a send-prefix' "$T")" "C-a C-a sends the prefix"
assert_eq "5" "$(grep -oE 'status-interval [0-9]+' "$T" | awk '{print $2}')" "status refreshes every 5 s"

# Same path on every OS (Omarchy's migrations edit ~/.config/tmux/tmux.conf)
assert_eq "1" "$(grep -c 'config/tmux/tmux.conf" "${HOME}/.config/tmux/tmux.conf"' "$REPO/bootstrap.sh")" "bootstrap links tmux.conf into ~/.config/tmux"
assert_eq "0" "$(grep -c '\.tmux\.conf' "$REPO/bootstrap.sh" "$T" | awk -F: '{s+=$2} END {print s}')" "nothing uses ~/.tmux.conf"
assert_eq "0" "$(grep -c '\$DOTFILES' "$T")" "tmux.conf doesn't depend on \$DOTFILES"

# Options as tmux itself reads them, on a private server
if command -v tmux >/dev/null; then
  S="dotfiles-test-$$"
  # tmux.conf loads its theme from ~/dotfiles, where bootstrap.sh clones the repo
  [[ -e $HOME/dotfiles ]] || ln -s "$REPO" "$HOME/dotfiles"
  tmux -L "$S" -f "$T" new-session -d -s t 2>/dev/null
  opt() { tmux -L "$S" show-options -gv "$1" 2>/dev/null; }
  assert_eq "on" "$(opt extended-keys)" "tmux passes modified keys through"
  assert_eq "csi-u" "$(opt extended-keys-format)" "modified keys use CSI-u"
  assert_eq "on" "$(opt focus-events)" "apps get focus events"
  assert_eq "on" "$(tmux -L "$S" show-options -sv set-clipboard 2>/dev/null)" "copies reach the system clipboard"
  assert_eq "on" "$(opt allow-passthrough)" "passthrough allowed"
  assert_eq "50000" "$(opt history-limit)" "history keeps 50000 lines"
  assert_eq "on" "$(opt detach-on-destroy)" "closing the last window detaches"
  assert_eq "bottom" "$(opt status-position)" "status bar stays at the bottom"
  assert_eq "1" "$(grep -cxF 'set -as terminal-features ",*:clipboard"' "$T")" "terminal clipboard (OSC 52) declared for every terminal"
  assert_eq "1" "$(tmux -L "$S" show-options -sv terminal-features 2>/dev/null | grep -c 'xterm-kitty:extkeys')" "kitty extended keys declared"
  for k in M-Enter M-S-Enter M-Escape; do
    assert_eq "1" "$(tmux -L "$S" list-keys -T root "$k" 2>/dev/null | grep -c .)" "$k works without the prefix"
  done
  assert_eq "1" "$(tmux -L "$S" list-keys -T prefix r 2>/dev/null | grep -c '\.config/tmux/tmux\.conf')" "prefix r reloads ~/.config/tmux/tmux.conf"
  # Theme: TokyoNight Night (the palette nvim uses), 24-hour clock
  assert_eq "bg=#292e42,fg=#c0caf5" "$(opt status-style)" "status bar in TokyoNight"
  assert_eq "1" "$(opt window-status-current-format | grep -c '#16161e')" "current window highlighted in TokyoNight"
  assert_eq "1" "$(opt status-right | grep -c '%H:%M')" "clock shows 24-hour time"
  assert_eq "0" "$(opt status-right | grep -c '%I\|%p')" "no 12-hour clock"
  assert_eq "24" "$(tmux -L "$S" show-window-options -gv clock-mode-style 2>/dev/null)" "clock mode is 24-hour"
  [[ $(uname) == Darwin ]] || assert_eq "0" "$(opt status-right | grep -c osascript)" "no Apple Music widget outside macOS"
  # The macOS part reuses theme.conf's variables: load it here as macOS would
  tmux -L "$S" source-file "$REPO/config/tmux/themes/theme-macos.conf" 2>/dev/null
  assert_eq "1" "$(opt status-right | grep -c 'osascript -l JavaScript ~/dotfiles/applescripts/tunes.js')" "macOS shows Apple Music"
  assert_eq "1" "$(opt status-right | grep -cF '#[bg=#7aa2f7]#[fg=#16161e]')" "macOS music block keeps its colours"
  tmux -L "$S" kill-server 2>/dev/null
fi
TH="$REPO/config/tmux/themes/theme.conf"
assert_eq "0" "$(grep -ciE '#0b2942|#01111d|#ffffff' "$TH")" "no Night Owl colours left"
assert_eq "0" "$(grep -c '\$DOTFILES\|\$thm_' "$TH")" "theme uses no unset variables"

# --- leftovers from removed tools
for gone in proxyon fbmovie karabinerLoad diff-so-fancy gpurge keychain-environment-variable; do
  assert_eq "0" "$(grep -rc "$gone" "$REPO/config/bash" | awk -F: '{s+=$2} END {print s}')" "no $gone"
done
assert_eq "absent" "$([ -e "$REPO/bin/extract" ] && echo present || echo absent)" "single extract (function)"

# --- DNS script refuses to run without an IP
mk_home
shim curl 'exit 0'
shim host 'echo "x has address 1.2.3.4"'
out=$(CLOUDFLARE_ZONE=z CLOUDFLARE_DNS_RECORD=r CLOUDFLARE_API_TOKEN=k bash "$REPO/scripts/cloudflare-update-dns.sh" 2>&1); rc=$?
assert_eq "1" "$rc" "dns script fails when the public IP can't be read"
assert_eq "0" "$(echo "$out" | grep -c 'no changes needed')" "dns script doesn't claim the record is current"
PATH=$ORIG_PATH

finish
