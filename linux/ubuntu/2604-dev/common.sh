#!/bin/bash

# =============================================================================
# Sourced by the numbered setup scripts - not run on its own. It provides:
# - PATH and the variables of nvm and .NET, see set_user_path
# - log: prints a green status line
# - step: prints a colour-ruled header that opens a step of the script
# - sudo_keepalive: asks for the sudo password once, up front, and keeps the
#   sudo timestamp fresh until the script exits
# - tmp_dir: creates the script's scratch directory for downloads, TMP_DIR,
#   which is removed when the script exits
# - SETUP_DIR, the directory the scripts live in, and ZSH_COMPLETIONS, the
#   directory the generated Zsh completions go to
# - NODE_MAJOR and TYPESCRIPT_PACKAGE, the versions setup-01-devtools.sh
#   installs and update-all.sh keeps current
# - ALACRITTY_SRC and ALACRITTY_CACHE_VOLUME, where setup-03-alacritty.sh
#   builds and clean-tmp.sh cleans up
# - collect_failures, attempt, need, failed and show_failures: run the parts of
#   a script so that one that fails does not keep the others from running
# - ask_yes_no and ask_docker_images: ask a yes/no question
# - log_run: records a long run in a log file
# - use_local_docker: keeps docker commands off a remote machine
# - github_latest: prints the version of a repository's latest release
# - github_download: downloads a file of a release and checks it
# - install_github_tool: installs or updates one of the command line tools that
#   come as a single binary from GitHub
# - repair_aliases: corrects the aliases after the clone was moved
# - install_nvm, allow_npm_scripts, install_node, install_dotnet and
#   install_orca: the steps those same two scripts share
# - setup_begin: parses the arguments, then stops the script when it has
#   already completed
# - setup_invalidate: drops the script's completion marker at the point it
#   starts changing the machine, so an interrupted run is not taken for the
#   completed one it replaced
# - setup_end: records the script's completion, or lists what failed
# - offer_reboot and offer_logout: end a script with a reboot or log-out
#
# Completion is recorded as one file per script under STATE_DIR, named after
# the script and holding the completion time. A script whose file exists
# exits at once; pass --force (or FORCE=1) to run it again, or delete the
# file. The numbers are the order to run the scripts in, but no script asks
# for the file of another one: it tests for the programs it uses, so that a
# font that could not be downloaded does not keep Git from being set up. The
# backups of desktop settings - the dconf keys and the dock - live under
# STATE_DIR too, each kind in its own subdirectory; a file or directory
# that is replaced is backed up next to itself as <name>.bak-<timestamp>.
#
# The scripts that are meant to run repeatedly - setup-agents.sh,
# update-sys.sh, update-all.sh, clean-tmp.sh and check-setup.sh - source this
# file for log, step, sudo_keepalive, tmp_dir and the directories, and never
# call setup_begin, setup_invalidate or setup_end, so they carry no marker and
# run every time.
#
# Sourcing this file sets the EXIT trap that ends the sudo loop and removes
# TMP_DIR; no script sets an EXIT trap of its own, which would replace it.
# =============================================================================

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dev-workstation"
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SETUP_NAME="$(basename "$0" .sh)"

# Where the generated Zsh completions go (setup-01-devtools.sh, setup-03-
# alacritty.sh and update-all.sh write them): Oh My Zsh's custom/completions
# directory, which oh-my-zsh.sh puts on fpath BEFORE it runs compinit - a
# directory appended to fpath from the end of .zshrc would be too late, since
# compinit only registers what is on fpath when it runs.
# shellcheck disable=SC2034 # used by the scripts that source this file
ZSH_COMPLETIONS="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/completions"

# The versions setup-01-devtools.sh installs and update-all.sh updates within.
# Kept here so that the two cannot disagree.
#
# NODE_MAJOR is the current Node.js LTS line. Raising it is all a move to the
# next one takes: update-all.sh installs it and carries the global packages
# over.
#
# TypeScript stays on 6: typescript-language-server drives the tsserver.js
# that TypeScript 7, the native port, no longer ships, and refuses to start
# without it. Its README asks for typescript@6 for the same reason.
#
# .NET is not here: install_dotnet looks up which version is current.
# shellcheck disable=SC2034 # used by the scripts that source this file
NODE_MAJOR=26
# shellcheck disable=SC2034 # used by the scripts that source this file
TYPESCRIPT_PACKAGE="typescript@6"

# Where setup-03-alacritty.sh keeps the Alacritty source tree, and the Docker
# volume holding the cargo/rustup caches, so that building again does not
# download the toolchain again. clean-tmp.sh removes the volume and the build
# output in the tree.
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_SRC="${ALACRITTY_SRC:-$HOME/alacritty}"
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_CACHE_VOLUME="alacritty-rust-cache"

# Set by sudo_keepalive and tmp_dir; the trap below reads them.
SUDO_KEEPALIVE_PID=""
TMP_DIR=""

# mktemp puts TMP_DIR under TMPDIR when that is set. A relative TMPDIR is
# made absolute here, against the directory the script was started in:
# setup-01-devtools.sh and update-all.sh change to / before their tools run,
# and a relative path would be resolved against that instead. Exported, so
# the tools they run read TMPDIR the same way. -m, because a TMPDIR that
# does not exist is mktemp's error to report, not this line's.
if [ -n "${TMPDIR:-}" ]; then
    TMPDIR="$(realpath -m -- "$TMPDIR")"
    export TMPDIR
fi

# Puts what the setup scripts install for this user on PATH, and sets the
# variables nvm and .NET need. The lines they write to .zshrc only reach an
# interactive zsh. Started from anywhere else - a bash shell, cron, "ssh host
# update-all.sh" - a script would not find nvim, uv, claude and herdr in
# ~/.local/bin, dotnet in ~/.dotnet, or npm and codex under nvm, and would
# take them for not installed.
#
# NVM_DIR and DOTNET_ROOT are set outright, not taken from the environment:
# they name the directories the installers are given. ~/.dotnet goes before
# /usr/bin, see setup-01-devtools.sh. The Node.js on PATH is nvm's default, as
# that is the one the global packages belong to. A default that is not an exact
# version, which only one set by hand is, needs nvm itself to be resolved.
#
# Called below for every script, and again once Node.js has been installed.
set_user_path() {
    local node dir
    export NVM_DIR="$HOME/.nvm"
    export DOTNET_ROOT="$HOME/.dotnet"
    export DOTNET_CLI_TELEMETRY_OPTOUT=1
    node="$(cat "$NVM_DIR/alias/default" 2> /dev/null || true)"
    for dir in "$DOTNET_ROOT/tools" "$DOTNET_ROOT" "$HOME/.local/bin" "${node:+$NVM_DIR/versions/node/$node/bin}"; do
        if [ -n "$dir" ] && [[ "$PATH" != "$dir:"* ]]; then
            PATH="$dir:$PATH"
        fi
    done
    export PATH
}
set_user_path

# The trap's kill fails when the loop has already ended, and under set -e a
# failing command in an EXIT trap would replace the script's exit status
# with 1 - hence the || true. A script that ends in exec (the reboots, the
# log-out) never runs the trap: the loop then ends on its own, and TMP_DIR
# is left to /tmp, which Ubuntu clears at boot.
common_cleanup() {
    if [ -n "$SUDO_KEEPALIVE_PID" ]; then
        kill "$SUDO_KEEPALIVE_PID" 2> /dev/null || true
    fi
    if [ -n "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR"
    fi
}
trap common_cleanup EXIT

# printf, not echo -e: echo -e interprets backslashes in what it is given, so
# a path containing one - or the output of printf '%q' - would be printed
# wrong, and a command line printed for the user to copy would be wrong with
# it. No caller passes an escape sequence of its own.
log() {
    printf '\033[32m%s\033[0m\n' "$1"
}

# A header for each step of a script: a blank line, a rule of "/" in gradient
# colours, the title in bold white let into a second such rule, the rule
# again, a blank line. The rule is 79 characters, the width the comment rules
# in the scripts have.
step() {
    # A 256-colour gradient from orange through yellow and green to cyan,
    # stretched once over the width of the rule.
    local colors=(208 214 220 226 190 154 118 82 46 47 48 49 50 51)
    local i seg rule="" tail=""
    for ((i = 0; i < 79; i++)); do
        printf -v seg '\033[38;5;%sm/' "${colors[i * ${#colors[@]} / 79]}"
        rule+="$seg"
        # The title line is the rule with the title in bold white let into
        # it: "// ", the title, a space, then slashes to the right edge in
        # the colours those columns have in the rule.
        if [ "$i" -ge $((${#1} + 4)) ]; then
            tail+="$seg"
        fi
    done
    printf '\n%s\033[0m\n' "$rule"
    printf '\033[38;5;%sm// \033[1;37m%s\033[0m %s\033[0m\n' \
        "${colors[0]}" "$1" "$tail"
    printf '%s\033[0m\n\n' "$rule"
}

# Call at the top of a script that uses sudo, after setup_begin, so that the
# password is asked once, at the start, rather than at the first sudo call -
# which may come minutes into a long download or build, with nobody watching
# the terminal. A background loop refreshes the sudo timestamp every minute
# for as long as the script runs, so it cannot expire (15 minutes by default)
# partway through and ask again. The loop is killed by the EXIT trap above
# and also watches the script's PID, in case the trap never runs (a script
# that ends in exec, or is killed); -n makes sure it never prompts on its
# own.
#
# When the timestamp is already valid - update-all.sh calls update-sys.sh,
# and both call this - "sudo -n -v" succeeds and the message is skipped. It
# is -v, not a NOPASSWD-able command like true, that is tested: only -v
# proves the authentication itself is cached.
#
# The loop's output goes to /dev/null so that the sleep it may leave behind
# for up to a minute holds no pipe open when the script's output is piped.
sudo_keepalive() {
    if ! sudo -n -v 2> /dev/null; then
        log "Some steps need root - enter your password once for sudo."
        sudo -v
    fi
    (
        while kill -0 "$$" 2> /dev/null; do
            sudo -n -v || exit
            sleep 60
        done
    ) > /dev/null 2>&1 &
    SUDO_KEEPALIVE_PID=$!
}

# Asks the yes/no question it is given; succeeds for a yes and fails for
# anything else, end of input included. With no terminal to ask on, the answer
# is no.
ask_yes_no() {
    local answer=""
    if [ -t 0 ]; then
        read -r -p "$1 [y/N] " answer || {
            echo
            answer=""
        }
    fi
    [[ "$answer" =~ ^[yY]([eE][sS])?$ ]]
}

# Asks the question it is given and sets PULL_DOCKER_IMAGES to 1 for a yes
# and 0 for anything else, end of input included. Set to either beforehand,
# the variable is the answer and nothing is asked; with no terminal to ask
# on, the answer is no. setup-02-docker-images.sh and update-all.sh ask
# through this, so that the answer means the same in both.
ask_docker_images() {
    case "${PULL_DOCKER_IMAGES:-}" in
        0 | 1) return ;;
        "") ;;
        *)
            echo "PULL_DOCKER_IMAGES must be 0 or 1, not '$PULL_DOCKER_IMAGES'." >&2
            exit 1
            ;;
    esac
    if ask_yes_no "$1"; then
        PULL_DOCKER_IMAGES=1
    else
        PULL_DOCKER_IMAGES=0
    fi
}

# Call before the first download. Creates TMP_DIR, a private directory under
# mktemp's rules, so that downloads never land on fixed names in /tmp that
# another user or an earlier run could have left there; the EXIT trap above
# removes it. Calling it again is harmless.
tmp_dir() {
    if [ -z "$TMP_DIR" ]; then
        TMP_DIR="$(mktemp -d)"
    fi
}

# -----------------------------------------------------------------------------
# Carry on after a failure
# -----------------------------------------------------------------------------
# One part that fails must not keep the others from running, but it has to end
# itself at the command that failed. "if part" or "part ||" would not do that:
# they switch set -e off inside the function, which then carries on and may
# report success. So attempt runs each part in a subshell with set -e on, and
# only looks at its exit status. Always call it as a plain statement, for the
# same reason.
#
# Being in a subshell, a part cannot hand variables to the next one. What went
# wrong is therefore collected in a file. It is listed at the end, where a
# message from the middle of a long run would have scrolled away.
#
# Call collect_failures first, after log_run. Its trap makes Ctrl+C end the
# whole script. Without that, a program that handles it itself would look like
# one that failed, and the next part would start. A subshell does not inherit
# the trap, so attempt sets it again.
FAILED_LIST=""
collect_failures() {
    tmp_dir
    FAILED_LIST="$TMP_DIR/failed"
    : > "$FAILED_LIST"
    trap 'exit 130' INT
}

# Adds a line to the list. Also called by a part itself, for something that
# failed without ending it.
failed() {
    printf '%s\n' "$1" >> "$FAILED_LIST"
}

# attempt WHAT COMMAND... - WHAT is the line for the list, with the command to
# retry it after a dash where there is one.
attempt() {
    local what="$1" status
    shift
    rm -f "$TMP_DIR/missing"
    set +e
    (
        trap 'exit 130' INT
        set -e
        "$@"
    )
    status=$?
    set -e
    if [ "$status" -eq 0 ]; then
        return
    fi
    if [ -s "$TMP_DIR/missing" ]; then
        what+=" (skipped, because $(cat "$TMP_DIR/missing") is missing)"
    fi
    log "This failed: $what. Continuing with the rest."
    failed "$what"
}

# need NAME... - put at the start of a part: ends it when a program, or a file
# given with its path, that an earlier part should have installed is missing.
need() {
    local name
    for name in "$@"; do
        if [[ "$name" == */* ]]; then
            [ ! -e "$name" ] || continue
        elif command -v "$name" > /dev/null 2>&1; then
            continue
        fi
        echo "$name is missing." >&2
        printf '%s' "$name" > "$TMP_DIR/missing"
        return 1
    done
}

# Prints the list under the title it is given; fails when there is nothing.
show_failures() {
    if [ ! -s "$FAILED_LIST" ]; then
        return 1
    fi
    echo >&2
    echo "$1" >&2
    sed 's/^/  - /' "$FAILED_LIST" >&2
    echo >&2
}

# Records the run in a log file under STATE_DIR/logs, which is named at the
# end. Called with the script's arguments, after setup_begin and before the
# first question. It starts the script once more under "script", which gives it
# a terminal of its own: with a plain pipe to tee, questions, progress bars and
# colours would change. The outer run only waits and passes the exit status on.
#
# For the long runs only. The scripts with logins stay out, because one-time
# codes and account details would be written down. A password for sudo is not
# recorded, as it is not shown either. Without a terminal, as in cron, there is
# no log; the output can simply be redirected then.
#
# The last ten logs of each script are kept. "less -R" shows the colours.
LOG_KEEP=10
log_run() {
    local dir="$STATE_DIR/logs" file status=0 old
    if [ -n "${DEV_WORKSTATION_LOG:-}" ] || [ ! -t 0 ] || [ ! -t 1 ] || ! command -v script > /dev/null 2>&1; then
        return
    fi
    mkdir -p "$dir"
    file="$dir/$SETUP_NAME-$(date +%Y%m%d-%H%M%S).log"
    (umask 077 && : > "$file")
    # The names sort by date.
    old=("$dir/$SETUP_NAME-"20*.log)
    if [ ${#old[@]} -gt "$LOG_KEEP" ]; then
        rm -f -- "${old[@]:0:${#old[@]}-LOG_KEEP}"
    fi
    DEV_WORKSTATION_LOG="$file" script -qefc \
        "$(printf '%q ' "$SETUP_DIR/$SETUP_NAME.sh" "$@")" "$file" || status=$?
    log "Log of this run: $file"
    exit "$status"
}

# Makes the docker commands that follow act on this machine, whatever context
# was selected with "docker context use" or DOCKER_HOST. On a remote one, a
# build would not find the source tree, the images would land over there, and
# the cleanup would hit the other machine.
use_local_docker() {
    unset DOCKER_HOST
    export DOCKER_CONTEXT=default
}

# setup-01-devtools.sh writes aliases for three of the scripts to .zshrc, with
# their full paths. After the clone was moved or renamed those lead nowhere, so
# they are pointed at the scripts here. Only an alias whose script is gone is
# changed: a second clone or a worktree must not take over working ones, and
# an alias of your own under the same name is not touched.
repair_aliases() {
    local zshrc="$HOME/.zshrc" name old new target
    [ -f "$zshrc" ] || return 0
    for name in update-sys update-all clean-tmp check-setup; do
        old="$(grep "^alias $name=" "$zshrc" | tail -n 1 || true)"
        # The path is quoted twice, see setup-01-devtools.sh. xargs takes one
        # level off each time and, unlike eval, runs nothing.
        target="$(xargs printf '%s' <<< "${old#*=}" 2> /dev/null | xargs printf '%s' 2> /dev/null || true)"
        if [[ "$target" != /*/"$name.sh" ]] || [ -e "$target" ]; then
            continue
        fi
        new="$(printf 'alias %s=%q' "$name" "$(printf '%q' "$SETUP_DIR/$name.sh")")"
        tmp_dir
        OLD="$old" NEW="$new" awk '{ print ($0 == ENVIRON["OLD"]) ? ENVIRON["NEW"] : $0 }' "$zshrc" > "$TMP_DIR/zshrc"
        # Written into the file rather than moved over it: it may be a link.
        cat "$TMP_DIR/zshrc" > "$zshrc"
        log "The $name alias now points to $SETUP_DIR - open a new terminal to use it."
    done
}

# Prints the version of a GitHub repository's latest release, without the
# leading "v" of its tag. Called with owner/name. Read from where the
# releases/latest page redirects to rather than from the GitHub API, which
# refuses an address after 60 anonymous requests in an hour - and one refusal
# would end the script that asked.
github_latest() {
    local url
    url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest")"
    if [[ "$url" != */releases/tag/* ]]; then
        echo "Could not find the latest release of $1 (got $url)." >&2
        return 1
    fi
    url="${url##*/}"
    printf '%s\n' "${url#v}"
}

# Downloads a file of a GitHub release and compares it with the SHA-256 digest
# published for it. Called with owner/name, the tag, the name of the file and
# where to put it. This finds a damaged download, or one that was exchanged on
# the way; not a release that was tampered with at its source.
#
# GitHub's API has the digests and refuses an address after 60 anonymous
# requests in an hour. dive's releases have none, but a file with checksums.
# Names are compared without regard to case, as GitHub does for downloads. A
# file no digest can be found for is used all the same, which is said.
github_download() {
    local repo="$1" tag="$2" asset="$3" target="$4" wanted actual
    curl -fsSL -o "$target" "https://github.com/$repo/releases/download/$tag/$asset"
    wanted="$(curl -fsS "https://api.github.com/repos/$repo/releases/tags/$tag" 2> /dev/null |
        jq -r --arg asset "$asset" '.assets[] | select((.name | ascii_downcase) == ($asset | ascii_downcase)) | .digest // empty' || true)"
    wanted="${wanted#sha256:}"
    if [ -z "$wanted" ]; then
        wanted="$(curl -fsSL "https://github.com/$repo/releases/download/$tag/${asset%%_linux_*}_checksums.txt" 2> /dev/null |
            awk -v asset="$asset" '$2 == asset { print $1 }' || true)"
    fi
    if [ -z "$wanted" ]; then
        log "  No checksum could be read for $asset - using it unchecked."
        return
    fi
    actual="$(sha256sum "$target" | cut -d' ' -f1)"
    if [ "$actual" != "$wanted" ]; then
        rm -f "$target"
        echo "$asset does not match its checksum, so it was deleted. Try again later." >&2
        echo "  expected $wanted" >&2
        echo "  got      $actual" >&2
        return 1
    fi
    log "  The checksum of $asset is correct."
}

# Installs the latest release of one of the tools below into /usr/local/bin, or
# moves the one there to it. Called with the tool's name. Every one of them is
# a single binary, on its own or in an archive, that neither apt nor the tool
# itself keeps current. %s in the file name stands for the version.
#
# A tool that is current is left alone, so a run with nothing to do downloads
# nothing. The installed version is the first number with a dot in what
# --version prints, which holds for all of them: lazygit names Git's version
# too, but after its own. One that is missing or does not start has none and is
# installed again. Asked by the full path, because another copy, such as an
# older one from the archive, may come first on PATH or be the only one.
install_github_tool() {
    local name="$1" target="/usr/local/bin/$1" repo asset latest installed
    case "$name" in
        lazygit) repo=jesseduffield/lazygit asset=lazygit_%s_linux_x86_64.tar.gz ;;
        lazydocker) repo=jesseduffield/lazydocker asset=lazydocker_%s_Linux_x86_64.tar.gz ;;
        dive) repo=wagoodman/dive asset=dive_%s_linux_amd64.tar.gz ;;
        yq) repo=mikefarah/yq asset=yq_linux_amd64 ;;
        tree-sitter) repo=tree-sitter/tree-sitter asset=tree-sitter-linux-x64.gz ;;
        hadolint) repo=hadolint/hadolint asset=hadolint-linux-x86_64 ;;
        sqlcmd) repo=microsoft/go-sqlcmd asset=sqlcmd-linux-amd64.tar.bz2 ;;
        *)
            echo "install_github_tool does not know $name." >&2
            return 1
            ;;
    esac
    latest="$(github_latest "$repo")"
    installed="$("$target" --version 2> /dev/null | grep -Eo '[0-9]+(\.[0-9]+)+' | sed -n 1p || true)"
    if [ "$installed" = "$latest" ]; then
        log "$name $installed is up to date."
        return
    fi

    log "Installing $name $latest (installed: ${installed:-none})..."
    asset="${asset//%s/$latest}"
    github_download "$repo" "v$latest" "$asset" "$TMP_DIR/$asset"
    mkdir -p "$TMP_DIR/github-tool"
    case "$asset" in
        *.tar.*) tar -C "$TMP_DIR/github-tool" -xf "$TMP_DIR/$asset" "$name" ;;
        *.gz) gunzip -c "$TMP_DIR/$asset" > "$TMP_DIR/github-tool/$name" ;;
        *) cp "$TMP_DIR/$asset" "$TMP_DIR/github-tool/$name" ;;
    esac
    sudo install -m 0755 "$TMP_DIR/github-tool/$name" "$target"
    rm -rf "$TMP_DIR/github-tool" "${TMP_DIR:?}/$asset"
    # Ends the caller when the new one does not start.
    "$target" --version > /dev/null
}

# Installs the latest nvm release into NVM_DIR, or moves the one there to it;
# the caller sets NVM_DIR and sources nvm.sh afterwards. The installer would
# also add lines that load nvm to the shell profile; PROFILE=/dev/null, which
# both callers set, keeps it from touching one. An nvm that is loaded and
# current is left alone.
install_nvm() {
    local version
    version="$(github_latest nvm-sh/nvm)"
    if command -v nvm > /dev/null 2>&1 && [ "$(nvm --version)" = "$version" ]; then
        log "nvm $version is up to date."
        return
    fi
    log "Installing nvm $version..."
    curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/v$version/install.sh" | bash
}

# Allows OpenCode's install script, in ~/.npmrc. npm 12 - which update-all.sh
# moves to, as "npm update -g" covers npm itself - runs no package's install
# script unless it is allowed by name, and without its own, which puts the
# platform binary in place, OpenCode does not start. None of the other global
# packages has one.
#
# Only added to the list, which may hold packages you allowed yourself. npm
# prints it separated by commas, however the file spells it, and as
# "undefined" when an older version that does not know the setting finds none.
allow_npm_scripts() {
    local allowed
    allowed="$(npm config get allow-scripts --location=user)"
    if [ "$allowed" = "undefined" ]; then
        allowed=""
    fi
    if [[ ",${allowed// /}," != *,opencode-ai,* ]]; then
        npm config set "allow-scripts=${allowed:+$allowed,}opencode-ai" --location=user
    fi
}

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

# Installs the newest Node.js of the line NODE_MAJOR names and makes it the
# default; a no-op when that is already so. The caller has sourced nvm.sh. A
# new version starts with an empty global package tree, so the packages are
# carried over from the version that was the default, and only then the default
# is moved. On the first install there is nothing to carry over.
#
# The default alias is set to the exact version, never to a floating "26": that
# would resolve to the newest installed 26.x the moment the install lands, so a
# carry-over that failed halfway would find "before" and "after" equal on the
# next run and never be retried. A machine set up by an earlier version of
# setup-01-devtools.sh still carries the floating alias, so it is pinned to
# what it resolves to before the install - a no-op where it is exact already.
#
# The superseded version is NOT removed. Every open terminal has its bin
# directory on PATH - nvm puts the exact version there - and deleting it would
# leave node, npm and the global tools failing in all of them until they are
# restarted. The command to remove it is printed instead.
install_node() {
    local before after packages_before packages_after missing name
    # N/A, with an exit status of its own, when there is no default yet.
    before="$(nvm version default || true)"
    if [ "$before" != "N/A" ]; then
        nvm alias default "$before" > /dev/null
    fi
    nvm install "$NODE_MAJOR"
    after="$(nvm version "$NODE_MAJOR")"
    allow_npm_scripts
    if [ "$before" = "N/A" ]; then
        nvm alias default "$after"
    elif [ "$before" != "$after" ]; then
        # The exit status is not what decides: older nvm versions report
        # success whatever npm said, newer ones a failure without the names. So
        # the result is checked here instead: every global package of the old
        # version has to be in the new one before the default moves. When one
        # is missing the default stays where it is, and the next run - before
        # and after then still differ - carries the packages over again.
        nvm reinstall-packages "$before" || true

        # Each list in its own assignment, so that set -e stops here when npm
        # cannot produce one. The old version's list can never be empty - npm
        # itself is a global package - so an empty one is a failure too.
        #
        # corepack does not count as missing: it is bundled with Node.js rather
        # than installed, nvm never carries it over, and Node.js 25 and later
        # no longer ship it - so a move there from 24 would never pass the
        # check.
        packages_before="$(global_packages "$before")"
        packages_after="$(global_packages "$after")"
        if [ -z "$packages_before" ]; then
            echo "npm under Node.js $before lists no global packages, not even npm" >&2
            echo "itself - its output above is not to be trusted. The default stays on" >&2
            echo "$before." >&2
            return 1
        fi
        missing="$(LC_ALL=C comm -23 <(printf '%s\n' "$packages_before") <(printf '%s\n' "$packages_after" corepack | LC_ALL=C sort -u))"
        if [ -n "$missing" ]; then
            echo "Not every global package made it to Node.js $after:" >&2
            while IFS= read -r name; do
                echo "  $name" >&2
            done <<< "$missing"
            echo "The default stays on $before. Fix the npm error above, then run this" >&2
            echo "again - it carries the packages over once more. One you no longer need" >&2
            echo "can be removed with: nvm exec $before npm uninstall -g <name>" >&2
            return 1
        fi
        nvm alias default "$after"
        nvm use default > /dev/null
        log "Node.js $before -> $after; the global packages were carried over."
        log "Once the terminals that were open are restarted, remove the old version with:"
        log "  nvm uninstall $before"
    fi
    node -v
}

# Succeeds when the SDK version $2 under the directory $1 is there and starts.
# Its dotnet.dll is run directly, because a plain "dotnet --version" would
# answer for whichever version is the newest.
dotnet_works() {
    local dll="$1/sdk/$2/dotnet.dll"
    [ -f "$dll" ] && [ "$(DOTNET_ROOT="$1" "$1/dotnet" "$dll" --version 2> /dev/null)" = "$2" ]
}

# Installs the newest SDK of the latest .NET release into ~/.dotnet with
# Microsoft's dotnet-install.sh; a version already there and working is a
# no-op. Which one that is, is read from Microsoft's index, so a new .NET is
# picked up without an edit here. Previews do not count.
#
# One version is enough: projects are built in containers with the SDK they
# need. This one is for csharp-ls, the C# language server, which moves to a
# new .NET early (it needs the 11 SDK from 0.29 on) and also loads projects
# for older ones.
#
# The installer copies straight into its target and later takes any version
# directory it finds for a complete one. Interrupted, it would leave a broken
# SDK that nothing repairs, and update-all.sh would remove the working one
# before it. So it installs into a directory of its own, and what it put there
# is moved in only after a check, the SDK itself last: once that is there,
# everything it needs is too. ~/.dotnet is named outright, whatever an
# inherited DOTNET_INSTALL_DIR says, because DOTNET_ROOT and the PATH entries
# name it.
install_dotnet() {
    local root="$HOME/.dotnet" stage="$HOME/.dotnet/.new-sdk" index version installer
    index="$(curl -fsSL https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json)"
    version="$(jq -r '
        [."releases-index"[] | select(."support-phase" == "active" or ."support-phase" == "maintenance")]
            | max_by(."channel-version" | tonumber) | ."latest-sdk" // empty' <<< "$index")"
    if [ -z "$version" ]; then
        echo "Could not read the current .NET version from Microsoft's release index." >&2
        return 1
    fi
    rm -rf "$stage"
    if dotnet_works "$root" "$version"; then
        log "The .NET SDK $version is up to date."
        return
    fi

    log "Installing the .NET SDK $version..."
    installer="$(curl -fsSL https://dot.net/v1/dotnet-install.sh)"
    bash -s -- --version "$version" --install-dir "$stage" <<< "$installer"
    if ! dotnet_works "$stage" "$version"; then
        rm -rf "$stage"
        echo "The .NET SDK $version does not start after its installation. What was" >&2
        echo "installed before is unchanged." >&2
        return 1
    fi
    mv "$stage/sdk/$version" "$stage/complete-sdk"
    rm -rf "${root:?}/sdk/$version"
    mkdir -p "$root/sdk"
    # Not over the files in place: a running dotnet could not be written to.
    find "$stage" -mindepth 1 -maxdepth 1 ! -name complete-sdk \
        -exec cp -a --remove-destination -t "$root" {} +
    mv "$stage/complete-sdk" "$root/sdk/$version"
    rm -rf "$stage"
}

# Installs the latest Orca ADE release, or upgrades to it. Orca ships as a
# .deb attached to its GitHub releases, not from an apt repository.
#
# An installed version that is the latest or newer - Orca also updates itself,
# and has a release-candidate channel - is left alone, which saves a download
# of over 250 MB.
install_orca() {
    local latest deb installed
    latest="$(github_latest stablyai/orca)"
    deb="orca-ide_${latest}_amd64.deb"
    # Empty when the package is removed but not purged.
    installed="$(dpkg-query -W -f='${db:Status-Status} ${Version}' orca-ide 2> /dev/null | sed -n 's/^installed //p' || true)"

    if [ -n "$installed" ] && dpkg --compare-versions "$installed" ge "$latest"; then
        log "Orca ADE $installed is up to date."
        return
    fi

    log "Installing Orca ADE $latest${installed:+ over $installed}..."
    tmp_dir
    github_download stablyai/orca "v$latest" "$deb" "$TMP_DIR/$deb"
    # Installed by path so apt pulls in the dependencies itself.
    sudo apt install -y "$TMP_DIR/$deb"
    rm -f "$TMP_DIR/$deb"
}

# Call at the top of a numbered script with the script's arguments. The only
# argument is -f/--force; anything else stops the script with a usage line,
# so a typo cannot be taken for a plain run. A script's own FORCE=1 counts
# the same as the flag.
setup_begin() {
    local arg marker
    for arg in "$@"; do
        case "$arg" in
            -f | --force)
                FORCE=1
                ;;
            *)
                echo "Unknown argument: $arg" >&2
                echo "Usage: $0 [--force]" >&2
                exit 1
                ;;
        esac
    done
    FORCE="${FORCE:-0}"

    marker="$STATE_DIR/$SETUP_NAME.done"
    if [ -f "$marker" ] && [ "$FORCE" != "1" ]; then
        log "$SETUP_NAME.sh already completed on $(cat "$marker")."
        log "Re-run with --force to run it again."
        exit 0
    fi
}

# Call at the point a script is about to change the system, after its
# prerequisite checks and after every early exit that leaves the machine as it
# found it. It drops the completion marker, so that from here until setup_end
# writes it again nothing claims this script has completed.
#
# Without it, --force walks past an existing marker without clearing it: a
# forced re-run that then dies halfway - a failed download, a Ctrl-C, a power
# cut - leaves the marker of the earlier, successful run in place, and the
# next plain run exits at once believing the work was done.
#
# Placement is the whole point. Too early and abandoning the script at a
# prompt, or a prerequisite check that stops before touching anything,
# destroys a marker that was still true.
setup_invalidate() {
    rm -f "$STATE_DIR/$SETUP_NAME.done"
}

# Call once the script has done everything it can - before a reboot prompt,
# since that never returns. When a part failed, it lists them, records nothing
# and fails, which ends the script with 1 unless the caller handles it. The
# next plain run then does everything again; what is in place already is
# quickly passed.
setup_end() {
    if show_failures "Not everything could be set up:"; then
        echo "The errors are further up. Run this again to retry, no --force needed:" >&2
        echo "  $SETUP_DIR/$SETUP_NAME.sh" >&2
        return 1
    fi
    mkdir -p "$STATE_DIR"
    date '+%Y-%m-%d %H:%M' > "$STATE_DIR/$SETUP_NAME.done"
    log "Completion recorded in $STATE_DIR/$SETUP_NAME.done."
}

# The end of setup-00-packages.sh and setup-01-devtools.sh. Not a question:
# what they change only takes effect at the next login, and the scripts after
# them depend on it. Enter reboots; Ctrl-C is the way out for whoever wants to
# reboot later or run the script again first - the completion marker, when
# earned, is written already.
offer_reboot() {
    local status=0
    setup_end || status=1
    step "Reboot after installation"
    log "The machine has to reboot for the changes to take effect."
    if [ "$status" -ne 0 ]; then
        log "You can also press Ctrl+C and run this script again first."
    fi
    if [ ! -t 0 ]; then
        log "Reboot it before you run the next script."
        exit "$status"
    fi
    read -r -p "Press Enter to reboot..."
    echo "Rebooting..."
    exec sudo /sbin/reboot
}

# The GNOME Shell only loads a new extension at login, and on Wayland, the
# default of Ubuntu 26.04, it cannot be restarted on its own. This is the last
# command of a script, called with the exit status to end with where there is
# no session to log out of, as over SSH. NO_LOGOUT=1 leaves the log-out to the
# caller.
offer_logout() {
    if [ "${NO_LOGOUT:-0}" = "1" ]; then
        return "$1"
    fi
    step "Log out to load the extensions"
    log "The session has to end for the GNOME extensions to load. Continue with"
    log "setup-07-git.sh after logging back in. Ctrl+Alt+T now opens Alacritty."
    log ""
    if [ -t 0 ] && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] &&
        command -v gnome-session-quit > /dev/null 2>&1; then
        read -r -p "Press Enter to log out..."
        echo "Logging out..."
        exec gnome-session-quit --logout --no-prompt
    fi
    log "Log out and log back in."
    return "$1"
}
