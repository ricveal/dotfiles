# brew-up: independent steps, one failure doesn't stop the rest, summary at the end.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
LOG_SHIM='echo "$(basename "$0") $*" >> "$HOME/calls.log"'

setup() {
  mk_home
  shim brew "$LOG_SHIM"' ; [[ "$1" == doctor ]] && exit 1; exit 0'
  shim mas "$LOG_SHIM"' ; [[ "$1" == outdated ]] && echo "409183694 Keynote (14.0 -> 14.1)"; exit 0'
  shim sudo "$LOG_SHIM"' ; shift 0; "$@"'
}

setup
out=$("$REPO/bin/macos/brew-up" 2>&1); rc=$?
assert_eq "1" "$rc" "exits non-zero when a step fails"
assert_eq "1" "$(grep -c '^brew update$' "$HOME/calls.log")" "brew update runs once"
assert_eq "0" "$(grep -c '^brew cu' "$HOME/calls.log")" "no brew cu"
assert_eq "1" "$(grep -c '^brew missing$' "$HOME/calls.log")" "steps after a failure still run"
assert_eq "1" "$(grep -c '^sudo mas upgrade$' "$HOME/calls.log")" "mas upgrade runs with sudo when apps are outdated"
assert_eq "1" "$(echo "$out" | grep -cE 'FAIL.*doctor')" "summary reports the failed step"
assert_eq "1" "$(echo "$out" | grep -cE 'ok +upgrade$')" "summary reports passed steps"

setup
shim mas "$LOG_SHIM"' ; exit 0'
"$REPO/bin/macos/brew-up" >/dev/null 2>&1
assert_eq "0" "$(grep -c 'sudo' "$HOME/calls.log")" "no sudo when no App Store app is outdated"

setup
shim brew "$LOG_SHIM"' ; exit 0'
"$REPO/bin/macos/brew-up" >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "exits zero when every step passes"

assert_eq "1" "$(grep -c '^alias update=.brew-up.$' "$REPO/config/bash/macos/aliases")" "update alias calls brew-up"
assert_eq "0" "$(grep -c 'buo/cask-upgrade' "$REPO/Brewfile")" "cask-upgrade tap dropped"

assert_eq "1" "$(grep -c '^step skills .*skills-sync' "$REPO/bin/macos/brew-up")" "brew-up updates the agent skills"
PATH=$ORIG_PATH
finish
