#!/bin/bash

# =============================================================================
# Sourced by the numbered setup scripts - not run on its own. It provides:
# - PATH and the variables of nvm and .NET, see set_user_path
# - log: prints a green status line, and error a red one
# - step: prints a colour-ruled header that opens a step of the script
# - sudo_keepalive: asks for the sudo password once, up front, and keeps the
#   sudo timestamp fresh until the script exits
# - tmp_dir: creates the script's scratch directory for downloads, TMP_DIR,
#   which is removed when the script exits
# - SETUP_DIR, the directory the scripts live in, and ZSH_COMPLETIONS, the
#   directory the generated Zsh completions go to
# - the lists of lists.sh: what is installed, and in which versions
# - ALACRITTY_SRC, ALACRITTY_TARGET and ALACRITTY_CACHE_VOLUME, where
#   setup-03-alacritty.sh builds and clean-tmp.sh cleans up, and
#   ALACRITTY_THEME_DIR, the themes
# - refuse_arguments, refuse_sudo, refuse_git_variables and
#   refuse_other_system: end a script that was started in the wrong way
# - stop_at_failure or collect_failures: whether a part that fails ends the
#   script, as in the setup scripts, or not, as in the others
# - attempt, gather, need, failed, left_out and show_results: run the parts of
#   a script and say what became of them
# - need_root and as_root: the same for the password of sudo
# - listed: whether something is still on its list
# - need_from and need_desktop: check at the start of a script what it needs
#   from an earlier script, and that there is a desktop session
# - ask_yes_no and ask_once: ask a yes/no question
# - offer and offer_alacritty: ask whether to move to a newer version
# - log_run: records a long run in a log file
# - quoted: prints a path for a command to copy
# - SSH_DIR and find_ssh_keys: the private keys in ~/.ssh
# - use_local_docker: keeps docker commands off a remote machine
# - take_lock and without_lock: keep two runs of these scripts apart
# - fetch, fetch_text, download, verify_checksum and run_installer: downloads
# - clone_into: clones a repository, all of it or nothing
# - replace_file: writes a configuration file in one step
# - github_latest: prints the version of a repository's latest release
# - github_download: downloads a file of a release and checks it
# - verify_tag: checks the signature of a Git tag
# - install_apt_key and renew_apt_keys: the keys of the package sources
# - install_github_tool: installs or updates one of the command line tools that
#   come as a single binary from GitHub
# - write_completion: writes the completions of a tool for Zsh
# - install_shell_config: sets up Zsh, and PATH for every shell
# - load_node and need_node: select the default Node.js, and check that it is
# - install_docker_helper, install_neovim, install_nerd_fonts, install_codex,
#   drop_npm_codex, install_nvm, allow_npm_scripts, install_node,
#   install_uv_release, install_dotnet, install_orca and install_az_extension:
#   the steps the setup scripts share with update-all.sh
# - setup_begin: parses the arguments, then stops the script when it has
#   already completed, which setup_pending tells
# - setup_invalidate: drops the script's completion marker at the point it
#   starts changing the machine, so an interrupted run is not taken for the
#   completed one it replaced
# - setup_continues: says that a plain run continues one with --force
# - setup_end: records the script's completion
# - offer_reboot and offer_logout: end a script with a reboot or log-out
#
# Completion is recorded as one file per script under STATE_DIR, named after
# the script and holding the completion time. A script whose file exists exits
# at once; pass --force (or FORCE=1) to run it again, or delete the file. The
# numbers are the order to run the scripts in, but no script asks for the file
# of another one: it tests for the programs it uses. Only run-setup.sh does, to
# know which of its scripts are still to run. The backups of desktop
# settings - the dconf keys and the dock - live under STATE_DIR too, each kind
# in its own subdirectory; a file or directory that is replaced is backed up
# next to itself as <name>.bak-<timestamp>.
#
# The scripts that are meant to run repeatedly - setup-agents.sh, setup-ssh.sh,
# update-sys.sh, update-all.sh, clean-tmp.sh and check-setup.sh - source this
# file for log, step, sudo_keepalive, tmp_dir and the directories, and never
# call setup_begin, setup_invalidate or setup_end, so they carry no marker and
# run every time.
#
# Sourcing this file sets the EXIT trap that ends the sudo loop and removes
# TMP_DIR; no script sets an EXIT trap of its own, which would replace it.
# =============================================================================

# The choices this script was started with, for the command that say_stopped
# prints. Read before anything below sets one of them.
CHOICES=""
for choice in PULL_DOCKER_IMAGES REMOVE_FIREFOX_SNAP ALACRITTY_VERSION ALACRITTY_SRC \
    UPDATE_NEOVIM UPDATE_ALACRITTY UPDATE_FONTS; do
    if [ -n "${!choice:-}" ]; then
        printf -v CHOICES '%s%s=%q ' "$CHOICES" "$choice" "${!choice}"
    fi
done
unset choice

# The name of the script that has started this one, run-setup or update-all. It
# has the lock already, so this one does not take it. Taken out of the
# environment, so that nothing this script starts can pass the lock by mistake.
CALLER="${DEV_WORKSTATION_CALLER:-}"
unset DEV_WORKSTATION_CALLER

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

# Where the files of config/shell go, see install_shell_config.
SHELL_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/dev-workstation"

# shellcheck source=lists.sh
source "$SETUP_DIR/lists.sh"

# Where setup-03-alacritty.sh keeps the Alacritty source tree, the folder it
# builds in, and the Docker volume holding the cargo/rustup caches, so that
# building again does not download the toolchain again. clean-tmp.sh removes
# the last two. The build folder is not the "target" of the source tree, because
# ALACRITTY_SRC may name a checkout you build in yourself.
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_SRC="${ALACRITTY_SRC:-$HOME/alacritty}"
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_TARGET="${XDG_CACHE_HOME:-$HOME/.cache}/dev-workstation/alacritty-target"
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_CACHE_VOLUME="alacritty-rust-cache"

# The clone with the themes for Alacritty. It stays under $HOME/.config
# whatever XDG_CONFIG_HOME says: config/alacritty/alacritty.toml imports a theme by that
# literal path, and Alacritty expands only "~" in it.
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_THEME_DIR="$HOME/.config/alacritty/themes/alacritty-theme"

# Set by sudo_keepalive and tmp_dir; the trap below reads them.
SUDO_KEEPALIVE_PID=""
TMP_DIR=""
LOCK_FD=""

# A temporary copy the script itself is working on, outside of TMP_DIR. Removed
# by the trap below, until the script empties this.
STAGE=""

# Set by stop_at_failure or collect_failures, and by step.
ON_FAILURE=""
RESULTS=""
CURRENT_STEP=""
# Set by setup_begin and setup_continues.
RETRY_FORCED=0
# The option an update or clean script was started with. Without it, the
# command that repeats "clean-tmp --dry-run" would delete what was only to be
# listed.
RETRY_OPTION=""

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
# variables nvm and .NET need. config/shell/env.sh does the same for the
# shells, but a script may be started from somewhere that has not read it:
# cron, "ssh host update-all.sh", or a terminal from before the installation.
#
# NVM_DIR and DOTNET_ROOT are set outright, not taken from the environment:
# they name the directories the installers are given. ~/.dotnet goes before
# /usr/bin, see config/shell/env.sh. The Node.js on PATH is nvm's default, as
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
#
# A setup script that ends early says so here, whichever way it ended: in a
# part, at a check of its own or through set -e. 130 is Ctrl+C.
common_cleanup() {
    local status=$?
    if [ -n "$SUDO_KEEPALIVE_PID" ]; then
        kill "$SUDO_KEEPALIVE_PID" 2> /dev/null || true
    fi
    if [ "$ON_FAILURE" = "stop" ] && [ "$status" -ne 0 ] && [ "$status" -ne 130 ]; then
        say_stopped || true
    elif [ "$ON_FAILURE" = "stop" ] && [ "$status" -eq 130 ]; then
        printf '\nInterrupted. To continue:\n  %s\n' "$(own_command)" >&2 || true
    fi
    if [ -n "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR"
    fi
    if [ -n "$STAGE" ]; then
        rm -rf "$STAGE"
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
error() {
    printf '\033[31m%s\033[0m\n' "$1" >&2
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
    CURRENT_STEP="$1"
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
# Fails when the password is refused, which ends the caller unless it handles
# that, as update-all.sh does.
#
# The loop's output goes to /dev/null so that the sleep it may leave behind
# for up to a minute holds no pipe open when the script's output is piped.
sudo_keepalive() {
    if ! sudo -n -v 2> /dev/null; then
        log "Some steps need root - enter your password once for sudo."
        sudo -v || return 1
    fi
    (
        [ -z "$LOCK_FD" ] || exec {LOCK_FD}>&-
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

# ask_once VARIABLE QUESTION - asks, and sets the variable to 1 for a yes and 0
# for anything else, end of input included. Set to either beforehand, the
# variable is the answer and nothing is asked; with no terminal to ask on, the
# answer is no.
ask_once() {
    case "${!1:-}" in
        0 | 1) return ;;
        "") ;;
        *)
            echo "$1 must be 0 or 1, not '${!1}'." >&2
            exit 1
            ;;
    esac
    if ask_yes_no "$2"; then
        printf -v "$1" 1
    else
        printf -v "$1" 0
    fi
}

# offer VARIABLE NAME INSTALLED REPO HINT - asks whether to move a program to a
# newer version, when there is one on GitHub. Sets NEWER_<VARIABLE> to it, and
# UPDATE_<VARIABLE> to the answer. One that is not installed, whose version is
# empty, is not offered.
offer() {
    local variable="$1" name="$2" installed="$3" repo="$4" hint="$5" latest from
    printf -v "NEWER_$variable" ''
    if [ -z "$installed" ]; then
        printf -v "UPDATE_$variable" 0
        return
    fi
    if ! latest="$(github_latest "$repo")"; then
        printf -v "UPDATE_$variable" 0
        failed "the check for a newer version of $name"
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

# offer_alacritty - the same for setup-03-alacritty.sh, and for run-setup.sh,
# which asks before its first script starts. A development version is offered
# the release as well, because that would replace it. No question when
# ALACRITTY_VERSION is set: that is the choice already.
offer_alacritty() {
    local installed latest
    installed="$(alacritty_version)"
    if [ -n "${ALACRITTY_VERSION:-}" ] || [ -z "$installed" ]; then
        return
    fi
    if ! latest="$(github_latest alacritty/alacritty)"; then
        echo "Could not look up the latest version of Alacritty. Try again later." >&2
        exit 1
    fi
    if [ "$installed" != "$latest" ]; then
        ask_once UPDATE_ALACRITTY "Replace Alacritty $installed with $latest (it is built for some minutes)?"
    fi
}
# Prints the version of the installed Alacritty, or nothing. One that does not
# start, because a library is gone for example, counts as not installed.
alacritty_version() {
    /usr/local/bin/alacritty --version 2> /dev/null | awk '{ print $2 }' || true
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

# quoted PATH - prints it as it is when it is a plain one, and otherwise so
# that a shell takes it for one word. That also shows control characters.
quoted() {
    if [[ "$1" =~ ^[A-Za-z0-9/._@%+=:,-]+$ ]]; then
        printf '%s' "$1"
    else
        printf '%q' "$1"
    fi
}

# find_ssh_keys - looks through ~/.ssh for setup-ssh.sh and check-setup.sh, and
# sets these to file names there:
# - SSH_KEYS: the private keys, which are the regular files whose first line is
#   that of a private key. The name says nothing, so none is interpreted
# - SSH_MISNAMED: private keys, or links to one, with a name that SSH uses for
#   something else. They are in none of the other lists
# - SSH_UNREADABLE: files this user may not read
SSH_DIR="$HOME/.ssh"
# shellcheck disable=SC2034 # used by the scripts that source this file
find_ssh_keys() {
    local file name
    SSH_KEYS=() SSH_MISNAMED=() SSH_UNREADABLE=()
    for file in "$SSH_DIR"/* "$SSH_DIR"/.[!.]*; do
        [ -f "$file" ] || continue
        name="${file##*/}"
        case "$name" in
            config | known_hosts | authorized_keys | *.pub)
                ! is_private_key "$file" || SSH_MISNAMED+=("$name")
                ;;
            *)
                if [ -L "$file" ]; then
                    continue
                elif [ ! -r "$file" ]; then
                    SSH_UNREADABLE+=("$name")
                elif is_private_key "$file"; then
                    SSH_KEYS+=("$name")
                fi
                ;;
        esac
    done
}
is_private_key() {
    [[ "$(first_line "$1")" =~ ^-----BEGIN\ ([A-Z0-9]+\ )*PRIVATE\ KEY-----$'\r'?$ ]]
}
# Not more than a line can have there, because the file can be anything.
first_line() {
    head -c 100 -- "$1" 2> /dev/null | tr -d '\0' | sed -n 1p
}

# -----------------------------------------------------------------------------
# Refuse a wrong start
# -----------------------------------------------------------------------------
# Each of these ends the script. Called before it writes a log, takes the lock
# or asks for the password. The numbered scripts do that through setup_begin.

# refuse_arguments "$@" - for the scripts that take none, so that a typing
# mistake does not go unnoticed.
refuse_arguments() {
    if [ $# -gt 0 ]; then
        echo "Unknown argument: $1" >&2
        echo "Usage: $0, which takes no arguments" >&2
        exit 1
    fi
}

# Started with sudo, a script would set up the home folder of root, or that of
# the user with files that belong to root. A normal user can have SUDO_USER
# too, after "sudo -iu <name>", and root without it is a container.
refuse_sudo() {
    if [ "$EUID" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then
        echo "Start this without sudo, as the user it is for. It asks for the password" >&2
        echo "itself when it needs it. Nothing was changed." >&2
        exit 1
    fi
}

# refuse_git_variables [--force] - Git takes the repository from these and not
# from the folder a script names, so it would change another one: pull into it,
# or check out another version there. The option is that of the script, for the
# command.
refuse_git_variables() {
    local name are_set=()
    for name in GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY; do
        # Also when it is empty.
        if [[ -v $name ]]; then
            are_set+=("$name")
        fi
    done
    if [ ${#are_set[@]} -gt 0 ]; then
        echo "Set in this terminal: ${are_set[*]}. Git would work on that repository" >&2
        echo "instead of those this script is for. Nothing was changed. To go on:" >&2
        echo "  unset ${are_set[*]} && $(run_again "$SETUP_NAME" "${1:-}")" >&2
        exit 1
    fi
}

# The setup only knows this system. The update and clean scripts do not ask:
# they have to work on after an upgrade to a newer Ubuntu.
supported_system() (
    # shellcheck disable=SC1091 # read on the target machine
    . /etc/os-release
    [ "${ID:-}" = "ubuntu" ] && [ "${VERSION_ID:-}" = "26.04" ] && [ "$(uname -m)" = "x86_64" ]
)
refuse_other_system() {
    if ! supported_system; then
        echo "This setup is for Ubuntu 26.04 on x86-64 only, and this is another system:" >&2
        echo "  $(sed -n 's/^PRETTY_NAME=//p' /etc/os-release | tr -d '"') on $(uname -m)" >&2
        echo "Nothing was changed." >&2
        exit 1
    fi
}

# -----------------------------------------------------------------------------
# Stop at a failure, or carry on
# -----------------------------------------------------------------------------
# A setup script stops at the first part that fails, because the parts after it
# may need what is missing. An update or clean script carries on, to get as
# much done as possible, and lists at the end what became of each part. Which
# of the two it is, a script says with stop_at_failure or collect_failures. The
# functions both kinds share need not know.
#
# Either way a part has to end itself at the command that failed. "if part" or
# "part ||" would not do that: they switch set -e off inside the function,
# which then carries on and may report success. So attempt runs each part in a
# subshell with set -e on, and only looks at its exit status. Always call it as
# a plain statement, for the same reason.
#
# Being in a subshell, a part cannot hand variables to the next one. What
# became of it is therefore collected in a file, a line each: done, left or
# failed, then what it is about.
#
# Call one of the two first, after log_run. It also takes the lock, see
# take_lock. Its trap makes Ctrl+C end the whole script. Without that, a
# program that handles it itself would look like one that failed. A subshell
# does not inherit the trap, so attempt sets it again.
stop_at_failure() {
    ON_FAILURE=stop
    start_results
}
collect_failures() {
    ON_FAILURE=collect
    start_results
}
start_results() {
    tmp_dir
    RESULTS="$TMP_DIR/results"
    : > "$RESULTS"
    trap 'exit 130' INT
    take_lock
}
results() {
    sed -n "s/^$1|//p" "$RESULTS"
}

# failed WHAT - records a failure; in a setup script, also ends it. Called by
# attempt, and by a part itself for something it can say more about, or that
# does not keep the rest of an update from running.
#
# WHAT is the line for the list, with the command to retry it after " - ".
# Where none is named, an update or clean script adds the one that runs it
# again. Every explanation goes before the dash, so that the rest can be copied
# and run from any folder. That is why nothing with npm, npx or dotnet stands
# there: in a terminal, another Node.js version or the settings of a project
# may apply.
failed() {
    local what="$1"
    if [ "$ON_FAILURE" = "stop" ]; then
        printf 'failed|%s\n' "$what" >> "$RESULTS"
        # The message comes from common_cleanup.
        exit 1
    fi
    if [[ "$what" != *" - "* ]]; then
        what+=" - $(own_command)"
    fi
    printf 'failed|%s\n' "$what" >> "$RESULTS"
    error "This failed: $what"
}

# left_out WHAT - for what was not done on purpose: a question answered with
# no, a program that is not installed, a cache that is in use. Not a failure,
# and not a success either.
left_out() {
    printf 'left|%s\n' "$1" >> "$RESULTS"
    echo "Left out: $1"
}

# attempt WHAT COMMAND... - runs a part. WHAT is the line for the list, as for
# failed.
attempt() {
    local what="$1" status before missing
    shift
    rm -f "$TMP_DIR/missing"
    before="$(wc -l < "$RESULTS")"
    set +e
    (
        # A program the part leaves running must not hold the lock.
        [ -z "$LOCK_FD" ] || exec {LOCK_FD}>&-
        trap 'exit 130' INT
        set -e
        "$@"
    )
    status=$?
    set -e
    if [ "$status" -eq 0 ]; then
        # Unless the part has recorded something itself, or only gathers.
        if [ -z "${GATHERS:-}" ] && [ "$(wc -l < "$RESULTS")" -eq "$before" ]; then
            printf 'done|%s\n' "${what%% - *}" >> "$RESULTS"
        fi
        return 0
    fi
    if [ "$ON_FAILURE" = "stop" ] && [ -n "$(results failed)" ]; then
        exit "$status"
    fi
    if [ -s "$TMP_DIR/missing" ]; then
        missing=" ($(cat "$TMP_DIR/missing") is missing)"
        case "$what" in
            *" - "*) what="${what%% - *}$missing - ${what#* - }" ;;
            *) what+="$missing" ;;
        esac
    fi
    failed "$what"
}

# gather FILE WHAT COMMAND... - attempt for a part that only finds out what
# there is to do. What it prints goes to FILE, which is empty after a failure,
# and only a failure is listed. GATHERED tells the two apart.
gather() {
    local file="$1" GATHERS=1
    shift
    rm -f "$file"
    attempt "$1" write_to "$file" "${@:2}"
    if [ -e "$file" ]; then
        GATHERED=1
    else
        # shellcheck disable=SC2034 # used by the scripts that source this
        GATHERED=0
        : > "$file"
    fi
}
write_to() {
    local file="$1"
    shift
    "$@" > "$file.part"
    mv "$file.part" "$file"
}

# need NAME... - put at the start of a part: ends it when a program, or a file
# given with its path, that an earlier part should have installed is missing.
need() {
    local name
    for name in "$@"; do
        if ! is_there "$name"; then
            echo "$name is missing." >&2
            printf '%s' "$name" > "$TMP_DIR/missing"
            return 1
        fi
    done
}
is_there() {
    if [[ "$1" == */* ]]; then
        [ -e "$1" ]
    else
        command -v "$1" > /dev/null 2>&1
    fi
}

# listed ENTRY LIST... - whether an entry is still on its list in lists.sh.
listed() {
    local entry="$1" name
    shift
    for name in "$@"; do
        [ "$name" != "$entry" ] || return 0
    done
    return 1
}

# herdr_agents - prints the agents that get an integration of herdr, a line
# each. OpenCode only counts when it is installed.
herdr_agents() {
    local agent
    for agent in "${HERDR_AGENTS[@]}"; do
        if [ "$agent" != "opencode" ] || listed opencode-ai "${NPM_PACKAGES[@]}"; then
            printf '%s\n' "$agent"
        fi
    done
}

# need_from SCRIPT NAME... - the same at the start of a script, before it
# changes anything: ends it when something is missing that the earlier SCRIPT
# installs. That one is named with --force, because it does nothing otherwise
# when it has completed before.
need_from() {
    local script="$1" name missing=()
    shift
    for name in "$@"; do
        is_there "$name" || missing+=("$name")
    done
    if [ ${#missing[@]} -gt 0 ]; then
        echo "Missing: ${missing[*]}" >&2
        if supported_system; then
            echo "Run this first, it installs what is missing:" >&2
            echo "  $SETUP_DIR/$script.sh --force" >&2
        else
            echo "$script.sh installs that, but only on Ubuntu 26.04." >&2
        fi
        exit 1
    fi
}

# need_desktop - ends the script unless it runs in a desktop session. GNOME
# only takes settings over the session bus, and an application needs a display.
# Called at the start, so that this does not come out after an hour.
need_desktop() {
    if [ -z "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || ! busctl --user status > /dev/null 2>&1; then
        echo "This needs the running desktop. Start it in a terminal on the desktop," >&2
        echo "not over SSH and not on a text console." >&2
        exit 1
    fi
}

# need_root - the same for a part that uses sudo, for the case that the
# password was refused at the start. Without it, every such part would ask
# again.
need_root() {
    if ! sudo -n -v 2> /dev/null; then
        echo "This needs the password for sudo." >&2
        printf 'the password for sudo' > "$TMP_DIR/missing"
        return 1
    fi
}

# as_root COMMAND... - for a part that is a single command with sudo.
as_root() {
    need_root
    sudo "$@"
}

# Lists what became of each part, the failures last, where they are seen. Fails
# when there are any.
show_results() {
    local what failures=0
    step "Result"
    while IFS= read -r what; do
        printf '  \033[32m✓ %s\033[0m\n' "$what"
    done < <(results "done")
    while IFS= read -r what; do
        printf '  – %s\n' "$what"
    done < <(results left)
    while IFS= read -r what; do
        error "  ✗ $what"
        failures=1
    done < <(results failed)
    echo
    [ "$failures" -eq 0 ]
}

# Prints the command that runs a script again, with the choices this one was
# started with: its name, and --force where that is needed.
run_again() {
    printf '%s%q%s\n' "$CHOICES" "$SETUP_DIR/$1.sh" "${2:+ $2}"
}

# Prints the command that repeats this script: the alias of an update or clean
# script, with its option, and the path of a setup script. One that
# update-all.sh has started is repeated by that: after an upgrade to a newer
# Ubuntu, a terminal could not start it, see refuse_other_system.
own_command() {
    if [ "$CALLER" = "update-all" ]; then
        echo update-all
    elif [[ " ${ALIAS_SCRIPTS[*]} " == *" $SETUP_NAME "* ]]; then
        echo "$SETUP_NAME${RETRY_OPTION:+ $RETRY_OPTION}"
    elif [ "$RETRY_FORCED" = "1" ]; then
        run_again "$SETUP_NAME" --force
    else
        run_again "$SETUP_NAME"
    fi
}

# setup_command NAME [--force] - the command of a setup script, for a failure
# in an update that this script repairs. On another system than the setup is
# for, it would be refused.
setup_command() {
    if supported_system; then
        printf '%q%s\n' "$SETUP_DIR/$1.sh" "${2:+ $2}"
    else
        echo update-all
    fi
}

# What a setup script says when it stops. One started with --force needs that
# again, or it would find the old installation and be content with it, see
# setup_continues for the exception.
say_stopped() {
    local what
    what="$(results failed)"
    if [ -z "$what" ]; then
        what="$SETUP_NAME.sh${CURRENT_STEP:+, in the step \"$CURRENT_STEP\"}"
    fi
    echo >&2
    error "This failed: $what"
    echo "The error is further up. The script has stopped, because what comes next may" >&2
    echo "need this. Run it again once the cause is gone:" >&2
    echo "  $(own_command)" >&2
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
# no log; the output can simply be redirected then. What another script has
# started is in the log of that one.
#
# The last ten logs of each script are kept. "less -R" shows the colours.
LOG_KEEP=10
log_run() {
    local dir="$STATE_DIR/logs" file status=0 old
    if [ -n "${DEV_WORKSTATION_LOG:-}$CALLER" ] || [ ! -t 0 ] || [ ! -t 1 ] || ! command -v script > /dev/null 2>&1; then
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

# Only one setup, update or clean script runs at a time. Two updates would
# delete each other's temporary copies, and clean-tmp.sh what a setup is using:
# the build of Alacritty, the download of a Node.js version. A script that
# another one has started goes on under the lock of that one, see CALLER. Taken
# after log_run, which starts the script again.
take_lock() {
    if [ -n "$LOCK_FD" ] || [ -n "$CALLER" ]; then
        return 0
    fi
    mkdir -p "$STATE_DIR"
    exec {LOCK_FD}> "$STATE_DIR/lock"
    if ! flock -x -n "$LOCK_FD"; then
        # Nothing has failed that say_stopped could name.
        ON_FAILURE=""
        echo "A setup, an update or clean-tmp is running already, and two of them would" >&2
        echo "get in each other's way. When it has finished, start this again:" >&2
        echo "  $(own_command)" >&2
        exit 1
    fi
}

# without_lock COMMAND... - for a command outside of attempt. A program it
# leaves running must not hold the lock after the script has ended.
without_lock() {
    (
        [ -z "$LOCK_FD" ] || exec {LOCK_FD}>&-
        "$@"
    )
}

# Makes the docker commands that follow act on this machine, whatever context
# or builder was selected with "docker context use", "docker buildx use" or the
# variables. On a remote one, a build would not find the source tree, the
# images would land over there, and the cleanup would hit the other machine.
use_local_docker() {
    unset DOCKER_HOST BUILDX_BUILDER
    export DOCKER_CONTEXT=default
}

# For jq: the registries whose login is in Docker's config.json itself.
# shellcheck disable=SC2034 # used by the scripts that source this
DOCKER_FILE_LOGINS='[(.auths // {}) | to_entries[] | select((.value.auth // .value.identitytoken // "") != "") | .key] | join(", ")'

# -----------------------------------------------------------------------------
# Downloads
# -----------------------------------------------------------------------------
# download URL FILE saves what it downloads, fetch_text URL prints it, and
# fetch is curl with the options for both. Each tries three more times after
# any failure, and gives up on a connection that has stopped to deliver; a
# limit for the whole time would hit a slow line, and keep a large file from
# being tried again.
#
# fetch_text saves the text first: what curl has printed of an answer that
# breaks off stays there, and the next attempt would be added to it.
#
# fetch_optional is for a file that may not exist. It takes "not found" for an
# answer and tries again only after a timeout or a server error.
fetch() {
    fetch_optional --retry-all-errors "$@"
}
fetch_optional() {
    curl -fsSL --retry 3 --connect-timeout 20 \
        --speed-limit 1000 --speed-time 60 "$@"
}
download() {
    fetch -o "$2" "$1"
}
fetch_text() {
    local file status=0
    file="$(mktemp -p "$TMP_DIR" text.XXXXXX)" || return 1
    "${2:-fetch}" -o "$file" "$1" || status=$?
    if [ "$status" -eq 0 ]; then
        cat "$file"
    fi
    rm -f "$file"
    return "$status"
}

# verify_checksum FILE CHECKSUM - for SHA-256 or SHA-512, told apart by their
# length. A file that does not match is deleted. This finds a damaged download,
# or one that was exchanged on the way; not one that was tampered with at its
# source.
verify_checksum() {
    local file="$1" wanted="${2,,}" actual
    case "${#wanted}" in
        64) actual="$(sha256sum "$file")" ;;
        128) actual="$(sha512sum "$file")" ;;
        *)
            rm -f "$file"
            echo "There is no usable checksum for ${file##*/}, so it is not installed. Try again later." >&2
            return 1
            ;;
    esac
    actual="${actual%% *}"
    if [ "$actual" != "$wanted" ]; then
        rm -f "$file"
        echo "${file##*/} does not match its checksum, so it was deleted. Try again later." >&2
        echo "  expected $wanted" >&2
        echo "  got      $actual" >&2
        return 1
    fi
    log "  The checksum of ${file##*/} is correct."
}

# run_installer SHELL URL [ARGUMENT...] - runs an installer script. It is saved
# first: piped into the shell, one that breaks off halfway would be run as far
# as it came.
run_installer() {
    local shell="$1" url="$2" file
    shift 2
    file="$(mktemp -p "$TMP_DIR" installer.XXXXXX)"
    download "$url" "$file"
    "$shell" "$file" "$@"
    rm -f "$file"
}

# clone_into and replace_file work on a temporary copy next to the destination
# and rename it at the end, so that there is never half of one, not even after
# a power cut. The copy gets a name from mktemp: one that is always the same
# could be a file of the user. Each function is a subshell, whose trap removes
# the copy, also after a failure and Ctrl+C. After a power cut, one can stay;
# nothing goes by it.

# clone_into DIRECTORY URL [OPTION...] - clones a repository.
clone_into() (
    dir="$1" url="$2"
    shift 2
    mkdir -p "$(dirname "$dir")"
    copy="$(mktemp -d "$(dirname "$dir")/.${dir##*/}.dev-workstation.XXXXXX")"
    trap 'rm -rf "$copy"' EXIT
    trap 'exit 130' INT
    # mktemp makes it private. Without a letter for whom, this goes by the
    # umask, like a new folder.
    chmod +rwx "$copy"
    git clone "$@" "$url" "$copy"
    mv -T "$copy" "$dir"
)

# move_aside PATH - keeps something that is replaced, under a new name.
move_aside() {
    local backup
    backup="$1.bak-$(date +%Y%m%d%H%M%S)"
    mv -T "$1" "$backup"
    log "  Moved $1 -> $backup"
}

# replace_file [--root] FILE [MODE] - gives a file the content from standard
# input. A link stays a link, and a file that is there keeps its owner and its
# permissions. A new one gets MODE, or what is usual.
replace_file() (
    as=()
    if [ "$1" = "--root" ]; then
        as=(sudo)
        shift
    fi
    target="$("${as[@]}" readlink -f -- "$1")"
    copy="$("${as[@]}" mktemp "$(dirname "$target")/.${target##*/}.dev-workstation.XXXXXX")"
    trap '"${as[@]}" rm -f "$copy"' EXIT
    trap 'exit 130' INT
    if "${as[@]}" test -e "$target"; then
        "${as[@]}" cp -p "$target" "$copy"
    else
        "${as[@]}" chmod "${2:-644}" "$copy"
    fi
    "${as[@]}" tee "$copy" > /dev/null
    "${as[@]}" mv -fT "$copy" "$target"
)

# Prints the version of a GitHub repository's latest release, without the
# leading "v" of its tag. Called with owner/name. Read from where the
# releases/latest page redirects to rather than from the GitHub API, which
# refuses an address after 60 anonymous requests in an hour - and one refusal
# would end the script that asked.
github_latest() {
    local url
    url="$(fetch -I -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest")"
    if [[ "$url" != */releases/tag/* ]]; then
        echo "Could not find the latest release of $1 (got $url)." >&2
        return 1
    fi
    url="${url##*/}"
    printf '%s\n' "${url#v}"
}

# Prints the SHA-256 checksum of a file of a GitHub release: owner/name, tag
# and name of the file. GitHub works one out for every file it is given. Its
# API has them, but refuses an address after 60 anonymous requests in an hour;
# then they are read from the page that lists the files. dive's releases are
# too old to have any, but come with a file of checksums. Names are compared
# without regard to case, as GitHub does for downloads.
github_checksum() {
    local repo="$1" tag="$2" asset="$3" sum
    sum="$(fetch_text "https://api.github.com/repos/$repo/releases/tags/$tag" fetch_optional 2> /dev/null |
        jq -r --arg asset "$asset" '.assets[] | select((.name | ascii_downcase) == ($asset | ascii_downcase)) | .digest // empty' || true)"
    if [ -z "$sum" ]; then
        sum="$(fetch_text "https://github.com/$repo/releases/expanded_assets/$tag" fetch_optional 2> /dev/null |
            awk -v name="/$asset\"" '
                /href="[^"]*\/releases\/download\// { found = index(tolower($0), tolower(name)) }
                found && match($0, /sha256:[0-9a-f]+/) { print substr($0, RSTART, RLENGTH); exit }' || true)"
    fi
    if [ -z "$sum" ]; then
        sum="$(fetch_text "https://github.com/$repo/releases/download/$tag/${asset%%_linux_*}_checksums.txt" fetch_optional 2> /dev/null |
            awk -v asset="$asset" '$2 == asset { print $1 }' || true)"
    fi
    printf '%s\n' "${sum#sha256:}"
}

# Downloads a file of a GitHub release and checks it: owner/name, the tag, the
# name of the file and where to put it. Without a checksum it fails, because
# there is one for everything that is installed here.
github_download() {
    local repo="$1" tag="$2" asset="$3" target="$4"
    download "https://github.com/$repo/releases/download/$tag/$asset" "$target"
    verify_checksum "$target" "$(github_checksum "$repo" "$tag" "$asset")"
}

# verify_tag DIRECTORY TAG ACCOUNT... - checks that a tag was signed by one of
# these GitHub accounts, with the keys GitHub has for them. So somebody who got
# into the repository alone cannot publish a version. The keys are not pinned:
# a maintainer who changes theirs would stop every installation. A key that has
# expired since is fine, one that was revoked is not.
verify_tag() {
    local dir="$1" tag="$2" keys="$TMP_DIR/tag-keys" account result
    shift 2
    need gpg
    rm -rf "$keys"
    mkdir -m 700 "$keys"
    for account in "$@"; do
        download "https://github.com/$account.gpg" "$keys/$account.asc"
        # Fails when one key of several cannot be read.
        gpg --homedir "$keys" --batch --quiet --import "$keys/$account.asc" 2> /dev/null || true
    done
    result="$(GNUPGHOME="$keys" git -C "$dir" -c gpg.program=gpg verify-tag --raw "$tag" 2>&1 || true)"
    if ! grep -q '^\[GNUPG:\] VALIDSIG ' <<< "$result" || grep -Eq '^\[GNUPG:\] (BADSIG|REVKEYSIG) ' <<< "$result"; then
        echo "$tag has no valid signature by $*, so it is not installed." >&2
        return 1
    fi
    log "  The signature of $tag is valid."
}

# Installs the signing key of a package source, or renews it: the name of the
# file, as in APT_KEYS of lists.sh. It may only hold keys that are listed
# there. apt takes armored (.asc) and binary (.gpg) keys alike.
install_apt_key() {
    local entry name url wanted key
    for entry in "${APT_KEYS[@]}"; do
        IFS='|' read -r name url wanted <<< "$entry"
        [ "$name" != "$1" ] || break
    done
    if [ "$name" != "$1" ]; then
        echo "lists.sh has no key $1." >&2
        return 1
    fi
    need gpg
    download "$url" "$TMP_DIR/$name"
    if cmp -s "$TMP_DIR/$name" "/etc/apt/keyrings/$name"; then
        return
    fi
    rm -rf "$TMP_DIR/gnupg"
    mkdir -m 700 "$TMP_DIR/gnupg"
    entry="$(gpg --homedir "$TMP_DIR/gnupg" --batch --show-keys --with-colons "$TMP_DIR/$name" 2> /dev/null |
        awk -F: '$1 == "pub" { primary = 1 } $1 == "fpr" && primary { print $10; primary = 0 }')"
    if [ -z "$entry" ]; then
        echo "$url did not return a key." >&2
        return 1
    fi
    while IFS= read -r key; do
        if [[ " $wanted " != *" $key "* ]]; then
            echo "$name has a key that is not known here, so it was not installed:" >&2
            echo "  $key" >&2
            echo "If the vendor has announced it, add it to APT_KEYS in lists.sh." >&2
            return 1
        fi
    done <<< "$entry"
    need_root
    sudo install -D -o root -g root -m 644 "$TMP_DIR/$name" "/etc/apt/keyrings/$name"
    log "  Installed the key $name."
}

# Renews the keys that are installed. Before an apt update: with an outdated
# key, that fails for the source, and nothing else would ever replace it.
renew_apt_keys() {
    local entry
    for entry in "${APT_KEYS[@]}"; do
        if [ -e "/etc/apt/keyrings/${entry%%|*}" ]; then
            attempt "the key ${entry%%|*} of a package source" install_apt_key "${entry%%|*}"
        fi
    done
}

# write_completion NAME COMMAND... - writes the completions of a tool for Zsh
# with the tool's own command. Written again after each update, so that they
# fit the version. When the command fails, the old file stays.
write_completion() {
    local name="$1"
    shift
    if [ ! -e "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]; then
        # Its installer would take the directory for an installation.
        return
    fi
    if "$@" > "$TMP_DIR/completion" && [ -s "$TMP_DIR/completion" ]; then
        install -D -m 644 "$TMP_DIR/completion" "$ZSH_COMPLETIONS/_$name"
    else
        failed "the completion of $name"
    fi
}

# -----------------------------------------------------------------------------
# The configuration of the shells
# -----------------------------------------------------------------------------
# Zsh is the shell to work in, and Bash only runs scripts. What they need is in
# config/shell. It is copied to SHELL_CONFIG, so that a shell still starts
# properly when the clone has been moved or deleted, and the files the shells
# read get one line each that reads it: ~/.zshrc for the interactive Zsh, and
# ~/.zprofile and ~/.profile for login shells, which only get PATH and the
# variables. GNOME starts its session through one, and Bash scripts have them
# from the program that starts them.
#
# setup-00-packages.sh calls this with the directory of the scripts, for the
# aliases. update-all.sh calls it without: then the directory only changes when
# the scripts are gone from the old one, so that a second clone or a worktree
# does not take over the aliases.
#
# The files may be links, which stay links.
install_shell_config() {
    local file dir name old
    mkdir -p "$SHELL_CONFIG"
    for file in "$SETUP_DIR"/config/shell/*.{sh,zsh}; do
        install -m 644 "$file" "$SHELL_CONFIG/${file##*/}"
    done
    # From an earlier version of the scripts, which set up Bash as well. Its
    # line in ~/.bashrc looks for the file first, so it does nothing then.
    rm -f "$SHELL_CONFIG/bash.sh" "$SHELL_CONFIG/interactive.sh"

    # shellcheck source=/dev/null
    dir="$(
        if [ -r "$SHELL_CONFIG/location.sh" ]; then . "$SHELL_CONFIG/location.sh"; fi
        printf '%s' "${DEV_WORKSTATION:-}"
    )"
    if [ ! -e "$dir/update-all.sh" ]; then
        set -- "$SETUP_DIR"
    fi
    if [ -n "${1:-}" ] && [ "$1" != "$dir" ]; then
        printf 'DEV_WORKSTATION=%q\n' "$1" > "$SHELL_CONFIG/location.sh"
        log "The aliases lead to $1."
    fi

    # These first: without Oh My Zsh there is no ~/.zshrc.
    add_shell_line "$HOME/.zprofile" env.sh
    add_shell_line "$HOME/.profile" env.sh
    # Bash reads only the first of these three that is there.
    for file in "$HOME/.bash_profile" "$HOME/.bash_login"; do
        if [ -e "$file" ]; then
            add_shell_line "$file" env.sh
        fi
    done

    # Earlier versions of the scripts wrote all of this into ~/.zshrc itself.
    # Those lines go, as far as they are unchanged.
    need "$HOME/.zshrc"
    old="$(cat "$HOME/.zshrc")"
    # The block for nvm ends with the first "fi" that is not indented. Without
    # one, sed would delete the rest of the file.
    if sed -n '/^# nvm, loaded when it is first used$/,$p' <<< "$old" | grep -x 'fi' > /dev/null; then
        old="$(sed '/^# nvm, loaded when it is first used$/,/^fi$/d' <<< "$old")"
    fi
    # grep ends with 1 when no line is left, and with 2 when it failed. Then
    # nothing may be written: the result is empty as well.
    old="$(grep -vxF -f "$SETUP_DIR/config/shell/old-zshrc-lines" <<< "$old")" || [ $? -eq 1 ]
    for name in "${ALIAS_SCRIPTS[@]}"; do
        old="$(grep -v "^alias $name=.*/$name\.sh$" <<< "$old")" || [ $? -eq 1 ]
    done
    if [ "$old" != "$(cat "$HOME/.zshrc")" ]; then
        file="$HOME/.zshrc.bak-$(date +%Y%m%d%H%M%S)"
        cp -L "$HOME/.zshrc" "$file"
        replace_file "$HOME/.zshrc" <<< "$old"
        log "Moved the settings in .zshrc to $SHELL_CONFIG (backup: $file)."
    fi

    # update-all.sh updates Oh My Zsh, so it does not have to ask itself. This
    # has to be above the line that loads it.
    if ! grep -q "^ *zstyle ':omz:update' mode" "$HOME/.zshrc"; then
        sed -i --follow-symlinks "0,/^source .*oh-my-zsh\.sh/s//zstyle ':omz:update' mode disabled # update-all does it\n&/" "$HOME/.zshrc"
    fi

    add_shell_line "$HOME/.zshrc" zsh.zsh
}

# add_shell_line FILE NAME - has FILE read NAME of SHELL_CONFIG. Written with
# ".", which every shell knows.
add_shell_line() {
    local line
    # shellcheck disable=SC2016 # expands in the shell
    line='. "${XDG_CONFIG_HOME:-$HOME/.config}/dev-workstation/'"$2"'"'
    if [ -f "$1" ] && grep -qF "$line" "$1"; then
        return
    fi
    printf '\n# The settings of dev-workstation. Put your own below this line.\n%s\n' \
        "if [ -r ${line#. } ]; then $line; fi" >> "$1"
    log "$1 now reads $SHELL_CONFIG/$2."
}

# The helper that lets Docker keep its logins in the keyring. It has no
# settings of the user, so the version here always replaces it.
install_docker_helper() {
    local file="$SETUP_DIR/config/docker/docker-credential-keyring"
    if [ -x "/usr/local/bin/${file##*/}" ] && cmp -s "$file" "/usr/local/bin/${file##*/}"; then
        return
    fi
    need_root
    sudo install -m 755 "$file" "/usr/local/bin/${file##*/}"
    log "Installed the helper for the logins of Docker."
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
    need_root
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

# Prints the version of the installed Neovim, or nothing.
NVIM_PREFIX="/opt/nvim-linux-x86_64"
neovim_version() {
    "$NVIM_PREFIX/bin/nvim" --version 2> /dev/null | sed -n '1s/^NVIM v//p' || true
}

# Installs the latest Neovim release into /opt, or moves the one there to it.
# The version in the Ubuntu archive goes stale long before the next LTS. The
# new one is unpacked next to the old one and started once before it takes its
# place, so that a failure leaves the old one.
#
# The names .new and .old are fixed, unlike those of clone_into: only Neovim is
# in this place, and with a name from mktemp, each interrupted run would leave
# hundreds of megabytes that nothing removes.
#
# With UPDATE_NEOVIM=0, one that works stays as it is.
#
# It is linked into ~/.local/bin, next to uv, claude, herdr and the rest: one
# directory to put on PATH for whatever wants these - a shell, a hook, cron, an
# editor's settings.
install_neovim() {
    local latest="" installed archive=nvim-linux-x86_64.tar.gz
    installed="$(neovim_version)"
    if [ "${UPDATE_NEOVIM:-}" != "0" ] || [ -z "$installed" ]; then
        latest="$(github_latest neovim/neovim)"
    fi
    if [ -z "$latest" ]; then
        log "Neovim stays at $installed."
    elif [ "$installed" = "$latest" ]; then
        log "Neovim $installed is up to date."
    else
        log "Installing Neovim $latest (installed: ${installed:-none})..."
        need_root
        github_download neovim/neovim "v$latest" "$archive" "$TMP_DIR/$archive"
        sudo rm -rf "$NVIM_PREFIX.new" "$NVIM_PREFIX.old"
        sudo mkdir -p "$NVIM_PREFIX.new"
        sudo tar -C "$NVIM_PREFIX.new" --strip-components=1 --no-same-owner -xzf "$TMP_DIR/$archive"
        rm -f "$TMP_DIR/$archive"
        if ! "$NVIM_PREFIX.new/bin/nvim" --clean --headless +quit; then
            sudo rm -rf "$NVIM_PREFIX.new"
            echo "Neovim $latest does not start. What was installed before is unchanged." >&2
            return 1
        fi
        if [ -e "$NVIM_PREFIX" ]; then
            sudo mv "$NVIM_PREFIX" "$NVIM_PREFIX.old"
        fi
        sudo mv "$NVIM_PREFIX.new" "$NVIM_PREFIX"
        sudo rm -rf "$NVIM_PREFIX.old"
    fi
    mkdir -p "$HOME/.local/bin"
    ln -sfn "$NVIM_PREFIX/bin/nvim" "$HOME/.local/bin/nvim"
}

# Installs the fonts of NERD_FONTS in lists.sh, or moves them to the latest
# release. The release is noted in the directory of each font, because the
# files do not say it, in .release. That is written last, so a font without it
# is not complete.
#
# nerd_fonts_version prints the oldest release of them, 0 when one is not
# complete, and nothing when one is missing. That is for "all" of them; with
# "complete", it only looks at those that are.
#
# With UPDATE_FONTS=0, the fonts that are complete stay as they are.
FONTS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
nerd_fonts_version() {
    local entry dir versions=""
    for entry in "${NERD_FONTS[@]}"; do
        IFS='|' read -r _ dir _ <<< "$entry"
        if [ -s "$FONTS_DIR/$dir/.release" ]; then
            versions+="$(cat "$FONTS_DIR/$dir/.release")"$'\n'
        elif [ "$1" = "complete" ]; then
            continue
        elif [ -d "$FONTS_DIR/$dir" ]; then
            versions+=$'0\n'
        else
            return
        fi
    done
    sort -V <<< "${versions%$'\n'}" | sed -n 1p
}
install_nerd_font() {
    local archive="$1" dir="$FONTS_DIR/$2" files="$3" latest
    if [ "${UPDATE_FONTS:-}" = "0" ] && [ -s "$dir/.release" ]; then
        log "$2 stays at $(cat "$dir/.release")."
        return
    fi
    need unzip
    latest="$(github_latest ryanoasis/nerd-fonts)"
    if [ "$(cat "$dir/.release" 2> /dev/null)" = "$latest" ]; then
        log "$2 $latest is up to date."
        return
    fi
    log "Installing $2 $latest..."
    github_download ryanoasis/nerd-fonts "v$latest" "$archive" "$TMP_DIR/$archive"
    rm -rf "$TMP_DIR/font"
    unzip -oq "$TMP_DIR/$archive" "$files" -d "$TMP_DIR/font"
    mkdir -p "$FONTS_DIR"
    # Another file system than TMP_DIR, so the files are copied one by one. Not
    # through a folder next to it: programs find the fonts in that one too.
    rm -f "$dir/.release"
    rm -rf "$dir"
    mv "$TMP_DIR/font" "$dir"
    replace_file "$dir/.release" <<< "$latest"
    # The archive has over 100 MB, and a reboot skips the cleanup at the end.
    rm -f "$TMP_DIR/$archive"
    fc-cache -f "$FONTS_DIR" > /dev/null
}
install_nerd_fonts() {
    local entry archive dir files retry=""
    # update-all.sh does not offer a font that is missing.
    if [ "$ON_FAILURE" = "collect" ]; then
        retry=" - $(setup_command setup-00-packages --force)"
    fi
    for entry in "${NERD_FONTS[@]}"; do
        IFS='|' read -r archive dir files <<< "$entry"
        attempt "the font $dir$retry" install_nerd_font "$archive" "$dir" "$files"
    done
}

# Selects nvm's default Node.js, which has the global packages: sourcing nvm.sh
# alone keeps the version that is active in the terminal. Without a default it
# fails, and need_node then ends every part that uses npm or npx. They must not
# fall back to the npm of a project.
NODE_READY=""
load_node() {
    NODE_READY=""
    if [ ! -s "$NVM_DIR/nvm.sh" ]; then
        echo "nvm is not installed - setup-01-devtools.sh installs it." >&2
        return 1
    fi
    # shellcheck disable=SC1091 # created by install_nvm
    \. "$NVM_DIR/nvm.sh" --no-use
    if ! nvm use default > /dev/null 2>&1; then
        echo "nvm has no default Node.js version - setup-01-devtools.sh sets it." >&2
        return 1
    fi
    if [ "$(command -v npm)" != "$NVM_BIN/npm" ]; then
        PATH="$NVM_BIN:$PATH"
    fi
    NODE_READY=1
}
need_node() {
    if [ -z "$NODE_READY" ]; then
        echo "The default Node.js version is missing." >&2
        printf 'the default Node.js version' > "$TMP_DIR/missing"
        return 1
    fi
}

# Installs Codex with the installer of OpenAI, or moves the one there to the
# latest version, which is the same command. The installer compares the
# download with a SHA-256 of OpenAI, and only replaces the old version after
# that. It keeps the versions under packages/standalone and links to one of
# them.
#
# It replaces whatever is in the place of its link, so something else there is
# left alone and counts as a failure.
#
# PATH is a short one, because the installer must not see a Codex from npm. It
# would leave that one first on PATH, and add a line to ~/.zshrc against it.
# Without CODEX_NON_INTERACTIVE, it asks in a terminal whether to start Codex.
install_codex() {
    local root="${CODEX_HOME:-$HOME/.codex}/packages/standalone" link="$HOME/.local/bin/codex"
    if [ -e "$link" ] || [ -L "$link" ]; then
        if [ ! -L "$link" ] || [[ "$(realpath -ms -- "$(readlink -- "$link")")" != "$(realpath -ms -- "$root")/"* ]]; then
            echo "$link is not from the installer of OpenAI, which would replace it." >&2
            echo "It stays as it is. Move it to another place to install Codex." >&2
            failed "Codex, because $link is not from its installer"
            return
        fi
    fi
    PATH="$HOME/.local/bin:/usr/bin:/bin" CODEX_NON_INTERACTIVE=1 CODEX_INSTALL_DIR="$HOME/.local/bin" \
        run_installer sh https://chatgpt.com/codex/install.sh
    # Without Node.js on PATH. Ends the caller when it does not start.
    env PATH=/usr/bin:/bin "$link" --version
    : > "$TMP_DIR/codex-installed"
}

# Earlier versions of the scripts installed Codex with npm. Its folder comes
# before ~/.local/bin on PATH, so the old one would still start. drop_npm_codex
# removes it from the default Node.js version once the new one is there; it
# goes by the folder of the package, so a later run makes up for what was not
# possible. Without that package it does nothing, and calls no npm.
#
# Called twice, before and after the step for Node.js. Before, because
# install_node would carry the package over to a new version. After, because
# that step can make a version the default that was installed before and still
# has the package, or set a default where there was none. The second call, with
# "last", also names the versions that still have it. Those are left alone.
#
# Not a step to call with attempt: it only becomes one when there is something
# to do.
NPM_CODEX=lib/node_modules/@openai/codex
drop_npm_codex() {
    local default dir others=""
    if [ ! -e "$TMP_DIR/codex-installed" ] || [ ! -s "$NVM_DIR/nvm.sh" ]; then
        return 0
    fi
    # N/A when there is no usable default.
    # shellcheck disable=SC1091 # created by install_nvm
    default="$(
        \. "$NVM_DIR/nvm.sh" --no-use
        nvm version default || true
    )"
    if [ -e "$NVM_DIR/versions/node/$default/$NPM_CODEX" ] && [ ! -e "$TMP_DIR/npm-codex-failed" ]; then
        attempt "removing the Codex of npm" remove_npm_codex "$default"
    fi
    if [ "${1:-}" = "last" ]; then
        for dir in "$NVM_DIR"/versions/node/*/"$NPM_CODEX"; do
            dir="${dir#"$NVM_DIR/versions/node/"}"
            dir="${dir%"/$NPM_CODEX"}"
            if [ -e "$NVM_DIR/versions/node/$dir/$NPM_CODEX" ] && [ "$dir" != "$default" ]; then
                others+="${others:+, }$dir"
            fi
        done
        if [ -n "$others" ]; then
            left_out "the Codex of npm in the Node.js versions that are not the default: $others. It starts where one of them is selected, see docs/tools.md"
        fi
    fi
}
remove_npm_codex() {
    # Taken away at the end, so a failure keeps the second call from trying.
    : > "$TMP_DIR/npm-codex-failed"
    # The npm of nvm's default version, never another one.
    load_node
    npm uninstall -g @openai/codex
    if [ -e "$NVM_DIR/versions/node/$1/$NPM_CODEX" ]; then
        echo "npm has not removed it: $NVM_DIR/versions/node/$1/$NPM_CODEX" >&2
        return 1
    fi
    rm -f "$TMP_DIR/npm-codex-failed"
}

# Installs the latest nvm release into NVM_DIR, or moves the one there to it;
# the caller sources nvm.sh afterwards. This is what nvm's own installer does,
# a checkout of the tag, but with its signature checked before.
install_nvm() {
    local version
    version="$(github_latest nvm-sh/nvm)"
    if [ -s "$NVM_DIR/nvm.sh" ] && [ "$(git -C "$NVM_DIR" describe --tags --exact-match 2> /dev/null)" = "v$version" ]; then
        log "nvm $version is up to date."
        return
    fi
    log "Installing nvm $version..."
    need git
    git init --quiet "$NVM_DIR"
    git -C "$NVM_DIR" fetch --quiet --force --depth 1 https://github.com/nvm-sh/nvm.git \
        "refs/tags/v$version:refs/tags/v$version"
    verify_tag "$NVM_DIR" "v$version" ljharb
    git -C "$NVM_DIR" -c advice.detachedHead=false checkout --quiet --force "refs/tags/v$version"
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
    if ! listed opencode-ai "${NPM_PACKAGES[@]}"; then
        return
    fi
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
    # -b: never from the source code. When the finished package cannot be
    # downloaded, that is a failure, and the next run tries again.
    nvm install -b "$NODE_MAJOR"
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

# install_uv_release VERSION [DIRECTORY] - installs a release of uv with its
# installer, after comparing that with the checksum GitHub has for it. The
# installer compares the one of uv itself. "uv self update" runs the same
# installer, but does not check it.
#
# INSTALLER_NO_MODIFY_PATH, because it would otherwise add a line for PATH to
# the shell profile. config/shell/env.sh has ~/.local/bin on it already.
install_uv_release() {
    github_download astral-sh/uv "$1" uv-installer.sh "$TMP_DIR/uv-installer.sh"
    env INSTALLER_NO_MODIFY_PATH=1 ${2:+"UV_INSTALL_DIR=$2"} sh "$TMP_DIR/uv-installer.sh"
}

# Succeeds when the SDK version $2 under the directory $1 is there and starts.
# Its dotnet.dll is run directly, because a plain "dotnet --version" would
# answer for whichever version is the newest.
dotnet_works() {
    local dll="$1/sdk/$2/dotnet.dll"
    [ -f "$dll" ] && [ "$(DOTNET_ROOT="$1" "$1/dotnet" "$dll" --version 2> /dev/null)" = "$2" ]
}

# Installs the newest SDK of the latest .NET release into ~/.dotnet; a version
# already there and working is a no-op. Which one that is, the address and the
# checksum are read from Microsoft's index, so a new .NET is picked up without
# an edit here. Previews do not count. This is what Microsoft's
# dotnet-install.sh does, except that it does not compare the checksum.
#
# One version is enough: projects are built in containers with the SDK they
# need. This one is for csharp-ls, the C# language server, which moves to a
# new .NET early (it needs the 11 SDK from 0.29 on) and also loads projects
# for older ones.
#
# Unpacked straight into ~/.dotnet, an interrupted run would leave a broken SDK
# that nothing repairs, and update-all.sh would remove the working one before
# it. So it goes into a directory of its own, and is moved in only after a
# check, the SDK itself last: once that is there, everything it needs is too.
#
# That directory has a fixed name, unlike the copies of clone_into: only .NET
# is in ~/.dotnet, and with a name from mktemp, each interrupted run would
# leave hundreds of megabytes that nothing removes.
install_dotnet() {
    local root="$HOME/.dotnet" stage="$HOME/.dotnet/.new-sdk" index version url checksum
    index="$(fetch_text https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json)"
    read -r version url <<< "$(jq -r '
        [."releases-index"[] | select(."support-phase" == "active" or ."support-phase" == "maintenance")]
            | max_by(."channel-version" | tonumber) | "\(."latest-sdk" // "") \(."releases.json" // "")"' <<< "$index")"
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
    download "$url" "$TMP_DIR/dotnet-releases.json"
    read -r url checksum <<< "$(jq -r --arg version "$version" '
        first(.releases[].sdks[] | select(.version == $version) | .files[]
            | select(.rid == "linux-x64" and (.name | endswith(".tar.gz")))) | "\(.url) \(.hash)"' "$TMP_DIR/dotnet-releases.json")"
    download "$url" "$TMP_DIR/dotnet-sdk.tar.gz"
    verify_checksum "$TMP_DIR/dotnet-sdk.tar.gz" "$checksum"
    mkdir -p "$stage"
    tar -C "$stage" -xzf "$TMP_DIR/dotnet-sdk.tar.gz"
    rm -f "$TMP_DIR/dotnet-sdk.tar.gz"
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
    need_root
    github_download stablyai/orca "v$latest" "$deb" "$TMP_DIR/$deb"
    # Installed by path so apt pulls in the dependencies itself.
    sudo apt install -y "$TMP_DIR/$deb"
    rm -f "$TMP_DIR/$deb"
}

# Installs an extension of the Azure CLI, or updates the one that is there. It
# goes into ~/.azure/cliextensions, so it needs no root, and apt does not know
# it.
install_az_extension() {
    need az
    az extension add --upgrade --yes --name "$1"
}

# Call at the top of a numbered script with the script's arguments. The only
# argument is -f/--force; anything else stops the script with a usage line,
# so a typo cannot be taken for a plain run. A script's own FORCE=1 counts
# the same as the flag.
setup_begin() {
    local arg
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
    RETRY_FORCED="$FORCE"

    refuse_sudo
    if [ "$FORCE" = "1" ]; then
        refuse_git_variables --force
    else
        refuse_git_variables
    fi
    # update-all.sh still updates the Docker images and Alacritty after an
    # upgrade to a newer Ubuntu, and has the scripts for them do it.
    if [ "$CALLER" != "update-all" ]; then
        refuse_other_system
    fi

    if ! setup_pending "$SETUP_NAME"; then
        log "$SETUP_NAME.sh already completed on $(cat "$STATE_DIR/$SETUP_NAME.done")."
        log "Re-run with --force to run it again."
        exit 0
    fi
}

# setup_pending NAME - whether a numbered script still has something to do.
setup_pending() {
    [ ! -f "$STATE_DIR/$1.done" ] || [ "${FORCE:-0}" = "1" ]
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

# Call once a plain run would go on where this one has got to, when --force
# again would do harm: setup-04-lazyvim.sh would replace the configuration it
# has just installed.
setup_continues() {
    RETRY_FORCED=0
}

# Call once the script has done everything - before a reboot prompt, since that
# never returns. A setup script that stopped at a failure does not get here.
# Only setup-02-docker-images.sh does, when update-all.sh has it carry on: then
# this lists what failed, records nothing and fails.
setup_end() {
    if [ "$ON_FAILURE" = "collect" ] && ! show_results; then
        return 1
    fi
    mkdir -p "$STATE_DIR"
    date '+%Y-%m-%d %H:%M' > "$STATE_DIR/$SETUP_NAME.done"
    log "Completion recorded in $STATE_DIR/$SETUP_NAME.done."
    # From here on, nothing is left to continue.
    ON_FAILURE=""
}

# The end of setup-00-packages.sh and setup-01-devtools.sh. Not a question:
# what they change only takes effect at the next login, and the scripts after
# them depend on it. Enter reboots; Ctrl-C is the way out for whoever wants to
# reboot later - the completion marker is written already.
offer_reboot() {
    setup_end
    step "Reboot after installation"
    log "The machine has to reboot for the changes to take effect."
    if [ ! -t 0 ]; then
        log "Reboot it before you run the next script."
        exit 0
    fi
    read -r -p "Press Enter to reboot..."
    echo "Rebooting..."
    exec sudo /sbin/reboot
}

# The GNOME Shell only loads a new extension at login, and on Wayland, the
# default of Ubuntu 26.04, it cannot be restarted on its own. This is the last
# command of a script. NO_LOGOUT=1 leaves the log-out to the caller.
offer_logout() {
    if [ "${NO_LOGOUT:-0}" = "1" ]; then
        return 0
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
}
