# Minimal assertions for the dotfiles shell tests. Sourced by tests/test_*.sh.

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAILURES=0

# assert_eq <expected> <actual> <name>
assert_eq() {
  if [[ "$1" == "$2" ]]; then
    echo "PASS $3"
    return
  fi
  echo "FAIL $3: expected [$1], got [$2]"
  FAILURES=$((FAILURES + 1))
}

# assert_ok <name> <cmd...> — command must exit 0
assert_ok() {
  local name=$1; shift
  if "$@" >/dev/null 2>&1; then echo "PASS $name"; return; fi
  echo "FAIL $name: command failed: $*"
  FAILURES=$((FAILURES + 1))
}

# assert_fail <name> <cmd...> — command must exit non-zero
assert_fail() {
  local name=$1; shift
  if ! "$@" >/dev/null 2>&1; then echo "PASS $name"; return; fi
  echo "FAIL $name: command unexpectedly succeeded: $*"
  FAILURES=$((FAILURES + 1))
}

# mk_home — fresh temp HOME with a shims dir first in PATH
mk_home() {
  unset SOPS_AGE_KEY_FILE SOPS_AGE_KEY_CMD SOPS_AGE_KEY
  HOME="$(mktemp -d)"
  export HOME
  mkdir -p "$HOME/shims"
  export PATH="$HOME/shims:$PATH"
}

# shim <name> <body> — fake executable in $HOME/shims
shim() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" > "$HOME/shims/$1"
  chmod +x "$HOME/shims/$1"
}

finish() { exit $((FAILURES > 0)); }
