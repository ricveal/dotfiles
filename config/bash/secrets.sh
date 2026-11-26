# sops/age helpers. No secret is loaded here: only which identity to use.
#
#   age-to <github-user> <file>   encrypt <file> to someone's GitHub SSH keys → <file>.age
#   age-open <file.age>           decrypt to stdout with this machine's identity
#   with-secrets <file> <cmd…>    run <cmd> with a sops-encrypted env file loaded
#
# Works in bash and zsh.
#
# Identity: ~/.config/sops/age/keys.txt (hardware-bound, see age-keygen-hw)
# or ~/.config/sops/age/keys.age (passphrase-protected fallback).

AGE_KEYS_DIR="${HOME}/.config/sops/age"

if [[ -f "${AGE_KEYS_DIR}/keys.txt" ]]; then
  export SOPS_AGE_KEY_FILE="${AGE_KEYS_DIR}/keys.txt"
elif [[ -f "${AGE_KEYS_DIR}/keys.age" ]]; then
  export SOPS_AGE_KEY_CMD="age -d ${AGE_KEYS_DIR}/keys.age"
fi

# Fails with a hint when this machine has no identity yet
_age_identity_ready() {
  [[ -n "${SOPS_AGE_KEY_FILE:-}${SOPS_AGE_KEY_CMD:-}" ]] && return 0
  echo "No age identity on this machine: run age-keygen-hw first." >&2
  return 1
}

age-to() {
  local user=${1:-} file=${2:-} keys
  if [[ -z "$user" || ! -f "$file" ]]; then
    echo "usage: age-to <github-user> <file>" >&2
    return 1
  fi

  # Download first: never leave a .age encrypted to nobody
  keys=$(mktemp)
  if ! curl -fsSL "https://github.com/${user}.keys" > "$keys" || [[ ! -s "$keys" ]]; then
    echo "No public keys found for GitHub user '${user}'." >&2
    rm -f "$keys"
    return 1
  fi
  age -R "$keys" -o "${file}.age" "$file"
  local rc=$?
  rm -f "$keys"
  return $rc
}

age-open() {
  if [[ $# -lt 1 ]]; then
    echo "usage: age-open <file.age>" >&2
    return 1
  fi
  _age_identity_ready || return 1
  if [[ -n "${SOPS_AGE_KEY_FILE:-}" ]]; then
    age -d -i "$SOPS_AGE_KEY_FILE" "$1"
    return
  fi
  age -d -i <(eval "$SOPS_AGE_KEY_CMD") "$1"
}

with-secrets() {
  if [[ $# -lt 2 ]]; then
    echo "usage: with-secrets <sops-file> <command> [args...]" >&2
    return 2
  fi
  local file=$1; shift
  _age_identity_ready || return 1
  sops exec-env "$file" "$(_sh_quote "$@")"
}

# Single-quote each argument for /bin/sh, which sops runs the command with
# (printf %q may emit $'...', which dash doesn't understand)
_sh_quote() {
  local arg out="" sq="'" escaped="'\\''"
  for arg in "$@"; do
    out+="'${arg//$sq/$escaped}' "
  done
  printf '%s' "$out"
}
