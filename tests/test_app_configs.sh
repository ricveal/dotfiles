# App configs versioned in the repo (bin/dotfiles-link links them: test_dotfiles_link.sh).
source "$(dirname "$0")/lib.sh"
B="$REPO/bootstrap.sh"

for f in config/vscode/settings.json config/vscode/keybindings.json config/opencode/opencode.json config/opencode/tui.json; do
  assert_ok "$f exists" test -s "$REPO/$f"
done
assert_ok "vscode snippets versioned" test -s "$REPO/config/vscode/snippets/javascript.json"

assert_ok "bootstrap parses" bash -n "$B"
# One bootstrap for both OSes: shared links, each OS its own installs
for cmd in bin/dotfiles-link bin/linux/pkg-install "chsh -s" "brew bundle"; do
  assert_eq "1" "$(grep -c -- "$cmd" "$B")" "bootstrap runs $cmd"
done

# Claude Code: generic rules and settings (layer-specific rules come from each layer)
C="$REPO/config/claude"
assert_ok "general rules versioned" test -s "$C/rules/general.md"
assert_ok "claude settings are valid JSON" jq -e . "$C/settings.json"
assert_eq "0" "$(grep -ciE 'consultant|employ|a client|the client' "$C/rules/general.md")" "general rules carry no work context"

# Ghostty: fallbacks are separate font-family lines (a comma list is one name),
# and nothing macOS-only is loaded on every OS through config-file
GH="$REPO/config/ghostty/config"
assert_eq "0" "$(grep -E '^font-family' "$GH" | grep -c ',')" "ghostty font families are not comma lists"
assert_eq "0" "$(grep -c '^config-file = .*ghostty/mac' "$GH")" "ghostty mac file isn't loaded on every OS"
if command -v ghostty >/dev/null && fc-list | grep -q 'Monaspace Neon'; then
  GT=$(mktemp -d); mkdir -p "$GT/ghostty"; cp "$GH" "$GT/ghostty/config"
  face() { XDG_CONFIG_HOME=$GT ghostty +show-face --string=a --style="$1" 2>&1 | head -1; }
  assert_eq "1" "$(face regular | grep -c 'Monaspace Neon')" "ghostty renders text in Monaspace Neon"
  assert_eq "1" "$(face italic | grep -c 'Monaspace Radon')" "ghostty renders italics in Monaspace Radon"
  rm -rf "$GT"
fi

# opencode: valid JSON, the same settings and TokyoNight in v1 (tui.json) and v2 (cli.json)
O="$REPO/config/opencode"
assert_ok "opencode.json is valid JSON" jq -e . "$O/opencode.json"
assert_eq "disabled" "$(jq -r .share "$O/opencode.json" 2>/dev/null)" "opencode sessions can't be shared"
assert_eq "opencode" "$(jq -r '.disabled_providers[]' "$O/opencode.json" 2>/dev/null)" "opencode's own provider is hidden"
assert_eq "disable" "$(jq -r .update "$O/opencode.json" 2>/dev/null)" "opencode doesn't update itself"
assert_eq "null" "$(jq -r .autoupdate "$O/opencode.json" 2>/dev/null)" "opencode uses the v2 update key"
assert_eq "tokyonight" "$(jq -r .theme "$O/tui.json" 2>/dev/null)" "opencode 1 uses TokyoNight"
assert_eq "tokyonight" "$(jq -r .theme.name "$O/cli.json" 2>/dev/null)" "opencode 2 uses TokyoNight"

# Claude Code settings: the same on every machine
CS="$C/settings.json"
assert_eq "auto" "$(jq -r .permissions.defaultMode "$CS")" "claude starts in auto mode"
assert_eq "opus" "$(jq -r .model "$CS")" "claude defaults to opus"
assert_eq "medium" "$(jq -r .effortLevel "$CS")" "claude effort is medium"
assert_eq "null" "$(jq -r .modelSettings "$CS")" "no per-model effort"
assert_eq "user-invocable-only" "$(jq -r '.skillOverrides["superpowers:systematic-debugging"]' "$CS")" "systematic-debugging only on request"
assert_eq "frontend-design mattpocock-skills plannotator plannotator-run superpowers" \
  "$(jq -r '.enabledPlugins | to_entries | map(select(.value)) | map(.key | sub("@.*"; "")) | sort | join(" ")' "$CS")" "claude plugins"
assert_eq "0" "$(jq -r '[.hooks // {} | .. | .command? // empty | select(test("/(Users|home)/"))] | length' "$CS")" "claude hooks use no absolute home path"
R=$REPO/config/claude/rules/general.md
assert_eq "1" "$(grep -c 'Simple choice and clear direction' "$R")" "rules: decide simple calls"
assert_eq "1" "$(grep -c 'plannotator annotate' "$R")" "rules: review docs in plannotator"
assert_eq "1" "$(grep -c 'mattpocock-skills:code-review' "$R")" "rules: one code-review route"
assert_eq "1" "$(grep -c 'plannotator review' "$R")" "rules: human diff pass"
assert_eq "1" "$(grep -c 'Plannotator Inbox' "$R")" "rules: inbox route"
assert_eq "custom:tokyonight" "$(jq -r .theme "$CS")" "claude uses the TokyoNight theme"
assert_eq "dark" "$(jq -r .base "$C/themes/tokyonight.json" 2>/dev/null)" "TokyoNight theme is versioned"

# zsh and starship: the same files on every machine, no oh-my-zsh or spaceship
assert_eq "0" "$(grep -ciE 'oh-my-zsh|ZSH_CUSTOM|spaceship|git-extra-commands' "$B")" "bootstrap installs no oh-my-zsh or spaceship"
# A Mac set up before this change has ~/.zshrc -> config/bash/macos/rc: it now only forwards
assert_eq "1" "$(grep -v '^#' "$REPO/config/bash/macos/rc" | grep -c .)" "macOS rc is a single forwarding line"
assert_eq "$REPO" "$(env -i HOME="$(mktemp -d)" PATH=/usr/bin:/bin zsh -f -i -c "source $REPO/config/bash/macos/rc 2>/dev/null; echo \$DOTFILES" 2>/dev/null | tail -1)" "the old macOS rc loads zshrc"
assert_eq "0" "$(grep -c 'oh-my-zsh' "$REPO/CLAUDE.md")" "CLAUDE.md doesn't mention oh-my-zsh"
assert_eq "0" "$(grep -c "omarchy-zsh" "$REPO/config/omarchy-drift/watch")" "omarchy-drift doesn't watch omarchy-zsh (uninstalled)"
assert_eq "1" "$(grep -c '^brew "starship"' "$REPO/Brewfile")" "Brewfile installs starship"

# git: rerere also stages the resolutions it reuses
assert_eq "true" "$(git config -f "$REPO/config/git/.gitconfig" rerere.autoupdate)" "git rerere autoupdate"
# tmux: the title string needs titles on
assert_eq "1" "$(grep -c "^set-option -g set-titles on$" "$REPO/config/tmux/tmux.conf")" "tmux sets terminal titles"
assert_eq "absent" "$([ -x "$REPO/config/tmux/tmux.conf" ] && echo present || echo absent)" "tmux.conf is not executable"
# herdr: valid TOML with the keys ported from tmux
H="$REPO/config/herdr/config.toml"
assert_ok "herdr config is valid TOML" python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$H"
herdr_key() { python3 -c 'import sys, tomllib; c = tomllib.load(open(sys.argv[1], "rb"))
for k in sys.argv[2].split("."): c = c[k]
print(c)' "$H" "$1" 2>/dev/null; }
assert_eq "['prefix+v', 'prefix+period', 'alt+shift+enter']" "$(herdr_key keys.split_vertical)" "herdr splits right with prefix+."
assert_eq "['prefix+ctrl+l', 'alt+right']" "$(herdr_key keys.next_tab)" "herdr next tab with prefix+ctrl+l"
assert_eq "bottom" "$(herdr_key ui.tab_bar_position)" "herdr tabs at the bottom, like tmux's bar"
# herdr: settings taken from Omarchy
assert_eq "False" "$(herdr_key update.version_check)" "herdr leaves updates to the package manager"
assert_eq "False|False" "$(herdr_key ui.pane_scrollbars)|$(herdr_key ui.confirm_close)" "herdr: no scrollbars, no close prompt"
assert_eq "['prefix+1..9', 'alt+1..9']" "$(herdr_key keys.switch_tab)" "herdr switches tabs with alt+1..9"
assert_eq "ctrl+alt+shift+left|alt+shift+right|alt+down" \
  "$(herdr_key keys.resize_pane_left)|$(herdr_key keys.move_tab_next)|$(herdr_key keys.next_workspace)" "herdr direct keys from tmux"
assert_eq "prefix+;" "$(herdr_key keys.last_pane)" "herdr last pane with prefix+;"
assert_eq "zoom" "$(python3 -c 'import sys, tomllib; print(tomllib.load(open(sys.argv[1], "rb"))["ui"]["tab_bar_right"][0]["type"])' "$H")" "herdr shows the zoom flag first"
# ghostty: settings taken from Omarchy
for s in "window-padding-y = 14" "resize-overlay = never" "gtk-toolbar-style = flat" "cursor-style-blink = false"; do
  assert_eq "1" "$(grep -cxF "$s" "$REPO/config/ghostty/config")" "ghostty: $s"
done

# hypr: Omarchy's per-user overrides (monitors.lua stays per machine)
for f in input bindings looknfeel autostart; do
  assert_ok "hypr/$f.lua in the repo" test -f "$REPO/config/hypr/$f.lua"
done
assert_eq "absent" "$([ -e "$REPO/config/hypr/monitors.lua" ] && echo present || echo absent)" "hypr/monitors.lua stays out of the repo"

# vscode: shared by macOS and Linux
V="$REPO/config/vscode/settings.json"
assert_eq "1" "$(grep -c "\"update.mode\": \"none\"" "$V")" "VS Code doesn't update itself"
assert_eq "1" "$(grep -c "\"editor.fontFamily\": \"'Monaspace Neon'," "$V")" "VS Code uses Monaspace Neon first"
assert_eq "1" "$(grep -c "\"terminal.external.linuxExec\": \"ghostty\"" "$V")" "VS Code opens ghostty on Linux"

# btop, eza, lazygit, lazydocker, gh: owned by the repo, the same on every OS
B="$REPO/config/btop/btop.conf"
assert_eq "1" "$(grep -cx "color_theme = \"tokyo-night\"" "$B")" "btop uses its built-in TokyoNight"
assert_eq "1" "$(grep -cx "save_config_on_exit = false" "$B")" "btop doesn't rewrite its config on exit"
assert_ok "eza TokyoNight theme" grep -q "^filekinds:" "$REPO/config/eza/theme.yml"
assert_eq "1" "$(grep -c "delta --dark --paging=never" "$REPO/config/lazygit/config.yml")" "lazygit shows diffs with delta"
assert_ok "lazydocker config" test -f "$REPO/config/lazydocker/config.yml"
assert_eq "co: pr checkout" "$(grep -o "co: pr checkout" "$REPO/config/gh/config.yml")" "gh config keeps the co alias"
assert_eq "absent" "$([ -e "$REPO/config/gh/hosts.yml" ] && echo present || echo absent)" "gh hosts.yml (token) stays out"

# dotfiles-link links their configs on macOS
for tool in btop lazygit lazydocker; do
  assert_eq "1" "$(grep -c "^brew \"$tool\"" "$REPO/Brewfile")" "Brewfile installs $tool"
done

finish
