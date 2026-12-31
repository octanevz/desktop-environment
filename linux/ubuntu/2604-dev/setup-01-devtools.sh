#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Installs Docker Engine and Containerd, with a size limit on container logs
#   and the logins in the GNOME keyring
# - Raises the limits for file watchers (inotify)
# - Installs Neovim and the tree-sitter CLI. A Neovim that works already is
#   only moved to a newer version after a question, which UPDATE_NEOVIM=1 or 0
#   answers beforehand
# - Installs lazygit, lazydocker, dive and ast-grep
# - Installs yq (the Go one)
# - Installs hadolint, the Dockerfile linter
# - Installs Google Chrome
# - Installs Visual Studio Code
# - Installs Orca ADE
# - Installs JetBrains Toolbox
# - Installs GitHub CLI
# - Installs Azure CLI and its extensions
# - Installs sqlcmd, the SQL Server command line client
# - Installs Codex, and removes the one from npm of earlier versions of this
#   script
# - Installs Node.js using nvm, which new shells load only when it is used
# - Installs npm packages (OpenCode, markdown-tree-parser, Prettier,
#   markdownlint-cli2, the Pyright and TypeScript language servers, the Dev
#   Containers CLI)
# - Installs uv (Python packages, projects and interpreters) and Ruff, the
#   Python linter and formatter
# - Installs nbdime (readable diffs of Jupyter notebooks) and nbstripout
#   (commits without their outputs, where turned on)
# - Installs the csharp-ls language server and the latest .NET SDK it needs
# - Installs Claude Code
# - Installs herdr
# - Writes the completions of these tools for Zsh
# - Leaves out the optional tools that have been removed from lists.sh
#
# PATH, the variables and the aliases for them are in config/shell, which
# setup-00-packages.sh has set up.
#
# - Stops at the first part that fails; the next run continues from there
# - Reboots the system after installation
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
setup_begin "$@"
log_run "$@"
stop_at_failure

# What the parts below need of the packages. What this script installs itself
# is tested where it is used.
need_from setup-00-packages curl docker-credential-secretservice git gpg jq

# For JetBrains Toolbox, which has to be started once.
need_desktop
offer NEOVIM Neovim "$(neovim_version)" neovim/neovim "a new version can break plugins"
sudo_keepalive

# Nothing between here and the end leaves the machine untouched - it writes an
# apt source straight away - so the completion marker goes now.
setup_invalidate

# Every download below lands in TMP_DIR. Each is removed as soon as it is
# installed rather than left to the exit cleanup: this script ends in a
# reboot, which never runs that, and the Orca .deb alone is over 250 MB.
#
# The script runs from /. Some of the tools below take settings from the
# directory they are started in and its parents: dotnet obeys a global.json
# there (using the SDK it pins, or failing when that one is not installed),
# npm reads a project .npmrc, nvm dies on a prefix set in one, uv reads a
# uv.toml or pyproject.toml. This is a machine-level install and must not be
# steered by whatever project the terminal happens to be in. / is the one
# directory that cannot be inside a project: not TMP_DIR, which mktemp puts
# under TMPDIR and so wherever the caller pointed that, and not $HOME. Every
# path below is absolute or resolved through SETUP_DIR, so nothing else
# changes. update-all.sh does the same.
cd /

# Reads the package lists of one source, named by its file in
# /etc/apt/sources.list.d. Not of all of them: --error-on=any fails when any
# source cannot be reached, and one broken repository would then keep
# everything after it from being installed.
update_source() {
    sudo apt update -y --error-on=any \
        -o Dir::Etc::sourcelist="/etc/apt/sources.list.d/$1" \
        -o Dir::Etc::sourceparts=/dev/null \
        -o APT::Get::List-Cleanup=0
}

# write_source PACKAGE FILE KEY COMPONENT - writes the source of a package on
# APT_SOURCES into that file of /etc/apt/sources.list.d. KEY is the name of the
# file in /etc/apt/keyrings.
write_source() {
    local address
    address="$(apt_source "$1")"
    replace_file --root "/etc/apt/sources.list.d/$2" << EOF
Types: deb
URIs: ${address% *}
Suites: ${address#* }
Components: $4
Architectures: amd64
Signed-By: /etc/apt/keyrings/$3
EOF
}

# install_tool NAME [ARGUMENT...] - for the tools that need nothing but
# common.sh's install_github_tool. With the arguments, the tool prints its
# completions for Zsh. One that has been removed from the list is left out
# without a word.
install_tool() {
    if listed "$1" "${GITHUB_TOOLS[@]}"; then
        step "Install $1"
        install_github_tool "$1"
        if [ $# -gt 1 ]; then
            write_completion "$1" "$@"
        fi
    fi
}

# -----------------------------------------------------------------------------
# Install Docker Engine and Containerd
# -----------------------------------------------------------------------------
# Before the first apt command: with an outdated key, apt update fails for the
# source, also in a run with --force.
renew_apt_keys

install_docker() {
    step "Install Docker Engine and Containerd"
    # Uninstall all conflicting packages. One that is not installed is no
    # failure for apt.
    sudo apt remove -y docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc

    # Add Docker's official GPG key:
    install_apt_key docker.asc

    # Docker has a suite for each release of Ubuntu. If it does not have this
    # one yet, put the name of the previous one into APT_SOURCES of lists.sh.
    write_source docker-ce docker.sources docker.asc stable

    update_source docker.sources

    # Install latest version of Docker Engine and containerd
    sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    # Post-installation steps: manage Docker as a non-root user
    sudo groupadd -f docker
    sudo usermod -aG docker "$USER"
}
attempt "Docker" install_docker

# Docker's default log driver, json-file, never trims what a container prints,
# so a chatty training run or Jupyter server fills the disk over time. The
# "local" driver keeps about 100 MB per container, compressed, and "docker
# logs" works the same. A daemon.json that already says something about logs is
# left alone, and any other setting in it is kept. It takes effect at the
# reboot this script ends with, for containers created after it.
#
# The build cache needs no limit here: Docker keeps that in check itself.
#
# Checked with dockerd before it is installed, because a daemon.json that
# dockerd rejects keeps Docker from starting at all.
limit_container_logs() {
    need dockerd
    log "Limiting the size of the container logs..."
    DAEMON_JSON=/etc/docker/daemon.json
    DAEMON_CONFIG='{}'
    if sudo test -s "$DAEMON_JSON"; then
        DAEMON_CONFIG="$(sudo cat "$DAEMON_JSON")"
    fi
    if jq -e 'has("log-driver") or has("log-opts")' <<< "$DAEMON_CONFIG" > /dev/null 2>&1; then
        log "  $DAEMON_JSON already configures the logs - leaving it alone."
    else
        jq '. + {"log-driver": "local"}' <<< "$DAEMON_CONFIG" > "$TMP_DIR/daemon.json"
        dockerd --validate --config-file "$TMP_DIR/daemon.json"
        if sudo test -e "$DAEMON_JSON"; then
            # It may hold the password of a proxy or registry, so it keeps its
            # permissions, and so does the copy.
            DAEMON_BACKUP="$DAEMON_JSON.bak-$(date +%Y%m%d%H%M%S)"
            sudo cp -p "$DAEMON_JSON" "$DAEMON_BACKUP"
            log "  Backed up $DAEMON_JSON -> $DAEMON_BACKUP"
        fi
        sudo mkdir -p "${DAEMON_JSON%/*}"
        replace_file --root "$DAEMON_JSON" < "$TMP_DIR/daemon.json"
        rm -f "$TMP_DIR/daemon.json"
    fi
}
attempt "the size limit for the container logs" limit_container_logs

# "docker login" writes the password almost readable into ~/.docker/config.json
# unless it is told of a better place. That is the GNOME keyring here, through
# config/docker/docker-credential-keyring, which says more.
#
# A file that already names a place is left alone. So is one with logins in it:
# Docker would no longer find those, and they would stay in the file.
store_docker_logins() {
    local config="${DOCKER_CONFIG:-$HOME/.docker}/config.json" content='{}' logins backup
    need docker-credential-secretservice jq
    log "Keeping the logins of Docker in the keyring..."
    install_docker_helper
    if [ -s "$config" ]; then
        content="$(cat "$config")"
    fi
    if jq -e '(.credsStore // "") != "" or (.credHelpers // {}) != {}' <<< "$content" > /dev/null; then
        log "  $config already says where they are kept."
        return
    fi
    logins="$(jq -r "$DOCKER_FILE_LOGINS" <<< "$content")"
    if [ -n "$logins" ]; then
        log "  $config has logins in it, so it stays as it is:"
        log "  $logins. Run \"docker logout\" for each, then this script with"
        log "  --force, and log in again."
        return
    fi
    if [ -s "$config" ]; then
        backup="$config.bak-$(date +%Y%m%d%H%M%S)"
        cp -p "$config" "$backup"
        log "  Backed up $config -> $backup"
    else
        install -d -m 700 "${config%/*}"
    fi
    jq '. + {"credsStore": "keyring"}' <<< "$content" > "$TMP_DIR/docker-config.json"
    replace_file "$config" 600 < "$TMP_DIR/docker-config.json"
}
attempt "the logins of Docker in the keyring" store_docker_logins

# -----------------------------------------------------------------------------
# Raise the limits for file watchers
# -----------------------------------------------------------------------------
# Every program that watches files for changes needs at least one inotify
# instance: editors, .NET, the watch mode of bundlers and tests. Ubuntu allows
# 128 per user ID, and a container whose user has the same ID as you draws on
# the same 128. When they run out, the errors rarely name the cause: "too many
# open files", or changes that go unnoticed.
#
# Each file or directory that is watched takes one of the watches. Ubuntu's
# file search lowers those to 65,536, and a project with node_modules can need
# more; Visual Studio Code recommends the value set here. Both cost next to
# nothing until they are used.
#
# A limit that is higher already is left alone. One this script has raised
# before stays in the file, which is written as a whole.
raise_watcher_limits() {
    local file=/etc/sysctl.d/60-dev-workstation.conf entry key value current lines=() raise=()
    step "Raise the limits for file watchers"
    for entry in "${INOTIFY_LIMITS[@]}"; do
        IFS='|' read -r key value <<< "$entry"
        current="$(sysctl -n "$key")"
        if [ "$current" -lt "$value" ]; then
            raise+=("$key=$value")
            lines+=("$key = $value")
        elif grep -qs "^$key = " "$file"; then
            lines+=("$key = $value")
        fi
    done
    if [ ${#raise[@]} -eq 0 ]; then
        log "The limits are high enough already."
        return
    fi
    printf '%s\n' "${lines[@]}" | replace_file --root "$file"
    sudo sysctl -q -w "${raise[@]}"
    log "Raised ${raise[*]}."
}
attempt "the limits for file watchers" raise_watcher_limits

# -----------------------------------------------------------------------------
# Install Neovim
# -----------------------------------------------------------------------------
# From its GitHub releases, with common.sh's install_neovim. Moving to a newer
# one can break the LazyVim plugins, hence the question at the start. Without a
# yes, one that works stays as it is.
install_neovim_step() {
    step "Install Neovim"
    install_neovim
    nvim --version | head -1
}
attempt "Neovim" install_neovim_step

# -----------------------------------------------------------------------------
# Install the tree-sitter CLI
# -----------------------------------------------------------------------------
# nvim-treesitter compiles its parsers with it and asks for 0.26.1 or later,
# while the archive's tree-sitter-cli stays at 0.25 for the life of the
# release. LazyVim would fetch its own copy, but only when there is no
# tree-sitter on PATH at all, so an old one is never replaced. Installed from
# its GitHub releases, which carry the bare binary gzipped; update-all.sh
# refreshes it.
install_tree_sitter() {
    step "Install the tree-sitter CLI"
    # Installed by an earlier version of setup-00-packages.sh. Tested on the
    # install status, since a bare dpkg-query -W also answers for a package
    # that was removed but not purged.
    if dpkg-query -W -f='${Status}' tree-sitter-cli 2> /dev/null | grep -q '^install ok installed'; then
        log "  Removing the archive tree-sitter-cli in favour of the upstream one..."
        sudo apt remove -y tree-sitter-cli
        sudo apt autoremove -y
    fi

    install_github_tool tree-sitter

    write_completion tree-sitter tree-sitter complete --shell zsh
}
attempt "the tree-sitter CLI" install_tree_sitter

# -----------------------------------------------------------------------------
# Install lazygit
# -----------------------------------------------------------------------------
# Installed from its GitHub releases rather than the archive, whose version
# is pinned for the lifetime of the release. update-all.sh refreshes it.
attempt "lazygit" install_tool lazygit

# -----------------------------------------------------------------------------
# Install lazydocker
# -----------------------------------------------------------------------------
# A terminal UI for Docker from the lazygit author, installed the same way:
# from its GitHub releases, since Ubuntu does not package it. update-all.sh
# refreshes it.
attempt "lazydocker" install_tool lazydocker

# -----------------------------------------------------------------------------
# Install dive
# -----------------------------------------------------------------------------
# dive explores a Docker image one layer at a time, showing what each layer
# added and which files a later layer made redundant - the one thing lazydocker
# above does not do. Installed from its GitHub releases like lazygit and
# lazydocker, since Ubuntu does not package it; update-all.sh refreshes it.
#
# The release carries a .deb as well, but the tarball is used for the same
# reason it is for the other two: nothing else here needs dpkg to know about
# the binary, and /usr/local/bin keeps all three together.
attempt "dive" install_tool dive completion zsh

# -----------------------------------------------------------------------------
# Install ast-grep
# -----------------------------------------------------------------------------
# Searches and changes code by its structure, where rg only sees text. From its
# GitHub releases like the tools above; update-all.sh refreshes it. Not from
# npm: that package also installs the short form sg, which on Ubuntu is a
# command for groups, and runs a script when it is installed.
attempt "ast-grep" install_tool ast-grep

# -----------------------------------------------------------------------------
# Install yq
# -----------------------------------------------------------------------------
# yq is jq for YAML. Which yq matters: two unrelated programs answer to that
# name, and the one in the archive is kislyuk's Python wrapper around jq, whose
# expression syntax is jq's. This installs mikefarah's Go implementation - the
# one nearly all documentation and answers online assume - whose syntax is its
# own. Mixing them up costs an afternoon, so the archive package is removed
# below if it is there.
#
# From its GitHub releases like lazygit, lazydocker and dive above; the asset
# is a bare binary rather than a tarball, so there is nothing to unpack.
# update-all.sh refreshes it.
install_yq() {
    step "Install yq"
    # The archive package owns /usr/bin/yq. /usr/local/bin comes first on PATH,
    # so the one installed here would win either way, but leaving both would
    # mean a script or a root shell with a different PATH silently getting the
    # other tool.
    if dpkg-query -W -f='${Status}' yq 2> /dev/null | grep -q '^install ok installed'; then
        log "  Removing the archive yq (the Python one) in favour of the Go one..."
        sudo apt remove -y yq
        sudo apt autoremove -y
    fi

    install_github_tool yq

    write_completion yq yq shell-completion zsh
}
attempt "yq" install_yq

# -----------------------------------------------------------------------------
# Install hadolint
# -----------------------------------------------------------------------------
# hadolint is to Dockerfiles what shellcheck is to shell scripts, and applies
# the rules of that to their RUN lines as well. A bare binary from its GitHub
# releases, like yq above. update-all.sh refreshes it.
attempt "hadolint" install_tool hadolint

# -----------------------------------------------------------------------------
# Install Google Chrome
# -----------------------------------------------------------------------------
# Whether the source is the one that Chrome has written, apt uses it, and its
# key is one.
chrome_has_source() {
    local key=/usr/share/keyrings/google-chrome.gpg missing
    missing="$(missing_sources)" || return 1
    ! grep -qx google-chrome-stable <<< "$missing" &&
        grep -qsxF -- "Signed-By: $key" /etc/apt/sources.list.d/google-chrome.sources &&
        unknown_fingerprints "$key" "" > /dev/null
}
install_chrome() {
    step "Install Google Chrome"
    # The package looks after its source itself: when it is installed or
    # updated, it writes google-chrome.sources, with a key of its own. That is
    # left alone as long as it works.
    if chrome_has_source; then
        log "Chrome looks after its package source itself."
    else
        log "Installing the Google signing key and repository..."
        install_apt_key google-chrome.asc
        write_source google-chrome-stable google-chrome.sources google-chrome.asc main
    fi
    update_source google-chrome.sources

    log "Installing Google Chrome (stable)..."
    sudo apt install -y google-chrome-stable

    # Verify installation
    log "Google Chrome installation completed successfully!"
    google-chrome --version
}
attempt "Google Chrome" install_chrome

# -----------------------------------------------------------------------------
# Install Visual Studio Code
# -----------------------------------------------------------------------------
install_vscode() {
    step "Install Visual Studio Code"
    # Installed from the Microsoft apt repository rather than the snap, so that
    # update-sys/update-all keep it current together with everything else.

    # Import the Microsoft GPG key
    install_apt_key microsoft.asc

    write_source code vscode.sources microsoft.asc main
    update_source vscode.sources
    sudo apt install -y code
}
attempt "Visual Studio Code" install_vscode

# -----------------------------------------------------------------------------
# Install Orca ADE
# -----------------------------------------------------------------------------
# Installed from the .deb on its GitHub releases by common.sh's install_orca,
# which update-all.sh calls as well. The package also sets up an apt source with
# a key of its own, and the app updates itself (Check for Updates / Restart to
# Update). Each of them installs the .deb with dpkg, so the version that
# install_orca compares is the real one.
#
# Dependencies are left to apt (the .deb is installed by path, not with dpkg).
# Verified against Ubuntu 26.04 (resolute): the package's libgtk-3-0 and
# libatspi2.0-0 dependencies no longer exist under those names, but
# libgtk-3-0t64 and libatspi2.0-0t64 Provide them, so apt resolves both. The
# rest it pulls in - libayatana-appindicator3-1, libayatana-ido3-0.4-0,
# libayatana-indicator3-7, libxdo3, xdotool, xvfb, xclip - are all present,
# some from universe, which setup-00-packages.sh enables.
install_orca_ade() {
    local link="$HOME/.local/bin/orca-ide"
    step "Install Orca ADE"
    if ! check_link "$link" /opt/Orca "Orca ADE"; then
        failed "Orca ADE, because $link is another command"
        return
    fi
    install_orca

    # The package installs to /opt/Orca and puts its CLI at
    # /opt/Orca/resources/bin/orca-ide. Link it into ~/.local/bin, which
    # setup-00-packages.sh puts on PATH.
    #
    # The CLI is called orca-ide, never plain orca, and it must stay that way:
    # "orca" is the GNOME screen reader package on Debian/Ubuntu and owns
    # /usr/bin/orca, so a bare "orca" symlink would start speech output.
    mkdir -p "$HOME/.local/bin"
    ln -sfn /opt/Orca/resources/bin/orca-ide "$link"
    log "Linked orca-ide into ~/.local/bin."

    dpkg-query -W -f='Orca ADE ${Version} installed successfully!\n' orca-ide
}
attempt "Orca ADE" install_orca_ade

# -----------------------------------------------------------------------------
# Install JetBrains Toolbox
# -----------------------------------------------------------------------------
# Downloaded directly, because JetBrains has no installer of its own. An
# installation that is there is left alone: Toolbox updates itself. It is
# complete once the link is there, which is made last. The archive only has
# bin/ in it, so unpacking it again leaves the data of Toolbox alone.
install_toolbox() {
    local dir="$HOME/.local/share/JetBrains/Toolbox" link="$HOME/.local/bin/jetbrains-toolbox"
    local entry="${XDG_DATA_HOME:-$HOME/.local/share}/applications/jetbrains-toolbox.desktop"
    local release url checksum i
    step "Install JetBrains Toolbox"
    if ! check_link "$link" "$dir" "JetBrains Toolbox"; then
        failed "JetBrains Toolbox, because $link is another command"
        return
    fi
    if [ -x "$dir/bin/jetbrains-toolbox" ] && [ -L "$link" ]; then
        log "JetBrains Toolbox is already installed."
    else
        release="$(fetch_text 'https://data.services.jetbrains.com/products/releases?code=TBA&latest=true&type=release')"
        read -r url checksum <<< "$(jq -r '.TBA[0].downloads.linux | "\(.link) \(.checksumLink)"' <<< "$release")"
        checksum="$(fetch_text "$checksum" | cut -d' ' -f1)"
        download "$url" "$TMP_DIR/jetbrains-toolbox.tar.gz"
        verify_checksum "$TMP_DIR/jetbrains-toolbox.tar.gz" "$checksum"
        mkdir -p "$dir" "$HOME/.local/bin"
        # Without it, an interrupted run counts as incomplete.
        rm -f "$link"
        tar -C "$dir" --strip-components=1 -xzf "$TMP_DIR/jetbrains-toolbox.tar.gz"
        rm -f "$TMP_DIR/jetbrains-toolbox.tar.gz"
        ln -sfn "$dir/bin/jetbrains-toolbox" "$link"
    fi

    # The first launch is what writes the .desktop file (setup-06-configs.sh
    # pins it to the dock) and the autostart entry, so it has to happen. setsid
    # puts Toolbox in its own session, -f forks so this script does not wait,
    # and the redirections cut it off the terminal - nothing is left to press
    # Enter for. That it started only shows in the file.
    if [ -e "$entry" ]; then
        return
    fi
    log "Launching JetBrains Toolbox for its first-time setup..."
    setsid -f "$dir/bin/jetbrains-toolbox" \
        < /dev/null > "$TMP_DIR/toolbox.log" 2>&1
    for ((i = 0; i < 30; i++)); do
        if [ -e "$entry" ]; then
            return
        fi
        sleep 1
    done
    cat "$TMP_DIR/toolbox.log"
    failed "JetBrains Toolbox, which has not written $entry after its start - $link"
}
attempt "JetBrains Toolbox" install_toolbox

# -----------------------------------------------------------------------------
# Install GitHub CLI
# -----------------------------------------------------------------------------
install_github_cli() {
    step "Install GitHub CLI"
    # The Ubuntu archive version is frozen per release, so the upstream repo is
    # used.

    log "Installing the GitHub CLI signing key and repository..."
    install_apt_key githubcli-archive-keyring.gpg

    write_source gh github-cli.sources githubcli-archive-keyring.gpg main
    update_source github-cli.sources
    sudo apt install -y gh

    gh --version
}
attempt "the GitHub CLI" install_github_cli

# -----------------------------------------------------------------------------
# Install Azure CLI
# -----------------------------------------------------------------------------
# From Microsoft's apt repository, so update-sys and update-all keep it
# current. Always installed; whether to log in is asked by setup-08-azure.sh.
install_azure_cli() {
    step "Install Azure CLI"
    # The key is the one Visual Studio Code's repository is signed with.
    install_apt_key microsoft.asc

    write_source azure-cli azure-cli.sources microsoft.asc main
    update_source azure-cli.sources
    sudo apt install -y azure-cli

    az version
}
attempt "the Azure CLI" install_azure_cli

# Without the extension, the first command that needs it asks whether to
# install it, which an agent cannot answer.
for extension in "${AZ_EXTENSIONS[@]}"; do
    attempt "the extension $extension of the Azure CLI" install_az_extension "$extension"
done

# -----------------------------------------------------------------------------
# Install sqlcmd
# -----------------------------------------------------------------------------
# The command line client for SQL Server and Azure SQL, which Neovim's database
# browser runs its T-SQL through, as it runs psql for PostgreSQL. This is the
# Go version from its GitHub releases, a single binary, rather than the older
# mssql-tools18 package, which needs the ODBC driver. update-all.sh refreshes
# it.
#
# Its completion has the options but not the subcommands, such as "create":
# sqlcmd answers for the older program, which has none.
attempt "sqlcmd" install_tool sqlcmd completion zsh

# -----------------------------------------------------------------------------
# Install Codex
# -----------------------------------------------------------------------------
# With the installer of OpenAI, which puts a link into ~/.local/bin. So Codex
# does not need Node.js and starts whatever version a terminal has selected.
# Before the step for Node.js, see drop_npm_codex in common.sh.
install_codex_step() {
    step "Install Codex"
    install_codex

    write_completion codex codex completion zsh
}
attempt "Codex" install_codex_step
drop_npm_codex

# -----------------------------------------------------------------------------
# Install Node.js using nvm
# -----------------------------------------------------------------------------
install_nodejs() {
    step "Install Node.js $NODE_MAJOR using nvm"
    log "Installing Node.js..."

    # Loading nvm in every new shell would take about 0.3 seconds each time, in
    # every herdr pane, too. config/shell puts the default Node.js on PATH
    # directly instead, and loads nvm when it is first called.
    install_nvm

    # shellcheck disable=SC1091 # created by install_nvm just above
    \. "$NVM_DIR/nvm.sh"

    # Download and install Node.js. On a re-run with --force that brings a
    # newer version, the global packages move along, those added by hand too.
    install_node

    # Verify npm version
    npm -v

    log "Node.js installation completed successfully!"
}
attempt "Node.js" install_nodejs

# The part above ran in a subshell, so its PATH is gone.
set_user_path
drop_npm_codex last

# -----------------------------------------------------------------------------
# Install npm packages
# -----------------------------------------------------------------------------
# OpenCode is the third coding agent, next to Codex above and Claude Code
# below, which have installers of their own. pyright and
# typescript-language-server (with typescript) are the servers the pyright-lsp
# and typescript-lsp Claude Code plugins from setup-agents.sh expect to find on
# PATH. TypeScript is held at the major version lists.sh names - see there.
#
# The Dev Containers CLI starts the container a project describes in its
# devcontainer.json and runs commands in it, from a terminal or an agent; VS
# Code uses the same file.
#
# As with the packages of apt, one that fails keeps npm from installing any,
# and npm names it. The list is in lists.sh.
install_npm_packages() {
    step "Install npm packages"
    need npm
    log "Installing the npm packages..."
    allow_npm_scripts
    npm install -g "${NPM_PACKAGES[@]}"
}
attempt "the npm packages" install_npm_packages

# -----------------------------------------------------------------------------
# Install uv
# -----------------------------------------------------------------------------
# uv (https://docs.astral.sh/uv) is the Python side of this setup: it installs
# packages, manages per-project virtualenvs and downloads interpreters, none of
# which the archive's pip and venv do well. It also brings
# uvx, which runs a Python tool in a throwaway environment without installing
# anything first. Ruff, below, is installed properly rather than run that way,
# because an editor has to find it on PATH.
#
# Installed with the Astral installer rather than from apt, whose version would
# be frozen for the life of the release. common.sh's install_uv_release checks
# the installer before it runs, and update-all.sh updates uv the same way.
install_uv() {
    local version
    step "Install uv"
    # Started rather than looked for: one that is broken, or without its uvx,
    # is installed again.
    if uv --version > /dev/null 2>&1 && uvx --version > /dev/null 2>&1; then
        log "uv is already installed ($(uv --version)). Skipping the installer."
        log "update-all moves it to a newer version."
    else
        log "Installing uv..."
        version="$(github_latest astral-sh/uv)"
        install_uv_release "$version"
    fi

    write_completion uv uv generate-shell-completion zsh
    write_completion uvx uvx --generate-shell-completion zsh

    uv --version
}
attempt "uv" install_uv

# -----------------------------------------------------------------------------
# Install the uv tools
# -----------------------------------------------------------------------------
# - Ruff is the linter and formatter for Python.
# - nbdime understands Jupyter notebooks: nbdiff and nbdiff-web compare two of
#   them cell by cell, the latter in the browser with the images rendered, and
#   nbshow prints one as text. setup-07-git.sh has Git use nbshow, so that "git
#   diff" shows changed code instead of raw JSON.
# - nbstripout keeps the outputs, and the data in them, out of the commits of a
#   repository, while they stay in the files on disk. It does nothing until it
#   is turned on in one, with "nbstripout --install": whether outputs belong in
#   the history depends on the project.
#
# "uv tool install" rather than uvx: that one leaves nothing on PATH, where an
# editor, a pre-commit hook or LazyVim's formatter looks for a tool. Each gets
# an environment of its own, so nothing of them gets near a project's packages.
# On a tool that is already there it does not upgrade, hence the check.
# update-all.sh upgrades them.
step "Install the uv tools"
install_uv_tool() {
    local tool="$1"
    need uv
    log "Installing $tool..."
    if uv tool list 2> /dev/null | grep -q "^$tool "; then
        uv tool upgrade "$tool"
    else
        uv tool install "$tool"
    fi
    if [ "$tool" = "ruff" ]; then
        write_completion ruff ruff generate-shell-completion zsh
    fi
}
for tool in "${UV_TOOLS[@]}"; do
    attempt "$tool" install_uv_tool "$tool"
done

# -----------------------------------------------------------------------------
# Install the .NET SDK and csharp-ls
# -----------------------------------------------------------------------------
# Microsoft's own download rather than a package of the archive: Ubuntu tracks
# the 1xx SDK feature band, while this is the newest band of the newest .NET,
# so the latest tooling is available the day Microsoft publishes it. The price
# is that apt knows nothing about it - update-all.sh re-runs the same install
# to keep up. Which version, and what it is for, is in common.sh.
#
# Everything lands under ~/.dotnet, which is why config/shell/env.sh sets
# DOTNET_ROOT and PATH. libicu and libssl, which the runtime needs, come
# from setup-00-packages.sh.
install_dotnet_sdk() {
    step "Install the .NET SDK"
    # An archive SDK from an earlier version of this script is removed: it is
    # redundant next to the user-local one, and would shadow it in every shell
    # whose .zshrc still appends ~/.dotnet to PATH. Tested on the install
    # status, as the yq check above is: a bare dpkg-query -W also answers for a
    # package that was removed but not purged.
    if dpkg-query -W -f='${Status}' dotnet-sdk-10.0 2> /dev/null | grep -q '^install ok installed'; then
        log "Removing the archive .NET SDK in favour of the one from Microsoft..."
        sudo apt remove -y dotnet-sdk-10.0
        sudo apt autoremove -y
    fi

    install_dotnet

    dotnet --list-sdks

    write_completion dotnet dotnet completions script zsh
}
attempt "the .NET SDK" install_dotnet_sdk

# csharp-ls is the server the csharp-lsp Claude Code plugin expects. Global tools
# land in ~/.dotnet/tools. The function is in common.sh, for update-all.sh too.
step "Install csharp-ls"
attempt "csharp-ls" install_csharp_ls

# -----------------------------------------------------------------------------
# Install Claude Code
# -----------------------------------------------------------------------------
# The installer drops the binary in ~/.local/bin, which setup-00-packages.sh
# already puts on PATH.
install_claude_code() {
    step "Install Claude Code"
    log "Installing Claude Code..."
    run_installer bash https://claude.ai/install.sh

    log "Claude Code installation completed successfully!"
}
attempt "Claude Code" install_claude_code

# -----------------------------------------------------------------------------
# Install herdr
# -----------------------------------------------------------------------------
# herdr (https://herdr.dev) is a terminal workspace manager for AI coding
# agents. It is a single ~21 MB static binary, not a package - there is no apt
# repository and no dpkg entry for it.
#
# The installer drops the binary in $HOME/.local/bin (override with
# HERDR_INSTALL_DIR), which setup-00-packages.sh already puts on PATH, so no
# second PATH entry is added here.
#
# It updates itself with "herdr update" - which update-all.sh runs - and
# switches release channels with "herdr channel set stable|preview".
# Its config lives at ~/.config/herdr/config.toml.
install_herdr() {
    step "Install herdr"
    if herdr --version > /dev/null 2>&1; then
        log "herdr is already installed ($(herdr --version)). Skipping the installer."
        log "Update it with: herdr update"
    else
        log "Installing herdr..."
        run_installer sh https://herdr.dev/install.sh
    fi

    write_completion herdr herdr completion zsh

    herdr --version
    log "herdr installation completed successfully!"
}
attempt "herdr" install_herdr

offer_reboot
