#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks whether to update the Docker images as well
# - Runs update-sys.sh (apt packages and snaps)
# - Updates the tldr pages
# - Updates to the latest .NET SDK, and prunes the
#   older SDKs and runtimes
# - Updates nvm and Node.js 26, carrying the global packages over to the new
#   version
# - Updates the global npm packages
# - Updates uv and the uv tools (Ruff, nbdime)
# - Updates csharp-ls
# - Updates Claude Code and its plugins
# - Updates the agent skills
# - Updates herdr with its agent integrations, and Orca ADE with its skills
# - Updates the Oh My Zsh custom plugins and the Alacritty themes - the git
#   clones the setup scripts make
# - Updates the LazyVim plugins, and the language servers, linters, formatters
#   and debuggers Neovim uses
# - Updates lazygit, lazydocker, dive, yq, the tree-sitter CLI, hadolint and
#   sqlcmd
# - Regenerates the Zsh completions of yq, uv, uvx, Ruff and herdr, so they
#   never lag the version just installed
# - Pulls the Docker images of setup-02-docker-images.sh, if the answer was yes
# - Shows the disk space Docker uses
# - Lists what could not be updated, and then exits with 1. A step that fails
#   does not keep the others from running
#
# Set PULL_DOCKER_IMAGES=1 or 0 to answer the Docker question beforehand. With
# no terminal to ask on and the variable unset, the images are left alone.
#
# Not updated here: Neovim (setup-01-devtools.sh --force moves it), Alacritty
# (setup-03-alacritty.sh), the Nerd Fonts, and what updates itself - JetBrains
# Toolbox, Oh My Zsh and the GNOME extensions.
#
# Registered as the update-all alias by setup-01-devtools.sh.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# Asked before anything else, the sudo password included, so that the rest
# runs unattended. The images are pulled at the very end.
ask_docker_images "Update the Docker images too (can be several GB)?"

sudo_keepalive

# -----------------------------------------------------------------------------
# Put the user-local tools on PATH
# -----------------------------------------------------------------------------
# The PATH entries setup-00-packages.sh and setup-01-devtools.sh write to
# .zshrc only reach an interactive zsh. Started through the update-all alias
# this script inherits them; started from anywhere else - a bash shell, cron,
# "ssh host update-all.sh" - it would not find uv, ruff, claude and herdr in
# ~/.local/bin, dotnet in ~/.dotnet, csharp-ls in ~/.dotnet/tools or nvm's npm
# at all. So the same entries are made here, as setup-01-devtools.sh makes
# them for its own run, and the telemetry opt-out it sets comes with them.
# DOTNET_ROOT is set outright, as setup-01-devtools.sh sets it, not taken from
# the environment: the install below always lands in ~/.dotnet, and the
# pruning after it must work on that same tree - an inherited DOTNET_ROOT
# pointing elsewhere would have it prune one tree and install into another.
# ~/.dotnet goes first on PATH, as setup-01-devtools.sh puts it - see there:
# an apt dotnet-host or runtime would otherwise own "dotnet", find no SDK
# and fail at "dotnet --version".
# NVM_DIR is pinned the same way, to the directory setup-01-devtools.sh
# told the installer to use. Sourcing nvm.sh keeps whatever Node.js version
# is already active in the calling shell - an "nvm use 22" for some project,
# say - so the default is selected outright: it is the default's global
# packages that setup-01-devtools.sh installed and this script updates. No
# default means that script has not run, which is said rather than left to
# the npm step to trip over.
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

export PATH="$HOME/.local/bin:$PATH"
export DOTNET_ROOT="$HOME/.dotnet"
export PATH="$DOTNET_ROOT:$PATH:$DOTNET_ROOT/tools"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export NVM_DIR="$HOME/.nvm"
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
load_node || exit 1

# Created here, so that all steps share it and the EXIT trap removes it.
tmp_dir

# -----------------------------------------------------------------------------
# Run one step
# -----------------------------------------------------------------------------
# A step that fails must not keep the others from running, but it has to end
# itself at the command that failed. "if update_x" or "update_x ||" would not
# do that: they switch set -e off inside the function, which then carries on
# and may report success. So each step runs in a subshell with set -e on, and
# only its exit status is looked at. Always called as a plain statement, for
# the same reason.
#
# Being in a subshell, a step cannot hand variables to the next one. What went
# wrong is therefore collected in a file. It is listed at the end, where a
# message from the middle of a long run would have scrolled away.
#
# Called with what is updated, the command to retry it with ("" if there is
# none) and the function or command that does it.
FAILED_LIST="$TMP_DIR/failed-updates"
: > "$FAILED_LIST"

# Also called by a step itself, for a part that failed without ending it.
failed() {
    printf '%s\n' "$1" >> "$FAILED_LIST"
}

run_step() {
    local what=$1 retry=$2 status
    shift 2
    step "Update $what"
    set +e
    (
        trap 'exit 130' INT
        set -e
        "$@"
    )
    status=$?
    set -e
    if [ "$status" -ne 0 ]; then
        log "Could not update $what - continuing with the rest."
        failed "$what${retry:+ - $retry}"
    fi
}

# Ctrl+C ends the whole script. Without this, a program that handles it itself
# would look like one that failed, and the next one would start. A subshell
# does not inherit the trap, so run_step sets it again.
trap 'exit 130' INT

# -----------------------------------------------------------------------------
# Regenerate one Zsh completion
# -----------------------------------------------------------------------------
# The completions setup-01-devtools.sh generates - _yq, _uv, _uvx, _ruff and
# _herdr - are each produced by the tool itself, so they describe the version
# that wrote them. This script is what moves those versions, so each is
# written again right after its tool is updated, into the directory
# common.sh's ZSH_COMPLETIONS names and with the same mode
# setup-01-devtools.sh uses. Called with the completion's name and the
# command that prints it.
write_completion() {
    local name=$1
    shift
    mkdir -p "$ZSH_COMPLETIONS"
    "$@" > "$ZSH_COMPLETIONS/_$name"
    chmod 644 "$ZSH_COMPLETIONS/_$name"
    log "  Regenerated the $name Zsh completion."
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
run_step "the system packages" "update-sys" "$SETUP_DIR/update-sys.sh"

# -----------------------------------------------------------------------------
# Update the tldr pages
# -----------------------------------------------------------------------------
# tldr itself comes from apt, its pages do not.
run_step "the tldr pages" "tldr --update" tldr --update

# -----------------------------------------------------------------------------
# Update the .NET SDK
# -----------------------------------------------------------------------------
# setup-01-devtools.sh installs the SDK with dotnet-install.sh into ~/.dotnet,
# outside apt, so the same call - common.sh's install_dotnet - is repeated
# here. It resolves the latest .NET, so a new release is installed as soon as
# it is out, and is a no-op for an SDK that is already there. It fails unless
# that SDK starts, and nothing is pruned then.
#
# The installer adds the new version next to the old ones and never removes
# anything, so every versioned directory under ~/.dotnet is pruned: the SDKs,
# the shared runtimes (Microsoft.NETCore.App and Microsoft.AspNetCore.App),
# the host resolver, the targeting packs and the templates. Pruned to the
# newest entry OF EACH MAJOR VERSION, not to the newest entry outright: a
# runtime of another major put under ~/.dotnet by hand - an 8.0 for a tool
# that targets net8.0, say - is not something this script installed, and a
# framework-dependent program never rolls forward across a major, so
# removing it would stop that program from starting. Only the superseded
# patches of each major go. Only ~/.dotnet is touched - an SDK from apt
# lives elsewhere. Note that a project whose global.json pins an older SDK
# patch would stop building after this; none here do.
prune_versions() {
    local dir="$1"
    [ -d "$dir" ] || return 0
    local versions
    versions="$(find "$dir" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V)"
    [ -n "$versions" ] || return 0
    local version major newest
    while IFS= read -r version; do
        # The newest of this version's major: the last sorted entry under it.
        major="${version%%.*}"
        newest="$(printf '%s\n' "$versions" | grep "^$major\." | tail -n 1)"
        [ "$version" = "$newest" ] && continue
        rm -rf "${dir:?}/$version"
        log "  Removed ${dir#"$DOTNET_ROOT/"}/$version (kept $newest)."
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
# about, so the same install is repeated here: "nvm install" with the major
# version common.sh names resolves the newest release of it and is a no-op
# when that is already there. A new version starts
# with an empty global package tree, so when one arrives the packages are
# carried over from the version that was the default and the default is
# moved. All of it before the npm step below, which then updates the packages
# under the new version.
#
# The default alias is set to the exact version, as setup-01-devtools.sh sets
# it, never to a floating "26": that would resolve to the newest installed
# 26.x the moment the install lands, so a carry-over that failed halfway
# would find "before" and "after" equal on the next run and never be
# retried. With the exact version, the alias moves only once the packages
# have moved. A machine set up by an earlier version of setup-01-devtools.sh
# still carries the floating alias, and its completion marker keeps that
# script from setting it again, so the alias is pinned to what it resolves
# to right here, before the install - a no-op where it is exact already.
#
# The superseded version is NOT removed. Every open terminal has its bin
# directory on PATH - nvm puts the exact version there - and deleting it
# would leave node, npm and the global tools failing in all of them until
# they are restarted. The command to remove it is printed instead.
#
# nvm itself goes first. It has no update command; its installer is what moves
# an existing copy to a newer release. PROFILE=/dev/null, because the lines
# that load nvm are in .zshrc already.

# The names of the global packages of one Node.js version, sorted, one per
# line - npm's own list, which is what nvm reinstall-packages copies. --json
# rather than --parseable, whose paths would need the scope put back on;
# jq comes from setup-00-packages.sh, and rejects anything that is not JSON.
# LC_ALL=C so that comm below, which compares under the locale, sees the
# order it expects. Always called in a plain assignment, never inside a
# process substitution: a failure there - npm broken under one version - is
# invisible to set -e, and an empty list would then read as "nothing to
# carry over".
global_packages() {
    nvm exec --silent "$1" npm ls -g --depth=0 --json |
        jq -r '.dependencies // {} | keys[]' | LC_ALL=C sort
}

update_node() {
    PROFILE=/dev/null install_nvm
    # shellcheck disable=SC1091 # created by the nvm installer
    \. "$NVM_DIR/nvm.sh"

    log "Updating Node.js..."
    NODE_BEFORE="$(nvm version default)"
    nvm alias default "$NODE_BEFORE" > /dev/null
    nvm install "$NODE_MAJOR"
    NODE_AFTER="$(nvm version "$NODE_MAJOR")"
    if [ "$NODE_BEFORE" != "$NODE_AFTER" ]; then
        nvm reinstall-packages "$NODE_BEFORE"
        # nvm reports the carry-over as done whatever npm said: its exit status
        # is that of the message it prints last, not of the npm install behind
        # it, so a package that failed to install would go unnoticed and the
        # default would move without it. So the result is checked here instead:
        # every global package of the old version has to be in the new one
        # before the default moves. When one is missing the default stays where
        # it is, and the next run - before and after then still differ -
        # carries the packages over again. Each list in its own assignment, so
        # that set -e ends the step when npm cannot produce one. The old
        # version's list can never be empty - npm itself is a global package -
        # so an empty one is a failure too.
        #
        # corepack does not count as missing: it is bundled with Node.js rather
        # than installed, nvm never carries it over, and Node.js 25 and later
        # no longer ship it - so a move there from 24 would never pass the
        # check.
        PACKAGES_BEFORE="$(global_packages "$NODE_BEFORE")"
        PACKAGES_AFTER="$(global_packages "$NODE_AFTER")"
        if [ -z "$PACKAGES_BEFORE" ]; then
            echo "npm under Node.js $NODE_BEFORE lists no global packages, not even npm" >&2
            echo "itself - its output above is not to be trusted. The default stays on" >&2
            echo "$NODE_BEFORE." >&2
            exit 1
        fi
        MISSING_PACKAGES="$(LC_ALL=C comm -23 <(printf '%s\n' "$PACKAGES_BEFORE") <(printf '%s\n' "$PACKAGES_AFTER" corepack | LC_ALL=C sort -u))"
        if [ -n "$MISSING_PACKAGES" ]; then
            echo "Not every global package made it to Node.js $NODE_AFTER:" >&2
            while IFS= read -r name; do
                echo "  $name" >&2
            done <<< "$MISSING_PACKAGES"
            echo "The default stays on $NODE_BEFORE. Fix the npm error above, then run" >&2
            echo "update-all again - it carries the packages over once more." >&2
            exit 1
        fi
        nvm alias default "$NODE_AFTER"
        nvm use default > /dev/null
        log "Node.js $NODE_BEFORE -> $NODE_AFTER; the global packages were carried over."
        log "Once the terminals that were open are restarted, remove the old version with:"
        log "  nvm uninstall $NODE_BEFORE"
    fi
    node -v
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
# major version it is held at - see common.sh. So everything else is updated by
# name, and TypeScript on its own within that version.
update_npm_packages() {
    log "Updating the global npm packages..."
    allow_npm_scripts
    NPM_PACKAGES="$(npm ls -g --depth=0 --json | jq -r '.dependencies // {} | keys[] | select(. != "typescript")')"
    readarray -t npm_packages <<< "$NPM_PACKAGES"
    npm update -g "${npm_packages[@]}"
    npm install -g "$TYPESCRIPT_PACKAGE"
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
    log "Updating uv..."
    if ! uv self update; then
        log "  Could not update uv - is it the one setup-01-devtools.sh installed?"
        failed "uv - uv self update"
    fi
    write_completion uv uv generate-shell-completion zsh
    write_completion uvx uvx --generate-shell-completion zsh

    # The tools uv installed: Ruff, nbdime and whatever has been added by hand
    # since - they are versioned independently of uv itself and do not move
    # with it. --all rather than naming them, so a tool added later is not
    # forgotten here.
    log "Updating the uv tools..."
    uv tool upgrade --all
    write_completion ruff ruff generate-shell-completion zsh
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
    CLAUDE_MARKETPLACES="$(claude plugin marketplace list --json | jq -c '[.[].name]')"
    if [ "$CLAUDE_MARKETPLACES" = "[]" ]; then
        log "  No plugin marketplace is configured - setup-agents.sh adds them."
    else
        claude plugin marketplace update
        CLAUDE_PLUGINS="$(claude plugin list --json |
            jq -r --argjson known "$CLAUDE_MARKETPLACES" \
                '.[] | select(.scope == "user") | .id | select((split("@") | last) as $from | $known | index($from))')"
        while IFS= read -r plugin; do
            [ -n "$plugin" ] || continue
            # Its own stdin, or it would read the rest of the list.
            if ! claude plugin update "$plugin" < /dev/null; then
                log "  Could not update $plugin."
                failed "the Claude Code plugin $plugin - claude plugin update $plugin"
            fi
        done <<< "$CLAUDE_PLUGINS"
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
run_step "the agent skills" "npx skills update -g" npx -y skills update -g -y

# -----------------------------------------------------------------------------
# Update herdr
# -----------------------------------------------------------------------------
# A fast static-binary swap through its own updater. The integrations
# setup-agents.sh installs are files the binary carries, so a new version can
# bring new ones; installing one again replaces it. Only those already there
# are renewed, and one that fails is reported rather than ending the step.
update_herdr() {
    log "Updating herdr..."
    herdr update
    write_completion herdr herdr completion zsh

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
# Update the Oh My Zsh custom plugins
# -----------------------------------------------------------------------------
# setup-00-packages.sh clones them from GitHub. Oh My Zsh's own updater pulls
# the framework only and leaves custom/plugins alone, so they are pulled here.
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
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
# Update the LazyVim plugins
# -----------------------------------------------------------------------------
# lazy.nvim checks for plugin updates on its own but only applies them on :Lazy
# update, which config/nvim/lazy-update.lua runs headlessly and checks for
# failures. The lock file, which records the commit of every plugin, is copied
# first: should an update break something, put the copy back over
# ~/.config/nvim/lazy-lock.json and run :Lazy restore. A failure is reported
# rather than ending the step, as in setup-04-lazyvim.sh. Only a LazyVim
# configuration is touched, and Neovim itself is not.
update_lazyvim() {
    NVIM_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
    # The file setup-04-lazyvim.sh leaves there until all plugins are in.
    if [ -e "$NVIM_CONFIG/.setup-04-unfinished" ]; then
        log "The LazyVim installation is unfinished - run setup-04-lazyvim.sh again."
        failed "LazyVim, which is not completely installed - setup-04-lazyvim.sh"
    elif [ -f "$NVIM_CONFIG/lazyvim.json" ]; then
        if [ -f "$NVIM_CONFIG/lazy-lock.json" ]; then
            mkdir -p "$STATE_DIR/lazyvim"
            cp "$NVIM_CONFIG/lazy-lock.json" "$STATE_DIR/lazyvim/lazy-lock.json.previous"
            log "Saved the previous plugin versions -> $STATE_DIR/lazyvim/lazy-lock.json.previous"
        fi
        log "Updating the LazyVim plugins..."
        if "$HOME/.local/bin/nvim" --headless "+luafile $SETUP_DIR/config/nvim/lazy-update.lua" > "$TMP_DIR/lazy.log" 2>&1; then
            log "The LazyVim plugins are up to date."
        else
            cat "$TMP_DIR/lazy.log"
            log "The plugin update failed - start nvim and run :Lazy update by hand."
            failed "the LazyVim plugins - :Lazy update inside Neovim"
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
# Update lazygit
# -----------------------------------------------------------------------------
# setup-01-devtools.sh installs it from its GitHub releases: it has no
# self-update and apt knows nothing about it.
#
# The installed version is compared first, so a run with nothing to do costs
# one API call instead of a 10 MB download. The match is anchored to the
# ", version=" field because "lazygit --version" also prints "git version=".
update_lazygit() {
    LAZYGIT_LATEST="$(github_latest jesseduffield/lazygit)"
    LAZYGIT_INSTALLED="$(lazygit --version | grep -Po ', version=\K[^,]*')"

    if [ "$LAZYGIT_INSTALLED" = "$LAZYGIT_LATEST" ]; then
        log "lazygit $LAZYGIT_INSTALLED is up to date."
    else
        log "Updating lazygit $LAZYGIT_INSTALLED -> $LAZYGIT_LATEST..."
        curl -fsSL -o "$TMP_DIR/lazygit.tar.gz" "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_LATEST}/lazygit_${LAZYGIT_LATEST}_Linux_x86_64.tar.gz"
        tar -C "$TMP_DIR" -xzf "$TMP_DIR/lazygit.tar.gz" lazygit
        sudo install -m 0755 "$TMP_DIR/lazygit" /usr/local/bin/lazygit
        lazygit --version
    fi
}
run_step "lazygit" "" update_lazygit

# -----------------------------------------------------------------------------
# Update lazydocker
# -----------------------------------------------------------------------------
# Installed by setup-01-devtools.sh from its GitHub releases, and updated the
# same way as lazygit above. "lazydocker --version" prints "Version: x.y.z"
# on its first line.
update_lazydocker() {
    LAZYDOCKER_LATEST="$(github_latest jesseduffield/lazydocker)"
    LAZYDOCKER_INSTALLED="$(lazydocker --version | grep -Po '^Version: \K.*')"

    if [ "$LAZYDOCKER_INSTALLED" = "$LAZYDOCKER_LATEST" ]; then
        log "lazydocker $LAZYDOCKER_INSTALLED is up to date."
    else
        log "Updating lazydocker $LAZYDOCKER_INSTALLED -> $LAZYDOCKER_LATEST..."
        curl -fsSL -o "$TMP_DIR/lazydocker.tar.gz" "https://github.com/jesseduffield/lazydocker/releases/download/v${LAZYDOCKER_LATEST}/lazydocker_${LAZYDOCKER_LATEST}_Linux_x86_64.tar.gz"
        tar -C "$TMP_DIR" -xzf "$TMP_DIR/lazydocker.tar.gz" lazydocker
        sudo install -m 0755 "$TMP_DIR/lazydocker" /usr/local/bin/lazydocker
        lazydocker --version | head -1
    fi
}
run_step "lazydocker" "" update_lazydocker

# -----------------------------------------------------------------------------
# Update dive
# -----------------------------------------------------------------------------
# Installed by setup-01-devtools.sh from its GitHub releases, and updated the
# same way as the two above. "dive --version" prints "dive 0.13.1".
update_dive() {
    DIVE_LATEST="$(github_latest wagoodman/dive)"
    DIVE_INSTALLED="$(dive --version | grep -Po '^dive \K.*')"

    if [ "$DIVE_INSTALLED" = "$DIVE_LATEST" ]; then
        log "dive $DIVE_INSTALLED is up to date."
    else
        log "Updating dive $DIVE_INSTALLED -> $DIVE_LATEST..."
        curl -fsSL -o "$TMP_DIR/dive.tar.gz" "https://github.com/wagoodman/dive/releases/download/v${DIVE_LATEST}/dive_${DIVE_LATEST}_linux_amd64.tar.gz"
        tar -C "$TMP_DIR" -xzf "$TMP_DIR/dive.tar.gz" dive
        sudo install -m 0755 "$TMP_DIR/dive" /usr/local/bin/dive
        dive --version
    fi
}
run_step "dive" "" update_dive

# -----------------------------------------------------------------------------
# Update yq
# -----------------------------------------------------------------------------
# Installed by setup-01-devtools.sh from its GitHub releases, and updated the
# same way as the three above. "yq --version" prints the project URL before
# the version, hence the anchored match rather than a bare field.
update_yq() {
    YQ_LATEST="$(github_latest mikefarah/yq)"
    YQ_INSTALLED="$(yq --version | grep -Po 'version v\K.*')"

    if [ "$YQ_INSTALLED" = "$YQ_LATEST" ]; then
        log "yq $YQ_INSTALLED is up to date."
    else
        log "Updating yq $YQ_INSTALLED -> $YQ_LATEST..."
        curl -fsSL -o "$TMP_DIR/yq" "https://github.com/mikefarah/yq/releases/download/v${YQ_LATEST}/yq_linux_amd64"
        sudo install -m 0755 "$TMP_DIR/yq" /usr/local/bin/yq
        yq --version
    fi
    write_completion yq yq shell-completion zsh
}
run_step "yq" "" update_yq

# -----------------------------------------------------------------------------
# Update the tree-sitter CLI
# -----------------------------------------------------------------------------
# Installed by setup-01-devtools.sh from its GitHub releases, and updated the
# same way as the four above. "tree-sitter --version" prints the commit after
# the version. Asked by its full path: a machine set up before that script
# installed it has the older one from the archive, or none, and gets this one.
update_tree_sitter() {
    TREE_SITTER_LATEST="$(github_latest tree-sitter/tree-sitter)"
    TREE_SITTER_INSTALLED="$(/usr/local/bin/tree-sitter --version 2> /dev/null | awk '{ print $2 }' || true)"

    if [ "$TREE_SITTER_INSTALLED" = "$TREE_SITTER_LATEST" ]; then
        log "tree-sitter $TREE_SITTER_INSTALLED is up to date."
    else
        log "Updating tree-sitter ${TREE_SITTER_INSTALLED:-(not installed)} -> $TREE_SITTER_LATEST..."
        curl -fsSL -o "$TMP_DIR/tree-sitter.gz" "https://github.com/tree-sitter/tree-sitter/releases/download/v${TREE_SITTER_LATEST}/tree-sitter-linux-x64.gz"
        gunzip -f "$TMP_DIR/tree-sitter.gz"
        sudo install -m 0755 "$TMP_DIR/tree-sitter" /usr/local/bin/tree-sitter
        /usr/local/bin/tree-sitter --version
    fi
}
run_step "the tree-sitter CLI" "" update_tree_sitter

# -----------------------------------------------------------------------------
# Update hadolint
# -----------------------------------------------------------------------------
# Installed by setup-01-devtools.sh from its GitHub releases, and updated the
# same way as the five above. "hadolint --version" ends in the version. A
# machine set up before that script installed it gets it here.
update_hadolint() {
    HADOLINT_LATEST="$(github_latest hadolint/hadolint)"
    HADOLINT_INSTALLED="$(hadolint --version 2> /dev/null | awk '{ print $NF }' || true)"

    if [ "$HADOLINT_INSTALLED" = "$HADOLINT_LATEST" ]; then
        log "hadolint $HADOLINT_INSTALLED is up to date."
    else
        log "Updating hadolint ${HADOLINT_INSTALLED:-(not installed)} -> $HADOLINT_LATEST..."
        curl -fsSL -o "$TMP_DIR/hadolint" "https://github.com/hadolint/hadolint/releases/download/v${HADOLINT_LATEST}/hadolint-linux-x86_64"
        sudo install -m 0755 "$TMP_DIR/hadolint" /usr/local/bin/hadolint
        hadolint --version
    fi
}
run_step "hadolint" "" update_hadolint

# -----------------------------------------------------------------------------
# Update sqlcmd
# -----------------------------------------------------------------------------
# Installed by setup-01-devtools.sh from its GitHub releases, and updated the
# same way as the six above. "sqlcmd --version" prints "Version: x.y.z" among
# other lines. A machine set up before that script installed it gets it here.
update_sqlcmd() {
    SQLCMD_LATEST="$(github_latest microsoft/go-sqlcmd)"
    SQLCMD_INSTALLED="$(sqlcmd --version 2> /dev/null | grep -Po '[Vv]ersion:? v?\K[0-9][0-9.]*' | head -1 || true)"

    if [ "$SQLCMD_INSTALLED" = "$SQLCMD_LATEST" ]; then
        log "sqlcmd $SQLCMD_INSTALLED is up to date."
    else
        log "Updating sqlcmd ${SQLCMD_INSTALLED:-(not installed)} -> $SQLCMD_LATEST..."
        curl -fsSL -o "$TMP_DIR/sqlcmd.tar.bz2" "https://github.com/microsoft/go-sqlcmd/releases/download/v${SQLCMD_LATEST}/sqlcmd-linux-amd64.tar.bz2"
        tar -C "$TMP_DIR" -xjf "$TMP_DIR/sqlcmd.tar.bz2" sqlcmd
        sudo install -m 0755 "$TMP_DIR/sqlcmd" /usr/local/bin/sqlcmd
        sqlcmd --version
    fi
}
run_step "sqlcmd" "" update_sqlcmd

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

# Exits with 1, so that whatever runs this can tell as well.
if [ -s "$FAILED_LIST" ]; then
    echo >&2
    echo "Not everything could be updated:" >&2
    sed 's/^/  - /' "$FAILED_LIST" >&2
    echo >&2
    echo "The errors are further up. Run update-all again to retry, or the command" >&2
    echo "after the dash." >&2
    exit 1
fi

if [ "$PULL_DOCKER_IMAGES" = "1" ]; then
    log "Everything is up to date."
else
    log "Everything but the Docker images is up to date."
fi
