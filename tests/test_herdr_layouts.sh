# herdr layouts (hdl, hds, hdlm, hsl) and aliases, under bash and zsh, against a fake herdr.
source "$(dirname "$0")/lib.sh"

mk_home
# Fake herdr: logs each call; each split or workspace gets the next id (p2, p3...) in JSON like the real one
shim herdr '
echo "$*" >> "$HOME/calls"
next() { n=$(( $(cat "$HOME/n" 2>/dev/null || echo 1) + 1 )); echo "$n" > "$HOME/n"; }
case "$1 $2" in "pane split" | "workspace create") next ;; esac
case "$1 $2" in
  "pane split") echo "{\"result\":{\"pane\":{\"pane_id\":\"p$n\"}}}" ;;
  "workspace create") echo "{\"result\":{\"root_pane\":{\"pane_id\":\"w$n:p1\"}}}" ;;
esac'

# calls_of <shell> <command> — the herdr calls a command makes inside herdr, from /work/app
calls_of() {
  rm -f "$HOME/calls" "$HOME/n"
  mkdir -p "$HOME/work/app/one" "$HOME/work/app/two"
  local src="cd $HOME/work/app; DOTFILES=$REPO; source $REPO/config/bash/aliases; source $REPO/config/bash/functions"
  local env=(HERDR_PANE_ID=p1 HERDR_TAB_ID=t1 EDITOR=nvim)
  if [[ $1 == zsh ]]; then
    env "${env[@]}" zsh -f -c "setopt aliases; $src; eval '$2'" >/dev/null 2>&1
  else
    env "${env[@]}" bash -c "shopt -s expand_aliases; $src
$2" >/dev/null 2>&1
  fi
  cat "$HOME/calls" 2>/dev/null
}

for sh in bash zsh; do
  # hdl: nvim left, the AI on the right (30%), a terminal below (15%)
  assert_eq "pane split p1 --direction down --ratio 0.85 --cwd $HOME/work/app --no-focus
pane split p1 --direction right --ratio 0.7 --cwd $HOME/work/app --no-focus
tab rename t1 app
pane run p3 claude
pane run p1 nvim ." "$(calls_of $sh 'hdl claude')" "$sh: hdl claude"

  # A second AI stacks under the first
  assert_eq "pane split p3 --direction down --ratio 0.5 --cwd $HOME/work/app --no-focus
pane run p4 cx" "$(calls_of $sh 'hdl c cx' | sed -n 4,5p)" "$sh: hdl stacks a second AI"

  # ide, ic, ix share hdl's layout; ide leaves a shell on the right
  assert_eq "pane run p1 nvim ." "$(calls_of $sh ide | grep 'pane run')" "$sh: ide runs only nvim"
  assert_eq "pane run p3 c" "$(calls_of $sh ic | grep 'pane run p3')" "$sh: ic runs opencode on the right"
  assert_eq "pane run p3 cx" "$(calls_of $sh ix | grep 'pane run p3')" "$sh: ix runs claude on the right"
  assert_eq "" "$(calls_of $sh icx)" "$sh: icx is gone"

  # hds: nvim | diff watch over terminal | opencode
  assert_eq "pane split p1 --direction down --ratio 0.5 --cwd $HOME/work/app --no-focus
pane split p1 --direction right --ratio 0.5 --cwd $HOME/work/app --no-focus
pane split p2 --direction right --ratio 0.5 --cwd $HOME/work/app --no-focus
tab rename t1 app
pane run p1 nvim .
pane run p3 hunk diff --watch
pane run p4 opencode" "$(calls_of $sh hds)" "$sh: hds"

  # hdlm: one workspace per subfolder, each running hdl
  assert_eq "workspace create --cwd $HOME/work/app/one --label one --no-focus
pane run w2:p1 hdl c
workspace create --cwd $HOME/work/app/two --label two --no-focus
pane run w3:p1 hdl c" "$(calls_of $sh 'hdlm c')" "$sh: hdlm"

  # hsl: 4 panes as a 2x2 grid, the same command in each
  assert_eq "pane split p1 --direction right --ratio 0.5 --cwd $HOME/work/app --no-focus
pane split p1 --direction down --ratio 0.5 --cwd $HOME/work/app --no-focus
pane split p2 --direction down --ratio 0.5 --cwd $HOME/work/app --no-focus
tab rename t1 app
pane run p1 pi
pane run p3 pi
pane run p2 pi
pane run p4 pi" "$(calls_of $sh 'hsl 4 pi')" "$sh: hsl 4"

  # Session aliases
  assert_eq "session list" "$(calls_of $sh hls)" "$sh: hls"
  assert_eq "session attach work" "$(calls_of $sh 'hat work')" "$sh: hat"
  assert_eq "--session work" "$(calls_of $sh 'hns work')" "$sh: hns"
done

# Outside herdr the layouts refuse and touch nothing
rm -f "$HOME/calls"
bash -c "DOTFILES=$REPO; source $REPO/config/bash/functions; unset HERDR_PANE_ID; hdl claude" >/dev/null 2>&1
assert_eq "1" "$?" "hdl fails outside herdr"
assert_eq "absent" "$([ -f "$HOME/calls" ] && echo present || echo absent)" "hdl calls nothing outside herdr"

finish
