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

finish
