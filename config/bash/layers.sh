# Extra config layers (other dotfiles repos) drop shell files here.
# *.sh are sourced in any shell (bash or zsh), *.zsh only in zsh; lexical
# order; a missing or empty folder is fine.

# List the folder with unmatched globs expanding to nothing (zsh and bash
# failglob error on them), then restore the user's options before sourcing
if [ -n "${ZSH_VERSION:-}" ]; then
  if [[ ! -o nullglob ]]; then
    setopt nullglob
    layers_reset_nullglob=1
  fi
else
  layers_opts=$(shopt -p nullglob failglob)
  shopt -s nullglob
  shopt -u failglob
fi
layer_files=(~/.config/zsh/conf.d/*.sh ~/.config/zsh/conf.d/*.zsh)
if [ -n "${layers_reset_nullglob:-}" ]; then
  unsetopt nullglob
fi
if [ -n "${layers_opts:-}" ]; then
  eval "$layers_opts"
fi

for layer_file in "${layer_files[@]}"; do
  case "$layer_file" in
    *.zsh) [ -n "${ZSH_VERSION:-}" ] || continue ;;
  esac
  source "$layer_file"
done
unset layer_file layer_files layers_reset_nullglob layers_opts
