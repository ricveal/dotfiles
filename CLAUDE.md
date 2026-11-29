# dotfiles

Public dotfiles for macOS and Linux (Omarchy), with the same zsh on both.
Everything here is published on GitHub.

## Layers

Other, private dotfiles repos extend this one on some machines. This repo knows
nothing about them: it only offers generic extension points, and its files never
name a layer, employer, client or their paths. `tests/test_public.sh` enforces
this against `~/.config/dotfiles/public-denylist`, which lives outside the
repo so the terms themselves stay private. Without that file the test passes
unchecked: install it on every machine. Before committing content copied
from a machine (app preferences, snippets, configs), check it for names,
hostnames and secrets.

Extension points a layer can fill:

| Point | Loaded by |
|---|---|
| `~/.config/zsh/conf.d/*.sh` (any shell), `*.zsh` (zsh only) | `config/bash/layers.sh` |
| `~/.gitconfig.local` | `[include]` in `config/git/.gitconfig` |
| `~/.ssh/config.d/*` | `Include` in `config/ssh/config` |
| `~/.config/brewfiles/*.Brewfile` | `bin/macos/brew-sync` |
| `~/.config/archfiles/*.Archfile` (and a local `ignore` list) | `bin/linux/pkg-sync`, `bin/linux/pkg-install` |
| `~/.claude/rules/*.md`, `~/.claude/skills/*` | Claude Code |
| Alfred workflows | `bin/macos/alfred-link <dir> <prefix>` |
| `config/nvim/lua/config/work.lua` (git-ignored) | `config/nvim/lua/config/lazy.lua` |

## Shell

`config/zsh/zshrc` is `~/.zshrc` on every machine; OS-specific zsh settings go
in `config/zsh/macos.zsh` and `config/zsh/linux.zsh`. Files in `config/bash/`
(except `macos/`) are shared by zsh and by bash (`config/bash/rc`): keep them
valid in both. macOS-only aliases and functions go in `config/bash/macos/`.
Multi-step or failure-prone commands become scripts in `bin/`, not aliases;
scripts for one OS go in `bin/macos/` or `bin/linux/` (only that OS has them
on PATH; tests that need its tools skip elsewhere). Scripts call siblings by
path, not through PATH, so they also work from `bootstrap.sh`.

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

Own the config of every tool in use, even when it equals Omarchy's default.
Leave out app-generated state, credentials (gh's `hosts.yml`) and per-machine
files (`monitors.lua`). Before adding settings, list each one with its effect
and OS, and wait for the user's decision on each.

`bootstrap.sh` sets up a new Mac or Omarchy machine. Configs from `config/` are
linked by `bin/dotfiles-link` (both OSes, re-runnable, backs up what's in the
way): add every new link there, not by hand. Link whole files or folders, also on
Omarchy, rather than including a fragment from Omarchy's file: its edits then
show up as diffs to review. Settings for one OS go in their own file
(`config/ghostty/mac`, `config/hypr`). Some apps replace a symlinked
file or folder when they save: after linking a new one, make the app write a
setting and check the link survived. Alfred breaks with
links, so its preferences folder lives in `config/alfred` as Alfred's sync
folder; own workflows are plain folders there, and their secrets are workflow
user-configuration values (in the git-ignored `prefs.plist`).

## Omarchy updates

Omarchy's updates and some migrations skip linked configs. `omarchy-drift`
shows what they would have changed: adopt what is worth it on every machine,
then run `omarchy-drift --reviewed`. Register each new config that Omarchy
also ships in `config/omarchy-drift/watch`.

## Agent skills

Claude Code plugins go in `enabledPlugins` in `config/claude/settings.json`;
enabling one doesn't download it, `claude-plugins` does.
Skill repos go in `config/skills/sources`; `skills-sync` links their skills
into `~/.claude/skills`, which opencode reads too. Private skills go in a layer.

## Secrets

Never in this repo. Machine secrets are sops/age files in a layer repo,
handled with `config/bash/secrets.sh` and `bin/age-keygen-hw`.

## Tests

`tests/run.sh` runs every `tests/test_*.sh` (plain bash with helpers in
`tests/lib.sh`: `mk_home` for a throwaway `$HOME`, `shim` for fake commands).
Write the failing test first; run shell checks under both `bash` and `zsh -f`.
