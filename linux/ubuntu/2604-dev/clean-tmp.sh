#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks whether to remove the Docker build cache as well
# - Removes files nobody has used for TMP_MAX_AGE from /tmp and /var/tmp, and
#   the installers Orca downloaded for its own updates
# - Empties the download caches of apt, nvm, npm, uv and NuGet
# - Removes what building Alacritty left behind
# - Removes the Docker build cache, if the answer was yes
# - Lists old Node.js versions and the backups of the setup scripts
# - Shows the free disk space before and after
# - Lists what became of each step, and exits with 1 when one failed. That does
#   not keep the others from running. What is in use is left out, not a failure
#
# What it removes is downloaded or built again when it is needed - except your
# own files in /tmp and /var/tmp, which are gone: keep nothing there that you
# still need. With no terminal to ask on, the Docker build cache is left alone.
#
# Not touched: Docker images, containers and volumes other than the one
# Alacritty is built with, the trash, logs, the *.bak-* backups of the setup
# scripts, node_modules, .venv and other project files, and the caches of
# desktop programs such as Chrome, which limit these themselves.
#
# It does not start while a setup or update script is running.
#
# There is an alias for it, see config/shell/interactive.sh.
# =============================================================================

# How long a file in a temporary directory must have been unused. Long enough
# for a program or an agent session left open over a weekend.
TMP_MAX_AGE="3d"

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
use_local_docker

if ! take_lock; then
    echo "A setup or update is running, or another clean-tmp, and this would remove" >&2
    echo "files it needs. Run clean-tmp again when it has finished." >&2
    exit 1
fi
collect_failures

# -----------------------------------------------------------------------------
# Ask about the Docker build cache
# -----------------------------------------------------------------------------
# Asked before anything else, the sudo password included, so that the rest
# runs unattended. It is a question because the next build of every image
# starts from scratch without it, which can take long. Not asked when Docker
# cannot be reached or has nothing to remove.
DOCKER_CACHE="$(docker system df --format '{{if eq .Type "Build Cache"}}{{.Reclaimable}}{{end}}' 2> /dev/null | tr -d '[:space:]' || true)"
CLEAN_DOCKER=0
if [ -n "$DOCKER_CACHE" ] && [ "$DOCKER_CACHE" != "0B" ]; then
    if ask_yes_no "Remove the Docker build cache too ($DOCKER_CACHE; the next builds take longer)?"; then
        CLEAN_DOCKER=1
    fi
fi

# Without the password, the steps that need it fail, see need_root.
if ! sudo_keepalive; then
    failed "what needs the password for sudo"
fi

# The tools below must not take settings from the project the terminal happens
# to be in; update-all.sh explains this in detail.
cd /

free_space() {
    df -h --output=avail "$HOME" | tail -n 1 | tr -d ' '
}
FREE_BEFORE="$(free_space)"

# -----------------------------------------------------------------------------
# Clean the temporary directories
# -----------------------------------------------------------------------------
# With systemd-tmpfiles, which Ubuntu runs every day to remove files after 10
# days in /tmp and 30 in /var/tmp; this only shortens the time. Unlike an
# "rm -rf /tmp/*" it goes by when each file was last read or changed, and
# leaves alone the sockets programs are listening on and everything mounted
# there, such as a running AppImage. /tmp is held in memory on Ubuntu, so
# cleaning it frees memory rather than disk space.
#
# The x lines are exceptions: the sockets and lock files of the display
# server, and the private directories of services and snaps, which a running
# one still needs when they are old and empty. The same goes for the
# directories Chrome, programs based on Chromium and Electron programs such as
# Orca and VS Code make at their start. A link in there leads new windows to
# the running program; without it, a link clicked elsewhere no longer opens in
# a Chrome that has been running for longer. /tmp/ssh-* is the exception
# Ubuntu makes for the sockets of ssh-agent, which only its own daily run
# knows.
#
# A file that a program has open is spared as well, however old it is. Which
# ones these are is read from /proc: the open files, and the mapped ones, such
# as a library that was unpacked to /tmp. Anybody can choose a name in /tmp,
# and root reads this configuration: characters with a meaning in it are
# escaped, and a name with control characters is left out. LC_ALL=C has sed
# take the names as bytes, or one that is not valid UTF-8 would get past the
# quotes.
#
# Orca downloads each update of itself, over 250 MB, and keeps the file. The
# line for a directory that does not exist has no effect.
step "Clean the temporary directories"
open_tmp_files() {
    { sudo find /proc/[0-9]*/fd /proc/[0-9]*/map_files -type l \
        \( -lname '/tmp/*' -o -lname '/var/tmp/*' \) -printf '%l\0' 2> /dev/null || true; } |
        sort -zu |
        LC_ALL=C sed -z -e '/[[:cntrl:]]/d' -e 's/[][*?\]/\\&/g' -e 's/[\"]/\\&/g' -e 's/%/%%/g' -e 's/.*/x "&"/' |
        tr '\0' '\n'
}
show_tmp() {
    sudo du -xsh /tmp /var/tmp 2> /dev/null || true
}
clean_tmp_dirs() {
    local open_files
    need_root
    # Not in the configuration itself: a failure would go unnoticed there, and
    # the open files would not be spared.
    open_files="$(open_tmp_files)"
    log "Before:"
    show_tmp
    sudo systemd-tmpfiles --clean - << CONFIG
e /tmp - - - $TMP_MAX_AGE
e /var/tmp - - - $TMP_MAX_AGE
e "${XDG_CACHE_HOME:-$HOME/.cache}/orca-updater/pending" - - - $TMP_MAX_AGE
x /tmp/.*-unix
x /tmp/.X*-lock
x /tmp/snap-private-tmp
x /tmp/systemd-private-*
x /var/tmp/systemd-private-*
x /tmp/com.google.Chrome.*
x /tmp/.org.chromium.*
x /tmp/scoped_dir*
x /tmp/ssh-*
$open_files
CONFIG
    log "After removing what was unused for $TMP_MAX_AGE:"
    show_tmp
}
attempt "the temporary directories" clean_tmp_dirs

# -----------------------------------------------------------------------------
# Empty the download caches
# -----------------------------------------------------------------------------
# Each through the tool's own command. A tool that is not installed is skipped.
step "Empty the download caches"
clean_apt() {
    log "apt..."
    need_root
    sudo apt-get clean
}
attempt "the cache of apt - sudo apt-get clean" clean_apt

# --no-use: the default version is selected below, not one an .nvmrc or the
# calling shell names.
clean_nvm() {
    log "nvm..."
    # shellcheck disable=SC1091 # created by the nvm installer in setup-01
    \. "$NVM_DIR/nvm.sh" --no-use
    nvm cache clear
}

# npm wants --force because it considers its cache self-healing and never in
# need of cleaning; the reason here is its size. Programs started with npx live
# in another directory, which stays.
clean_npm() {
    log "npm..."
    # shellcheck disable=SC1091 # created by the nvm installer in setup-01
    \. "$NVM_DIR/nvm.sh" --no-use
    if ! nvm use default > /dev/null 2>&1; then
        left_out "the cache of npm (Node.js has no default version)"
        return
    fi
    npm cache clean --force --loglevel=error
}
if [ -s "$NVM_DIR/nvm.sh" ]; then
    attempt "the cache of nvm - nvm cache clear" clean_nvm
    attempt "the cache of npm - npm cache clean --force" clean_npm
fi

# uv waits for its other processes to finish before it empties the cache, and
# a tool started with uvx counts as one for as long as it runs. So it is given
# a few seconds and then left out. uv has no exit status of its own for that,
# only the message.
clean_uv() {
    log "uv..."
    if UV_LOCK_TIMEOUT=5 uv cache clean 2> "$TMP_DIR/uv.log"; then
        cat "$TMP_DIR/uv.log" >&2
    elif grep -q "when waiting for lock" "$TMP_DIR/uv.log"; then
        left_out "the cache of uv (in use)"
    else
        cat "$TMP_DIR/uv.log" >&2
        return 1
    fi
}
if command -v uv > /dev/null 2>&1; then
    attempt "the cache of uv - uv cache clean" clean_uv
fi

# What NuGet downloaded, not the unpacked packages in ~/.nuget/packages: the
# projects on this machine use those.
if command -v dotnet > /dev/null 2>&1; then
    log "NuGet..."
    for cache in http-cache temp; do
        attempt "the $cache of NuGet - dotnet nuget locals $cache --clear" \
            dotnet nuget locals "$cache" --clear
    done
fi

# -----------------------------------------------------------------------------
# Remove the build files of Alacritty
# -----------------------------------------------------------------------------
# The Rust toolchain in a Docker volume and the build output in the source
# tree, about 2 GB together. setup-03-alacritty.sh fetches the toolchain again
# the next time a new version is built. When a container still uses the volume,
# a build is running, and the build output stays as well.
#
# The build output only goes when setup-03-alacritty.sh made it: it leaves a
# file there, and the man pages it generates are in the output of an earlier
# version of it. ALACRITTY_SRC may name a checkout you work in.
step "Remove the build files of Alacritty"
clean_alacritty() {
    local message
    if ! message="$(docker volume rm --force "$ALACRITTY_CACHE_VOLUME" 2>&1)"; then
        if [[ "$message" == *"volume is in use"* ]]; then
            left_out "the build files of Alacritty (in use)"
            return
        fi
        echo "$message" >&2
        return 1
    fi
    if [ -e "$ALACRITTY_SRC/target/.setup-03-alacritty" ] || [ -d "$ALACRITTY_SRC/target/man" ]; then
        # sudo, because a build that was killed leaves files owned by root.
        need_root
        sudo rm -rf -- "$ALACRITTY_SRC/target"
    elif [ -d "$ALACRITTY_SRC/target" ]; then
        left_out "$ALACRITTY_SRC/target (not from setup-03-alacritty.sh)"
    fi
}
if command -v docker > /dev/null 2>&1; then
    attempt "the build files of Alacritty" clean_alacritty
else
    left_out "the build files of Alacritty (Docker is not installed)"
fi

# -----------------------------------------------------------------------------
# Remove the Docker build cache
# -----------------------------------------------------------------------------
# --all includes the layers that are still valid, not only the outdated ones.
# What an existing image shares with the cache stays with the image. The list
# of what was removed can be hundreds of lines long, so only its total is
# shown. The builder is named, because one on another machine may be selected.
step "Remove the Docker build cache"
clean_docker() {
    docker buildx prune --builder default --all --force | tail -n 1
}
if [ "$CLEAN_DOCKER" = "1" ]; then
    attempt "the Docker build cache - docker buildx prune --all" clean_docker
elif [ -n "$DOCKER_CACHE" ] && [ "$DOCKER_CACHE" != "0B" ]; then
    left_out "the Docker build cache ($DOCKER_CACHE)"
else
    log "Nothing to remove, or Docker cannot be reached."
fi

# -----------------------------------------------------------------------------
# Show what else could go
# -----------------------------------------------------------------------------
# Only listed, with the sizes: the Node.js versions a newer one has replaced,
# which terminals that are still open may be running, and the copies the setup
# scripts made of what they replaced, among them whole Neovim directories. A
# size du cannot tell is no reason to stop.
step "Show what else could go"
NODE_DEFAULT="$(cat "$NVM_DIR/alias/default" 2> /dev/null || true)"
OLD_NODES=()
for dir in "$NVM_DIR"/versions/node/v*; do
    if [ -d "$dir" ] && [ "${dir##*/}" != "$NODE_DEFAULT" ]; then
        OLD_NODES+=("$dir")
    fi
done
if [ ${#OLD_NODES[@]} -gt 0 ]; then
    log "Node.js versions that are not the default ($NODE_DEFAULT):"
    du -sh "${OLD_NODES[@]}" || true
    log "To remove one: nvm uninstall <version>"
    echo
fi

# The timestamp of 14 digits is what the scripts append. A directory that
# matches is not searched for more.
BACKUP_DIRS=()
for dir in "${XDG_CONFIG_HOME:-$HOME/.config}" "${XDG_DATA_HOME:-$HOME/.local/share}" \
    "${XDG_STATE_HOME:-$HOME/.local/state}" "${XDG_CACHE_HOME:-$HOME/.cache}" "$HOME/.local/bin" \
    "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; do
    if [ -d "$dir" ]; then
        BACKUP_DIRS+=("$dir")
    fi
done
BACKUPS=()
if [ ${#BACKUP_DIRS[@]} -gt 0 ]; then
    readarray -d '' BACKUPS < <(find "${BACKUP_DIRS[@]}" -maxdepth 3 -regextype posix-extended \
        -regex '.*\.bak-[0-9]{14}' -print0 -prune 2> /dev/null)
fi
if [ ${#BACKUPS[@]} -gt 0 ]; then
    log "Backups of what the setup scripts replaced:"
    du -sh "${BACKUPS[@]}" | sort -h || true
    log "Delete those you no longer need by hand."
fi
if [ ${#OLD_NODES[@]} -eq 0 ] && [ ${#BACKUPS[@]} -eq 0 ]; then
    log "No old Node.js versions and no backups found."
fi

log "Free disk space: $FREE_BEFORE before, $(free_space) now."

if ! show_results; then
    echo "The errors are further up. Run clean-tmp again to retry, or the command after" >&2
    echo "the dash." >&2
    exit 1
fi
