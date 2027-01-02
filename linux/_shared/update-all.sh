#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks whether to update the Docker images as well, and Neovim, Alacritty and
#   the Nerd Fonts when there is a newer version
# - Brings the settings of the shells up to date with config/shell
# - Runs update-sys.sh (apt packages and snaps), which asks before an update of
#   Docker ends running containers
# - Renews the helper that keeps the logins of Docker in the keyring
# - Updates the tldr pages
# - Updates to the latest .NET SDK, and the SDKs of older major versions that
#   are there and still supported, and prunes what they replace
# - Updates Codex
# - Updates nvm and Node.js, carrying the global packages over to the new
#   version
# - Updates the global npm packages
# - Updates uv and the uv tools (Ruff, nbdime, nbstripout, pytest)
# - Updates csharp-ls, the extensions of the Azure CLI, and the AWS CLI
# - Updates Claude Code and its plugins, and its status line, unless you have
#   changed it
# - Updates the agent skills
# - Updates herdr with its agent integrations, and Orca ADE with its skills
# - Updates Oh My Zsh, its custom plugins and the Alacritty themes - the git
#   clones the setup scripts make
# - Updates Neovim, Alacritty and the Nerd Fonts, if the answer was yes
# - Updates the tools of GITHUB_TOOLS in lists.sh, such as lazygit, yq and the
#   tree-sitter CLI
# - Replaces languages.lua of Neovim with the current version, unless you have
#   changed it
# - Updates the LazyVim plugins, and the language servers, linters, formatters
#   and debuggers Neovim uses
# - Regenerates the completions of the tools that print their own, such as uv,
#   herdr and Codex, so they never lag the version just installed
# - Pulls the Docker images of setup-02-docker-images.sh, if the answer was yes
# - Shows the disk space Docker uses
# - Says whether a reboot is needed and a newer Node.js LTS is out
# - Lists what became of each step, and exits with 1 when one failed. That does
#   not keep the others from running
#
# Each question can be answered beforehand, with 1 or 0 in PULL_DOCKER_IMAGES,
# UPDATE_NEOVIM, UPDATE_ALACRITTY, UPDATE_FONTS and UPDATE_DOCKER. With no
# terminal to ask on and the variable unset, the answer is no.
#
# JetBrains Toolbox and the GNOME extensions update themselves.
#
# There is an alias for it, see config/shell/zsh.zsh.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
refuse_arguments "$@"
refuse_sudo
refuse_git_variables
log_run "$@"
collect_failures
use_local_docker

# As in setup-04-lazyvim.sh.
export NVIM_APPNAME=nvim

# -----------------------------------------------------------------------------
# Ask what to update
# -----------------------------------------------------------------------------
# Asked before anything else, the sudo password included, so that the rest
# runs unattended. Only the question about Docker comes later, in
# update-sys.sh: whether there is a newer one is in the new package lists, and
# those need the password.
#
# Neovim, Alacritty and the fonts are not updated unasked: a new Neovim can
# break plugins, Alacritty is built for some minutes, and the fonts are over
# 100 MB. offer in common.sh sets NEWER_<name> to the version that is out, and
# UPDATE_<name> to the answer.
if [ -z "${PULL_DOCKER_IMAGES:-}" ]; then
    say_docker_space
fi
ask_once PULL_DOCKER_IMAGES "Update the Docker images too (can be several GB)?"
offer NEOVIM Neovim "$(neovim_version)" neovim/neovim "a new version can break plugins"
offer ALACRITTY Alacritty "$(alacritty_version)" alacritty/alacritty "it is built for some minutes"
offer FONTS "the Nerd Fonts" "$(nerd_fonts_version)" ryanoasis/nerd-fonts "over 100 MB"

# Without the password, the steps that need it are skipped, see need_root.
if ! sudo_keepalive; then
    failed "what needs the password for sudo"
fi

# -----------------------------------------------------------------------------
# Select the default Node.js, and run from a directory no project can reach
# -----------------------------------------------------------------------------
# common.sh puts the user-local tools on PATH. Its load_node selects the
# default Node.js, whatever version is active in the calling shell: it is the
# default's global packages that setup-01-devtools.sh installed and this script
# updates. Without a default, the steps that need npm or npx are skipped.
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

# Once more after the update of Node.js, where a failure counts.
load_node 2> /dev/null || true

# -----------------------------------------------------------------------------
# Run one step
# -----------------------------------------------------------------------------
# With attempt from common.sh, which explains why a step that fails does not
# end the script. Called with what is updated, the command to retry it with (""
# for this script itself) and the function or command that does it.
#
# Each update that does not depend on another one is a step of its own. When
# one fails, the list at the end still has the others.
run_step() {
    local what=$1 retry=$2
    shift 2
    step "Update $what"
    attempt "$what${retry:+ - $retry}" "$@"
}

# The same for the completions of a tool, which belong to its step above.
completion_step() {
    attempt "the completion of $1" update_completion "$1"
}
update_completion() {
    need "$1"
    write_completion "$1"
}

# -----------------------------------------------------------------------------
# Update the system packages
# -----------------------------------------------------------------------------
# Done by running update-sys.sh rather than repeating what it does, so the two
# stay in step. Resolved through common.sh's SETUP_DIR, so it works no matter
# where it is called from.
update_system() {
    need_root
    run_script "$SETUP_DIR/update-sys.sh"
}
run_step "the system packages" "update-sys" update_system

# -----------------------------------------------------------------------------
# Update the settings of the shells
# -----------------------------------------------------------------------------
# The files in config/shell are copies in ~/.config, see common.sh. This also
# corrects the aliases after the clone was moved and this was started from its
# new place.
run_step "the settings of the shells" "" install_shell_config

# -----------------------------------------------------------------------------
# Update the helper for the logins of Docker
# -----------------------------------------------------------------------------
# setup-01-devtools.sh copies it from config/docker.
update_docker_helper() {
    need docker
    install_docker_helper
}
run_step "the helper for the logins of Docker" "$(setup_command setup-01-devtools --force)" update_docker_helper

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
# When that moves on to a new major version, the older one stays, because a
# project may need it. Microsoft goes on closing security holes in it, so it is
# updated as well, as long as it is supported. What is not any more is only
# named.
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
# A project whose global.json pins an older SDK only builds after this with
# "rollForward": "latestFeature", which docs/tools.md says.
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

prune_dotnet() {
    local dir
    log "Pruning the older .NET SDKs and runtimes..."
    prune_versions "$DOTNET_ROOT/sdk"
    prune_versions "$DOTNET_ROOT/host/fxr"
    prune_versions "$DOTNET_ROOT/templates"
    for dir in "$DOTNET_ROOT"/shared/*/ "$DOTNET_ROOT"/packs/*/; do
        prune_versions "${dir%/}"
    done
}

update_dotnet() {
    install_dotnet
    prune_dotnet
    dotnet --list-sdks
}
run_step "the .NET SDK" "" update_dotnet

# list_older_dotnet - prints the major versions of the SDKs that are there, a
# line each, without the latest .NET and what is newer. Behind it are the
# latest SDK of that version and the address install_dotnet_version needs, or
# nothing when it is not supported any more.
list_older_dotnet() {
    local releases latest major
    releases="$(dotnet_releases)"
    latest="${releases%% *}"
    while IFS= read -r major; do
        if [ "$major" -lt "$latest" ]; then
            grep "^$major " <<< "$releases" || echo "$major"
        fi
    done < <(find "$DOTNET_ROOT/sdk" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*' -printf '%f\n' | cut -d. -f1 | sort -un)
}
update_older_dotnet() {
    install_dotnet_version "$1" "$2" older
    prune_dotnet
}
if [ -d "$DOTNET_ROOT/sdk" ]; then
    gather "$TMP_DIR/older-dotnet" "the older versions of .NET" list_older_dotnet
    while read -r major version url <&3; do
        if [ -n "$version" ]; then
            run_step "the .NET SDK $major" "" update_older_dotnet "$version" "$url"
        else
            left_out "the .NET SDK $major, which gets no security updates from Microsoft any more. If no project needs it - find ~/.dotnet -maxdepth 3 -name '$major.*' -prune -exec rm -r {} +"
        fi
    done 3< "$TMP_DIR/older-dotnet"
fi
completion_step dotnet

# -----------------------------------------------------------------------------
# Update Codex
# -----------------------------------------------------------------------------
# With the installer setup-01-devtools.sh uses.
run_step "Codex" "" install_codex
completion_step codex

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
load_node || failed "the default Node.js version - $(setup_command setup-01-devtools --force)"

# -----------------------------------------------------------------------------
# Update the global npm packages
# -----------------------------------------------------------------------------
# OpenCode, the language servers and the rest of what setup-01-devtools.sh
# installs with npm. "npm update -g" takes every package to its latest version
# whatever range it was installed with, and would move TypeScript past the
# major version it is held at - see lists.sh. That one is updated within it.
#
# One by one, because a package that fails keeps npm from updating any other in
# the same call.
list_npm_packages() {
    need_node
    allow_npm_scripts
    npm ls -g --depth=0 --json | jq -r '.dependencies // {} | keys[]'
}
update_npm_package() {
    need_node
    if [ "$1" = "typescript" ]; then
        npm install -g "typescript@$TYPESCRIPT_MAJOR"
    else
        npm update -g "$1"
    fi
}
step "Update the global npm packages"
gather "$TMP_DIR/npm-packages" "the global npm packages" list_npm_packages
readarray -t NPM_INSTALLED < "$TMP_DIR/npm-packages"
for package in "${NPM_INSTALLED[@]}"; do
    log "$package..."
    attempt "the npm package $package" update_npm_package "$package"
done

# -----------------------------------------------------------------------------
# Update uv
# -----------------------------------------------------------------------------
# With the installer setup-01-devtools.sh uses, checked in the same way. "uv
# self update" would run it unchecked. With --dry-run, it downloads none, but
# still says whether this uv came from the installer: a uv from apt or pip, or
# one without the receipt the installer leaves, is not replaced.
update_uv() {
    local installed latest status=0
    need uv
    uv self update --dry-run > "$TMP_DIR/uv.log" 2>&1 || status=$?
    if [ "$status" -eq 2 ] && grep -q 'only available for uv binaries installed via the standalone' "$TMP_DIR/uv.log"; then
        left_out "uv ($(command -v uv) is not from the installer setup-01-devtools.sh uses)"
        return
    elif [ "$status" -ne 0 ]; then
        cat "$TMP_DIR/uv.log" >&2
        return 1
    fi
    installed="$(uv self version --short | cut -d' ' -f1)"
    latest="$(github_latest astral-sh/uv)"
    if dpkg --compare-versions "$installed" ge "$latest"; then
        log "uv $installed is up to date."
        return
    fi
    log "Updating uv from $installed to $latest..."
    install_uv_release "$latest" "$(dirname "$(readlink -f "$(command -v uv)")")"
    uv --version
}
run_step "uv" "" update_uv
completion_step uv
completion_step uvx

# The tools uv installed: Ruff, nbdime, nbstripout, pytest and whatever has
# been added by hand since - they are versioned independently of uv itself and
# do not move with it. --all rather than naming them, so a tool added later is
# not forgotten here.
update_uv_tools() {
    need uv
    uv tool upgrade --all
}
run_step "the uv tools" "uv tool upgrade --all" update_uv_tools
completion_step ruff

# -----------------------------------------------------------------------------
# Update csharp-ls
# -----------------------------------------------------------------------------
# A .NET global tool, which apt knows nothing about.
run_step "csharp-ls" "" install_csharp_ls

# -----------------------------------------------------------------------------
# Update the extensions of the Azure CLI
# -----------------------------------------------------------------------------
# The Azure CLI itself comes from apt. An extension that is missing is
# installed.
AZ_RETRY=""
if ! command -v az > /dev/null 2>&1; then
    AZ_RETRY="$(setup_command setup-01-devtools --force)"
fi
update_az_extension() {
    need az
    install_az_extension "$1"
}
for extension in "${AZ_EXTENSIONS[@]}"; do
    run_step "the extension $extension of the Azure CLI" "${AZ_RETRY:-az extension add --upgrade --name $extension}" \
        update_az_extension "$extension"
done

# -----------------------------------------------------------------------------
# Update the AWS CLI
# -----------------------------------------------------------------------------
# It is in no package source, so this runs the installer of
# setup-01-devtools.sh. One that is missing is installed.
run_step "the AWS CLI" "" install_aws_cli

# -----------------------------------------------------------------------------
# Update Claude Code
# -----------------------------------------------------------------------------
update_claude_code() {
    need claude
    claude update
}
run_step "Claude Code" "claude update" update_claude_code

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
# only the ones from a configured marketplace are taken.
list_claude_marketplaces() {
    need claude
    claude plugin marketplace list --json | jq -r '.[].name'
}
update_claude_marketplaces() {
    claude plugin marketplace update
}
list_claude_plugins() {
    claude plugin list --json |
        jq -r --rawfile known "$TMP_DIR/marketplaces" \
            '.[] | select(.scope == "user") | .id
                | select((split("@") | last) as $from | $known | split("\n") | index($from))'
}
step "Update the Claude Code plugins"
gather "$TMP_DIR/marketplaces" "the Claude Code plugins" list_claude_marketplaces
if [ -s "$TMP_DIR/marketplaces" ]; then
    attempt "the Claude Code marketplaces - claude plugin marketplace update" update_claude_marketplaces
    gather "$TMP_DIR/plugins" "the list of the Claude Code plugins" list_claude_plugins
    readarray -t CLAUDE_INSTALLED < "$TMP_DIR/plugins"
    for plugin in "${CLAUDE_INSTALLED[@]}"; do
        attempt "the Claude Code plugin $plugin - claude plugin update $plugin" claude plugin update "$plugin"
    done
elif [ "$GATHERED" = "1" ]; then
    left_out "the Claude Code plugins (no marketplace - setup-agents.sh adds them)"
fi

# The copy setup-agents.sh has made. One that was deleted does not come back.
update_status_line() {
    case "$(status_line_state)" in
        current) log "The status line of Claude Code is up to date." ;;
        old)
            replace_file "$CLAUDE_STATUS_LINE" < "$SETUP_DIR/config/claude/statusline-command.sh"
            log "Replaced $CLAUDE_STATUS_LINE with the current version."
            ;;
        changed) left_out "the status line of Claude Code, because you have changed it (docs/updating.md says how to compare it)" ;;
        missing) left_out "the status line of Claude Code (not there - setup-agents.sh installs it)" ;;
    esac
}
attempt "the status line of Claude Code" update_status_line

# -----------------------------------------------------------------------------
# Update the agent skills
# -----------------------------------------------------------------------------
# The skills installed globally with the skills CLI, for Claude Code, Codex and
# OpenCode alike. Run through npx like the install in setup-agents.sh, so the
# CLI itself is always current too. Nothing to do until that script has been
# run, which the CLI reports rather than fails on. The Orca skills are updated
# together with Orca, below.
update_skills() {
    need_node
    npx -y skills update -g -y
}
run_step "the agent skills" "" update_skills

# -----------------------------------------------------------------------------
# Update herdr
# -----------------------------------------------------------------------------
# A fast static-binary swap through its own updater. The integrations
# setup-agents.sh installs are files the binary carries, so a new version can
# bring new ones; installing one again replaces it. Only those already there
# are renewed.
#
# Inside herdr, which sets HERDR_ENV in its panes, its updater refuses to run.
# It may have to stop the server, and with it the pane this runs in.
update_herdr() {
    need herdr
    herdr update
}
list_integrations() {
    need herdr
    herdr integration status | installed_integrations
}
if [ "${HERDR_ENV:-}" = "1" ]; then
    left_out "herdr, which cannot be updated from inside. Start update-all in a terminal outside of herdr for it"
else
    run_step "herdr" "herdr update" update_herdr
fi
completion_step herdr
gather "$TMP_DIR/integrations" "the herdr integrations" list_integrations
readarray -t INTEGRATIONS < "$TMP_DIR/integrations"
for agent in "${INTEGRATIONS[@]}"; do
    attempt "the herdr integration for $agent - herdr integration install $agent" \
        herdr integration install "$agent"
done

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
    install_orca
    log "If Orca is running, restart it to use a version just installed."
}
update_orca_skills() {
    local result skipped
    need orca-ide
    result="$(orca-ide skills update --all --json)"
    jq -r '.summary.skills[]? | "  \(.name): \(.line)"' <<< "$result"
    skipped="$(jq -r '[.summary.skills[]? | select(.leftAlone | length > 0) | .name] | join(", ")' <<< "$result")"
    if [ -n "$skipped" ]; then
        failed "the Orca skills $skipped, which differ from those of Orca - $(setup_command setup-agents)"
    fi
}
if dpkg-query -W -f='${Status}' orca-ide 2> /dev/null | grep -q '^install ok installed'; then
    run_step "Orca ADE" "" update_orca
    run_step "the Orca skills" "orca-ide skills update --all" update_orca_skills
else
    left_out "Orca ADE (not installed - setup-01-devtools.sh installs it)"
fi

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
run_step "Oh My Zsh" "" update_oh_my_zsh
update_zsh_plugin() {
    if [ -e "$ZSH_CUSTOM_PLUGINS/$1" ] && ! zsh_plugin_installed "$1"; then
        failed "$1, which is not completely installed - $(setup_command setup-00-packages --force)"
        return
    fi
    pull_clone "$1" "$ZSH_CUSTOM_PLUGINS/$1"
}
for plugin in "${ZSH_PLUGINS[@]%%|*}"; do
    run_step "$plugin" "" update_zsh_plugin "$plugin"
done

# -----------------------------------------------------------------------------
# Update the Alacritty themes
# -----------------------------------------------------------------------------
# setup-06-configs.sh clones the theme repository alacritty.toml imports from
# and leaves it tracking master.
update_alacritty_themes() {
    pull_clone "The clone of the Alacritty themes" "$ALACRITTY_THEME_DIR"
    if [ -d "$ALACRITTY_THEME_DIR" ] && ! alacritty_theme_installed; then
        failed "the theme of Alacritty, because ${ALACRITTY_THEME:-the one to import} is not in $ALACRITTY_THEME_DIR - $(setup_command setup-06-configs --force)"
    fi
}
run_step "the Alacritty themes" "" update_alacritty_themes

# -----------------------------------------------------------------------------
# Update Neovim, Alacritty and the Nerd Fonts
# -----------------------------------------------------------------------------
# Only after a yes at the start. Neovim goes before its plugins, so that they
# are updated for the new version.
if [ "$UPDATE_NEOVIM" = "1" ]; then
    run_step "Neovim" "" install_neovim
elif [ -n "$NEWER_NEOVIM" ]; then
    left_out "Neovim $NEWER_NEOVIM"
fi
update_alacritty() {
    need_root
    run_script env ALACRITTY_VERSION="v$NEWER_ALACRITTY" "$SETUP_DIR/setup-03-alacritty.sh" --force
}
if [ "$UPDATE_ALACRITTY" = "1" ]; then
    run_step "Alacritty" "" update_alacritty
elif [ -n "$NEWER_ALACRITTY" ]; then
    left_out "Alacritty $NEWER_ALACRITTY"
fi
if [ "$UPDATE_FONTS" = "1" ]; then
    step "Update the Nerd Fonts"
    install_nerd_fonts outdated
elif [ -n "$NEWER_FONTS" ]; then
    left_out "the Nerd Fonts $NEWER_FONTS"
fi
if [ ${#SYSTEM_FONTS[@]} -gt 0 ]; then
    step "Update the fonts of the desktop"
    install_system_fonts
fi
# This script only updates. One that failed above is in the list already.
for entry in "${NERD_FONTS[@]}"; do
    IFS='|' read -r _ name _ <<< "$entry"
    case "$(font_state "$name")" in
        complete) ;;
        *)
            if [ "$UPDATE_FONTS" != "1" ] || ! font_outdated "$name"; then
                left_out "the font $name, which is not completely installed - $(setup_command setup-00-packages --force)"
            fi
            ;;
    esac
done

# -----------------------------------------------------------------------------
# Update the tools from GitHub releases
# -----------------------------------------------------------------------------
# The ones setup-01-devtools.sh installs with the same function of common.sh,
# which leaves a current one alone. A machine set up before that script
# installed one of them gets it here. Before the plugins of Neovim, because
# those compile their parsers with tree-sitter and can ask for a newer one.
for tool in "${GITHUB_TOOLS[@]}"; do
    run_step "$tool" "" install_github_tool "$tool"
done
for tool in "${GITHUB_TOOLS[@]}"; do
    if has_completion "$tool"; then
        completion_step "$tool"
    fi
done

# -----------------------------------------------------------------------------
# Update the LazyVim plugins
# -----------------------------------------------------------------------------
# lazy.nvim checks for plugin updates on its own but only applies them on :Lazy
# update, which config/nvim/lazy-update.lua runs headlessly and checks for
# failures. The lock file, which records the commit of every plugin, is copied
# first. Should an update break something, the guide docs/updating.md describes
# the way back. Only copies from before a change are kept, the last five: the
# next run must not replace the last good versions with the broken ones. Only a
# LazyVim configuration is touched, and Neovim itself is not.
#
# Neovim is started as in setup-04-lazyvim.sh. The time limit is for a build
# step or a download that never ends; --foreground lets Ctrl+C through.
LOCKS_KEPT=5
NVIM_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
nvim_headless() {
    timeout --foreground --kill-after=10 45m "$HOME/.local/bin/nvim" --headless \
        --cmd "luafile $SETUP_DIR/config/nvim/headless.lua" "+luafile $SETUP_DIR/config/nvim/$1"
}
update_lazyvim() {
    local saved="" status=0 old
    need "$HOME/.local/bin/nvim"
    mkdir -p "$STATE_DIR/lazyvim"
    if [ -f "$NVIM_CONFIG/lazy-lock.json" ]; then
        saved="$STATE_DIR/lazyvim/lazy-lock-$(date +%Y%m%d-%H%M%S).json"
        cp "$NVIM_CONFIG/lazy-lock.json" "$saved"
    fi
    FAILED_BUILDS="$STATE_DIR/lazyvim/failed-builds" \
        nvim_headless lazy-update.lua > "$TMP_DIR/lazy.log" 2>&1 || status=$?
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
    if [ "$status" -ne 0 ]; then
        cat "$TMP_DIR/lazy.log"
        say_if_too_long "$status"
        return 1
    fi
    log "The LazyVim plugins are up to date."
}

# The language servers, linters, formatters and debuggers, which mason.nvim
# installs and nothing else updates. Missing ones are installed.
update_nvim_tools() {
    local status=0
    need "$HOME/.local/bin/nvim"
    nvim_headless mason-sync.lua || status=$?
    say_if_too_long "$status"
    return "$status"
}
say_if_too_long() {
    if [ "$1" -eq 124 ] || [ "$1" -eq 137 ]; then
        echo "Neovim was ended, because it took longer than 45 minutes." >&2
    fi
}
# The copy of config/nvim/languages.lua. Before the two others, which install
# what it asks for. One with changes of your own stays, and one you have
# deleted does not come back.
update_languages() {
    local file="$NVIM_CONFIG/lua/plugins/languages.lua"
    case "$(languages_state)" in
        current) log "languages.lua is up to date." ;;
        old)
            replace_file "$file" < "$SETUP_DIR/config/nvim/languages.lua"
            log "Replaced $file with the current version."
            ;;
        changed) left_out "languages.lua of Neovim, because you have changed it (docs/updating.md says how to compare it)" ;;
        missing) left_out "languages.lua of Neovim, because it is not there" ;;
    esac
}

# The file setup-04-lazyvim.sh leaves there until all plugins are in.
if [ -e "$NVIM_CONFIG/.setup-04-unfinished" ]; then
    failed "LazyVim, which is not completely installed - $(setup_command setup-04-lazyvim)"
elif [ -f "$NVIM_CONFIG/lazyvim.json" ]; then
    run_step "the settings for the languages of Neovim" "" update_languages
    run_step "the LazyVim plugins" "" update_lazyvim
    run_step "the tools Neovim installs" "" update_nvim_tools
else
    left_out "LazyVim (not installed - setup-04-lazyvim.sh installs it)"
fi

# -----------------------------------------------------------------------------
# Update the Docker images
# -----------------------------------------------------------------------------
# Done by running setup-02-docker-images.sh, which holds the list of images and
# removes the versions the pulls replace. A yes also pulls the images that are
# not here yet. Last, so that a failed download holds nothing else up.
#
# KEEP_GOING=1, so that an image that fails does not keep the others from being
# updated.
update_docker_images() {
    run_script env KEEP_GOING=1 PULL_DOCKER_IMAGES=1 "$SETUP_DIR/setup-02-docker-images.sh" --force
}
if [ "$PULL_DOCKER_IMAGES" = "1" ]; then
    run_step "the Docker images" "" update_docker_images
else
    left_out "the Docker images"
fi

# -----------------------------------------------------------------------------
# Show the disk space Docker uses
# -----------------------------------------------------------------------------
# Images, stopped containers and build cache pile up unnoticed. Only shown:
# what can go is not for this script to decide. Not worth failing over
# either, so a daemon that cannot be reached is just said. The commands name
# the Docker of this machine, because the terminal may have another selected.
step "Show the disk space Docker uses"
if docker system df; then
    log "To free some: clean-tmp, which asks about the build cache, or"
    log "  docker -H unix:///var/run/docker.sock image prune      (untagged images)"
    log "  docker -H unix:///var/run/docker.sock container prune  (stopped containers)"
else
    log "Could not ask Docker - is it running?"
fi

# -----------------------------------------------------------------------------
# Say what else is left to do
# -----------------------------------------------------------------------------
# The reboot is for a new kernel for example, see reboot_needed in common.sh.
#
# The Node.js line only changes when lists.sh is edited, about once a year, and
# nothing else would say so.
say_if_newer_node() {
    local latest
    latest="$(fetch_text https://nodejs.org/dist/index.json |
        jq -r 'first(.[] | select(.lts)) | .version | ltrimstr("v") | split(".")[0]' || true)"
    if [ -z "$latest" ]; then
        failed "the check for a newer Node.js LTS"
    elif [ "$latest" -gt "$NODE_MAJOR" ]; then
        log "Node.js $latest is the new LTS, installed is $NODE_MAJOR. To move to it, change"
        log "NODE_MAJOR in lists.sh and run update-all again. Then look there, too,"
        log "whether TypeScript still has to stay on $TYPESCRIPT_MAJOR."
    fi
}
step "Say what else is left to do"
say_if_newer_node
if reboot_needed; then
    log "The system needs a reboot to finish its updates."
else
    log "No reboot is needed."
fi

# Exits with 1, so that whatever runs this can tell as well.
if ! show_results; then
    echo "The errors are further up. Run update-all again to retry, or the command" >&2
    echo "after the dash." >&2
    exit 1
fi
log "JetBrains Toolbox and the GNOME extensions update themselves."
