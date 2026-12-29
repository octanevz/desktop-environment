#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks whether to update the Docker images as well, and Neovim, Alacritty and
#   the Nerd Fonts when there is a newer version
# - Brings the settings of Zsh and Bash up to date with config/shell
# - Runs update-sys.sh (apt packages and snaps)
# - Updates the tldr pages
# - Updates to the latest .NET SDK, and prunes the
#   older SDKs and runtimes
# - Updates nvm and Node.js, carrying the global packages over to the new
#   version
# - Updates the global npm packages
# - Updates uv and the uv tools (Ruff, nbdime, nbstripout)
# - Updates csharp-ls
# - Updates Claude Code and its plugins
# - Updates the agent skills
# - Updates herdr with its agent integrations, and Orca ADE with its skills
# - Updates Oh My Zsh, its custom plugins and the Alacritty themes - the git
#   clones the setup scripts make
# - Updates Neovim, Alacritty and the Nerd Fonts, if the answer was yes
# - Updates the LazyVim plugins, and the language servers, linters, formatters
#   and debuggers Neovim uses
# - Updates lazygit, lazydocker, dive, yq, the tree-sitter CLI, hadolint and
#   sqlcmd
# - Regenerates the completions of yq, uv, uvx, Ruff and herdr, so they
#   never lag the version just installed
# - Pulls the Docker images of setup-02-docker-images.sh, if the answer was yes
# - Shows the disk space Docker uses
# - Says whether a reboot is needed and a newer Node.js LTS is out
# - Lists what could not be updated, and then exits with 1. A step that fails
#   does not keep the others from running
#
# Each question can be answered beforehand, with 1 or 0 in PULL_DOCKER_IMAGES,
# UPDATE_NEOVIM, UPDATE_ALACRITTY and UPDATE_FONTS. With no terminal to ask on
# and the variable unset, the answer is no.
#
# JetBrains Toolbox and the GNOME extensions update themselves.
#
# There is an alias for it, see config/shell/interactive.sh.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
log_run "$@"
collect_failures
use_local_docker

# As in setup-04-lazyvim.sh.
export NVIM_APPNAME=nvim

# -----------------------------------------------------------------------------
# Ask what to update
# -----------------------------------------------------------------------------
# Asked before anything else, the sudo password included, so that the rest
# runs unattended.
#
# Neovim, Alacritty and the fonts are not updated unasked: a new Neovim can
# break plugins, Alacritty is built for some minutes, and the fonts are over
# 100 MB. offer sets NEWER_<name> to the version that is out, and UPDATE_<name>
# to the answer. A program that is not installed is not offered.
offer() {
    local variable="$1" name="$2" installed="$3" repo="$4" hint="$5" latest from
    printf -v "NEWER_$variable" ''
    if [ -z "$installed" ]; then
        printf -v "UPDATE_$variable" 0
        return
    fi
    if ! latest="$(github_latest "$repo")"; then
        failed "the check for a newer version of $name"
        printf -v "UPDATE_$variable" 0
    elif dpkg --compare-versions "$installed" lt "$latest"; then
        printf -v "NEWER_$variable" '%s' "$latest"
        from="$installed"
        if [ "$from" = "0" ]; then
            from="an unknown version"
        fi
        ask_once "UPDATE_$variable" "Update $name from $from to $latest too ($hint)?"
    else
        printf -v "UPDATE_$variable" 0
    fi
}
ask_once PULL_DOCKER_IMAGES "Update the Docker images too (can be several GB)?"
offer NEOVIM Neovim "$(neovim_version)" neovim/neovim "a new version can break plugins"
offer ALACRITTY Alacritty "$(/usr/local/bin/alacritty --version 2> /dev/null | awk '{ print $2 }' || true)" \
    alacritty/alacritty "it is built for some minutes"
offer FONTS "the Nerd Fonts" "$(nerd_fonts_version)" ryanoasis/nerd-fonts "over 100 MB"

# Without the password, the steps that need it are skipped, see need_root.
if ! sudo_keepalive; then
    failed "what needs the password for sudo"
fi

# -----------------------------------------------------------------------------
# Select the default Node.js, and run from a directory no project can reach
# -----------------------------------------------------------------------------
# common.sh puts the user-local tools on PATH. Sourcing nvm.sh keeps whatever
# Node.js version is already active in the calling shell - an "nvm use 22" for
# some project, say - so the default is selected outright: it is the default's
# global packages that setup-01-devtools.sh installed and this script updates.
# No default means that script has not run; the steps that need npm are skipped
# then.
#
# The script runs from /. Some of the tools updated below take settings from
# the directory they are started in and its parents: dotnet obeys a
# global.json there (using the SDK it pins, or failing when that one is not
# installed - which would fail at "dotnet --version"), npm reads
# a project .npmrc, nvm dies on a prefix set in one - already when nvm.sh is
# sourced just below, which is why the cd comes first - and uv reads a
# uv.toml or pyproject.toml. These are machine-level updates and must not be
# steered by whatever project the terminal happens to be in. / is the one
# directory that cannot be inside a project: not TMP_DIR, which mktemp puts
# under TMPDIR and so wherever the caller pointed that, and not $HOME. Every
# path below is absolute or resolved through SETUP_DIR, so nothing else
# changes. setup-01-devtools.sh does the same.
cd /

load_node() {
    # shellcheck disable=SC1091 # created by the nvm installer in setup-01
    if [ -s "$NVM_DIR/nvm.sh" ]; then
        \. "$NVM_DIR/nvm.sh"
        if ! nvm use default > /dev/null 2>&1; then
            echo "nvm has no default Node.js version - run setup-01-devtools.sh first." >&2
            return 1
        fi
    fi
}
load_node || true

# -----------------------------------------------------------------------------
# Run one step
# -----------------------------------------------------------------------------
# With attempt from common.sh, which explains why a step that fails does not
# end the script. Called with what is updated, the command to retry it with (""
# if there is none) and the function or command that does it.
run_step() {
    local what=$1 retry=$2
    shift 2
    step "Update $what"
    attempt "$what${retry:+ - $retry}" "$@"
}

# -----------------------------------------------------------------------------
# Pull one git clone
# -----------------------------------------------------------------------------
# The setup scripts clone a few things straight from GitHub - the Oh My Zsh
# custom plugins, the Alacritty themes - which nothing else updates. Each is
# fast-forwarded here and reported as unchanged or as the commit range it moved
# by. Called with a name for the log and the clone's directory; a directory
# that is not a clone is reported, not an error, since it means the setup
# script that makes it has not run. Always called as a plain statement, never
# under if or ||: that would switch set -e off inside the function, and a
# failed pull would then read as "up to date".
pull_clone() {
    local name=$1 dir=$2 before after
    if [ ! -d "$dir/.git" ]; then
        log "$name is not installed - run the setup script that clones it."
        return
    fi
    before="$(git -C "$dir" rev-parse --short HEAD)"
    git -C "$dir" pull --ff-only --quiet
    after="$(git -C "$dir" rev-parse --short HEAD)"
    if [ "$before" = "$after" ]; then
        log "$name is up to date ($after)."
    else
        log "Updated $name ($before -> $after)."
    fi
}

# -----------------------------------------------------------------------------
# Update the system packages
# -----------------------------------------------------------------------------
# Done by running update-sys.sh rather than repeating what it does, so the two
# stay in step. Resolved through common.sh's SETUP_DIR, so it works no matter
# where it is called from.
update_system() {
    need_root
    "$SETUP_DIR/update-sys.sh"
}
run_step "the system packages" "update-sys" update_system

# -----------------------------------------------------------------------------
# Update the settings of Zsh and Bash
# -----------------------------------------------------------------------------
# The files in config/shell are copies in ~/.config, see common.sh. This also
# corrects the aliases after the clone was moved and this was started from its
# new place.
run_step "the settings of Zsh and Bash" "" install_shell_config

# -----------------------------------------------------------------------------
# Update the tldr pages
# -----------------------------------------------------------------------------
# tldr itself comes from apt, its pages do not.
run_step "the tldr pages" "tldr --update" tldr --update

# -----------------------------------------------------------------------------
# Update the .NET SDK
# -----------------------------------------------------------------------------
# setup-01-devtools.sh installs the SDK into ~/.dotnet, outside apt, so the
# same call - common.sh's install_dotnet - is repeated here. It resolves the
# latest .NET, so a new release is installed as soon as it is out, and is a
# no-op for an SDK that is already there. It fails unless that SDK starts, and
# nothing is pruned then.
#
# The installer adds the new version next to the old ones and never removes
# anything, so every versioned directory under ~/.dotnet is pruned: the SDKs,
# the shared runtimes (Microsoft.NETCore.App and Microsoft.AspNetCore.App), the
# host resolver, the targeting packs and the templates. Pruned to the newest
# entry OF EACH MAJOR VERSION, not to the newest entry outright: a runtime of
# another major put under ~/.dotnet by hand - an 8.0 for a tool that targets
# net8.0, say - is not something this script installed, and a
# framework-dependent program never rolls forward across a major, so removing
# it would stop that program from starting. Only the superseded patches of each
# major go. Only ~/.dotnet is touched - an SDK from apt lives elsewhere. A
# preview does not count as the newest while there is a release of that major,
# and one that is newer than the release stays: you have put it there yourself.
# Note that a project whose global.json pins an older SDK patch would stop
# building after this; none here do.
prune_versions() {
    local dir="$1"
    [ -d "$dir" ] || return 0
    local versions
    # sort -V puts 11.0.100-rc.1 after 11.0.100, but anything with a ~ first.
    versions="$(find "$dir" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sed 's/-/~/' | sort -V | sed 's/~/-/')"
    [ -n "$versions" ] || return 0
    local version major newest
    while IFS= read -r version; do
        # The newest of this version's major: the last release under it, or the
        # last entry when there are only previews.
        major="${version%%.*}"
        newest="$(grep "^$major\." <<< "$versions" | grep -v -- - | tail -n 1 || true)"
        newest="${newest:-$(grep "^$major\." <<< "$versions" | tail -n 1)}"
        # Sorted, so what comes after it is newer.
        if sed "/^${newest//./\\.}\$/,\$d" <<< "$versions" | grep -qxF -- "$version"; then
            rm -rf "${dir:?}/$version"
            log "  Removed ${dir#"$DOTNET_ROOT/"}/$version (kept $newest)."
        fi
    done <<< "$versions"
}

update_dotnet() {
    install_dotnet
    dotnet --list-sdks

    log "Pruning the older .NET SDKs and runtimes..."
    prune_versions "$DOTNET_ROOT/sdk"
    prune_versions "$DOTNET_ROOT/host/fxr"
    prune_versions "$DOTNET_ROOT/templates"
    for dir in "$DOTNET_ROOT"/shared/*/ "$DOTNET_ROOT"/packs/*/; do
        prune_versions "${dir%/}"
    done
}
run_step "the .NET SDK" "" update_dotnet

# -----------------------------------------------------------------------------
# Update nvm and Node.js
# -----------------------------------------------------------------------------
# setup-01-devtools.sh installs Node.js with nvm, which apt knows nothing
# about, so the same install - common.sh's install_node - is repeated here. It
# carries the global packages over to a new version before that becomes the
# default. All of it before the npm step below, which then updates the packages
# under the new version.
#
# nvm itself goes first. It has no update command.
update_node() {
    install_nvm
    # shellcheck disable=SC1091 # created by install_nvm
    \. "$NVM_DIR/nvm.sh"
    install_node
}
run_step "nvm and Node.js" "" update_node

# The step may have moved the default, which the npm and npx calls below use.
load_node || failed "the default Node.js version - setup-01-devtools.sh --force"

# -----------------------------------------------------------------------------
# Update the global npm packages
# -----------------------------------------------------------------------------
# Codex CLI, the language servers and the rest of what setup-01-devtools.sh
# installs with npm. "npm update -g" takes every package to its latest version
# whatever range it was installed with, and would move TypeScript past the
# major version it is held at - see lists.sh. So everything else is updated by
# name, and TypeScript on its own within that version.
update_npm_packages() {
    local packages
    need npm
    log "Updating the global npm packages..."
    allow_npm_scripts
    packages="$(npm ls -g --depth=0 --json | jq -r '.dependencies // {} | keys[] | select(. != "typescript")')"
    readarray -t packages <<< "$packages"
    npm update -g "${packages[@]}"
    npm install -g "typescript@$TYPESCRIPT_MAJOR"
}
run_step "the global npm packages" "" update_npm_packages

# -----------------------------------------------------------------------------
# Update uv
# -----------------------------------------------------------------------------
# setup-01-devtools.sh installs it with the Astral installer, outside apt, and
# it replaces its own binary in place. Only the installer's build can do that -
# a uv from apt or pip refuses - so a failure here means uv came from somewhere
# else, and saying so beats aborting the rest of the updates.
update_uv() {
    need uv
    log "Updating uv..."
    if ! uv self update; then
        log "  Could not update uv - is it the one setup-01-devtools.sh installed?"
        failed "uv - uv self update"
    fi
    write_completion uv uv generate-shell-completion @
    write_completion uvx uvx --generate-shell-completion @

    # The tools uv installed: Ruff, nbdime, nbstripout and whatever has been
    # added by hand since - they are versioned independently of uv itself and
    # do not move with it. --all rather than naming them, so a tool added later
    # is not forgotten here.
    log "Updating the uv tools..."
    uv tool upgrade --all
    write_completion ruff ruff generate-shell-completion @
}
run_step "uv and its tools" "uv tool upgrade --all" update_uv

# -----------------------------------------------------------------------------
# Update csharp-ls
# -----------------------------------------------------------------------------
# A .NET global tool, which apt knows nothing about.
run_step "csharp-ls" "dotnet tool update --global csharp-ls" dotnet tool update --global csharp-ls

# -----------------------------------------------------------------------------
# Update Claude Code
# -----------------------------------------------------------------------------
run_step "Claude Code" "claude update" claude update

# -----------------------------------------------------------------------------
# Update the Claude Code plugins
# -----------------------------------------------------------------------------
# Claude Code refreshes the plugins of the official marketplace by itself, in
# the background of a session, but not those of any other - codex-debate from
# the octanevz one, here. So every marketplace is refreshed and every plugin
# updated. "claude plugin marketplace update" alone only refreshes the
# listings, and there is no command that updates all plugins at once.
#
# "claude plugin list" also shows plugins that are built in, come with Orca or
# are synced from claude.ai, which "claude plugin update" cannot update, so
# only the ones from a configured marketplace are taken. A plugin that fails
# is reported rather than ending the step.
update_claude_plugins() {
    need claude
    CLAUDE_MARKETPLACES="$(claude plugin marketplace list --json | jq -c '[.[].name]')"
    if [ "$CLAUDE_MARKETPLACES" = "[]" ]; then
        log "  No plugin marketplace is configured - setup-agents.sh adds them."
    else
        claude plugin marketplace update
        INSTALLED_PLUGINS="$(claude plugin list --json |
            jq -r --argjson known "$CLAUDE_MARKETPLACES" \
                '.[] | select(.scope == "user") | .id | select((split("@") | last) as $from | $known | index($from))')"
        while IFS= read -r plugin; do
            [ -n "$plugin" ] || continue
            # Its own stdin, or it would read the rest of the list.
            if ! claude plugin update "$plugin" < /dev/null; then
                log "  Could not update $plugin."
                failed "the Claude Code plugin $plugin - claude plugin update $plugin"
            fi
        done <<< "$INSTALLED_PLUGINS"
    fi
}
run_step "the Claude Code plugins" "" update_claude_plugins

# -----------------------------------------------------------------------------
# Update the agent skills
# -----------------------------------------------------------------------------
# The skills installed globally with the skills CLI, for Claude Code, Codex and
# OpenCode alike. Run through npx like the install in setup-agents.sh, so the
# CLI itself is always current too. Nothing to do until that script has been
# run, which the CLI reports rather than fails on. The Orca skills are updated
# together with Orca, below.
update_skills() {
    need npx
    npx -y skills update -g -y
}
run_step "the agent skills" "npx skills update -g" update_skills

# -----------------------------------------------------------------------------
# Update herdr
# -----------------------------------------------------------------------------
# A fast static-binary swap through its own updater. The integrations
# setup-agents.sh installs are files the binary carries, so a new version can
# bring new ones; installing one again replaces it. Only those already there
# are renewed, and one that fails is reported rather than ending the step.
update_herdr() {
    need herdr
    log "Updating herdr..."
    if ! herdr update; then
        failed "herdr - herdr update"
    fi
    write_completion herdr herdr completion @

    log "Updating the herdr agent integrations..."
    HERDR_INTEGRATIONS="$(herdr integration status | awk -F: '!/: not installed/ { print $1 }')"
    while IFS= read -r agent; do
        [ -n "$agent" ] || continue
        if ! herdr integration install "$agent" < /dev/null; then
            log "  Could not update the integration for $agent."
            failed "the herdr integration for $agent - herdr integration install $agent"
        fi
    done <<< "$HERDR_INTEGRATIONS"
}
run_step "herdr" "herdr update" update_herdr

# -----------------------------------------------------------------------------
# Update Orca ADE
# -----------------------------------------------------------------------------
# The app offers its own updates, but only while it runs. This installs the
# same .deb from the same releases. A running Orca keeps the old version until
# it is restarted. Skipped when Orca has been removed, which install_orca
# would otherwise take for a first install.
#
# The skills setup-agents.sh installs from Orca come with the app, so they are
# brought to its version right after. Orca leaves a copy alone that differs
# from its own and still exits with 0, so its JSON output is checked for that.
update_orca() {
    if dpkg-query -W -f='${Status}' orca-ide 2> /dev/null | grep -q '^install ok installed'; then
        install_orca
        log "If Orca is running, restart it to use a version just installed."

        log "Updating the Orca skills..."
        if ORCA_RESULT="$(orca-ide skills update --all --json)"; then
            jq -r '.summary.skills[]? | "  \(.name): \(.line)"' <<< "$ORCA_RESULT"
            ORCA_SKIPPED="$(jq -r '[.summary.skills[]? | select(.leftAlone | length > 0) | .name] | join(", ")' <<< "$ORCA_RESULT")"
            if [ -n "$ORCA_SKIPPED" ]; then
                failed "the Orca skills $ORCA_SKIPPED - setup-agents.sh"
            fi
        else
            log "  Could not update the Orca skills."
            failed "the Orca skills - orca-ide skills update --all"
        fi
    else
        log "Orca ADE is not installed - setup-01-devtools.sh installs it."
    fi
}
run_step "Orca ADE" "" update_orca

# -----------------------------------------------------------------------------
# Update Oh My Zsh and its custom plugins
# -----------------------------------------------------------------------------
# Its own updater pulls the framework only and leaves custom/plugins alone, so
# the plugins setup-00-packages.sh clones are pulled here. The question Oh My
# Zsh asks by itself about every two weeks is turned off in .zshrc.
update_oh_my_zsh() {
    need zsh "$HOME/.oh-my-zsh/tools/upgrade.sh"
    ZSH="$HOME/.oh-my-zsh" zsh -f "$HOME/.oh-my-zsh/tools/upgrade.sh" -v minimal
}
run_step "Oh My Zsh" "omz update" update_oh_my_zsh
for plugin in "${ZSH_PLUGINS[@]%%|*}"; do
    run_step "$plugin" "" pull_clone "$plugin" "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/$plugin"
done

# -----------------------------------------------------------------------------
# Update the Alacritty themes
# -----------------------------------------------------------------------------
# setup-06-configs.sh clones the theme repository alacritty.toml imports from
# and leaves it tracking master; the path is the literal one that script
# uses, since the import in alacritty.toml names it that way.
run_step "the Alacritty themes" "" pull_clone "The Alacritty themes" "$HOME/.config/alacritty/themes/alacritty-theme"

# -----------------------------------------------------------------------------
# Update Neovim, Alacritty and the Nerd Fonts
# -----------------------------------------------------------------------------
# Only after a yes at the start. Neovim goes before its plugins, so that they
# are updated for the new version.
if [ "$UPDATE_NEOVIM" = "1" ]; then
    run_step "Neovim" "setup-01-devtools.sh --force" install_neovim
fi
update_alacritty() {
    need_root
    ALACRITTY_VERSION="v$NEWER_ALACRITTY" "$SETUP_DIR/setup-03-alacritty.sh" --force
}
if [ "$UPDATE_ALACRITTY" = "1" ]; then
    run_step "Alacritty" "setup-03-alacritty.sh --force" update_alacritty
fi
if [ "$UPDATE_FONTS" = "1" ]; then
    step "Update the Nerd Fonts"
    install_nerd_fonts
fi

# -----------------------------------------------------------------------------
# Update the LazyVim plugins
# -----------------------------------------------------------------------------
# lazy.nvim checks for plugin updates on its own but only applies them on :Lazy
# update, which config/nvim/lazy-update.lua runs headlessly and checks for
# failures. The lock file, which records the commit of every plugin, is copied
# first. Should an update break something, the guide docs/updating.md describes
# the way back. Only copies from before a change are kept, the last five: the
# next run must not replace the last good versions with the broken ones. A
# failure is reported
# rather than ending the step, as in setup-04-lazyvim.sh. Only a LazyVim
# configuration is touched, and Neovim itself is not.
LOCKS_KEPT=5
update_lazyvim() {
    local saved="" old
    NVIM_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
    # The file setup-04-lazyvim.sh leaves there until all plugins are in.
    if [ -e "$NVIM_CONFIG/.setup-04-unfinished" ]; then
        log "The LazyVim installation is unfinished - run setup-04-lazyvim.sh again."
        failed "LazyVim, which is not completely installed - setup-04-lazyvim.sh"
    elif [ -f "$NVIM_CONFIG/lazyvim.json" ]; then
        if [ -f "$NVIM_CONFIG/lazy-lock.json" ]; then
            mkdir -p "$STATE_DIR/lazyvim"
            saved="$STATE_DIR/lazyvim/lazy-lock-$(date +%Y%m%d-%H%M%S).json"
            cp "$NVIM_CONFIG/lazy-lock.json" "$saved"
        fi
        log "Updating the LazyVim plugins..."
        if "$HOME/.local/bin/nvim" --headless "+luafile $SETUP_DIR/config/nvim/lazy-update.lua" > "$TMP_DIR/lazy.log" 2>&1; then
            log "The LazyVim plugins are up to date."
        else
            cat "$TMP_DIR/lazy.log"
            log "The plugin update failed - start nvim and run :Lazy update by hand."
            failed "the LazyVim plugins - :Lazy update inside Neovim"
        fi
        if [ -n "$saved" ] && cmp -s "$saved" "$NVIM_CONFIG/lazy-lock.json"; then
            rm -f "$saved"
        elif [ -n "$saved" ]; then
            log "The versions from before are in $saved."
            # The names sort by date.
            old=("$STATE_DIR"/lazyvim/lazy-lock-*.json)
            if [ ${#old[@]} -gt "$LOCKS_KEPT" ]; then
                rm -f -- "${old[@]:0:${#old[@]}-LOCKS_KEPT}"
            fi
        fi

        # The language servers, linters, formatters and debuggers, which
        # mason.nvim installs and nothing else updates. Missing ones are
        # installed.
        log "Updating the tools Neovim installs..."
        if "$HOME/.local/bin/nvim" --headless "+luafile $SETUP_DIR/config/nvim/mason-sync.lua"; then
            log "The Neovim tools are up to date."
        else
            log "Not all of them could be updated - :Mason inside Neovim shows which."
            failed "the tools Neovim installs - :Mason inside Neovim"
        fi
    else
        log "LazyVim is not installed - setup-04-lazyvim.sh installs it."
    fi
}
run_step "the LazyVim plugins" "" update_lazyvim

# -----------------------------------------------------------------------------
# Update the tools from GitHub releases
# -----------------------------------------------------------------------------
# The ones setup-01-devtools.sh installs with the same function of common.sh,
# which leaves a current one alone. A machine set up before that script
# installed one of them gets it here.
for tool in "${GITHUB_TOOLS[@]}"; do
    run_step "$tool" "" install_github_tool "$tool"
done

if command -v yq > /dev/null 2>&1; then
    write_completion yq yq shell-completion @
fi

# -----------------------------------------------------------------------------
# Update the Docker images
# -----------------------------------------------------------------------------
# Done by running setup-02-docker-images.sh, which holds the list of images and
# removes the versions the pulls replace. A yes also pulls the images that are
# not here yet. Last, so that a failed download holds nothing else up.
update_docker_images() {
    if [ "$PULL_DOCKER_IMAGES" = "1" ]; then
        PULL_DOCKER_IMAGES=1 "$SETUP_DIR/setup-02-docker-images.sh" --force
    else
        log "Left alone - answer yes at the start to update them."
    fi
}
run_step "the Docker images" "setup-02-docker-images.sh --force" update_docker_images

# -----------------------------------------------------------------------------
# Show the disk space Docker uses
# -----------------------------------------------------------------------------
# Images, stopped containers and build cache pile up unnoticed. Only shown:
# what can go is not for this script to decide. Not worth failing over
# either, so a daemon that cannot be reached is just said.
step "Show the disk space Docker uses"
if docker system df; then
    log "To free some: clean-tmp (asks about the build cache), docker image prune"
    log "(untagged images), docker container prune (stopped containers)."
else
    log "Could not ask Docker - is it running?"
fi

# -----------------------------------------------------------------------------
# Say what else is left to do
# -----------------------------------------------------------------------------
# The reboot is what Ubuntu itself asks for, after a new kernel for example.
#
# The Node.js line only changes when lists.sh is edited, about once a year, and
# nothing else would say so. Only shown, and a check that fails is just said.
say_if_newer_node() {
    local latest
    latest="$(fetch https://nodejs.org/dist/index.json |
        jq -r 'first(.[] | select(.lts)) | .version | ltrimstr("v") | split(".")[0]' || true)"
    if [ -z "$latest" ]; then
        log "Could not check for a newer Node.js LTS."
    elif [ "$latest" -gt "$NODE_MAJOR" ]; then
        log "Node.js $latest is the new LTS, installed is $NODE_MAJOR. To move to it, change"
        log "NODE_MAJOR in lists.sh and run update-all again. Then look there, too,"
        log "whether TypeScript still has to stay on $TYPESCRIPT_MAJOR."
    fi
}
step "Say what else is left to do"
say_if_newer_node
if [ -e /run/reboot-required ]; then
    log "Ubuntu needs a reboot to finish its updates."
else
    log "No reboot is needed."
fi

# Exits with 1, so that whatever runs this can tell as well.
if show_failures "Not everything could be updated:"; then
    echo "The errors are further up. Run update-all again to retry, or the command" >&2
    echo "after the dash." >&2
    exit 1
fi

LEFT_OUT=()
if [ "$PULL_DOCKER_IMAGES" = "0" ]; then
    LEFT_OUT+=("the Docker images")
fi
if [ -n "$NEWER_NEOVIM" ] && [ "$UPDATE_NEOVIM" = "0" ]; then
    LEFT_OUT+=("Neovim $NEWER_NEOVIM")
fi
if [ -n "$NEWER_ALACRITTY" ] && [ "$UPDATE_ALACRITTY" = "0" ]; then
    LEFT_OUT+=("Alacritty $NEWER_ALACRITTY")
fi
if [ -n "$NEWER_FONTS" ] && [ "$UPDATE_FONTS" = "0" ]; then
    LEFT_OUT+=("the Nerd Fonts $NEWER_FONTS")
fi
log "Everything this script updates is up to date. JetBrains Toolbox and the GNOME"
log "extensions update themselves."
if [ "${#LEFT_OUT[@]}" -gt 0 ]; then
    printf -v LEFT_OUT_TEXT '%s, ' "${LEFT_OUT[@]}"
    log "Left out: ${LEFT_OUT_TEXT%, }."
fi
