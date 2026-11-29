# claude-plugins: installs the plugins enabled in config/claude/settings.json.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
CP="$REPO/bin/claude-plugins"
LOG_SHIM='echo "$(basename "$0") $*" >> "$HOME/calls.log"'
ENABLED=$(jq -r '.enabledPlugins | to_entries[] | select(.value) | "claude plugin install \(.key)"' "$REPO/config/claude/settings.json")

setup() {
  PATH=$ORIG_PATH
  mk_home
  : > "$HOME/calls.log"
}

# Installs exactly the enabled plugins
setup
shim claude "$LOG_SHIM"
"$CP" >/dev/null 2>&1; rc=$?
assert_eq "0" "$rc" "exits 0 when every install works"
assert_eq "$ENABLED" "$(cat "$HOME/calls.log")" "installs each enabled plugin"

# A failed install doesn't stop the rest, and is reported
setup
shim claude "$LOG_SHIM"' ; [[ "$3" == superpowers@* ]] && exit 1; exit 0'
out=$("$CP" 2>&1); rc=$?
assert_eq "1" "$rc" "exits 1 when an install fails"
assert_eq "$(echo "$ENABLED" | wc -l)" "$(wc -l < "$HOME/calls.log")" "keeps installing after a failure"
assert_eq "1" "$(echo "$out" | grep -c 'superpowers@')" "names the failed plugin"

# Without Claude Code there is nothing to do
setup
PATH="$HOME/shims:/usr/bin:/bin"
out=$("$CP" 2>&1); rc=$?
assert_eq "0" "$rc" "skips without Claude Code"
assert_eq "1" "$(echo "$out" | grep -c 'not installed')" "says why it skipped"

# bootstrap.sh runs it
assert_eq "1" "$(grep -c 'bin/claude-plugins' "$REPO/bootstrap.sh")" "bootstrap installs the plugins"

finish
