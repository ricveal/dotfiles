# Extension points: zsh conf.d, git include/identity, ssh config.d, cleanup.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH

# --- conf.d hook, in bash and zsh
for SH in bash 'zsh -f'; do
  mk_home
  mkdir -p "$HOME/.config/zsh/conf.d"
  echo 'export LAYER_A=1' > "$HOME/.config/zsh/conf.d/a.sh"
  echo 'export LAYER_B=$LAYER_A' > "$HOME/.config/zsh/conf.d/b.sh"
  assert_eq "1" "$($SH -c "source $REPO/config/bash/layers.sh; echo \$LAYER_B" 2>&1)" "conf.d .sh files sourced in order [$SH]"
  mk_home
  out=$($SH -c "source $REPO/config/bash/layers.sh" 2>&1); rc=$?
  assert_eq "0:" "$rc:$out" "missing conf.d is fine [$SH]"
done

mk_home; mkdir -p "$HOME/.config/zsh/conf.d"
echo 'export ZONLY=1; setopt nullglob' > "$HOME/.config/zsh/conf.d/w.zsh"
assert_eq "unset" "$(bash -c "source $REPO/config/bash/layers.sh 2>&1; echo \${ZONLY:-unset}")" "bash skips .zsh layer files"
assert_eq "1" "$(zsh -fc "source $REPO/config/bash/layers.sh; echo \$ZONLY")" "zsh loads .zsh layer files"

# Layers load with the user's own glob options, and keep the ones they set
mk_home; mkdir -p "$HOME/.config/zsh/conf.d"
echo '[[ -o nullglob ]] && echo on || echo off' > "$HOME/.config/zsh/conf.d/a.zsh"
assert_eq "off" "$(zsh -fc "source $REPO/config/bash/layers.sh")" "zsh layers load without nullglob forced on"
echo 'setopt nullglob' > "$HOME/.config/zsh/conf.d/a.zsh"
assert_eq "on" "$(zsh -fc "source $REPO/config/bash/layers.sh; [[ -o nullglob ]] && echo on || echo off")" "zsh layer's own nullglob is kept"
mk_home; mkdir -p "$HOME/.config/zsh/conf.d"
echo 'export LAYER_A=1' > "$HOME/.config/zsh/conf.d/a.sh"
assert_eq "1:off" "$(bash -O failglob -c "source $REPO/config/bash/layers.sh 2>/dev/null; shopt -q nullglob && n=on || n=off; echo \${LAYER_A:-unset}:\$n")" "bash with failglob loads layers and restores nullglob"

for rc_file in config/zsh/zshrc config/bash/rc; do
  assert_eq "1" "$(grep -c 'config/bash/layers.sh' "$REPO/$rc_file")" "$rc_file loads layers"
  assert_eq "1" "$(grep -c 'config/bash/secrets.sh' "$REPO/$rc_file")" "$rc_file loads secrets"
  assert_eq "0" "$(grep -cE 'variables.zsh|layers.zsh|secrets.zsh|Private / secret' "$REPO/$rc_file")" "$rc_file has no stale lines"
done
mk_home; shim curl 'echo called >> "$HOME/curl.log"'
out=$(CLOUDFLARE_ZONE=z CLOUDFLARE_DNS_RECORD=r CLOUDFLARE_API_TOKEN= bash "$REPO/scripts/cloudflare-update-dns.sh" 2>&1); rc=$?
assert_eq "1:absent" "$rc:$([ -e "$HOME/curl.log" ] && echo present || echo absent)" "dns script stops before the API when a credential is missing"
assert_eq "1" "$(echo "$out" | grep -c CLOUDFLARE_API_TOKEN)" "dns script names the missing credential"
assert_eq "1" "$(echo "$out" | grep -c 'add it to the sops file')" "dns script says where the credential goes"
assert_eq "0" "$(grep -c 'cloudflare.config.sh' "$REPO/scripts/cloudflare-update-dns.sh")" "dns script has no in-repo config fallback"

# Scoped API token (Bearer), not the account-wide global key
mk_home
shim curl 'for a in "$@"; do echo "$a"; done >> "$HOME/curl.args"; case "$*" in *checkip*) echo 5.6.7.8 ;; *dns_records\?*) echo "{\"result\":[{\"id\":\"rec\"}]}" ;; *zones\?*) echo "{\"result\":[{\"id\":\"zone\"}]}" ;; *) echo "{}" ;; esac'
shim host 'echo "r has address 1.2.3.4"'
CLOUDFLARE_ZONE=z CLOUDFLARE_DNS_RECORD=r CLOUDFLARE_API_TOKEN=tok bash "$REPO/scripts/cloudflare-update-dns.sh" >/dev/null 2>&1
assert_eq "3" "$(grep -c '^Authorization: Bearer tok$' "$HOME/curl.args")" "dns script authenticates every API call with the token"
assert_eq "0" "$(grep -cE 'X-Auth-(Key|Email)' "$HOME/curl.args")" "dns script doesn't use the global key"
PATH=$ORIG_PATH
for f in config/bash/functions config/bash/aliases config/bash/layers.sh config/bash/secrets.sh; do
  assert_ok "bash parses $f" bash -n "$REPO/$f"
done
mk_home
assert_eq "1" "$(env -i HOME="$HOME" PATH=/usr/bin:/bin bash -c "source $REPO/config/bash/rc; source $REPO/config/bash/rc; echo \$PATH" 2>/dev/null | tr : '\n' | grep -c '/dotfiles/bin$')" "linux rc puts dotfiles/bin on PATH once"
# Each OS adds its own scripts: bin/macos or bin/linux
case $(uname) in Darwin) own=macos other=linux ;; *) own=linux other=macos ;; esac
bpath=$(env -i HOME="$HOME" PATH=/usr/bin:/bin bash -c "source $REPO/config/bash/rc; source $REPO/config/bash/rc; echo \$PATH" 2>/dev/null | tr : '\n')
assert_eq "1" "$(grep -c "/dotfiles/bin/$own$" <<< "$bpath")" "bash rc puts bin/$own on PATH once"
assert_eq "0" "$(grep -c "/dotfiles/bin/$other$" <<< "$bpath")" "bash rc leaves bin/$other off PATH"
assert_eq "1" "$(grep -c '^typeset -U path PATH' "$REPO/config/zsh/zshrc")" "zshrc keeps PATH entries unique"
assert_ok "dns script syntax" bash -n "$REPO/scripts/cloudflare-update-dns.sh"
# Layers run it directly (with-secrets <file> ~/dotfiles/scripts/…), not via bash
assert_eq "100755" "$(git -C "$REPO" ls-files -s scripts/cloudflare-update-dns.sh | cut -d' ' -f1)" "dns script is executable in git"

# --- git
GC="$REPO/config/git/.gitconfig"
assert_eq "true" "$(git config --file "$GC" user.useConfigOnly)" "gitconfig useConfigOnly"
assert_eq "~/.gitconfig.local" "$(git config --file "$GC" include.path)" "gitconfig includes ~/.gitconfig.local"
assert_eq "0" "$(grep -c 'includeIf' "$GC")" "gitconfig has no conditional includes"

mk_home
ln -s "$GC" "$HOME/.gitconfig"
repo=$(mktemp -d); git -C "$repo" init -q
assert_fail "git refuses without identity" env -u GIT_AUTHOR_NAME -u GIT_AUTHOR_EMAIL -u GIT_COMMITTER_NAME -u GIT_COMMITTER_EMAIL -u EMAIL git -C "$repo" commit -q --allow-empty --no-gpg-sign -m x
printf '[user]\n  name = T\n  email = t@example.com\n' > "$HOME/.gitconfig.local"
assert_ok "git picks up local include" git -C "$repo" commit -q --allow-empty --no-gpg-sign -m x

# --- ssh
mk_home
mkdir -p "$HOME/.ssh/config.d"
printf 'Host demo\n  HostName example.invalid\n' > "$HOME/.ssh/config.d/x"
assert_eq "hostname example.invalid" "$(ssh -G -F "$REPO/config/ssh/config" demo 2>/dev/null | grep '^hostname ')" "ssh includes config.d"

# --- cleanup
for p in scripts/proxy_on.sh scripts/proxy_off.sh scripts/spotify_proxy_on.sh scripts/spotify_proxy_off.sh scripts/focus; do
  assert_eq "absent" "$([ -e "$REPO/$p" ] && echo present || echo absent)" "removed $p"
done

PATH=$ORIG_PATH
finish
