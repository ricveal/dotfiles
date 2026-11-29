# skills-sync: skills from the repos in config/skills/sources, linked into ~/.claude/skills.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
SS="$REPO/bin/skills-sync"

# skill_repo <dir> <skill-path>... — a git repo with a SKILL.md in each path
skill_repo() {
  local dir=$1; shift
  mkdir -p "$dir"
  local p; for p in "$@"; do mkdir -p "$dir/$p"; echo "---
name: ${p##*/}
---" > "$dir/$p/SKILL.md"; done
  git -C "$dir" init -q && git -C "$dir" add -A && git -C "$dir" -c user.name=t -c user.email=t@t commit -qm init
}

setup() {
  mk_home
  export XDG_DATA_HOME="$HOME/data" SKILLS_SYNC_TARGET="$HOME/.claude/skills" SKILLS_SYNC_SOURCES="$HOME/sources"
  mkdir -p "$HOME/up" "$SKILLS_SYNC_TARGET"
  skill_repo "$HOME/up/acme/tools" skills/alpha skills/nested/beta
  echo "# my skills" > "$SKILLS_SYNC_SOURCES"
  echo "$HOME/up/acme/tools" >> "$SKILLS_SYNC_SOURCES"
}
T() { echo "$SKILLS_SYNC_TARGET"; }

setup
out=$("$SS" 2>&1); rc=$?
assert_eq "0" "$rc" "syncs a source"
assert_eq "alpha beta" "$(ls "$(T)" | tr '\n' ' ' | sed 's/ $//')" "links each SKILL.md folder, nested ones too"
assert_eq "$HOME/data/skills-sync/acme/tools/skills/alpha" "$(readlink "$(T)/alpha")" "links point into the clone"
assert_ok "skill readable through the link" test -f "$(T)/alpha/SKILL.md"
out=$("$SS" 2>&1); rc=$?
assert_eq "0:0" "$rc:$(echo "$out" | grep -ciE "error|fatal|warn")" "second run is quiet"

# a new skill upstream arrives on the next run (pull)
mkdir -p "$HOME/up/acme/tools/skills/gamma"; echo x > "$HOME/up/acme/tools/skills/gamma/SKILL.md"
git -C "$HOME/up/acme/tools" add -A && git -C "$HOME/up/acme/tools" -c user.name=t -c user.email=t@t commit -qm gamma
"$SS" >/dev/null 2>&1
assert_ok "pulls new skills" test -L "$(T)/gamma"

# a skill gone upstream loses its link
git -C "$HOME/up/acme/tools" rm -rq skills/gamma && git -C "$HOME/up/acme/tools" -c user.name=t -c user.email=t@t commit -qm rm
"$SS" >/dev/null 2>&1
assert_eq "absent" "$([ -e "$(T)/gamma" ] || [ -L "$(T)/gamma" ] && echo present || echo absent)" "skill gone upstream loses its link"

# other things in the target are never touched
setup
mkdir -p "$(T)/alpha" "$(T)/synced"; echo mine > "$(T)/alpha/SKILL.md"
ln -s /usr/share/somewhere "$(T)/omarchy"
out=$("$SS" 2>&1)
assert_eq "mine" "$(cat "$(T)/alpha/SKILL.md")" "leaves other skills alone"
assert_eq "1" "$(echo "$out" | grep -c 'alpha')" "says which skill it skipped"
assert_eq "/usr/share/somewhere" "$(readlink "$(T)/omarchy")" "leaves foreign links alone"
assert_ok "still links the rest" test -L "$(T)/beta"

# removing a source removes only its links
setup
skill_repo "$HOME/up/other/more" delta
echo "$HOME/up/other/more" >> "$SKILLS_SYNC_SOURCES"
ln -s /usr/share/somewhere "$(T)/omarchy"
"$SS" >/dev/null 2>&1
grep -v acme "$SKILLS_SYNC_SOURCES" > "$HOME/sources.new" && mv "$HOME/sources.new" "$SKILLS_SYNC_SOURCES"
"$SS" >/dev/null 2>&1
assert_eq "delta omarchy" "$(ls "$(T)" | tr '\n' ' ' | sed 's/ $//')" "unlisted source loses its links"

# one failing source doesn't stop the rest
setup
# The broken source goes before the good one
{ head -1 "$SKILLS_SYNC_SOURCES"; echo "$HOME/up/nobody/missing"; tail -n +2 "$SKILLS_SYNC_SOURCES"; } > "$HOME/sources.new"
mv "$HOME/sources.new" "$SKILLS_SYNC_SOURCES"
out=$("$SS" 2>&1); rc=$?
assert_eq "1" "$rc" "exits 1 when a source fails"
assert_eq "1" "$(echo "$out" | grep -c 'nobody/missing')" "names the failing source"
assert_ok "one failing source doesn't stop the rest" test -L "$(T)/alpha"

# a source that fails to update (offline) keeps the skills it already has
setup
"$SS" >/dev/null 2>&1
mv "$HOME/up/acme/tools" "$HOME/up/acme/gone"
"$SS" >/dev/null 2>&1; rc=$?
assert_eq "1" "$rc" "a failed update is reported"
assert_ok "a failed update keeps the skills already linked" test -L "$(T)/alpha"

# owner/repo means GitHub
setup
echo "acme/widgets" > "$SKILLS_SYNC_SOURCES"
shim git 'echo "git $*" >> "$HOME/git.log"; exit 1'
"$SS" >/dev/null 2>&1
assert_eq "1" "$(grep -c 'https://github.com/acme/widgets.git' "$HOME/git.log")" "owner/repo clones from GitHub"
PATH=$ORIG_PATH

# no sources file or an empty list: nothing to do
setup; : > "$SKILLS_SYNC_SOURCES"
assert_eq "0" "$("$SS" >/dev/null 2>&1; echo $?)" "empty list is fine"
rm "$SKILLS_SYNC_SOURCES"
assert_eq "0" "$("$SS" >/dev/null 2>&1; echo $?)" "missing list is fine"

assert_eq "0" "$(grep -vE '^\s*(#|$)' "$REPO/config/skills/sources" 2>/dev/null | wc -l | tr -d ' ')" "the repo's list starts with no active source"
assert_ok "the repo's list exists" test -f "$REPO/config/skills/sources"

H="$REPO/config/omarchy/hooks/post-update.d/skills-sync"
assert_ok "Omarchy post-update hook is executable" test -x "$H"
assert_eq "1" "$(grep -cx '"$HOME/dotfiles/bin/skills-sync"' "$H" 2>/dev/null)" "the hook runs skills-sync"

finish
