# claude-plugins: installs the plugins enabled in config/claude/settings.json.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
CP="$REPO/bin/claude-plugins"
LOG_SHIM='echo "$(basename "$0") $*" >> "$HOME/calls.log"'
KNOWN='[[ "$*" == "plugin marketplace list"* ]] && { echo "[{\"name\": \"claude-plugins-official\"}]"; exit 0; }'
ENABLED=$(jq -r '.enabledPlugins | to_entries[] | select(.value) | "claude plugin install \(.key)"' "$REPO/config/claude/settings.json")

# Only the given tools, linked into one folder: a claude or jq anywhere else
# on this machine can't be reached
setup() {
  PATH=$ORIG_PATH
  mk_home
  unset MISE_DATA_DIR XDG_DATA_HOME
  : > "$HOME/calls.log"
  mkdir "$HOME/tools"
  local tool
  for tool in "$@"; do
    ln -s "$(command -v "$tool")" "$HOME/tools/$tool"
  done
}
TOOLS=(bash env basename dirname cat mktemp rm)
run() { PATH="$HOME/shims:$HOME/tools" "$CP" 2>&1; }
installs() { grep '^claude plugin install' "$HOME/calls.log"; }

# Installs exactly the enabled plugins
setup "${TOOLS[@]}" jq
shim claude "$KNOWN; $LOG_SHIM"
run >/dev/null; rc=$?
assert_eq "0" "$rc" "exits 0 when every install works"
assert_eq "$ENABLED" "$(installs)" "installs each enabled plugin"
assert_eq "0" "$(grep -c 'marketplace add.*claude-plugins-official' "$HOME/calls.log")" "leaves a known marketplace alone"

# A claude that reads stdin must not swallow the rest of the list
setup "${TOOLS[@]}" jq
shim claude "$KNOWN; $LOG_SHIM; cat >/dev/null"
run </dev/null >/dev/null
assert_eq "$ENABLED" "$(installs)" "installs every plugin when claude reads stdin"

# New machine: the marketplace is added first, and declared outside the
# linked settings.json (local scope, in a throwaway folder)
setup "${TOOLS[@]}" jq
shim claude '[[ "$*" == "plugin marketplace list"* ]] && { echo "[]"; exit 0; }; '"$LOG_SHIM"'; [[ "$*" == *"marketplace add"* ]] && echo "$PWD" > "$HOME/add.pwd"; exit 0'
run >/dev/null
assert_eq "claude plugin marketplace add --scope local anthropics/claude-plugins-official" "$(head -1 "$HOME/calls.log")" "adds the official marketplace first"
assert_eq "$ENABLED" "$(installs)" "then installs the plugins"
assert_eq "gone" "$([[ -s $HOME/add.pwd && ! -e $(cat "$HOME/add.pwd") ]] && echo gone)" "marketplace added from a throwaway folder"

# Third-party marketplaces declared in extraKnownMarketplaces are added too,
# before any install, unless already known
EXTRA_ADDS=$(jq -r '.extraKnownMarketplaces // {} | to_entries[] | "claude plugin marketplace add --scope local \(.value.source.repo // .value.source.url // .value.source.path)"' "$REPO/config/claude/settings.json")
assert_eq "1" "$([[ -n $EXTRA_ADDS ]] && echo 1)" "settings.json declares a third-party marketplace"
assert_eq "$EXTRA_ADDS" "$(grep 'marketplace add' "$HOME/calls.log" | grep -v claude-plugins-official)" "adds each extra marketplace"
assert_eq "1" "$(awk '/plugin install/ { print (add < NR) ? 1 : 0; exit } /marketplace add/ { add = NR }' "$HOME/calls.log")" "adds marketplaces before installing"
setup "${TOOLS[@]}" jq
KNOWN_ALL="[[ \"\$*\" == \"plugin marketplace list\"* ]] && { echo '$(jq -c '[{name: "claude-plugins-official"}] + [.extraKnownMarketplaces // {} | keys[] | {name: .}]' "$REPO/config/claude/settings.json")'; exit 0; }"
shim claude "$KNOWN_ALL; $LOG_SHIM"
run >/dev/null
assert_eq "0" "$(grep -c 'marketplace add' "$HOME/calls.log")" "leaves known extra marketplaces alone"

# A failed install doesn't stop the rest, and is reported
setup "${TOOLS[@]}" jq
shim claude "$KNOWN; $LOG_SHIM"' ; [[ "$3" == superpowers@* ]] && exit 1; exit 0'
out=$(run); rc=$?
assert_eq "1" "$rc" "exits 1 when an install fails"
assert_eq "$ENABLED" "$(installs)" "keeps installing after a failure"
assert_eq "1" "$(echo "$out" | grep -c 'superpowers@')" "names the failed plugin"

# Without jq the list can't be read: an error, not an empty list
setup "${TOOLS[@]}"
shim claude "$KNOWN; $LOG_SHIM"
out=$(run); rc=$?
assert_eq "1" "$rc" "exits 1 without jq"
assert_eq "1" "$(echo "$out" | grep -c 'jq is not installed')" "says jq is missing"

# Omarchy's claude is a mise wrapper, off a minimal PATH
setup "${TOOLS[@]}" jq
shim claude "$KNOWN; $LOG_SHIM"
mkdir -p "$HOME/.local/share/mise/command-wrappers/bin"
mv "$HOME/shims/claude" "$HOME/.local/share/mise/command-wrappers/bin/claude"
run >/dev/null
assert_eq "$ENABLED" "$(installs)" "finds claude among mise's wrappers"

# Without Claude Code there is nothing to do
setup "${TOOLS[@]}" jq
out=$(run); rc=$?
assert_eq "0" "$rc" "skips without Claude Code"
assert_eq "1" "$(echo "$out" | grep -c 'not installed')" "says why it skipped"

# bootstrap.sh runs both agent steps, and a failure doesn't stop it (set -e)
PATH=$ORIG_PATH
for cmd in skills-sync claude-plugins; do
  assert_eq "1" "$(grep -c "bin/$cmd\" || echo" "$REPO/bootstrap.sh")" "bootstrap survives a $cmd failure"
done

# The plannotator plugin calls the plannotator CLI: bootstrap installs it
# (official script, a failure doesn't stop it) before the plugins
pn=$(grep -n 'plannotator.ai/install.sh | bash ||' "$REPO/bootstrap.sh" | cut -d: -f1)
cp=$(grep -n 'bin/claude-plugins"' "$REPO/bootstrap.sh" | cut -d: -f1)
assert_eq "1" "$([[ -n $pn ]] && echo 1)" "bootstrap installs the plannotator CLI and survives a failure"
assert_eq "1" "$([[ -n $pn && $pn -lt $cp ]] && echo 1)" "plannotator CLI before the Claude Code plugins"
assert_eq "2" "$(grep -c 'plannotator inbox --open' "$REPO/bootstrap.sh")" "bootstrap lists turning on the Inbox (macOS and Linux)"

finish
