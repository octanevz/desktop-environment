#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Installs Docker Engine and Containerd, with a size limit on container logs
# - Raises the limit for file watchers (inotify)
# - Installs Neovim, makes it the default editor of the shell, and installs
#   the tree-sitter CLI
# - Installs lazygit, lazydocker and dive
# - Installs yq (the Go one) and its Zsh completion
# - Installs hadolint, the Dockerfile linter
# - Installs Google Chrome
# - Installs Visual Studio Code
# - Installs Orca ADE
# - Installs JetBrains Toolbox
# - Installs GitHub CLI
# - Installs Azure CLI
# - Installs sqlcmd, the SQL Server command line client
# - Installs Node.js using nvm, which new shells load only when it is used
# - Installs npm packages (Codex CLI, OpenCode, markdown-tree-parser,
#   Prettier, markdownlint-cli2, the Pyright and TypeScript language
#   servers, the Dev Containers CLI)
# - Installs uv (Python packages, projects and interpreters) and Ruff, the
#   Python linter and formatter, with their Zsh completions
# - Installs nbdime (readable diffs of Jupyter notebooks) and nbstripout
#   (commits without their outputs, where turned on)
# - Installs the csharp-ls language server and the latest .NET SDK it needs,
#   with Microsoft's dotnet-install.sh
# - Installs Claude Code
# - Installs herdr and its Zsh completion
# - Registers the update-sys, update-all, clean-tmp and check-setup aliases in
#   .zshrc
# - Lists what failed, and leaves it to the next run. A part that fails does
#   not keep the others from running
# - Reboots the system after installation
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
setup_begin "$@"
log_run "$@"
collect_failures
sudo_keepalive

# What nearly every part below needs. Everything else is tested where it is
# used.
for name in curl jq "$HOME/.zshrc"; do
    if ! command -v "$name" > /dev/null 2>&1 && [ ! -f "$name" ]; then
        echo "$name is missing. Run setup-00-packages.sh first." >&2
        exit 1
    fi
done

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

# Downloads an apt signing key into /etc/apt/keyrings. apt accepts armored
# (.asc) and binary (.gpg) keys alike in Signed-By, so nothing is dearmored.
# The download is staged in TMP_DIR and only installed once it succeeded,
# so a failed download can never truncate a keyring that is already in use.
install_keyring() {
    local url=$1 name=$2
    curl -fsSL -o "$TMP_DIR/$name" "$url"
    sudo install -D -o root -g root -m 644 "$TMP_DIR/$name" "/etc/apt/keyrings/$name"
    rm -f "$TMP_DIR/$name"
}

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

# For the tools that need nothing but common.sh's install_github_tool.
install_tool() {
    step "Install $1"
    install_github_tool "$1"
}

# -----------------------------------------------------------------------------
# Install Docker Engine and Containerd
# -----------------------------------------------------------------------------
install_docker() {
    step "Install Docker Engine and Containerd"
    # uninstall all conflicting packages
    for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do sudo apt remove -y $pkg || true; done

    # Add Docker's official GPG key:
    install_keyring https://download.docker.com/linux/ubuntu/gpg docker.asc

    # Add the repository to Apt sources. UBUNTU_CODENAME is used rather than
    # VERSION_CODENAME so the correct suite is picked on Ubuntu derivatives
    # too. Docker publishes per-Ubuntu-release suites; if the repo does not
    # carry this release yet, pin the previous LTS codename here.
    # shellcheck disable=SC1091 # /etc/os-release is read on the target machine
    sudo tee /etc/apt/sources.list.d/docker.sources << EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "$UBUNTU_CODENAME")
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF

    update_source docker.sources

    # Install latest version of Docker Engine and containerd
    sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    # Post-installation steps: manage Docker as a non-root user
    sudo groupadd docker || true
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
            # Copied over a file that exists, only the content changes.
            sudo cp "$TMP_DIR/daemon.json" "$DAEMON_JSON"
        else
            sudo install -D -o root -g root -m 644 "$TMP_DIR/daemon.json" "$DAEMON_JSON"
        fi
        rm -f "$TMP_DIR/daemon.json"
    fi
}
attempt "the size limit for the container logs" limit_container_logs

# -----------------------------------------------------------------------------
# Raise the limit for file watchers
# -----------------------------------------------------------------------------
# Every program that watches files for changes needs at least one inotify
# instance: editors, .NET, the watch mode of bundlers and tests. Ubuntu allows
# 128 per user ID, and a container whose user has the same ID as you draws on
# the same 128. When they run out, the errors rarely name the cause: "too many
# open files", or changes that go unnoticed. An instance costs next to nothing
# until it is used. A limit that is higher already is left alone.
raise_watcher_limit() {
    step "Raise the limit for file watchers"
    INOTIFY_INSTANCES=1024
    if [ "$(sysctl -n fs.inotify.max_user_instances)" -ge "$INOTIFY_INSTANCES" ]; then
        log "The limit is already $(sysctl -n fs.inotify.max_user_instances)."
    else
        echo "fs.inotify.max_user_instances = $INOTIFY_INSTANCES" |
            sudo tee /etc/sysctl.d/60-dev-workstation.conf > /dev/null
        sudo sysctl -q -p /etc/sysctl.d/60-dev-workstation.conf
        log "Raised the inotify instances per user to $INOTIFY_INSTANCES."
    fi
}
attempt "the limit for file watchers" raise_watcher_limit

# -----------------------------------------------------------------------------
# Install Neovim
# -----------------------------------------------------------------------------
# The Ubuntu archive freezes Neovim at the version available at release time,
# which goes stale long before the next LTS, so the official upstream
# "stable" tarball is installed to /opt instead of the apt package. Re-run
# this script with --force to move it to a newer stable - the completion
# marker stops a plain re-run at once; update-all.sh leaves it alone so that
# a Neovim bump cannot break the LazyVim plugins unannounced.
install_neovim() {
    step "Install Neovim"
    log "Installing Neovim (stable) from the official tarball..."

    NVIM_TARBALL="nvim-linux-x86_64.tar.gz"
    NVIM_PREFIX="/opt/nvim-linux-x86_64"

    github_download neovim/neovim stable "$NVIM_TARBALL" "$TMP_DIR/$NVIM_TARBALL"
    sudo rm -rf "$NVIM_PREFIX"
    sudo tar -C /opt -xzf "$TMP_DIR/$NVIM_TARBALL"
    rm -f "$TMP_DIR/$NVIM_TARBALL"

    # Matched as the exact line, the way setup-00-packages.sh matches its PATH
    # entry, so a commented-out or otherwise different mention of the directory
    # does not pass for the entry.
    NVIM_PATH_LINE="export PATH=\"\$PATH:$NVIM_PREFIX/bin\""
    if ! grep -qxF "$NVIM_PATH_LINE" ~/.zshrc; then
        echo "$NVIM_PATH_LINE" >> ~/.zshrc
        log "Added Neovim to PATH in .zshrc."
    else
        log "Neovim already on PATH in .zshrc."
    fi

    # The .zshrc entry above only reaches an interactive zsh. So nvim is linked
    # into ~/.local/bin as well, next to orca-ide, uv, ruff, claude, herdr and
    # the file-picker of setup-06-configs.sh: one directory to put on PATH for
    # whatever else wants these - a hook, cron, an editor's settings, and
    # common.sh for the scripts here - rather than /opt and each installer's
    # own place. This is what lets setup-07-git.sh set core.editor to a bare
    # "nvim" for Git run from a shell.
    mkdir -p "$HOME/.local/bin"
    ln -sfn "$NVIM_PREFIX/bin/nvim" "$HOME/.local/bin/nvim"
    log "Linked nvim into ~/.local/bin."

    # What the programs started from a shell open when they want something
    # edited: Claude Code on Ctrl-G, Ctrl-X Ctrl-E at the prompt, crontab -e.
    # Git has its own setting, see setup-07-git.sh. zsh switches to vi keys at
    # the prompt when EDITOR contains "vi", as this does, but Oh My Zsh sets
    # the emacs ones again.
    if ! grep -qxF 'export EDITOR=nvim' ~/.zshrc; then
        echo 'export EDITOR=nvim' >> ~/.zshrc
        log "Made Neovim the default editor in .zshrc."
    else
        log "Neovim is already the default editor in .zshrc."
    fi

    nvim --version | head -1
}
attempt "Neovim" install_neovim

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
attempt "dive" install_tool dive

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

    # Generated by yq itself, into the Oh My Zsh completions directory
    # common.sh's ZSH_COMPLETIONS names - see there for why it has to be that
    # one.
    mkdir -p "$ZSH_COMPLETIONS"
    yq shell-completion zsh > "$ZSH_COMPLETIONS/_yq"
    chmod 644 "$ZSH_COMPLETIONS/_yq"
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
install_chrome() {
    step "Install Google Chrome"
    # Add Google signing key and repository
    log "Installing the Google signing key and repository..."
    install_keyring https://dl.google.com/linux/linux_signing_key.pub google-chrome.asc

    sudo tee /etc/apt/sources.list.d/google-chrome.sources << EOF
Types: deb
URIs: http://dl.google.com/linux/chrome/deb/
Suites: stable
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/google-chrome.asc
EOF

    update_source google-chrome.sources

    log "Installing Google Chrome (stable)..."
    sudo apt install -y google-chrome-stable

    # The package maintains its own apt source from here on: its post-install
    # script and /etc/cron.daily/google-chrome write google-chrome.sources -
    # the same file name as above, so there is one entry, not two - and migrate
    # any legacy google-chrome.list they find. Nothing to clean up.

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
    install_keyring https://packages.microsoft.com/keys/microsoft.asc microsoft.asc

    # Add the VS Code repository to the sources list
    sudo tee /etc/apt/sources.list.d/vscode.sources << EOF
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64 arm64 armhf
Signed-By: /etc/apt/keyrings/microsoft.asc
EOF

    update_source vscode.sources
    sudo apt install -y code
}
attempt "Visual Studio Code" install_vscode

# -----------------------------------------------------------------------------
# Install Orca ADE
# -----------------------------------------------------------------------------
# Installed from the .deb on its GitHub releases by common.sh's install_orca,
# which update-all.sh calls as well. The app also updates itself from the same
# releases (Check for Updates / Restart to Update), installing the new .deb
# with dpkg, so either way the version install_orca compares is the real one.
#
# Dependencies are left to apt (the .deb is installed by path, not with dpkg).
# Verified against Ubuntu 26.04 (resolute): the package's libgtk-3-0 and
# libatspi2.0-0 dependencies no longer exist under those names, but
# libgtk-3-0t64 and libatspi2.0-0t64 Provide them, so apt resolves both. The
# rest it pulls in - libayatana-appindicator3-1, libayatana-ido3-0.4-0,
# libayatana-indicator3-7, libxdo3, xdotool, xvfb, xclip - are all present,
# some from universe, which setup-00-packages.sh enables.
install_orca_ade() {
    step "Install Orca ADE"
    install_orca

    # The package installs to /opt/Orca and puts its CLI at
    # /opt/Orca/resources/bin/orca-ide. Link it into ~/.local/bin, which
    # setup-00-packages.sh puts on PATH.
    #
    # The CLI is called orca-ide, never plain orca, and it must stay that way:
    # "orca" is the GNOME screen reader package on Debian/Ubuntu and owns
    # /usr/bin/orca, so a bare "orca" symlink would start speech output.
    mkdir -p "$HOME/.local/bin"
    ln -sfn /opt/Orca/resources/bin/orca-ide "$HOME/.local/bin/orca-ide"
    log "Linked orca-ide into ~/.local/bin."

    dpkg-query -W -f='Orca ADE ${Version} installed successfully!\n' orca-ide
}
attempt "Orca ADE" install_orca_ade

# -----------------------------------------------------------------------------
# Install JetBrains Toolbox
# -----------------------------------------------------------------------------
# Through the community installer, pinned to a commit. CI=1 stops it from
# launching Toolbox itself: it does so with a bare "&", leaving the app
# attached to the terminal, so its output lands on the prompt and, worse,
# whatever captures this script's output (a pipe, tee, a log) waits until
# Toolbox exits. The launch happens below instead, detached.
install_toolbox() {
    step "Install JetBrains Toolbox"
    curl -fsSL https://raw.githubusercontent.com/nagygergo/jetbrains-toolbox-install/4184247d1d12888024181f27dea7b7868d8f9e81/jetbrains-toolbox.sh | CI=1 bash

    # The first launch is what writes the .desktop file (setup-06-configs.sh
    # pins it to the dock) and the autostart entry, so it has to happen. setsid
    # puts Toolbox in its own session, -f forks so this script does not wait,
    # and the redirections cut it off the terminal - nothing is left to press
    # Enter for.
    log "Launching JetBrains Toolbox for its first-time setup..."
    setsid -f "$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox" \
        < /dev/null > /dev/null 2>&1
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
    install_keyring https://cli.github.com/packages/githubcli-archive-keyring.gpg githubcli-archive-keyring.gpg

    sudo tee /etc/apt/sources.list.d/github-cli.sources << EOF
Types: deb
URIs: https://cli.github.com/packages
Suites: stable
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/githubcli-archive-keyring.gpg
EOF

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
    install_keyring https://packages.microsoft.com/keys/microsoft.asc microsoft.asc

    sudo tee /etc/apt/sources.list.d/azure-cli.sources << EOF
Types: deb
URIs: https://packages.microsoft.com/repos/azure-cli/
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/microsoft.asc
EOF

    update_source azure-cli.sources
    sudo apt install -y azure-cli

    az version
}
attempt "the Azure CLI" install_azure_cli

# -----------------------------------------------------------------------------
# Install sqlcmd
# -----------------------------------------------------------------------------
# The command line client for SQL Server and Azure SQL, which Neovim's database
# browser runs its T-SQL through, as it runs psql for PostgreSQL. This is the
# Go version from its GitHub releases, a single binary, rather than the older
# mssql-tools18 package, which needs the ODBC driver. update-all.sh refreshes
# it.
attempt "sqlcmd" install_tool sqlcmd

# -----------------------------------------------------------------------------
# Install Node.js using nvm
# -----------------------------------------------------------------------------
install_nodejs() {
    step "Install Node.js $NODE_MAJOR using nvm"
    log "Installing Node.js..."

    # The installer defaults to $XDG_CONFIG_HOME/nvm when that variable is set
    # and to ~/.nvm otherwise. common.sh pins NVM_DIR to ~/.nvm either way, for
    # all scripts. The installer refuses an NVM_DIR that does not exist yet
    # unless it is its own default, hence the mkdir.
    mkdir -p "$NVM_DIR"

    # Download and install nvm. PROFILE=/dev/null, because the lines for .zshrc
    # come from below.
    PROFILE=/dev/null install_nvm

    # The installer's own lines load nvm in every new shell, which takes about
    # 0.3 seconds each time - in every herdr pane, too. So the default Node.js
    # goes on PATH directly, and nvm is only loaded when it is called. The
    # lines an earlier version of this script had the installer add are taken
    # out.
    #
    # The default is read when the shell starts, so it follows update-all.sh
    # and "nvm alias default". Both scripts write an exact version there; for
    # anything else, such as lts/*, nvm is loaded to work it out. A version
    # that is on PATH already stays, so that a shell started after "nvm use"
    # keeps it, as with the lines from nvm.
    if grep -qxF '# nvm, loaded when it is first used' ~/.zshrc; then
        log "nvm is already set up in .zshrc."
    else
        # shellcheck disable=SC2016 # matched as they are in .zshrc
        grep -vxF \
            -e 'export NVM_DIR="$HOME/.nvm"' \
            -e '[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm' \
            -e '[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion' \
            ~/.zshrc > "$TMP_DIR/zshrc" || true
        cat >> "$TMP_DIR/zshrc" << 'EOF'

# nvm, loaded when it is first used
export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
    nvm() {
        unfunction nvm
        \. "$NVM_DIR/nvm.sh"
        \. "$NVM_DIR/bash_completion"
        nvm "$@"
    }
    () {
        local dir
        for dir in ${(M)path:#$NVM_DIR/versions/node/*/bin}; do
            [ -d "$dir" ] && return
        done
        dir="$NVM_DIR/versions/node/$(cat "$NVM_DIR/alias/default" 2> /dev/null)/bin"
        if [ -d "$dir" ]; then
            path=("$dir" $path)
        else
            nvm use default > /dev/null 2>&1
        fi
    }
fi
EOF
        # Written into the file rather than moved over it: it may be a link.
        cat "$TMP_DIR/zshrc" > ~/.zshrc
        rm -f "$TMP_DIR/zshrc"
        log "Set up nvm in .zshrc."
    fi

    # shellcheck disable=SC1091 # created by the nvm installer just above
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

# -----------------------------------------------------------------------------
# Install npm packages
# -----------------------------------------------------------------------------
# Codex CLI and OpenCode are the two coding agents next to Claude Code, which
# has its own installer below. pyright and typescript-language-server (with
# typescript) are the servers the pyright-lsp and typescript-lsp Claude Code
# plugins from setup-agents.sh expect to find on PATH. TypeScript is held at
# the major version common.sh names - see there.
#
# The Dev Containers CLI starts the container a project describes in its
# devcontainer.json and runs commands in it, from a terminal or an agent; VS
# Code uses the same file.
#
# As with the packages of apt, one that fails would keep npm from installing
# any, so they are then installed one by one.
NPM_PACKAGES=(
    @openai/codex
    opencode-ai
    @kayvan/markdown-tree-parser
    prettier
    markdownlint-cli2
    pyright
    typescript-language-server
    @devcontainers/cli
    "$TYPESCRIPT_PACKAGE"
)
install_npm_packages() {
    local package
    step "Install npm packages"
    need npm
    log "Installing the npm packages..."
    allow_npm_scripts
    if npm install -g "${NPM_PACKAGES[@]}"; then
        return
    fi
    for package in "${NPM_PACKAGES[@]}"; do
        if ! npm install -g "$package"; then
            failed "the npm package $package"
        fi
    done
}
attempt "the npm packages" install_npm_packages

# -----------------------------------------------------------------------------
# Install uv
# -----------------------------------------------------------------------------
# uv (https://docs.astral.sh/uv) is the Python side of this setup: it installs
# packages, manages per-project virtualenvs and downloads interpreters, none of
# which the archive's python3-pip and python3-venv do well. It also brings
# uvx, which runs a Python tool in a throwaway environment without installing
# anything first. Ruff, below, is installed properly rather than run that way,
# because an editor has to find it on PATH.
#
# Installed with the Astral installer rather than from apt: it is a single
# static binary that updates itself with "uv self update", which update-all.sh
# runs, while the archive version would be frozen for the life of the release.
#
# INSTALLER_NO_MODIFY_PATH=1 because the installer would otherwise append its
# own PATH line to the shell profile. It installs into ~/.local/bin, which
# setup-00-packages.sh has already put on PATH, so that line would be a
# duplicate entry pointing at the same directory.
install_uv() {
    step "Install uv"
    if command -v uv > /dev/null 2>&1; then
        log "uv is already installed ($(uv --version)). Skipping the installer."
        log "Update it with: uv self update"
    else
        log "Installing uv..."
        curl -LsSf https://astral.sh/uv/install.sh | env INSTALLER_NO_MODIFY_PATH=1 sh
    fi

    # Generated by uv itself, into the Oh My Zsh completions directory
    # common.sh's ZSH_COMPLETIONS names, like the yq one above. uv and uvx
    # carry separate completions.
    log "Installing the uv Zsh completions..."
    mkdir -p "$ZSH_COMPLETIONS"
    uv generate-shell-completion zsh > "$ZSH_COMPLETIONS/_uv"
    uvx --generate-shell-completion zsh > "$ZSH_COMPLETIONS/_uvx"
    chmod 644 "$ZSH_COMPLETIONS/_uv" "$ZSH_COMPLETIONS/_uvx"

    uv --version
}
attempt "uv" install_uv

# -----------------------------------------------------------------------------
# Install Ruff
# -----------------------------------------------------------------------------
# Ruff is the Python linter and formatter, and the last gap in the set: this
# machine already formats JavaScript and friends with Prettier, Markdown with
# markdownlint-cli2 and shell with shfmt, while Python had nothing.
#
# "uv tool install" rather than "uvx ruff": uvx resolves and caches the tool on
# each first use, and leaves nothing on PATH - fine for a one-off command, no
# good for something an editor, a pre-commit hook or LazyVim's formatter has to
# find by name. The shim lands in ~/.local/bin, already on PATH from
# setup-00-packages.sh, and update-all.sh upgrades it.
#
# Checked before installing, the same way csharp-ls is below: "uv tool install"
# on a tool that is already there does not upgrade it.
install_ruff() {
    step "Install Ruff"
    need uv
    log "Installing Ruff..."
    if uv tool list 2> /dev/null | grep -q '^ruff '; then
        uv tool upgrade ruff
    else
        uv tool install ruff
    fi

    # Generated by Ruff itself, into the completions directory the uv ones went
    # to.
    ruff generate-shell-completion zsh > "$ZSH_COMPLETIONS/_ruff"
    chmod 644 "$ZSH_COMPLETIONS/_ruff"

    ruff --version
}
attempt "Ruff" install_ruff

# -----------------------------------------------------------------------------
# Install nbdime and nbstripout
# -----------------------------------------------------------------------------
# nbdime understands Jupyter notebooks: nbdiff and nbdiff-web compare two of
# them cell by cell, the latter in the browser with the images rendered, and
# nbshow prints one as text. setup-07-git.sh has Git use nbshow, so that "git
# diff" shows changed code instead of raw JSON.
#
# nbstripout keeps the outputs, and the data in them, out of the commits of a
# repository, while they stay in the files on disk. It does nothing until it is
# turned on in one, with "nbstripout --install": whether outputs belong in the
# history depends on the project.
#
# uv tools like Ruff above, each in an environment of its own, so nothing of
# them gets near a project's packages. update-all.sh upgrades them.
step "Install nbdime and nbstripout"
install_uv_tool() {
    local tool="$1"
    need uv
    log "Installing $tool..."
    if uv tool list 2> /dev/null | grep -q "^$tool "; then
        uv tool upgrade "$tool"
    else
        uv tool install "$tool"
    fi
}
attempt "nbdime" install_uv_tool nbdime
attempt "nbstripout" install_uv_tool nbstripout

# -----------------------------------------------------------------------------
# Install the .NET SDK and csharp-ls
# -----------------------------------------------------------------------------
# Installed with Microsoft's dotnet-install.sh rather than the archive's
# dotnet-sdk-10.0: Ubuntu tracks the 1xx SDK feature band, while the script
# resolves the newest band of the channel (currently 4xx), so the latest
# tooling is available the day Microsoft publishes it. The price is that apt
# knows nothing about it - update-all.sh re-runs the same install to keep up.
# Which version, and what it is for, is in common.sh.
#
# Everything lands under ~/.dotnet, which is why DOTNET_ROOT and the PATH
# entries below are needed. libicu and libssl, which the runtime needs, come
# from setup-00-packages.sh.
install_dotnet_sdk() {
    step "Install the .NET SDK"
    # An archive SDK from an earlier version of this script is removed: it is
    # redundant next to the user-local one, and would shadow it in every shell
    # whose .zshrc still appends ~/.dotnet to PATH. Tested on the install
    # status, as the yq check above is: a bare dpkg-query -W also answers for a
    # package that was removed but not purged.
    if dpkg-query -W -f='${Status}' dotnet-sdk-10.0 2> /dev/null | grep -q '^install ok installed'; then
        log "Removing the archive .NET SDK in favour of the dotnet-install.sh one..."
        sudo apt remove -y dotnet-sdk-10.0
        sudo apt autoremove -y
    fi

    install_dotnet

    # ~/.dotnet goes FIRST on PATH, not last as Microsoft's instructions have
    # it: an apt dotnet-host or dotnet-runtime-10.0 - pulled in for some other
    # program, without an SDK - owns /usr/bin/dotnet, and with ~/.dotnet behind
    # it that host would answer every "dotnet" call, find no SDK and fail; the
    # dotnet calls below and update-all.sh's would then abort. DOTNET_ROOT
    # alone does not settle this - it steers the host a program starts with,
    # not which dotnet the shell finds. The tools directory can stay behind: it
    # holds only the global tools, which nothing in /usr/bin competes with.
    # shellcheck disable=SC2016 # written to .zshrc verbatim, expands there
    if ! grep -qxF 'export DOTNET_ROOT="$HOME/.dotnet"' ~/.zshrc; then
        echo 'export DOTNET_ROOT="$HOME/.dotnet"' >> ~/.zshrc
        echo 'export PATH="$DOTNET_ROOT:$PATH"' >> ~/.zshrc
    fi
    # The .NET CLI reports usage to Microsoft unless told not to. common.sh
    # does the same for the calls the scripts make.
    if ! grep -qxF 'export DOTNET_CLI_TELEMETRY_OPTOUT=1' ~/.zshrc; then
        echo 'export DOTNET_CLI_TELEMETRY_OPTOUT=1' >> ~/.zshrc
    fi
    dotnet --list-sdks
}
attempt "the .NET SDK" install_dotnet_sdk

install_csharp_ls() {
    step "Install csharp-ls"
    need dotnet
    # csharp-ls is the server the csharp-lsp Claude Code plugin expects. Global
    # tools land in ~/.dotnet/tools, which nothing else puts on PATH.
    if dotnet tool list --global | grep -q '^csharp-ls '; then
        dotnet tool update --global csharp-ls
    else
        dotnet tool install --global csharp-ls
    fi

    # shellcheck disable=SC2016 # written to .zshrc verbatim, expands there
    if ! grep -qxF 'export PATH="$PATH:$HOME/.dotnet/tools"' ~/.zshrc; then
        echo 'export PATH="$PATH:$HOME/.dotnet/tools"' >> ~/.zshrc
    fi

    log "csharp-ls installation completed successfully!"
}
attempt "csharp-ls" install_csharp_ls

# -----------------------------------------------------------------------------
# Install Claude Code
# -----------------------------------------------------------------------------
# The installer drops the binary in ~/.local/bin, which setup-00-packages.sh
# already puts on PATH.
install_claude_code() {
    step "Install Claude Code"
    log "Installing Claude Code..."
    curl -fsSL https://claude.ai/install.sh | bash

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
    if command -v herdr > /dev/null 2>&1; then
        log "herdr is already installed ($(herdr --version)). Skipping the installer."
        log "Update it with: herdr update"
    else
        log "Installing herdr..."
        curl -fsSL https://herdr.dev/install.sh | sh
    fi

    # The Zsh completion is generated by herdr itself, into the Oh My Zsh
    # completions directory common.sh's ZSH_COMPLETIONS names. Regenerating it
    # on every run keeps it in step with whatever version is installed.
    log "Installing the herdr Zsh completion..."
    mkdir -p "$ZSH_COMPLETIONS"
    herdr completion zsh > "$ZSH_COMPLETIONS/_herdr"
    chmod 644 "$ZSH_COMPLETIONS/_herdr"

    herdr --version
    log "herdr installation completed successfully!"
}
attempt "herdr" install_herdr

# -----------------------------------------------------------------------------
# Register the aliases for the update and check scripts in .zshrc
# -----------------------------------------------------------------------------
register_aliases() {
    step "Register the aliases for the update and check scripts in .zshrc"
    chmod +x "$SETUP_DIR/update-sys.sh"
    chmod +x "$SETUP_DIR/update-all.sh"
    chmod +x "$SETUP_DIR/clean-tmp.sh"
    chmod +x "$SETUP_DIR/check-setup.sh"

    repair_aliases

    # An alias is parsed twice: once when it is defined, which strips one level
    # of quoting, and again at every use, when its text is re-parsed as a
    # command line. A path wrapped in single quotes therefore comes out bare at
    # use, and a checkout under a directory with a space would be split into
    # two words - one with an apostrophe would not even define. So the path is
    # shell-quoted twice with printf %q, once per parse; a plain path is
    # unchanged by both, so the usual line reads as before. %q escapes with
    # backslashes, which zsh reads as bash does. Matched as the start of a
    # line, like the aliases in setup-00-packages.sh, so a commented-out copy
    # does not count as installed.
    for alias_name in update-sys update-all clean-tmp check-setup; do
        if ! grep -q "^alias $alias_name=" ~/.zshrc; then
            printf 'alias %s=%q\n' "$alias_name" "$(printf '%q' "$SETUP_DIR/$alias_name.sh")" >> ~/.zshrc
            log "Added $alias_name alias to .zshrc."
        else
            log "$alias_name alias already exists in .zshrc."
        fi
    done

    log "Aliases registered successfully!"
}
attempt "the aliases for the update and check scripts" register_aliases

offer_reboot
