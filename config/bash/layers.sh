# Extra config layers (other dotfiles repos) drop shell files here.
# *.sh are sourced in any shell (bash or zsh), *.zsh only in zsh; lexical
# order; a missing or empty folder is fine.

# zsh errors on unmatched globs: allow them just while listing the folder
if [ -n "${ZSH_VERSION:-}" ] && [[ ! -o nullglob ]]; then
  setopt nullglob
  layers_reset_nullglob=1
fi

for layer_file in ~/.config/zsh/conf.d/*.sh ~/.config/zsh/conf.d/*.zsh; do
  [ -e "$layer_file" ] || continue
  case "$layer_file" in
    *.zsh) [ -n "${ZSH_VERSION:-}" ] || continue ;;
  esac
  source "$layer_file"
done

if [ -n "${layers_reset_nullglob:-}" ]; then
  unsetopt nullglob
fi
unset layer_file layers_reset_nullglob
