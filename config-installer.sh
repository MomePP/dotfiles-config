#!/bin/bash

# WARN: must have brew installed
brew install lazygit git-flow-next git-delta ripgrep fd eza fnm neovim gh bat pyenv tmux starship nikitabobko/tap/aerospace tree-sitter-cli carapace jq oven-sh/bun/bun
# Inline hints and syntax highlighting are the two things zsh has no built-in
# equivalent for. .zshrc sources them behind an existence check, so a machine
# without them still gets a working shell.
brew install zsh-autosuggestions zsh-syntax-highlighting
# brew install --cask ghostty@tip font-maple-mono-nf

config_path=~/.config

# INFO: -- resolve where this repo actually lives
#
# The repo can be cloned straight onto the install target
# (`git clone … ~/.config`), in which case source and destination are the same
# path: `install_config_dir` would `rm -rf` the tracked directory and then `cp`
# something that no longer exists, destroying the config instead of installing
# it. Resolve both sides up front and skip every item that is already in place.
repo_path="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
mkdir -p "$config_path"
config_path="$(cd "$config_path" && pwd -P)"
if [[ "$repo_path" == "$config_path" ]]; then
    echo "repo is ~/.config itself: config dirs/files stay in place, only external links are created"
fi

# INFO: -- helper to install a config directory
install_config_dir() {
    local name="$1"
    local source="$repo_path/$name"
    local target="$config_path/$name"
    local update="y"
    local found=false
    if [ "$source" = "$target" ]; then
        echo "kept $name config in place.."
        return
    fi
    if [ ! -d "$source" ]; then
        echo "missing $name in repo, skipped.."
        return
    fi
    if [ -d "$target" ]; then
        found=true
        read -r -p "found exist $name config.. overwrite (y) or (n) ? : " update
    fi
    if [ "$update" = "y" ]; then
        if $found; then
            rm -rf "$target"
        fi
        cp -r "$source" "$config_path"
        echo "added $name config !"
    else
        echo "skipped $name config.."
    fi
}

# INFO: -- helper to install a config file
install_config_file() {
    local name="$1"
    local source="$repo_path/$name"
    local target="$config_path/$name"
    local update="y"
    local found=false
    if [ "$source" = "$target" ]; then
        echo "kept $name config in place.."
        return
    fi
    if [ ! -f "$source" ]; then
        echo "missing $name in repo, skipped.."
        return
    fi
    if [ -f "$target" ]; then
        found=true
        read -r -p "found exist $name config.. overwrite (y) or (n) ? : " update
    fi
    if [ "$update" = "y" ]; then
        if $found; then
            rm "$target"
        fi
        cp "$source" "$config_path"
        echo "added $name config !"
    else
        echo "skipped $name config.."
    fi
}

# INFO: -- helper to symlink a config file into a location outside ~/.config
# claude-hud refuses a symlinked config: since 0.8.0 its loader lstats the file
# and ignores anything that is not a regular file, so a link silently drops the
# whole config back to defaults. Copy instead — nothing else writes that file,
# so the copy only drifts when you change it deliberately.
copy_config() {
    local source="$config_path/$1" # relative to $config_path
    local target="$2"              # absolute path to create
    local update="y"
    if [ ! -f "$source" ]; then
        echo "missing $1 in ~/.config, skipped $(basename "$target").."
        return
    fi
    if [[ -e "$target" ]]; then
        read -r -p "found exist $(basename "$target") .. overwrite (y) or (n) ? : " update
    fi
    if [ "$update" = "y" ]; then
        mkdir -p "$(dirname "$target")"
        cp "$source" "$target"
        echo "copied $target !"
    else
        echo "skipped $(basename "$target").."
    fi
}

# A pre-existing target may be a real directory, not just a file or a stale
# link: Claude Code creates ~/.claude/skills itself. `ln -s` into a surviving
# directory silently nests the link one level down, so the target is cleared
# (after the prompt) whatever its type.
symlink_config() {
    local source="$config_path/$1" # relative to $config_path
    local target="$2"              # absolute path to create
    local update="y"
    local found=false
    if [ ! -e "$source" ]; then
        echo "missing $1 in ~/.config, skipped $(basename "$target").."
        return
    fi
    if [[ -e "$target" || -L "$target" ]]; then
        found=true
        read -r -p "found exist $(basename "$target") .. overwrite (y) or (n) ? : " update
    fi
    if [ "$update" = "y" ]; then
        if $found; then
            rm -rf "$target" # remove old symlink, file or directory
        fi
        mkdir -p "$(dirname "$target")"
        ln -s "$source" "$target"
        echo "linked $target !"
    else
        echo "skipped $(basename "$target").."
    fi
}

# INFO: -- install config directories
config_dirs=(nvim aerospace aerospace-swipe bat bin carapace claude-code delta eza gh-dash ghostty git homebrew lazygit tmux zsh)
for dir in "${config_dirs[@]}"; do
    install_config_dir "$dir"
done

# INFO: -- install config files
#
# .gitconfig is installed here rather than linked straight out of the clone:
# the ~/.gitconfig link below points into ~/.config, so the file has to exist
# there first or a clone living anywhere else leaves a dangling link.
install_config_file "starship.toml"
install_config_file ".gitconfig"

# INFO: -- symlink gitconfig file (git only reads it from $HOME)
symlink_config ".gitconfig" ~/.gitconfig

# INFO: -- symlink the zsh rc files
#
# zsh only reads these two from $HOME (or $ZDOTDIR, which we do not set), so
# they cannot live under ~/.config on their own. .zprofile carries PATH and
# exported env; .zshrc carries everything interactive.
symlink_config "zsh/.zprofile" ~/.zprofile
symlink_config "zsh/.zshrc" ~/.zshrc

# INFO: -- symlink claude code settings + the caskroom relink helper
#
# claude-relink keeps ~/.local/bin/claude hardlinked to the current cask
# binary. macOS TCC grants app-data access by absolute path, and the cask
# installs to a version-stamped dir, so without a stable path every
# `brew upgrade` re-triggers "Data Access Blocked". The Stop hook in
# settings.json runs the relink; both must be present for it to work.
symlink_config "claude-code/settings.json" ~/.claude/settings.json
symlink_config "claude-code/CLAUDE.md" ~/.claude/CLAUDE.md
symlink_config "bin/claude-relink" ~/.local/bin/claude-relink

# claude-hud's display config. Copied, not linked — see copy_config above. It
# lives beside plugins/cache rather than inside it, so it survives every plugin
# update; only the statusLine path in settings.json is version-stamped, and
# that one is deliberately untracked (see claude-settings-sync IGNORED_KEYS).
copy_config "claude-code/claude-hud/config.json" ~/.claude/plugins/claude-hud/config.json

# The whole skills dir is linked, so a new hand-written skill needs no extra
# wiring here. Claude Code writes its own `learned/` skills into the same tree;
# that path is gitignored in claude-code/.gitignore rather than kept out by
# linking each skill separately.
symlink_config "claude-code/skills" ~/.claude/skills

# INFO: -- symlink OMP (oh-my-pi) global rules
#
# OMP does not read ~/.claude/CLAUDE.md by default; its user-level rules file is
# ~/.omp/agent/AGENTS.md. omp/AGENTS.md adds the OMP agent roles and imports the
# shared claude-code/instructions/ fragments, so the rules stay single-source.
symlink_config "omp/AGENTS.md" ~/.omp/agent/AGENTS.md
# OMP rules: subagent-brief carries what subagents must follow (they never see
# AGENTS.md); the others fire on the command they guard. claude-code/hooks/
# command-rules.sh shows the same files to Claude Code.
for rule in "$config_path"/omp/rules/*.md; do
    symlink_config "omp/rules/${rule##*/}" ~/.omp/agent/rules/"${rule##*/}"
done
# Shell guard: OMP's version of the claude-code/hooks/deny-*.sh PreToolUse hooks.
symlink_config "omp/extensions/shell-guard.ts" ~/.omp/agent/extensions/shell-guard.ts

# Idle compaction for Paseo's rpc-ui sessions; OMP only runs it in the TUI.
symlink_config "omp/extensions/idle-compaction.ts" ~/.omp/agent/extensions/idle-compaction.ts

# esp-clangd-update is called bare by the `brew` wrapper in zsh/.zshrc,
# and ~/.config/bin is not on PATH — so it needs the same ~/.local/bin symlink
# or every `brew update` on a fresh machine ends in "command not found".
symlink_config "bin/esp-clangd-update" ~/.local/bin/esp-clangd-update

# claude-settings-sync reports drift between ~/.claude/settings.json and the
# copy tracked here. The symlink above is only for provisioning: Claude Code and
# hook-registering tools (Paseo) rewrite the live file, so
# the tracked copy is a template and deliberate settings are carried across by
# hand — see .claude/knowledges/claude-settings-ownership.md.
symlink_config "bin/claude-settings-sync" ~/.local/bin/claude-settings-sync

# NOTE: Paseo is not provisioned here. The patched app and the theme come from
# two plugin repos, cloned to ~/Developer/paseo-plugins/ and installed by hand —
# see the Paseo section of README.md. The plugin then builds and updates the app
# from Settings -> Plugins -> paseo-vibrancy -> Vibrancy.
