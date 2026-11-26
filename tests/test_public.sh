# Nothing tracked may contain a term from the private denylist, which lives
# outside the repo so this test itself names nothing.
source "$(dirname "$0")/lib.sh"
DENYLIST="${PUBLIC_DENYLIST:-${HOME}/.config/dotfiles/public-denylist}"

if [[ ! -s "$DENYLIST" ]]; then
  echo "PASS public denylist absent on this machine (skipped)"
  finish
fi
hits=$(git -C "$REPO" grep -Iil -f "$DENYLIST" -- . ':!.gitignore' | tr '\n' ' ')
assert_eq "" "$hits" "tracked files contain no denylisted term"
finish
