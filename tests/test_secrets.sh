# sops/age helpers (config/bash/secrets.zsh) and bin/age-keygen-hw.
source "$(dirname "$0")/lib.sh"
ORIG_PATH=$PATH
SECRETS="$REPO/config/bash/secrets.sh"
KEYGEN="$REPO/bin/age-keygen-hw"
z() { $SH -c "source $SECRETS; $*"; }

run_helpers() {
# --- age-to
mk_home; cd "$HOME" || exit 1
ssh-keygen -q -t ed25519 -N '' -f "$HOME/k"
shim curl "cat $HOME/k.pub"
echo "secret text" > f.txt
z "age-to someone f.txt" >/dev/null 2>&1
assert_eq "secret text" "$(age -d -i "$HOME/k" f.txt.age 2>/dev/null)" "age-to encrypts to github keys [$SH]"

rm -f f.txt.age; shim curl "exit 22"
assert_fail "age-to fails when download fails [$SH]" z "age-to someone f.txt"
assert_eq "absent" "$([ -e f.txt.age ] && echo present || echo absent)" "age-to leaves no file on download failure [$SH]"
shim curl "exit 0"
assert_fail "age-to fails with no keys [$SH]" z "age-to someone f.txt"
assert_eq "absent" "$([ -e f.txt.age ] && echo present || echo absent)" "age-to leaves no file with no keys [$SH]"

# --- age-open and with-secrets
mk_home; cd "$HOME" || exit 1
mkdir -p .config/sops/age; age-keygen -o .config/sops/age/keys.txt 2>/dev/null
R=$(age-keygen -y .config/sops/age/keys.txt)
echo "hello" | age -r "$R" -o x.age
assert_eq "hello" "$(z 'age-open x.age' 2>/dev/null)" "age-open uses keys.txt [$SH]"

echo "X=42" > plain.env
sops encrypt --age "$R" --input-type dotenv --output-type dotenv plain.env > s.env 2>/dev/null
assert_eq "42" "$(z 'with-secrets s.env printenv X' 2>/dev/null)" "with-secrets runs with env [$SH]"

mk_home; cd "$HOME" || exit 1
err=$(z "with-secrets s.env touch ran" 2>&1 >/dev/null); rc=$?
assert_eq "1" "$((rc != 0))" "with-secrets without identity fails [$SH]"
assert_eq "1" "$(echo "$err" | grep -c age-keygen-hw)" "with-secrets without identity points to age-keygen-hw [$SH]"
assert_eq "absent" "$([ -e ran ] && echo present || echo absent)" "with-secrets without identity runs nothing [$SH]"
err=$(z "with-secrets" 2>&1 >/dev/null); rc=$?
assert_eq "2:1" "$rc:$(echo "$err" | grep -c '^usage: with-secrets')" "with-secrets without args prints usage [$SH]"
err=$(LC_ALL=C $SH -c "set -u; source $REPO/config/bash/secrets.sh; age-to" 2>&1); rc=$?
assert_eq "1:1:0" "$rc:$(echo "$err" | grep -c '^usage: age-to')":"$(echo "$err" | grep -ciE 'unbound|parameter not set')" "age-to without args under set -u prints usage [$SH]"
err=$(LC_ALL=C $SH -c "set -u; export SOPS_AGE_KEY_FILE=/dev/null; source $REPO/config/bash/secrets.sh; age-open" 2>&1); rc=$?
assert_eq "1:1:0" "$rc:$(echo "$err" | grep -c '^usage: age-open')":"$(echo "$err" | grep -ciE 'unbound|parameter not set')" "age-open without args under set -u prints usage [$SH]"

mkdir -p .config/sops/age; touch .config/sops/age/keys.age
assert_eq "age -d $HOME/.config/sops/age/keys.age" "$(z 'echo $SOPS_AGE_KEY_CMD')" "passphrase identity uses SOPS_AGE_KEY_CMD [$SH]"

}
for SH in bash 'zsh -f'; do run_helpers; done

# with-secrets hands sops a command string that any POSIX sh runs (dash on
# Debian has no $'...' quoting): capture it with a fake sops and run it in sh
for SH in bash 'zsh -f'; do
  mk_home; cd "$HOME" || exit 1
  shim sops 'printf "%s" "$3" > "$HOME/cmd"'
  export SOPS_AGE_KEY_FILE=/dev/null
  $SH -c "source $REPO/config/bash/secrets.sh; with-secrets s.env printf '[%s]' 'two words' \"it's\" \$'t\tb' '\$X' 'ñ'" >/dev/null 2>&1
  unset SOPS_AGE_KEY_FILE
  assert_eq "0" "$(grep -c "\$'" "$HOME/cmd")" "with-secrets quoting has no \$'...' [$SH]"
  assert_eq "[two words][it's][t	b][\$X][ñ]" "$(sh -c "$(cat "$HOME/cmd")")" "with-secrets arguments survive sh [$SH]"
done

# --- age-keygen-hw
fake_plugin() { # <name> <recipient>
  shim "$1" "echo \"\$*\" >> \$HOME/plugin.log
out=''; prev=''
for a in \"\$@\"; do [[ \$prev == -o ]] && out=\$a; prev=\$a; done
[[ -n \$out ]] && printf '# fake\nAGE-PLUGIN-FAKE-1\n' > \"\$out\"
case \"\$*\" in *recipients*|*-y*) echo $2;; esac"
}

mk_home; shim uname "echo Darwin"; fake_plugin age-plugin-se age1se1fake
out=$("$KEYGEN" 2>/dev/null)
assert_eq "1" "$(grep -c 'access-control any-biometry' "$HOME/plugin.log")" "keygen uses Secure Enclave on Darwin"
assert_eq "age1se1fake" "$(echo "$out" | tail -1)" "keygen prints SE recipient last"

mk_home; shim uname "echo Linux"; fake_plugin age-plugin-tpm age1tpm1fake; touch "$HOME/tpm"
out=$(AGE_KEYGEN_HW_TPM="$HOME/tpm" "$KEYGEN" 2>/dev/null)
assert_eq "1" "$(grep -c -- '--pin' "$HOME/plugin.log")" "keygen uses TPM with PIN on Linux"
assert_eq "age1tpm1fake" "$(echo "$out" | tail -1)" "keygen prints TPM recipient last"
assert_eq "1" "$(grep -c -- '-y --tpm-recipient' "$HOME/plugin.log")" "keygen asks for the age1tpm recipient (sops can't encrypt to age1tag)"

mk_home; shim uname "echo Darwin"; fake_plugin age-plugin-se age1se1fake
mkdir -p "$HOME/.config/sops/age"; echo original > "$HOME/.config/sops/age/keys.txt"
assert_fail "keygen refuses to overwrite" "$KEYGEN"
assert_eq "original" "$(cat "$HOME/.config/sops/age/keys.txt")" "keygen leaves existing key untouched"

mk_home; shim uname "echo FreeBSD"; shim age 'for a in "$@"; do [[ $a == -p ]] && exit 1; done; exec /opt/homebrew/bin/age "$@"'
assert_fail "keygen fallback reports failed passphrase" "$KEYGEN"
assert_eq "absent" "$([ -e "$HOME/.config/sops/age/keys.age" ] && echo present || echo absent)" "keygen fallback leaves no stub identity"

mk_home; shim uname "echo Linux"; touch "$HOME/tpm"
shim age-plugin-tpm 'out=""; prev=""; for a in "$@"; do [[ $prev == -o ]] && out=$a; prev=$a; done; [[ -n $out ]] && echo FAKE > "$out"; [[ " $* " == *" -y "* ]] && exit 1; exit 0'
assert_fail "keygen reports failed recipient" env AGE_KEYGEN_HW_TPM="$HOME/tpm" "$KEYGEN"
assert_eq "absent" "$([ -e "$HOME/.config/sops/age/keys.txt" ] && echo present || echo absent)" "keygen leaves no identity without recipient"

# --- mise
M="$REPO/config/mise/config.toml"
assert_eq "1" "$(grep -c '^sops.rops = false' "$M")" "mise uses sops binary"
assert_eq "1" "$(grep -c '^sops.age_key_file = "~/.config/sops/age/keys.txt"' "$M")" "mise age key file"

PATH=$ORIG_PATH
finish
