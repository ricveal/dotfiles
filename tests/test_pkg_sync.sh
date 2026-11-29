# bin/linux/pkg-sync and bin/linux/pkg-install: the Arch counterpart of the Brewfile.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH

# pkg-sync and pkg-install run on Arch only, and use GNU paste
if [[ $(uname) != Linux ]]; then
  echo "SKIP test_pkg_sync.sh needs Linux"
  exit 0
fi
SYNC="$REPO/bin/linux/pkg-sync"
INST="$REPO/bin/linux/pkg-install"

# A fake pacman: explicit leaves in $HOME/explicit, foreign (AUR) in
# $HOME/foreign, everything installed in $HOME/installed
PACMAN='case "$1" in
  -Qqet) cat "$HOME/explicit" ;;
  -Qqm) cat "$HOME/foreign" ;;
  -Qq) cat "$HOME/installed" ;;
  -Qi) echo "Name            : $2"; echo "Description     : about $2" ;;
esac'

setup() {
  mk_home
  export DOTFILES="$HOME/dot" ARCHFILES_DIR="$HOME/archfiles" OMARCHY_PATH="$HOME/omarchy"
  mkdir -p "$DOTFILES" "$ARCHFILES_DIR" "$OMARCHY_PATH/install"
  printf 'base-pkg\n# a comment\nother-pkg\n' > "$OMARCHY_PATH/install/omarchy-base.packages"
  echo "arch-pkg" > "$OMARCHY_PATH/install/omarchy-$(uname -m)-only.packages"
  printf 'base-pkg\narch-pkg\nmine\naurmine\nignored\n' > "$HOME/explicit"
  echo "aurmine" > "$HOME/foreign"
  cp "$HOME/explicit" "$HOME/installed"
  shim pacman "$PACMAN"
  shim omarchy 'echo "omarchy $*" >> "$HOME/omarchy.log"'
  echo ignored > "$ARCHFILES_DIR/ignore"
  : > "$DOTFILES/Archfile"
}

# --- pkg-sync
setup
out=$("$SYNC" </dev/null 2>&1); rc=$?
assert_eq "0" "$rc" "pkg-sync exits 0"
assert_eq "1" "$(echo "$out" | grep -c 'Not declared: pacman "mine"')" "asks about an undeclared package"
assert_eq "1" "$(echo "$out" | grep -c 'Not declared: aur "aurmine"')" "AUR packages are aur entries"
assert_eq "0" "$(echo "$out" | grep -cE 'base-pkg|arch-pkg')" "Omarchy's own packages aren't asked about"
assert_eq "0" "$(echo "$out" | grep -c 'ignored')" "ignored packages aren't asked about"
assert_eq "" "$(cat "$DOTFILES/Archfile")" "EOF answers nothing"

setup; echo 'pacman "x"' > "$ARCHFILES_DIR/extra.Archfile"
# asked in name order: aurmine, then mine
printf '2\n1\n' | "$SYNC" >/dev/null 2>&1
assert_eq '# about mine|pacman "mine"' "$(tr '\n' '|' < "$DOTFILES/Archfile" | sed 's/|$//')" "1 declares in the Archfile, with its description"
assert_eq "1" "$(grep -c 'aur "aurmine"' "$ARCHFILES_DIR/extra.Archfile")" "2 declares in the first layer"

setup
printf 'i\ns\n' | "$SYNC" >/dev/null 2>&1
assert_eq "ignored aurmine" "$(tr '\n' ' ' < "$ARCHFILES_DIR/ignore" | sed 's/ $//')" "i adds to the local ignore list"
assert_eq "" "$(cat "$DOTFILES/Archfile")" "s writes nothing"

setup; printf 'pacman "mine"\naur "aurmine"\n' > "$DOTFILES/Archfile"
out=$("$SYNC" </dev/null 2>&1)
assert_eq "1" "$(echo "$out" | grep -c 'Nothing new to declare.')" "nothing new"
echo 'pacman "gone"' >> "$DOTFILES/Archfile"
out=$("$SYNC" </dev/null 2>&1)
assert_eq "1" "$(echo "$out" | sed -n '/Declared but not installed:/,$p' | grep -c 'pacman "gone"')" "lists declared but not installed"

# --- pkg-install
setup
printf '# about\npacman "mine"\npacman "new1"\naur "newaur"\n' > "$DOTFILES/Archfile"
echo 'pacman "layered"' > "$ARCHFILES_DIR/extra.Archfile"
"$INST" >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "pkg-install exits 0"
assert_eq "omarchy pkg add new1 layered|omarchy pkg aur add newaur" "$(tr '\n' '|' < "$HOME/omarchy.log" | sed 's/|$//')" "installs only what's missing, AUR apart"
# AUR builds use the system's tools, not mise's (its python lacks makepkg's modules)
setup; printf 'aur "newaur"\n' > "$DOTFILES/Archfile"
shim omarchy 'echo "$PATH" >> "$HOME/omarchy.log"'
PATH="$HOME/.local/share/mise/installs/python/latest/bin:$HOME/.local/share/mise/shims:$PATH" "$INST" >/dev/null 2>&1
assert_eq "0" "$(grep -c mise "$HOME/omarchy.log")" "AUR builds run without mise on PATH"
setup; printf 'pacman "mine"\n' > "$DOTFILES/Archfile"
"$INST" >/dev/null 2>&1
assert_eq "absent" "$([ -e "$HOME/omarchy.log" ] && echo present || echo absent)" "nothing missing, nothing installed"

# VS Code extensions: the Brewfile's (and its layers'), the missing ones only
setup; printf 'pacman "mine"\n' > "$DOTFILES/Archfile"
printf 'brew "x"\nvscode "a.one"\nvscode "b.two"\n' > "$DOTFILES/Brewfile"
mkdir -p "$HOME/brewfiles"; echo 'vscode "c.three"' > "$HOME/brewfiles/work.Brewfile"
shim code 'case "$1" in --list-extensions) echo A.One ;; *) echo "code $*" >> "$HOME/code.log" ;; esac'
BREWFILES_DIR="$HOME/brewfiles" "$INST" >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "pkg-install with extensions exits 0"
assert_eq "code --install-extension b.two|code --install-extension c.three" "$(tr '\n' '|' < "$HOME/code.log" | sed 's/|$//')" "installs missing VS Code extensions, case-insensitively"
setup; printf 'pacman "mine"\n' > "$DOTFILES/Archfile"; printf 'vscode "a.one"\n' > "$DOTFILES/Brewfile"
VSCODE_BIN="$HOME/no-code" "$INST" >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "pkg-install without VS Code exits 0"

# --- without pacman (macOS)
mk_home
assert_eq "0" "$(env -i HOME="$HOME" PATH=/nonexistent /bin/bash "$SYNC" >/dev/null 2>&1; echo $?)" "pkg-sync without pacman exits 0"
assert_eq "0" "$(env -i HOME="$HOME" PATH=/nonexistent /bin/bash "$INST" >/dev/null 2>&1; echo $?)" "pkg-install without pacman exits 0"

# --- the repo's lists
A="$REPO/Archfile"
assert_ok "Archfile exists" test -s "$A"
assert_eq "0" "$(grep -vE '^(#|$)|^(pacman|aur) "[^"]+"$' "$A" | wc -l | tr -d ' ')" "Archfile has only entries and comments"
for p in yq zsh-autosuggestions zsh-completions zsh-history-substring-search; do
  assert_eq "1" "$(grep -c "^pacman \"$p\"$" "$A")" "Archfile declares $p"
done
assert_eq "1" "$(grep -c '^aur "zsh-fast-syntax-highlighting"$' "$A")" "AUR entries are marked aur"
assert_eq "0" "$(grep -cE '"(amd-ucode|alacritty|typora|yubikey-manager|watchman|datasette|sqlite-utils)"' "$A")" "machine-only and personal packages stay out"

for p in act asciinema aspell perl-image-exiftool go httpie tree audacity drawio-desktop handbrake wezterm sublime-text-4 google-chrome lmstudio ttf-fira-code ttf-jetbrains-mono ttf-hack-nerd ttf-nerd-fonts-symbols; do
  assert_eq "1" "$(grep -c "^pacman \"$p\"$" "$A")" "Archfile declares $p (Brewfile parity)"
done
for p in balena-etcher; do
  assert_eq "1" "$(grep -c "^aur \"$p\"$" "$A")" "Archfile declares AUR $p (Brewfile parity)"
done
PATH=$ORIG_PATH
finish
