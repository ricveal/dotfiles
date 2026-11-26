# App configs versioned in the repo and linked by bootstrap.sh.
source "$(dirname "$0")/lib.sh"
B="$REPO/bootstrap.sh"

for f in config/vscode/settings.json config/vscode/keybindings.json config/opencode/opencode.json config/opencode/tui.json; do
  assert_ok "$f exists" test -s "$REPO/$f"
done
assert_ok "vscode snippets versioned" test -s "$REPO/config/vscode/snippets/javascript.json"

assert_eq "1" "$(grep -c 'config/vscode/settings.json' "$B")" "bootstrap links VS Code settings"
assert_eq "1" "$(grep -c 'config/vscode/keybindings.json' "$B")" "bootstrap links VS Code keybindings"
assert_eq "1" "$(grep -c 'config/vscode/snippets' "$B")" "bootstrap links VS Code snippets"
assert_eq "1" "$(grep -c 'config/opencode/opencode.json' "$B")" "bootstrap links opencode config"
assert_eq "1" "$(grep -c 'config/opencode/tui.json' "$B")" "bootstrap links opencode tui"
assert_ok "bootstrap parses" bash -n "$B"

# Claude Code: generic rules and settings (layer-specific rules come from each layer)
C="$REPO/config/claude"
assert_ok "general rules versioned" test -s "$C/rules/general.md"
assert_ok "claude settings are valid JSON" jq -e . "$C/settings.json"
assert_eq "1" "$(grep -c 'config/claude/rules/general.md' "$B")" "bootstrap links the general rules"
assert_eq "1" "$(grep -c 'config/claude/settings.json' "$B")" "bootstrap links claude settings"
assert_eq "0" "$(grep -ciE 'consultant|employ|a client|the client' "$C/rules/general.md")" "general rules carry no work context"

finish
