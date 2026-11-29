# Alfred: preferences, snippets and own workflows linked from a layer; third-party list.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH

# Alfred is macOS-only, and so are PlistBuddy and plutil, which these tests need
if [[ $(uname) != Darwin ]]; then
  echo "SKIP Alfred tests need macOS"
  exit 0
fi

# fake_workflow <dir> <name> <author> [web]
fake_workflow() {
  mkdir -p "$1"
  /usr/libexec/PlistBuddy -c "Add :name string $2" -c "Add :createdby string $3" -c "Add :webaddress string ${4:-}" "$1/info.plist" >/dev/null
}

setup() {
  mk_home
  export ALFRED_PREFS="$HOME/Alfred.alfredpreferences"
  mkdir -p "$ALFRED_PREFS/workflows"
  SRC="$HOME/layer/alfred"
  mkdir -p "$SRC/preferences" "$SRC/snippets"
  fake_workflow "$SRC/workflows/blog" "Blog" "Ricardo Vega"
}

# --- alfred-link
setup
assert_ok "links a layer into Alfred" "$REPO/bin/macos/alfred-link" "$SRC" layer
assert_eq "$SRC/preferences" "$(readlink "$ALFRED_PREFS/preferences")" "preferences linked"
assert_eq "$SRC/snippets" "$(readlink "$ALFRED_PREFS/snippets")" "snippets linked"
assert_eq "$SRC/workflows/blog" "$(readlink "$ALFRED_PREFS/workflows/layer.blog")" "workflow linked"
assert_ok "second run is fine" "$REPO/bin/macos/alfred-link" "$SRC" layer

setup
rm -r "$SRC/preferences" "$SRC/snippets"
assert_ok "a layer with only workflows" "$REPO/bin/macos/alfred-link" "$SRC" layer
assert_eq "absent" "$([ -e "$ALFRED_PREFS/preferences" ] && echo present || echo absent)" "nothing linked that the layer lacks"

setup
mkdir -p "$ALFRED_PREFS/snippets" && touch "$ALFRED_PREFS/snippets/mine"
assert_fail "refuses to replace a real folder" "$REPO/bin/macos/alfred-link" "$SRC" layer
assert_ok "real folder left intact" test -f "$ALFRED_PREFS/snippets/mine"

setup
rm -r "$ALFRED_PREFS"
err=$("$REPO/bin/macos/alfred-link" "$SRC" layer 2>&1); rc=$?
assert_eq "1:1" "$rc:$(echo "$err" | grep -c 'Open Alfred once')" "no Alfred preferences yet: asks to open Alfred first"

setup
unset ALFRED_PREFS
mkdir -p "$HOME/Library/Application Support/Alfred" "$HOME/sync/Alfred.alfredpreferences/workflows"
printf '{"current": "%s"}' "$HOME/sync/Alfred.alfredpreferences" > "$HOME/Library/Application Support/Alfred/prefs.json"
"$REPO/bin/macos/alfred-link" "$SRC" layer >/dev/null 2>&1
assert_eq "$SRC/workflows/blog" "$(readlink "$HOME/sync/Alfred.alfredpreferences/workflows/layer.blog")" "finds Alfred's preferences folder from its prefs.json"

# --- alfred-workflows: third-party only
setup
fake_workflow "$ALFRED_PREFS/workflows/user.workflow.a" "Hackerboard" "Vítor Galvão" "https://github.com/alfredapp/hackerboard-workflow/"
fake_workflow "$ALFRED_PREFS/workflows/user.workflow.b" "Tostadora" "Ricardo Vega"
fake_workflow "$ALFRED_PREFS/workflows/user.workflow.c" "Clipboard Tools" "ricveal"
fake_workflow "$ALFRED_PREFS/workflows/create-markdown-file" "Create markdown file" ""
ln -s "$SRC/workflows/blog" "$ALFRED_PREFS/workflows/layer.blog"
out=$("$REPO/bin/macos/alfred-workflows")
assert_eq "1" "$(echo "$out" | grep -c '^- \[Hackerboard\](https://github.com/alfredapp/hackerboard-workflow/) — Vítor Galvão$')" "lists third-party workflows with their link"
assert_eq "0" "$(echo "$out" | grep -cE 'Tostadora|Clipboard Tools|Blog|Create markdown')" "skips own, versioned and linked workflows"

# --- brew-sync keeps the list current (it records what's installed); brew-up doesn't
setup
fake_workflow "$ALFRED_PREFS/workflows/user.workflow.a" "Hackerboard" "Vítor Galvão" "https://example.com"
shim brew 'exit 0'; shim mas 'exit 0'
export DOTFILES="$HOME/dot" BREWFILES_DIR="$HOME/brewfiles"
mkdir -p "$DOTFILES/config/alfred" "$BREWFILES_DIR" && touch "$DOTFILES/Brewfile"
"$REPO/bin/macos/brew-sync" </dev/null >/dev/null 2>&1
assert_eq "1" "$(grep -c Hackerboard "$DOTFILES/config/alfred/third-party-workflows.md" 2>/dev/null)" "brew-sync refreshes the third-party list"
assert_eq "0" "$(grep -c alfred "$REPO/bin/macos/brew-up")" "brew-up doesn't touch the repo"
unset DOTFILES BREWFILES_DIR
PATH=$ORIG_PATH

# --- repo content: Alfred's preferences folder lives in the repo (Alfred sync folder)
A="$REPO/config/alfred"
B="$A/Alfred.alfredpreferences"
for pattern in 'Alfred.alfredpreferences/workflows/user.workflow.*/' 'Alfred.alfredpreferences/workflows/work.*' 'Alfred.alfredpreferences/workflows/*/prefs.plist'; do
  assert_eq "1" "$(grep -cxF "$pattern" "$A/.gitignore" 2>/dev/null)" ".gitignore has $pattern"
done
assert_ok "preferences versioned" test -s "$B/preferences/prefs.plist"
assert_ok "snippets versioned" test -d "$B/snippets"
assert_ok "web searches versioned" test -s "$B/preferences/features/websearch/prefs.plist"
assert_ok "third-party list versioned" test -s "$A/third-party-workflows.md"
RL="$B/workflows/reading-list/info.plist"
assert_eq "0" "$(plutil -extract variables.SCHEDULER_TOKEN raw -o - "$RL" 2>/dev/null | grep -c .)" "reading list token not stored in the workflow"
assert_eq "SCHEDULER_TOKEN" "$(plutil -extract userconfigurationconfig.0.variable raw -o - "$RL" 2>/dev/null)" "reading list token is a user configuration field"
assert_eq "1" "$(grep -c 'config/alfred' "$REPO/bootstrap.sh")" "bootstrap tells how to point Alfred at the repo"

finish
