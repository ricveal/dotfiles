# dotfiles

Public dotfiles for macOS and Linux (Omarchy), with the same zsh on both.
Everything here is published on GitHub.

## Layers

Other, private dotfiles repos extend this one on some machines. This repo knows
nothing about them: it only offers generic extension points, and its files never
name a layer, employer, client or their paths. `tests/test_public.sh` enforces
this against `~/.config/dotfiles/public-denylist`, which lives outside the
repo so the terms themselves stay private. Before committing content copied
from a machine (app preferences, snippets, configs), check it for names,
hostnames and secrets.

Extension points a layer can fill:

| Point | Loaded by |
|---|---|
| `~/.config/zsh/conf.d/*.sh` (any shell), `*.zsh` (zsh only) | `config/bash/layers.sh` |
| `~/.gitconfig.local` | `[include]` in `config/git/.gitconfig` |
| `~/.ssh/config.d/*` | `Include` in `config/ssh/config` |
| `~/.config/brewfiles/*.Brewfile` | `bin/brew-sync` |
| `~/.config/archfiles/*.Archfile` (and a local `ignore` list) | `bin/pkg-sync`, `bin/pkg-install` |
| `~/.claude/rules/*.md`, `~/.claude/skills/*` | Claude Code |
| Alfred workflows | `bin/alfred-link <dir> <prefix>` |
| `config/nvim/lua/config/work.lua` (git-ignored) | `config/nvim/lua/config/lazy.lua` |

## Shell

`config/zsh/zshrc` is `~/.zshrc` on every machine; OS-specific zsh settings go
in `config/zsh/macos.zsh` and `config/zsh/linux.zsh`. Files in `config/bash/`
(except `macos/`) are shared by zsh and by bash (`config/bash/rc`): keep them
valid in both. macOS-only aliases and functions go in `config/bash/macos/`.
Multi-step or failure-prone commands become scripts in `bin/`, not aliases.

## Packages

`Brewfile` is the core set for every Mac. Record new installs with `brew-sync`,
never `brew bundle dump`: it asks which Brewfile each item belongs to and also
refreshes `config/alfred/third-party-workflows.md`. `update` runs `brew-up`.

`Archfile` is the same for Arch/Omarchy: what every Linux machine adds on top
of what Omarchy installs. Record new installs with `pkg-sync` (it leaves out
Omarchy's own lists and the local `~/.config/archfiles/ignore`); install what
is missing with `pkg-install`, which also installs the Brewfiles' VS Code
extensions (one list for both systems).

## App configs

`bootstrap.sh` sets up a new Mac or Omarchy machine. Configs from `config/` are
linked by `bin/dotfiles-link` (both OSes, re-runnable, backs up what's in the
way): add every new link there, not by hand. Some apps replace a symlinked
file or folder when they save: after linking a new one, make the app write a
setting and check the link survived. Alfred breaks with
links, so its preferences folder lives in `config/alfred` as Alfred's sync
folder; own workflows are plain folders there, and their secrets are workflow
user-configuration values (in the git-ignored `prefs.plist`). Claude Code writes
through its linked `settings.json`.

## Secrets

Never in this repo. Machine secrets are sops/age files in a layer repo;
`config/bash/secrets.sh` provides `with-secrets`, `age-open`, `age-to`, and
`bin/age-keygen-hw` creates the hardware-bound key.

## Tests

`tests/run.sh` runs every `tests/test_*.sh` (plain bash with helpers in
`tests/lib.sh`: `mk_home` for a throwaway `$HOME`, `shim` for fake commands).
Write the failing test first; run shell checks under both `bash` and `zsh -f`.
