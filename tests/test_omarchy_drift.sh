# omarchy-drift: what Omarchy changed in the repo's configs since the last review.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH

setup() {
  mk_home
  mkdir -p "$HOME/omarchy/migrations" "$HOME/omarchy/config/ghostty" "$HOME/omarchy/nvim"
  echo "font-size = 9" > "$HOME/omarchy/config/ghostty/config"
  echo "-- init" > "$HOME/omarchy/nvim/init.lua"
  cat > "$HOME/watch" <<EOF
# omarchy default   ~/.config path   repo path
$HOME/omarchy/config/ghostty/config ghostty/config config/ghostty/config

$HOME/omarchy/nvim nvim config/nvim
EOF
  export OMARCHY_PATH=$HOME/omarchy OMARCHY_DRIFT_WATCH=$HOME/watch XDG_STATE_HOME=$HOME/state
  unset DOTFILES
}

# mig <ts> <title> <body> — a fake Omarchy migration
mig() { printf 'echo "%s"\n\n%s\n' "$2" "$3" > "$HOME/omarchy/migrations/$1.sh"; }

STATE_REPO() { echo "$HOME/state/omarchy-drift"; }

# --- no Omarchy, first run, snapshot
setup; out=$(OMARCHY_PATH=$HOME/none "$REPO/bin/omarchy-drift" 2>&1); rc=$?
assert_eq "0" "$rc" "exits 0 without Omarchy"
assert_eq "omarchy-drift: Omarchy not found, nothing to do." "$out" "says Omarchy is missing"

setup; out=$("$REPO/bin/omarchy-drift" 2>&1)
assert_eq "font-size = 9" "$(cat "$(STATE_REPO)/ghostty/config" 2>/dev/null)" "first run copies a file default"
assert_ok "first run copies a folder default" test -f "$(STATE_REPO)/nvim/init.lua"
assert_eq "1" "$(echo "$out" | grep -c 'No baseline yet')" "first run says there is no baseline"
assert_eq "1" "$(echo "$out" | grep -c 'omarchy-drift --all')" "first run suggests --all"

setup; echo "$HOME/omarchy/config/kitty/kitty.conf kitty/kitty.conf -" >> "$HOME/watch"
echo "- mise config/mise/config.toml" >> "$HOME/watch"
"$REPO/bin/omarchy-drift" >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "missing default is skipped"

setup; "$REPO/bin/omarchy-drift" >/dev/null 2>&1
echo "$HOME/omarchy/nvim" >> "$HOME/watch"; echo "$HOME/omarchy/nvim .. x" >> "$HOME/watch"; echo "$HOME/omarchy/nvim - config/.." >> "$HOME/watch"
"$REPO/bin/omarchy-drift" >/dev/null 2>&1
assert_ok "incomplete or unsafe watch lines leave the state alone" test -d "$(STATE_REPO)/.git"
assert_eq "omarchy-drift" "$(ls "$HOME/state")" "nothing is written outside the state folder"

# --- pending changes and --reviewed
setup; "$REPO/bin/omarchy-drift" --reviewed >/dev/null 2>&1
out=$("$REPO/bin/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -c '^Nothing new since ')" "nothing new right after review"

echo "font-size = 10" > "$HOME/omarchy/config/ghostty/config"
out=$("$REPO/bin/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -c '^+font-size = 10')" "shows a changed default"

setup; "$REPO/bin/omarchy-drift" --reviewed >/dev/null 2>&1
rm "$HOME/omarchy/nvim/init.lua"
out=$("$REPO/bin/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -c 'deleted file')" "removed default shows as deleted"

setup; printf '[commit]\n  gpgsign = true\n[user]\n  useConfigOnly = true\n' > "$HOME/.gitconfig"
"$REPO/bin/omarchy-drift" --reviewed >/dev/null 2>&1
assert_eq "1" "$(git -C "$(STATE_REPO)" rev-list --count HEAD 2>/dev/null)" "reviewed commits despite signing config"

setup; shim pacman 'echo "omarchy 4.5.0-3"'
"$REPO/bin/omarchy-drift" --reviewed >/dev/null 2>&1
assert_eq "Reviewed Omarchy omarchy 4.5.0-3" "$(git -C "$(STATE_REPO)" log -1 --format=%s 2>/dev/null)" "review commit names the version"

PATH=$ORIG_PATH
finish
