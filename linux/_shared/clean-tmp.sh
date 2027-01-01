#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks whether to remove the Docker build cache as well
# - Removes files nobody has used for TMP_MAX_AGE from /tmp and /var/tmp, and
#   the installers Orca downloaded for its own updates
# - Empties the download caches of apt, nvm, npm, uv, pip and NuGet
# - Removes the sources of the parsers that Neovim has compiled, and what the
#   server of Copilot has unpacked
# - Removes the programs npx and pre-commit have installed for themselves, as
#   far as they are not in use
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
# scripts, node_modules, .venv and other project files, a "target" folder in
# the source tree of Alacritty, and the caches of desktop programs such as
# Chrome, which limit these themselves.
#
# With --dry-run, it only lists the files it would remove from /tmp and
# /var/tmp, and the old installers of Orca, and ends. The files there can be
# your own, and nothing brings them back. The caches and what belongs to Docker
# are not in that list.
#
# It does not start while a setup or update script is running.
#
# There is an alias for it, see config/shell/zsh.zsh.
# =============================================================================

# How long a file in a temporary directory must have been unused. Long enough
# for a program or an agent session left open over a weekend.
TMP_MAX_DAYS=3
TMP_MAX_AGE="${TMP_MAX_DAYS}d"

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
usage() {
    cat << EOF
Usage: clean-tmp [--dry-run]

Removes temporary files and download caches.

  --dry-run  only lists the files it would remove from /tmp and /var/tmp, and
             the old installers of Orca. The list does not have what a real run
             removes besides: the download caches, the programs of npx, the
             environments of pre-commit, the build files of Alacritty and, after
             a question, the Docker build cache
EOF
}
DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --dry-run)
            DRY_RUN=1
            # shellcheck disable=SC2034 # own_command in common.sh reads it
            RETRY_OPTION="--dry-run"
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $arg" >&2
            usage >&2
            exit 1
            ;;
    esac
done
refuse_sudo
use_local_docker
collect_failures

# -----------------------------------------------------------------------------
# Ask about the Docker build cache
# -----------------------------------------------------------------------------
# Asked before anything else, the sudo password included, so that the rest
# runs unattended. It is a question because the next build of every image
# starts from scratch without it, which can take long. Not asked when Docker
# has nothing to remove. When it does not answer, both steps that need it fail.
DOCKER_CACHE=""
DOCKER_ANSWERS=0
if [ "$DRY_RUN" = "0" ] && command -v docker > /dev/null 2>&1 &&
    DOCKER_CACHE="$(docker system df --format '{{if eq .Type "Build Cache"}}{{.Reclaimable}}{{end}}' | tr -d '[:space:]')"; then
    DOCKER_ANSWERS=1
fi
need_docker() {
    if [ "$DOCKER_ANSWERS" != "1" ]; then
        echo "Docker does not answer." >&2
        printf 'an answer from Docker' > "$TMP_DIR/missing"
        return 1
    fi
}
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
# With systemd-tmpfiles, which runs every day by itself to remove files after
# 10 days in /tmp and 30 in /var/tmp; this only shortens the time. Unlike an
# "rm -rf /tmp/*" it goes by when each file was last read or changed, and
# leaves alone the sockets programs are listening on and everything mounted
# there, such as a running AppImage. /tmp is held in memory, so cleaning it
# frees memory rather than disk space.
#
# The x lines are exceptions: the sockets and lock files of the display
# server, and the private directories of services and snaps, which a running
# one still needs when they are old and empty. The same goes for the
# directories Chrome, programs based on Chromium and Electron programs such as
# Orca and VS Code make at their start. A link in there leads new windows to
# the running program; without it, a link clicked elsewhere no longer opens in
# a Chrome that has been running for longer. /tmp/ssh-* is the exception
# the system makes for the sockets of ssh-agent, which only its own daily run
# knows.
#
# A file that a program has open is spared as well, however old it is, and so
# is the folder a program is working in. Which ones these are is read from
# /proc: the open files, the mapped ones, such as a library that was unpacked
# to /tmp, and the working folders. Anybody can choose a name in /tmp,
# and root reads this configuration: characters with a meaning in it are
# escaped, and a name with control characters is left out. LC_ALL=C has sed
# take the names as bytes, or one that is not valid UTF-8 would get past the
# quotes.
#
# When the search fails, nothing may be deleted. find ends with 1 as well when
# a process has ended in the meantime, which happens all the time, so what it
# says decides, see only_ended_processes. The shell sudo starts expands the
# pattern, because a user may not see all processes, and the word after its
# command takes the place of $0.
#
# With --dry-run, systemd-tmpfiles gets the same configuration and only says
# what it would do.
step "Clean the temporary directories"
open_tmp_files() {
    local status=0
    # It expands in the shell of root, and the files are ours.
    # shellcheck disable=SC2016,SC2024
    sudo env LC_ALL=C sh -c 'exec find /proc/[0-9]*/fd /proc/[0-9]*/map_files /proc/[0-9]*/cwd "$@"' sh -type l \
        \( -lname '/tmp/*' -o -lname '/var/tmp/*' \) -printf '%l\0' \
        > "$TMP_DIR/open" 2> "$TMP_DIR/open.log" || status=$?
    if [ "$status" -ne 0 ] && { [ "$status" -ne 1 ] || ! only_ended_processes find "$TMP_DIR/open.log"; }; then
        cat "$TMP_DIR/open.log" >&2
        echo "The search for open files has failed, so nothing is removed from /tmp." >&2
        return 1
    fi
    sort -zu "$TMP_DIR/open" |
        LC_ALL=C sed -z -e '/[[:cntrl:]]/d' -e 's/[][*?\]/\\&/g' -e 's/[\"]/\\&/g' -e 's/%/%%/g' -e 's/.*/x "&"/' |
        tr '\0' '\n'
}

# only_ended_processes PROGRAM LOG - whether a search in /proc complained about
# nothing but processes that have ended meanwhile. No message at all means that
# something else went wrong: sudo ends with 1 as well when it cannot start the
# program.
only_ended_processes() {
    [ -s "$2" ] && ! grep -qvE "^$1: .*: (No such process|No such file or directory)\$" "$2"
}
# list_tmp_files CONFIGURATION - what --dry-run shows.
list_tmp_files() {
    local status=0
    # The file is ours.
    # shellcheck disable=SC2024
    sudo systemd-tmpfiles --clean --dry-run - <<< "$1" > "$TMP_DIR/dry-run" 2>&1 || status=$?
    # Everything but the lines about what it would do, such as an error.
    grep -v '^Would ' "$TMP_DIR/dry-run" >&2 || true
    if [ "$status" -ne 0 ]; then
        return "$status"
    fi
    if grep -q '^Would remove ' "$TMP_DIR/dry-run"; then
        log "Unused for $TMP_MAX_DAYS days, so a real run would remove:"
        sed -n -e 's/^Would remove directory \(.*\)$/  \1 (folder)/p' -e 's/^Would remove "/  "/p' "$TMP_DIR/dry-run"
    else
        log "Nothing there has been unused for $TMP_MAX_DAYS days."
    fi
}
clean_tmp_dirs() {
    local open_files config
    need_root
    # Not in the configuration itself: a failure would go unnoticed there, and
    # the open files would not be spared.
    open_files="$(open_tmp_files)"
    config="$(
        cat << CONFIG
e /tmp - - - $TMP_MAX_AGE
e /var/tmp - - - $TMP_MAX_AGE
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
    )"
    if [ "$DRY_RUN" = "1" ]; then
        list_tmp_files "$config"
        return
    fi
    # Without the sizes: du reads the folders, which then count as used and stay.
    sudo systemd-tmpfiles --clean - <<< "$config"
    log "Removed what was unused for $TMP_MAX_DAYS days."
}

# Orca downloads each update of itself, over 250 MB, and keeps the file. Not in
# the configuration above: these files belong to the user, and root would take
# characters such as [ ] in the path for a pattern. The age is the same, but for
# a folder without the last access, because looking whether it is empty is one.
ORCA_DOWNLOADS="${XDG_CACHE_HOME:-$HOME/.cache}/orca-updater/pending"
clean_orca() {
    local age=() days="+$((TMP_MAX_DAYS - 1))"
    age=(-mindepth 1 -mtime "$days" -ctime "$days" '(' ! -type d -atime "$days" -o -type d -empty ')')
    if [ "$DRY_RUN" = "1" ]; then
        find "$ORCA_DOWNLOADS" -depth "${age[@]}" -printf '  "%p"\n' > "$TMP_DIR/orca"
        if [ -s "$TMP_DIR/orca" ]; then
            log "Old installers of Orca, which a real run would remove:"
            cat "$TMP_DIR/orca"
        fi
    else
        find "$ORCA_DOWNLOADS" -depth "${age[@]}" -print -delete
    fi
}
# The dry run ends here, before the caches: their tools have none, and what
# they remove comes back when it is needed.
if [ "$DRY_RUN" = "1" ]; then
    attempt "the list of the unused temporary files" clean_tmp_dirs
    if [ -d "$ORCA_DOWNLOADS" ]; then
        attempt "the list of the old installers of Orca" clean_orca
    fi
    if ! show_results; then
        echo "The errors are further up. To try again: $(own_command)" >&2
        exit 1
    fi
    log "Nothing was removed. A real run also removes the download caches and more"
    log "that can be downloaded or built again, see: clean-tmp --help"
    exit 0
fi
attempt "the temporary directories" clean_tmp_dirs
if [ -d "$ORCA_DOWNLOADS" ]; then
    attempt "the old installers of Orca" clean_orca
fi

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
# calling shell names. nvm would also delete the download of an installation
# that is running in another terminal, and its lock.
clean_nvm() {
    local locks="$NVM_DIR/.cache/locks"
    log "nvm..."
    if [ -d "$locks" ] && [ -n "$(ls -A "$locks")" ]; then
        left_out "the cache of nvm (in use; if no nvm is running, delete $locks)"
        return
    fi
    # shellcheck disable=SC1091 # created by the nvm installer in setup-01
    \. "$NVM_DIR/nvm.sh" --no-use
    nvm cache clear
}

# npm wants --force because it considers its cache self-healing and never in
# need of cleaning; the reason here is its size. Programs started with npx live
# in another directory, see clean_npx. The folder comes back empty: the sandbox
# of Claude Code cannot write to one that is missing when Claude Code starts,
# see setup-agents.sh.
#
# An installation that is running would end with an error. npm shows in the list
# of processes with its command as it was typed, such as "npm i". The commands
# that only start a program do not count, because that can run for days.
npm_in_use() {
    pgrep -u "$UID" -af '^npm ' |
        grep -vE '^[0-9]+ npm (exec|x|init|innit|create|run|run-script|rum|urn|start|stop|restart|test|tst|t)( |$)' > /dev/null
}
clean_npm() {
    local cache
    log "npm..."
    if ! load_node 2> /dev/null; then
        left_out "the caches of npm and npx (Node.js has no default version)"
        return
    fi
    if npm_in_use; then
        left_out "the cache of npm (in use)"
        return
    fi
    cache="$(npm config get cache)"
    npm cache clean --force --loglevel=error
    mkdir -p "$cache/_cacache"
}

# The programs npx has installed, each in a folder with a key for its name. npm
# would also remove one that is running. npx puts its folder on PATH, so it is
# in the environment of the program, while the command line alone does not have
# to show it.
#
# Root searches once for all of them, because a user cannot read the processes
# of others. grep ends with 1 when it finds nothing, and sudo when it could not
# start anything, so the inner shell turns the 1 of grep into 0. 2 is fine when
# only processes have ended meanwhile; what was found still counts then.
# Everything else is a failure, and nothing is removed.
#
# What the search cannot see is a program that starts after it, and one that
# was started with an environment of its own.
npx_in_use() {
    local status=0
    # It expands in the shell of root, and the files are ours.
    # shellcheck disable=SC2016,SC2024
    sudo env LC_ALL=C sh -c 'grep -zoahE "/_npx/[0-9a-f]+/" /proc/[0-9]*/environ /proc/[0-9]*/cmdline
        s=$?; [ "$s" -ne 1 ] || s=0; exit "$s"' > "$TMP_DIR/npx" 2> "$TMP_DIR/npx.log" || status=$?
    if [ "$status" -ne 0 ] && { [ "$status" -ne 2 ] || ! only_ended_processes grep "$TMP_DIR/npx.log"; }; then
        cat "$TMP_DIR/npx.log" >&2
        echo "The search for running programs has failed, so none of npx is removed." >&2
        return 1
    fi
    tr '\0' '\n' < "$TMP_DIR/npx" | sort -u
}
list_npx() {
    local cache
    # clean_npm has said so already.
    if ! load_node 2> /dev/null; then
        return
    fi
    cache="$(npm config get cache)/_npx"
    if [ -d "$cache" ]; then
        find "$cache" -mindepth 1 -maxdepth 1 -type d
    fi
}
clean_npx() {
    local key="$1" name="$2"
    load_node
    if grep -qxF "/_npx/$key/" "$TMP_DIR/npx-used"; then
        left_out "the npx program $name (in use)"
        return
    fi
    npm cache npx rm "$key"
}
search_npx() {
    need_root
    npx_in_use
}
if [ -s "$NVM_DIR/nvm.sh" ]; then
    attempt "the cache of nvm" clean_nvm
    attempt "the cache of npm" clean_npm
    gather "$TMP_DIR/npx-programs" "the programs of npx" list_npx
    if [ -s "$TMP_DIR/npx-programs" ]; then
        log "npx..."
        gather "$TMP_DIR/npx-used" "the search for running programs of npx" search_npx
        if [ "$GATHERED" = "1" ]; then
            while IFS= read -r dir; do
                key="$(basename "$dir")"
                # What was asked for, such as "cowsay@latest".
                name="$(jq -r '(._npx.packages // (.dependencies // {} | keys)) | join(", ")' "$dir/package.json" 2> /dev/null || true)"
                attempt "the npx program ${name:-$key}" clean_npx "$key" "${name:-$key}"
            done < "$TMP_DIR/npx-programs"
        fi
    fi
fi

# The environments of the hooks. gc only removes those no project on this
# machine uses any more. Without the folder, it would create it.
clean_pre_commit() {
    log "pre-commit..."
    pre-commit gc
}
if [ -d "${PRE_COMMIT_HOME:-${XDG_CACHE_HOME:-$HOME/.cache}/pre-commit}" ] && command -v pre-commit > /dev/null 2>&1; then
    attempt "the unused environments of pre-commit - pre-commit gc" clean_pre_commit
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

# Mason, the package manager of Neovim, installs its Python tools with pip, each
# in an environment of its own. The machine has no other pip. Any of them knows
# where the cache is and empties the whole of it, also under a pip that is
# running. -I keeps it from loading a module from the working folder.
clean_pip() {
    log "pip..."
    if pgrep -u "$UID" -f '(^|/)pip[0-9.]*( |$)|-m pip( |$)' > /dev/null; then
        left_out "the cache of pip (in use)"
        return
    fi
    "$1" -I -m pip cache purge
}
for python in "${XDG_DATA_HOME:-$HOME/.local/share}"/nvim/mason/packages/*/venv/bin/python; do
    if "$python" -I -m pip --version > /dev/null 2>&1; then
        attempt "the cache of pip" clean_pip "$python"
        break
    fi
done

# nvim-treesitter compiles the parsers for the highlighting there, and leaves
# the sources. Without a Neovim, nothing is being compiled.
clean_parsers() {
    log "Neovim..."
    if pgrep -u "$UID" -x nvim > /dev/null; then
        left_out "the sources of the parsers of Neovim (in use)"
        return
    fi
    rm -rf -- "${PARSERS[@]}"
}
PARSERS=()
for path in "${XDG_CACHE_HOME:-$HOME/.cache}"/nvim/tree-sitter-*; do
    if [ -e "$path" ] || [ -L "$path" ]; then
        PARSERS+=("$path")
    fi
done
if [ ${#PARSERS[@]} -gt 0 ]; then
    attempt "the sources of the parsers of Neovim" clean_parsers
fi

# The server of GitHub Copilot, which Neovim starts, unpacks a part of itself
# there: some of it once, and 7 MB into a new folder at every start. What is
# missing, it unpacks again. Other programs made with the same
# tool, pkg, use the folder too. So nothing is touched without the file that
# only Copilot has, and a temporary folder only goes when it has Copilot's list
# of agents. pkg does not look at XDG_CACHE_HOME.
PKG_CACHE="$HOME/.cache/pkg"
list_copilot() {
    if [ -z "$(find "$PKG_CACHE" -mindepth 2 -maxdepth 2 -type f -name copilot-tokenizer.node)" ]; then
        return
    fi
    find "$PKG_CACHE" -mindepth 2 -maxdepth 2 -type f -regextype posix-extended \
        -regex '.*/[0-9a-f]{64}/(copilot-tokenizer\.node|watcher\.node|rg)' -printf '%h\0'
    find "$PKG_CACHE" -mindepth 2 -maxdepth 2 -type f -path '*/tmp-*' -size -1024k \
        -exec grep -q '"chatAgents"' {} ';' -printf '%h\0'
}
clean_copilot() {
    log "Copilot..."
    if pgrep -u "$UID" -x nvim > /dev/null || pgrep -u "$UID" -f copilot-language-server > /dev/null; then
        left_out "the unpacked files of Copilot (in use)"
        return
    fi
    xargs -0 rm -rf -- < "$TMP_DIR/copilot"
}
if [ -d "$PKG_CACHE" ]; then
    gather "$TMP_DIR/copilot" "the unpacked files of Copilot" list_copilot
    if [ -s "$TMP_DIR/copilot" ]; then
        attempt "the unpacked files of Copilot" clean_copilot
    fi
fi

# What NuGet downloaded, not the unpacked packages in ~/.nuget/packages: the
# projects on this machine use those. Nor its temporary folder, which has the
# locks of a restore that is running. That one is in /tmp, where it is cleaned
# above when nobody has used it for a while.
if command -v dotnet > /dev/null 2>&1; then
    log "NuGet..."
    attempt "the download cache of NuGet" dotnet nuget locals http-cache --clear
fi

# -----------------------------------------------------------------------------
# Remove the build files of Alacritty
# -----------------------------------------------------------------------------
# The Rust toolchain in a Docker volume and the build output in a folder of its
# own, about 2 GB together. setup-03-alacritty.sh fetches the toolchain again
# the next time a new version is built. When a container still uses the volume,
# a build is running, and the build output stays as well.
#
# A "target" in the source tree is never touched: ALACRITTY_SRC may name a
# checkout you build in yourself.
step "Remove the build files of Alacritty"
clean_alacritty() {
    local message
    need_docker
    if ! message="$(docker volume rm --force "$ALACRITTY_CACHE_VOLUME" 2>&1)"; then
        if [[ "$message" == *"volume is in use"* ]]; then
            left_out "the build files of Alacritty (in use)"
            return
        fi
        echo "$message" >&2
        return 1
    fi
    if [ -e "$ALACRITTY_TARGET" ]; then
        # sudo, because a build that was killed leaves files owned by root.
        need_root
        sudo rm -rf -- "$ALACRITTY_TARGET"
    fi
}
if command -v docker > /dev/null 2>&1; then
    attempt "the build files of Alacritty" clean_alacritty
else
    left_out "the build files of Alacritty (Docker is not installed)"
fi
if [ -d "$ALACRITTY_SRC/target" ]; then
    left_out "$ALACRITTY_SRC/target (from an earlier version of the setup, or yours; delete it by hand if you do not build there yourself)"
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
    need_docker
    docker buildx prune --builder default --all --force | tail -n 1
}
if ! command -v docker > /dev/null 2>&1; then
    left_out "the Docker build cache (Docker is not installed)"
elif [ "$CLEAN_DOCKER" = "1" ] || [ "$DOCKER_ANSWERS" != "1" ]; then
    attempt "the Docker build cache" clean_docker
elif [ -n "$DOCKER_CACHE" ] && [ "$DOCKER_CACHE" != "0B" ]; then
    left_out "the Docker build cache ($DOCKER_CACHE)"
else
    log "Nothing to remove."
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
    log "To remove one, log out and in once if it was the default since your last login,"
    log "because running programs still use it. Then: nvm uninstall <version>"
    echo
fi

# The timestamp of 14 digits is what the scripts append. A directory that
# matches is not searched for more. In the home folder itself, only the direct
# entries are looked at. Orca keeps the skills it replaces in a folder of its
# own, without that name.
BACKUP_DIRS=()
for dir in "${XDG_CONFIG_HOME:-$HOME/.config}" "${XDG_DATA_HOME:-$HOME/.local/share}" \
    "${XDG_STATE_HOME:-$HOME/.local/state}" "${XDG_CACHE_HOME:-$HOME/.cache}" "$HOME/.local/bin" \
    "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins" \
    "${DOCKER_CONFIG:-$HOME/.docker}" /etc/docker; do
    if [ -d "$dir" ]; then
        BACKUP_DIRS+=("$dir")
    fi
done
find_backups() {
    local depth="$1"
    shift
    find "$@" -maxdepth "$depth" -regextype posix-extended -regex '.*\.bak-[0-9]{14}' -print0 -prune 2> /dev/null
}
# sort, because one of the folders can be inside of another.
readarray -d '' BACKUPS < <({
    find_backups 1 "$HOME"
    [ ${#BACKUP_DIRS[@]} -eq 0 ] || find_backups 3 "${BACKUP_DIRS[@]}"
} | sort -zu)
if [ -d "$HOME/.agents/.orca-skill-backups" ]; then
    BACKUPS+=("$HOME/.agents/.orca-skill-backups")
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
