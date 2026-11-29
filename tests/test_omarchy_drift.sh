# omarchy-drift: what Omarchy changed in the repo's configs since the last review.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH

# omarchy-drift runs on Omarchy only, and uses GNU date
if [[ $(uname) != Linux ]]; then
  echo "SKIP test_omarchy_drift.sh needs Linux"
  exit 0
fi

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
setup; out=$(OMARCHY_PATH=$HOME/none "$REPO/bin/linux/omarchy-drift" 2>&1); rc=$?
assert_eq "0" "$rc" "exits 0 without Omarchy"
assert_eq "omarchy-drift: Omarchy not found, nothing to do." "$out" "says Omarchy is missing"

setup; out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
assert_eq "font-size = 9" "$(cat "$(STATE_REPO)/ghostty/config" 2>/dev/null)" "first run copies a file default"
assert_ok "first run copies a folder default" test -f "$(STATE_REPO)/nvim/init.lua"
assert_eq "1" "$(echo "$out" | grep -c 'No baseline yet')" "first run says there is no baseline"
assert_eq "1" "$(echo "$out" | grep -c 'omarchy-drift --all')" "first run suggests --all"

setup; echo "$HOME/omarchy/config/kitty/kitty.conf kitty/kitty.conf -" >> "$HOME/watch"
echo "- mise config/mise/config.toml" >> "$HOME/watch"
"$REPO/bin/linux/omarchy-drift" >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "missing default is skipped"

setup; "$REPO/bin/linux/omarchy-drift" >/dev/null 2>&1
echo "$HOME/omarchy/nvim" >> "$HOME/watch"; echo "$HOME/omarchy/nvim .. x" >> "$HOME/watch"; echo "$HOME/omarchy/nvim - config/.." >> "$HOME/watch"
"$REPO/bin/linux/omarchy-drift" >/dev/null 2>&1
assert_ok "incomplete or unsafe watch lines leave the state alone" test -d "$(STATE_REPO)/.git"
assert_eq "omarchy-drift" "$(ls "$HOME/state")" "nothing is written outside the state folder"

# --- pending changes and --reviewed
setup; "$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -c '^Nothing new since ')" "nothing new right after review"

echo "font-size = 10" > "$HOME/omarchy/config/ghostty/config"
out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -c '^+font-size = 10')" "shows a changed default"

setup; "$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
rm "$HOME/omarchy/nvim/init.lua"
out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -c 'deleted file')" "removed default shows as deleted"

setup; printf '[commit]\n  gpgsign = true\n[user]\n  useConfigOnly = true\n' > "$HOME/.gitconfig"
"$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
assert_eq "1" "$(git -C "$(STATE_REPO)" rev-list --count HEAD 2>/dev/null)" "reviewed commits despite signing config"

setup; shim pacman 'echo "omarchy 4.5.0-3"'
"$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
assert_eq "Reviewed Omarchy omarchy 4.5.0-3" "$(git -C "$(STATE_REPO)" log -1 --format=%s 2>/dev/null)" "review commit names the version"

setup; printf '*.log\n' > "$HOME/excludes"; printf '[core]\n  excludesFile = %s\n' "$HOME/excludes" > "$HOME/.gitconfig"
echo "a" > "$HOME/omarchy/nvim/x.log"; printf 'data\n' > "$HOME/omarchy/nvim/.gitignore"; echo "a" > "$HOME/omarchy/nvim/data"
"$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
echo "b" > "$HOME/omarchy/nvim/x.log"; echo "b" > "$HOME/omarchy/nvim/data"
out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -cE '^\+\+\+ [a-z]/nvim/x.log')" "files the user's git ignores are still watched"
assert_eq "1" "$(echo "$out" | grep -cE '^\+\+\+ [a-z]/nvim/data')" "files a copied .gitignore ignores are still watched"

setup; echo "$HOME/omarchy/nvim .git/x -" >> "$HOME/watch"; echo "$HOME/omarchy/nvim last-migration -" >> "$HOME/watch"
"$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1; "$REPO/bin/linux/omarchy-drift" >/dev/null 2>&1
assert_eq "1" "$(git -C "$(STATE_REPO)" rev-list --count HEAD 2>/dev/null)" "a watch line can't overwrite the state repo's .git"
assert_eq "0" "$(cat "$(STATE_REPO)/last-migration" 2>/dev/null)" "a watch line can't overwrite last-migration"

# --- new migrations
setup
mig 1780000000 "Tweak ghostty" 'f="$HOME/.config/ghostty/config"'
mig 1780000100 "Tweak hyprland" 'f="$HOME/.config/hypr/hyprland.lua"'
out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
assert_eq "1" "$(echo "$out" | grep -c '1780000000.sh  |  Tweak ghostty')" "lists a migration touching a watched config"
assert_eq "0" "$(echo "$out" | grep -c 'Tweak hyprland')" "skips migrations of unwatched configs"
assert_eq "1" "$(echo "$out" | grep -c "^$(date -d @1780000000 +%F)  ")" "migration line starts with its date"

"$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
assert_eq "1780000100" "$(cat "$(STATE_REPO)/last-migration" 2>/dev/null)" "reviewed records the newest migration"
mig 1780000200 "Tweak nvim" 'd="$HOME/.config/nvim"'
out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
assert_eq "0" "$(echo "$out" | grep -c 'Tweak ghostty')" "reviewed migrations are not listed again"
assert_eq "1" "$(echo "$out" | grep -c 'Tweak nvim')" "new migration after review is listed"
assert_eq "0" "$(echo "$out" | grep -c '^Nothing new')" "a new migration alone is something new"

setup; "$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
echo "font-size = 10" > "$HOME/omarchy/config/ghostty/config"; mig 1780000400 "Tweak ghostty again" 'f="$HOME/.config/ghostty/config"'
out=$("$REPO/bin/linux/omarchy-drift" 2>&1)
m=$(echo "$out" | grep -n 'Tweak ghostty again' | cut -d: -f1); d=$(echo "$out" | grep -n '^+font-size = 10' | cut -d: -f1)
assert_eq "1" "$(( ${m:-99} < ${d:-0} ))" "migrations are listed before the diff"

setup; mig 1780000300 "Tweak nvim via XDG" 'd=${XDG_CONFIG_HOME:-$HOME/.config}/nvim'
assert_eq "1" "$("$REPO/bin/linux/omarchy-drift" 2>&1 | grep -c 'Tweak nvim via XDG')" "matches paths written with XDG_CONFIG_HOME"

setup; "$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
assert_eq "0" "$(cat "$(STATE_REPO)/last-migration" 2>/dev/null)" "no migrations keeps last-migration numeric"

# --- --check and --all
setup; "$REPO/bin/linux/omarchy-drift" --reviewed >/dev/null 2>&1
assert_eq "" "$("$REPO/bin/linux/omarchy-drift" --check 2>&1)" "check is silent when nothing is new"
echo "font-size = 10" > "$HOME/omarchy/config/ghostty/config"
mig 1780000000 "Tweak ghostty" 'f="$HOME/.config/ghostty/config"'
assert_eq "Omarchy changed 1 watched files and added 1 migrations: run omarchy-drift" "$("$REPO/bin/linux/omarchy-drift" --check 2>&1)" "check summarises in one line"
"$REPO/bin/linux/omarchy-drift" --check >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "check exits 0 with pending changes"

setup
assert_eq "Omarchy changed 2 watched files and added 0 migrations: run omarchy-drift" "$("$REPO/bin/linux/omarchy-drift" --check 2>&1)" "check on first run counts every file"

setup; mkdir -p "$HOME/dots/config/ghostty"; echo "font-size = 12" > "$HOME/dots/config/ghostty/config"
out=$(DOTFILES=$HOME/dots "$REPO/bin/linux/omarchy-drift" --all 2>&1); rc=$?
assert_eq "0" "$rc" "all exits 0 with differences"
assert_eq "1" "$(echo "$out" | grep -c '^+font-size = 12')" "all diffs the repo against Omarchy"
assert_eq "1" "$(echo "$out" | grep -c '^== ghostty/config')" "all names each tool"
assert_eq "0" "$(echo "$out" | grep -c '^== nvim')" "all skips tools missing from the repo"

mkdir -p "$HOME/dots/config/nvim"; echo "-- mine" > "$HOME/dots/config/nvim/init.lua"
out=$(DOTFILES=$HOME/dots "$REPO/bin/linux/omarchy-drift" --all ghostty 2>&1); rc=$?
assert_eq "0" "$rc" "all <tool> exits 0"
assert_eq "1" "$(echo "$out" | grep -c '^== ghostty/config')" "all <tool> shows that tool"
assert_eq "0" "$(echo "$out" | grep -c '^== nvim')" "all <tool> leaves out the others"
out=$(DOTFILES=$HOME/dots "$REPO/bin/linux/omarchy-drift" --all kitty 2>&1); rc=$?
assert_eq "2" "$rc" "all with an unknown tool exits 2"
assert_eq "1" "$(echo "$out" | grep -c 'ghostty nvim')" "unknown tool lists the watched ones"

"$REPO/bin/linux/omarchy-drift" --bogus >/dev/null 2>&1; rc=$?
assert_eq "2" "$rc" "unknown option exits 2"

# --- the repo's watch list and hook
WATCH_FILE="$REPO/config/omarchy-drift/watch"
assert_ok "watch file exists" test -f "$WATCH_FILE"
while read -r src target repo; do
  [[ -z $src || $src == \#* ]] && continue
  [[ $repo == - ]] || assert_ok "watched repo path exists: $repo" test -e "$REPO/$repo"
done < "$WATCH_FILE" 2>/dev/null
assert_eq "4" "$(grep -cE "^/usr/share/omarchy/config/hypr/[a-z]+\.lua +hypr/[a-z]+\.lua +config/hypr/[a-z]+\.lua$" "$WATCH_FILE")" "omarchy-drift watches the four hypr overrides"
HOOK="$REPO/config/omarchy/hooks/post-update.d/omarchy-drift"
assert_ok "hook is executable" test -x "$HOOK"
assert_eq "1" "$(grep -c 'omarchy-drift" --check' "$HOOK" 2>/dev/null)" "hook runs the check"

PATH=$ORIG_PATH
finish
