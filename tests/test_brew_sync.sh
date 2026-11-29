# bin/macos/brew-sync: declare new installs in the core or a layer Brewfile.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
SYNC="$REPO/bin/macos/brew-sync"
FIX="$REPO/tests/fixtures/installed.Brewfile"

setup() {
  mk_home
  export DOTFILES="$HOME/dot" BREWFILES_DIR="$HOME/brewfiles"
  mkdir -p "$DOTFILES" "$BREWFILES_DIR"
  shim brew "[[ \$1 == bundle && \$2 == dump ]] && cat $FIX"
}

# Nothing new: no prompt, no change
setup; cp "$FIX" "$DOTFILES/Brewfile"
out=$("$SYNC" </dev/null 2>&1); rc=$?
assert_eq "0" "$rc" "nothing new exits 0"
assert_eq "1" "$(echo "$out" | grep -c 'Nothing new to declare.')" "nothing new message"
assert_ok "nothing new leaves core untouched" cmp -s "$FIX" "$DOTFILES/Brewfile"

# New entries go where the user says
setup; grep -vE '^brew "jq"|^mas ' "$FIX" > "$DOTFILES/Brewfile"; cp "$DOTFILES/Brewfile" "$HOME/core.before"
: > "$BREWFILES_DIR/extra.Brewfile"
printf '2\ns\n' | "$SYNC" >/dev/null 2>&1
assert_eq 'brew "jq"' "$(grep -v '^#' "$BREWFILES_DIR/extra.Brewfile")" "assigns to chosen layer"
assert_ok "core unchanged when assigning elsewhere" cmp -s "$HOME/core.before" "$DOTFILES/Brewfile"
assert_eq "0" "$(cat "$DOTFILES/Brewfile" "$BREWFILES_DIR/extra.Brewfile" | grep -c '^mas ')" "skipped entry written nowhere"

# Matching ignores options and mas display name
setup; grep -vE '^brew "x"|^mas ' "$FIX" > "$DOTFILES/Brewfile"
printf 'brew "x"\nmas "Renamed", id: 123\n' >> "$DOTFILES/Brewfile"
out=$("$SYNC" </dev/null 2>&1)
assert_eq "1" "$(echo "$out" | grep -c 'Nothing new to declare.')" "matching ignores options and mas name"

# Declared but not installed
setup; cp "$FIX" "$DOTFILES/Brewfile"; echo 'brew "gone"' >> "$DOTFILES/Brewfile"
out=$("$SYNC" </dev/null 2>&1)
assert_eq "1" "$(echo "$out" | sed -n '/Declared but not installed:/,$p' | grep -c 'brew "gone"')" "lists declared but not installed"

# Hand-written Brewfile without a trailing newline
setup; grep -v '^brew "jq"' "$FIX" > "$DOTFILES/Brewfile"; printf 'brew "nonl"' > "$BREWFILES_DIR/extra.Brewfile"
out=$(printf '2\n' | "$SYNC" 2>&1)
assert_eq 'brew "nonl"|brew "jq"' "$(grep -v '^#' "$BREWFILES_DIR/extra.Brewfile" | paste -sd'|' -)" "append keeps last line of a file without trailing newline"
assert_eq "1" "$(echo "$out" | sed -n '/Declared but not installed:/,$p' | grep -c 'brew "nonl"')" "reads last line without trailing newline"

# Generic code, old alias gone
assert_eq "exists:0" "$([ -f "$SYNC" ] && echo exists):$(grep -ciwE 'work|private|personal' "$SYNC" 2>/dev/null)" "no layer names in code"
assert_eq "0" "$(grep -c brewbck "$REPO/config/bash/macos/aliases")" "brewbck alias removed"

PATH=$ORIG_PATH
finish
