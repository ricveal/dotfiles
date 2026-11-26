# Extra config layers (other dotfiles repos) drop zsh files here.
# Sourced in lexical order; a missing or empty folder is fine.
for layer_file in ~/.config/zsh/conf.d/*.zsh(N); do
  source "$layer_file"
done
unset layer_file
