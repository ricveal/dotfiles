# bin/dotfiles-link: every config linked on each OS, safely re-runnable.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
L="$REPO/bin/dotfiles-link"
D="$REPO/config"
AS="Library/Application Support"

# run_on <Darwin|Linux> — fresh HOME, then link as that OS
run_on() {
  mk_home
  shim uname "echo $1"
  DOTFILES="$REPO" "$L" > "$HOME/out" 2>&1
}
to() { readlink "$HOME/$1"; }

# --- shared by both OSes
for os in Darwin Linux; do
  run_on "$os"; rc=$?
  assert_eq "0" "$rc" "$os: exits 0"
  while read -r src dst; do
    assert_eq "$REPO/$src" "$(to "$dst")" "$os: $dst"
  done <<EOF
config/zsh/zshrc .zshrc
config/starship.toml .config/starship.toml
config/git/.gitconfig .gitconfig
scripts scripts
config/.curlrc .curlrc
config/.ripgreprc .ripgreprc
config/tmux/tmux.conf .config/tmux/tmux.conf
config/herdr/config.toml .config/herdr/config.toml
config/ghostty .config/ghostty
config/wezterm .config/wezterm
config/mise .config/mise
config/nvim .config/nvim
config/ssh/config .ssh/config
config/btop/btop.conf .config/btop/btop.conf
config/eza .config/eza
config/gh/config.yml .config/gh/config.yml
config/opencode/opencode.json .config/opencode/opencode.json
config/opencode/tui.json .config/opencode/tui.json
config/opencode/cli.json .config/opencode/cli.json
config/claude/settings.json .claude/settings.json
config/claude/rules/general.md .claude/rules/general.md
config/claude/themes/tokyonight.json .claude/themes/tokyonight.json
EOF
  for d in .config/zsh/conf.d .ssh/config.d; do
    assert_ok "$os: layer folder $d" test -d "$HOME/$d"
  done
done

# --- macOS only
run_on Darwin
assert_eq "$D/aerospace" "$(to .config/aerospace)" "Darwin: aerospace"
assert_eq "$D/karabiner.edn" "$(to .config/karabiner.edn)" "Darwin: karabiner.edn"
assert_eq "$D/ghostty/mac" "$(to "$AS/com.mitchellh.ghostty/config")" "Darwin: the ghostty mac file where only macOS reads it"
for f in settings.json keybindings.json snippets; do
  assert_eq "$D/vscode/$f" "$(to "$AS/Code/User/$f")" "Darwin: VS Code $f"
done
assert_eq "$D/lazygit/config.yml" "$(to "$AS/lazygit/config.yml")" "Darwin: lazygit"
assert_eq "$D/lazydocker/config.yml" "$(to "$AS/jesseduffield/lazydocker/config.yml")" "Darwin: lazydocker"
assert_ok "Darwin: brewfiles layer folder" test -d "$HOME/.config/brewfiles"
assert_eq "absent" "$([ -e "$HOME/.config/hypr" ] && echo present || echo absent)" "Darwin: no Hyprland links"

# --- Linux only
run_on Linux
for f in settings.json keybindings.json snippets; do
  assert_eq "$D/vscode/$f" "$(to ".config/Code/User/$f")" "Linux: VS Code $f"
done
assert_eq "$D/lazygit/config.yml" "$(to .config/lazygit/config.yml)" "Linux: lazygit"
assert_eq "$D/lazydocker/config.yml" "$(to .config/lazydocker/config.yml)" "Linux: lazydocker"
for f in input bindings looknfeel autostart; do
  assert_eq "$D/hypr/$f.lua" "$(to ".config/hypr/$f.lua")" "Linux: hypr/$f.lua"
done
for h in "$D"/omarchy/hooks/post-update.d/*; do
  assert_eq "$h" "$(to ".config/omarchy/hooks/post-update.d/$(basename "$h")")" "Linux: Omarchy hook $(basename "$h")"
done
assert_ok "Linux: archfiles layer folder" test -d "$HOME/.config/archfiles"
assert_eq "absent" "$([ -e "$HOME/Library" ] && echo present || echo absent)" "Linux: nothing in ~/Library"

# --- what is already there: kept as a backup, never nested or lost
mk_home; shim uname 'echo Linux'
mkdir -p "$HOME/.config/tmux" "$HOME/.config/nvim"
echo mine > "$HOME/.config/tmux/tmux.conf"; echo omarchy > "$HOME/.config/nvim/init.lua"
DOTFILES="$REPO" "$L" > "$HOME/out" 2>&1
assert_eq "$D/tmux/tmux.conf" "$(to .config/tmux/tmux.conf)" "an existing file is replaced by the link"
assert_eq "mine" "$(cat "$HOME"/.config/tmux/tmux.conf.bak.* 2>/dev/null)" "the existing file is kept as .bak"
assert_eq "omarchy" "$(cat "$HOME"/.config/nvim.bak.*/init.lua 2>/dev/null)" "an existing folder is kept as .bak"
assert_eq "absent" "$([ -e "$D/nvim/nvim" ] && echo present || echo absent)" "no link is created inside the repo"
assert_eq "1" "$(grep -c 'tmux/tmux.conf.bak' "$HOME/out")" "says where the previous file went"

# --- a second run changes nothing
before=$(find "$HOME" -name '*.bak.*' | wc -l)
DOTFILES="$REPO" "$L" > "$HOME/out2" 2>&1; rc=$?
assert_eq "0" "$rc" "second run exits 0"
assert_eq "$before" "$(find "$HOME" -name '*.bak.*' | wc -l)" "second run makes no backups"

PATH=$ORIG_PATH
finish
