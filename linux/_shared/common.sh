#!/bin/bash

# =============================================================================
# Sourced by the numbered setup scripts - not run on its own. It provides:
# - PATH and the variables of nvm and .NET, see set_user_path
# - log: prints a green status line, and error a red one
# - step: prints a color-ruled header that opens a step of the script
# - sudo_keepalive: asks for the sudo password once, up front, and keeps the
#   sudo timestamp fresh until the script exits
# - tmp_dir: creates the script's scratch directory for downloads, TMP_DIR,
#   which is removed when the script exits
# - SETUP_DIR, the directory the scripts live in, and ZSH_COMPLETIONS, the
#   directory the generated Zsh completions go to
# - DISTRO_DIR, the directory of the release of Ubuntu or Debian this runs on,
#   and what its distro.sh has
# - the lists of lists.sh and of the packages.sh of the release: what is
#   installed, and in which versions
# - ALACRITTY_SRC, ALACRITTY_TARGET and ALACRITTY_CACHE_VOLUME, where
#   setup-03-alacritty.sh builds and clean-tmp.sh cleans up, and
#   ALACRITTY_THEME_DIR, the themes
# - refuse_arguments, refuse_sudo, refuse_git_variables and
#   refuse_other_system: end a script that was started in the wrong way
# - stop_at_failure or collect_failures: whether a part that fails ends the
#   script, as in the setup scripts, or not, as in the others
# - attempt, gather, need, failed, succeeded, left_out and show_results: run
#   the parts of a script and say what became of them
# - run_script: starts another of these scripts as a part, and takes over its
#   list of what became of the parts
# - need_root and as_root: the same for the password of sudo
# - listed: whether something is still on its list
# - herdr_agents and installed_integrations: the integrations of herdr, those
#   wanted and those there
# - need_from, need_docker_daemon and need_desktop: check at the start of a
#   script what it needs from an earlier script, and that Docker answers or
#   that there is a desktop session
# - ask_yes_no and ask_once: ask a yes/no question
# - offer and offer_alacritty: ask whether to move to a newer version
# - log_run: records a long run in a log file
# - quoted: prints a path for a command to copy
# - SSH_DIR and find_ssh_keys: the private keys in ~/.ssh
# - use_local_docker: keeps docker commands off a remote machine
# - take_lock and without_lock: keep two runs of these scripts apart
# - fetch, fetch_text, download, verify_checksum and run_installer: downloads
# - clone_into: clones a repository, all of it or nothing
# - check_link: whether a link leads into the folder it should
# - move_aside and back_up: keep what is replaced or changed as a backup
# - replace_file: writes a configuration file in one step
# - config_file: finds a file of config/, for this release or for all
# - set_dconf, apply_dconf_file, read_dconf_file and say_dconf_undo: change
#   GNOME settings, and say how to put them back
# - gnome_ssh_agent: whether the SSH agent of GNOME is the active one
# - kernel_limit: reads a setting of the kernel
# - reboot_needed: whether an update asks for a reboot
# - DEBATE_PROBE: whether the sandbox for the debates with Codex can start
# - codex_rules_state and codex_docker_decision: the rule of Codex for Docker
# - git_config, git_effective, git_origin, lfs_registered and notebook_rule:
#   what the settings of Git are
# - zsh_plugin_installed, missing_alacritty_files, alacritty_theme_installed
#   and font_state: whether all of it is there
# - application_installed: whether a program has a desktop entry
# - github_latest: prints the version of a repository's latest release
# - github_download: downloads a file of a release and checks it
# - verify_tag: checks the signature of a Git tag
# - apt_source, missing_sources and source_advice: the package sources outside
#   of Ubuntu and Debian
# - pull_clone: updates a clone of Git
# - install_apt_key, renew_apt_keys and untrusted_apt_keys: the keys of these
# - install_github_tool: installs or updates one of the command line tools that
#   come as a single binary from GitHub
# - version_option: how a tool is asked for its version
# - write_completion, has_completion and wanted_completions: the completions of
#   the tools for Zsh
# - install_shell_config: sets up Zsh, and PATH for every shell
# - load_node and need_node: select the default Node.js, and check that it is
# - install_docker_helper, install_neovim, install_nerd_fonts, install_codex,
#   install_nvm, allow_npm_scripts, install_node, install_uv_release,
#   install_dotnet, install_csharp_ls, install_orca, install_aws_cli and
#   install_az_extension: the steps the setup scripts share with update-all.sh
# - dotnet_releases and install_dotnet_version: the supported versions of .NET,
#   and the installation of one
# - setup_arguments: parses the arguments of a setup script, and ends one that
#   was started in the wrong way
# - setup_begin: does the same, then stops the script when it has already
#   completed, which setup_pending tells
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
# know which of its scripts are still to run. The commands that put the GNOME
# settings back live under STATE_DIR too, in gnome-undo; a file or directory
# that is replaced is backed up next to itself as <name>.bak-<timestamp>.
#
# The scripts that are meant to run repeatedly - setup-services.sh,
# setup-agents.sh, setup-ssh.sh, update-sys.sh, update-all.sh, clean-tmp.sh and
# check-setup.sh - source this file for log, step, sudo_keepalive, tmp_dir and
# the directories, and never call setup_begin, setup_invalidate or setup_end,
# so they carry no marker and run every time.
#
# Sourcing this file sets the EXIT trap that ends the sudo loop and removes
# TMP_DIR; no script sets an EXIT trap of its own, which would replace it.
# =============================================================================

# The choices this script was started with, for the command that say_stopped
# prints. Read before anything below sets one of them.
CHOICES=""
for choice in PULL_DOCKER_IMAGES REMOVE_FIREFOX ALACRITTY_VERSION ALACRITTY_SRC \
    UPDATE_NEOVIM UPDATE_ALACRITTY UPDATE_FONTS UPDATE_DOCKER; do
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

# The file in which that script wants to have what became of each part, see
# run_script.
HAND_OVER="${DEV_WORKSTATION_RESULTS:-}"
unset DEV_WORKSTATION_RESULTS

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

# select_release - sets DISTRO_DIR to the folder with what is different on this
# release of Ubuntu or Debian, and RELEASE_SUPPORTED to whether the setup knows
# it. A new release gets a line of its own here, see
# context/project-context.md.
#
# The update and clean scripts have to work on after an upgrade to a release
# that has no folder yet. They go by the latest one of the same system then,
# for the names of packages for example. The suites of the package sources come
# from the system itself, see apt_source.
SUPPORTED_RELEASES="Ubuntu 26.04 and Debian 13"
select_release() {
    local release
    release="$(
        # shellcheck disable=SC1091 # read on the target machine
        . /etc/os-release
        # The last part is for systems made from one of the two.
        printf '%s-%s %s' "${ID:-}" "${VERSION_ID:-}" "${ID_LIKE:-}"
    )"
    RELEASE_SUPPORTED=1
    case "$release " in
        "ubuntu-26.04 "*) DISTRO_DIR=ubuntu/2604-dev ;;
        "debian-13 "*) DISTRO_DIR=debian/13-trixie-dev ;;
        *)
            RELEASE_SUPPORTED=0
            case " $release " in
                *" ubuntu"[-\ ]*) DISTRO_DIR=ubuntu/2604-dev ;;
                *" debian"[-\ ]*) DISTRO_DIR=debian/13-trixie-dev ;;
                *)
                    echo "These scripts only know Ubuntu and Debian. Nothing was changed." >&2
                    exit 1
                    ;;
            esac
            ;;
    esac
    DISTRO_DIR="$(dirname "$SETUP_DIR")/$DISTRO_DIR"
}
select_release

# In this order: lists.sh uses values of distro.sh, and packages.sh adds to the
# lists. Both systems have the same names in them, so shellcheck needs one.
# shellcheck source=../ubuntu/2604-dev/distro.sh
source "$DISTRO_DIR/distro.sh"
# shellcheck source=lists.sh
source "$SETUP_DIR/lists.sh"
# shellcheck source=../ubuntu/2604-dev/packages.sh
source "$DISTRO_DIR/packages.sh"

# Where setup-03-alacritty.sh keeps the Alacritty source tree, the folder it
# builds in, and the Docker volume holding the cargo/rustup caches, so that
# building again does not download the toolchain again. clean-tmp.sh removes
# the last two. The build folder is not the "target" of the source tree,
# because ALACRITTY_SRC may name a checkout you build in yourself.
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_SRC="${ALACRITTY_SRC:-$HOME/alacritty}"
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_TARGET="${XDG_CACHE_HOME:-$HOME/.cache}/dev-workstation/alacritty-target"
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_CACHE_VOLUME="alacritty-rust-cache"

# The clone with the themes for Alacritty. It stays under $HOME/.config
# whatever XDG_CONFIG_HOME says: config/alacritty/alacritty.toml imports a
# theme by that literal path, and Alacritty expands only "~" in it.
# shellcheck disable=SC2034 # used by the scripts that source this file
ALACRITTY_THEME_DIR="$HOME/.config/alacritty/themes/alacritty-theme"
# The one it imports, as a path in that clone. Empty when there is none.
ALACRITTY_THEME="$(sed -n "s|^[^#]*/alacritty-theme/\(themes/[^\"']*\)[\"'].*|\1|p" \
    "$SETUP_DIR/config/alacritty/alacritty.toml" | sed -n 1p)"

# Where the Zsh plugins go: under Oh My Zsh's custom directory, wherever
# ZSH_CUSTOM puts that.
ZSH_CUSTOM_PLUGINS="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"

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
# Set by show_results.
SHOWN=0
# Set by setup_arguments and setup_continues.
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
# is left to /tmp, which is cleared at boot.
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
    if [ -n "$HAND_OVER" ] && [ -n "$RESULTS" ]; then
        hand_over || true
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
# colors, the title in bold white let into a second such rule, the rule
# again, a blank line. The rule is 79 characters, the width the comment rules
# in the scripts have.
step() {
    # A 256-color gradient from orange through yellow and green to cyan,
    # stretched once over the width of the rule.
    local colors=(208 214 220 226 190 154 118 82 46 47 48 49 50 51)
    local i seg rule="" tail=""
    CURRENT_STEP="$1"
    for ((i = 0; i < 79; i++)); do
        printf -v seg '\033[38;5;%sm/' "${colors[i * ${#colors[@]} / 79]}"
        rule+="$seg"
        # The title line is the rule with the title in bold white let into
        # it: "// ", the title, a space, then slashes to the right edge in
        # the colors those columns have in the rule.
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
# ALACRITTY_VERSION is set: that is the choice already. Otherwise this sets it,
# unless the answer is no.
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
    # The one that was named, even if another comes out before it is built.
    if [ "${UPDATE_ALACRITTY:-}" != "0" ]; then
        ALACRITTY_VERSION="v$latest"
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

# The setup only knows the releases in select_release. The update and clean
# scripts do not ask: they have to work on after an upgrade to a newer one.
supported_system() {
    [ "$RELEASE_SUPPORTED" = "1" ] && [ "$(uname -m)" = "x86_64" ]
}
refuse_other_system() {
    if ! supported_system; then
        echo "This setup is for $SUPPORTED_RELEASES on x86-64 only, and this is another system:" >&2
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

# succeeded WHAT - for the part that is done, when it goes on with something
# that can have a result of its own. attempt records any other one.
succeeded() {
    printf 'done|%s\n' "$1" >> "$RESULTS"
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

# installed_integrations - reads what "herdr integration status" prints, and
# prints the agents whose integration is installed, a line each. It reads
# stdin, because each script handles a herdr that fails or hangs in its own
# way.
installed_integrations() {
    awk -F: '!/: not installed/ { print $1 }'
}

# The command that shows whether the read-only sandbox works in which
# codex-debate starts Codex. It needs no login, and the settings of Codex do
# not change it. An array and not a function, for "timeout" in check-setup.sh.
# shellcheck disable=SC2034 # used by the scripts that source this file
DEBATE_PROBE=(codex sandbox --permission-profile :read-only -- true)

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
            echo "$script.sh installs that, but only on $SUPPORTED_RELEASES." >&2
        fi
        exit 1
    fi
}

# need_docker_daemon - the same for Docker, and ends the script when the daemon
# cannot be reached: the docker group is not in effect yet, most likely.
# Otherwise, the first command that needs it would only print its raw error.
need_docker_daemon() {
    need_from setup-01-devtools docker
    if ! docker info > /dev/null 2>&1; then
        echo "Cannot talk to the Docker daemon. Make sure it is running and that" >&2
        echo "you have logged out and back in since setup-01-devtools.sh added you" >&2
        echo "to the docker group." >&2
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
    SHOWN=1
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

# run_script COMMAND... - for a part that is another script of this folder.
# What became of its parts goes into the list of this one, instead of a single
# line for all of them. That line is still written when the parts do not
# explain the result: the script has ended before its first one, or was
# interrupted.
run_script() {
    local list="$TMP_DIR/handed-over" status=0 kind what
    rm -f "$list"
    DEV_WORKSTATION_RESULTS="$list" DEV_WORKSTATION_CALLER="$SETUP_NAME" "$@" || status=$?
    if [ -e "$list" ]; then
        while IFS='|' read -r kind what; do
            case "$kind" in
                "done" | left) ;;
                # A setup script names no command, because it prints that.
                failed) [[ "$what" == *" - "* ]] || what+=" - $(own_command)" ;;
                *) continue ;;
            esac
            printf '%s|%s\n' "$kind" "$what" >> "$RESULTS"
        done < "$list"
        if [ "$status" -ne 130 ] && grep -q '^failed|' "$list" && grep -qx 'complete|' "$list"; then
            return 0
        fi
    fi
    return "$status"
}
# The other side of it: "complete" says that the script has come to its end, or
# has stopped at the part that is listed as failed.
hand_over() {
    cp "$RESULTS" "$HAND_OVER"
    if [ "$SHOWN" = "1" ] || { [ "$ON_FAILURE" = "stop" ] && [ -n "$(results failed)" ]; }; then
        echo 'complete|' >> "$HAND_OVER"
    fi
}

# Prints the command that runs a script again, with the choices this one was
# started with: its name, and --force where that is needed.
run_again() {
    printf '%s%q%s\n' "$CHOICES" "$SETUP_DIR/$1.sh" "${2:+ $2}"
}

# Prints the command that repeats this script: the alias of an update or clean
# script, with its option, and the path of a setup script. One that
# update-all.sh has started is repeated by that: after an upgrade to a newer
# release, a terminal could not start it, see refuse_other_system.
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
# colors would change. The outer run only waits and passes the exit status on.
#
# For the long runs only. The scripts with logins stay out, because one-time
# codes and account details would be written down. A password for sudo is not
# recorded, as it is not shown either. Without a terminal, as in cron, there is
# no log; the output can simply be redirected then. What another script has
# started is in the log of that one.
#
# The last ten logs of each script are kept. "less -R" shows the colors.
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

# Says how much space is free where Docker keeps its images, for the question
# whether to download some. In a new installation that is the folder of
# containerd, in an older one the folder of Docker. When Docker does not answer
# or the folder is not clear, it says nothing, because the question works
# without it.
say_docker_space() {
    local info driver address dir free
    info="$(timeout 10 docker info --format '{{range .DriverStatus}}{{if eq (index . 0) "driver-type"}}{{index . 1}}{{end}}{{end}}|{{with .Containerd}}{{.Address}}{{end}}|{{.DockerRootDir}}' 2> /dev/null)" || return 0
    IFS='|' read -r driver address dir <<< "$info"
    if [ "$driver" = "io.containerd.snapshotter.v1" ]; then
        # Another containerd than that of the system has another folder.
        [ "$address" = "/run/containerd/containerd.sock" ] || return 0
        dir="$(containerd config dump 2> /dev/null | sed -n "s/^root = ['\"]\(.*\)['\"]\$/\1/p")" || return 0
    fi
    [ -n "$dir" ] || return 0
    free="$(df -B1 --output=avail -- "$dir" 2> /dev/null | tail -n 1 |
        LC_ALL=C numfmt --to=si --round=down 2> /dev/null)" || return 0
    echo "Free space for images: ${free%?} ${free: -1}B (unpacked, they take several times the download)"
}

# For jq: the registries whose login is in Docker's config.json itself.
# shellcheck disable=SC2034 # used by the scripts that source this
DOCKER_FILE_LOGINS='[(.auths // {}) | to_entries[] | select([.value | .auth, .identitytoken, .registrytoken] | any((. // "") != "")) | .key] | join(", ")'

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

# clone_into DIRECTORY URL [OPTION...] - clones a repository. With SIGNED_TAG
# set, to the TAG ACCOUNT... of verify_tag, only if the signature is valid.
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
    if [ -n "${SIGNED_TAG:-}" ]; then
        # shellcheck disable=SC2086 # several words
        verify_tag "$copy" $SIGNED_TAG
    fi
    mv -T "$copy" "$dir"
)

# pull_clone NAME DIRECTORY - fast-forwards a clone that a setup script has
# made straight from GitHub, such as the plugins of Oh My Zsh and the themes
# for Alacritty, which nothing else updates. Says that it is unchanged, or the
# commits it has moved by. A directory that is not a clone is left out, not an
# error, since it means that the setup script has not run. Always called as a
# plain statement, never under if or ||: that would switch set -e off inside
# the function, and a failed pull would then read as "up to date".
pull_clone() {
    local name=$1 dir=$2 before after
    if [ ! -d "$dir/.git" ]; then
        left_out "$name (not installed - the setup script that clones it has not run)"
        return
    fi
    before="$(git -C "$dir" rev-parse --short HEAD)"
    git -C "$dir" pull --ff-only --quiet
    after="$(git -C "$dir" rev-parse --short HEAD)"
    if [ "$before" = "$after" ]; then
        log "$name: up to date ($after)."
    else
        log "$name: updated ($before -> $after)."
    fi
}

# backup_name PATH - what a backup of it is called. clean-tmp.sh finds the
# backups by this ending.
backup_name() {
    printf '%s\n' "$1.bak-$(date +%Y%m%d%H%M%S)"
}

# move_aside PATH [FOLDER] - keeps something that is replaced, under a new
# name, next to it or in FOLDER.
move_aside() {
    local backup
    backup="$(backup_name "${2:-$(dirname "$1")}/$(basename "$1")")"
    mv -T "$1" "$backup"
    log "  Moved $1 -> $backup"
}

# back_up [--root] FILE - keeps a copy of a file that is about to be changed,
# next to it and with the same permissions.
back_up() {
    local as=() backup
    if [ "$1" = "--root" ]; then
        as=(sudo)
        shift
    fi
    backup="$(backup_name "$1")"
    "${as[@]}" cp -p "$1" "$backup"
    log "  Backed up $1 -> $backup"
}

# check_link LINK ROOT NAME - whether a link in ~/.local/bin may be written: it
# is not there yet, or points to something in ROOT, the installation of NAME.
# Anything else is a command of the user. It stays, and this fails.
check_link() {
    local target
    if [ ! -e "$1" ] && [ ! -L "$1" ]; then
        return
    fi
    if [ -L "$1" ]; then
        target="$(readlink -- "$1")"
        # A relative one goes by the folder it is in. The links on the way are
        # not followed, so that one to an installation that is gone still fits.
        [[ "$target" == /* ]] || target="$(readlink -f -- "$(dirname "$1")")/$target"
        [[ "$(realpath -ms -- "$target")" != "$(realpath -ms -- "$2")/"* ]] || return 0
    fi
    echo "$1 is not from the installation of $3, which would replace it." >&2
    echo "It stays as it is. Move it to another place, and run this again." >&2
    return 1
}

# -----------------------------------------------------------------------------
# The settings of GNOME
# -----------------------------------------------------------------------------
# Through dconf, not "gsettings set", which ends with 0 even when it could not
# write. What a key was before goes into a file of commands that puts it back,
# "dconf reset" for one that was not set. One file for each run of a script.
# Their names sort by date: put back from the newest to the oldest, they lead
# to what was there before the setup.
DCONF_UNDO="$STATE_DIR/gnome-undo/$(date +%Y%m%d-%H%M%S)-$SETUP_NAME"

# set_dconf KEY VALUE - in the notation of "dconf read". Leaves a key alone
# that has the value already.
set_dconf() {
    local key="$1" value="$2" current undo
    current="$(dconf read "$key")"
    if [ "$current" = "$value" ]; then
        return
    fi
    # Before the write, so that no key changes whose old value is not saved.
    if [ -n "$current" ]; then
        undo="dconf write $key '${current//\'/\'\\\'\'}'"
    else
        undo="dconf reset $key"
    fi
    mkdir -p "$(dirname "$DCONF_UNDO")"
    printf '%s\n' "$undo" >> "$DCONF_UNDO"
    dconf write "$key" "$value" || failed "the GNOME setting $key"
    log "  $key: ${current:-<unset>} -> $value"
}

# config_file NAME - the path of a file of config/, in the folder of the
# release or in the shared one.
config_file() {
    local file="$DISTRO_DIR/config/$1"
    [ -e "$file" ] || file="$SETUP_DIR/config/$1"
    printf '%s\n' "$file"
}

# read_dconf_file FILE PATH - prints the settings in a file of config/dconf, a
# line each: the key below PATH, a tab and the value. The files are in the
# format of "dconf dump PATH", with comments that dconf itself would not take.
read_dconf_file() {
    local line path="$2"
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            "" | "#"*) ;;
            "[/]") path="$2" ;;
            "["*"]")
                path="${line#[}"
                path="$2${path%]}/"
                ;;
            *) printf '%s\t%s\n' "$path${line%%=*}" "${line#*=}" ;;
        esac
    done < "$(config_file "dconf/$1")"
}

# release_shortcuts - prints the shortcuts of your own kind in
# gnome-release.ini, as the paths GNOME has in CUSTOM_SHORTCUTS, a line each.
CUSTOM_SHORTCUTS=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings
release_shortcuts() {
    read_dconf_file gnome-release.ini / | sed -n "s|^\($CUSTOM_SHORTCUTS/[^/]*/\)binding\t.*|\1|p"
}

# apply_dconf_file FILE PATH
apply_dconf_file() {
    local key value
    need "$(config_file "dconf/$1")"
    read_dconf_file "$1" "$2" > "$TMP_DIR/dconf"
    while IFS=$'\t' read -r key value; do
        set_dconf "$key" "$value"
    done < "$TMP_DIR/dconf"
}

# Says how to undo what this run has changed.
say_dconf_undo() {
    if [ -e "$DCONF_UNDO" ]; then
        log "To put the GNOME settings back that this has changed:"
        log "  sh $(printf '%q' "$DCONF_UNDO")"
    fi
}

# -----------------------------------------------------------------------------
# What a setup script writes and check-setup.sh looks for
# -----------------------------------------------------------------------------
# zsh_plugin_installed NAME - by one of the two files Oh My Zsh knows a plugin
# by.
zsh_plugin_installed() {
    [ -s "$ZSH_CUSTOM_PLUGINS/$1/$1.plugin.zsh" ] || [ -s "$ZSH_CUSTOM_PLUGINS/$1/_$1" ]
}

# missing_alacritty_files - prints what is missing of all that
# setup-03-alacritty.sh installs, a line each. The terminfo is checked through
# infocmp, which finds it wherever tic put it.
missing_alacritty_files() {
    local file
    for file in /usr/local/bin/alacritty \
        /usr/share/pixmaps/Alacritty.svg \
        /usr/local/share/applications/Alacritty.desktop \
        /usr/local/share/man/man1/alacritty.1.gz \
        /usr/local/share/man/man1/alacritty-msg.1.gz \
        /usr/local/share/man/man5/alacritty.5.gz \
        /usr/local/share/man/man5/alacritty-bindings.5.gz \
        /usr/local/share/man/man7/alacritty-escapes.7.gz \
        "$ZSH_COMPLETIONS/_alacritty"; do
        [ -s "$file" ] || printf '%s\n' "$file"
    done
    infocmp alacritty > /dev/null 2>&1 || echo "the terminfo of alacritty"
}

# alacritty_theme_installed - whether the theme that config/alacritty imports
# is there.
alacritty_theme_installed() {
    [ -n "$ALACRITTY_THEME" ] && [ -s "$ALACRITTY_THEME_DIR/$ALACRITTY_THEME" ]
}

# application_installed FILE - whether a program has its desktop entry: in the
# folder of the user, in those of the system, such as /usr/local/share for
# Alacritty, or in the one of Snap, which is on XDG_DATA_DIRS inside a session
# but not over SSH. The dock only gets those that have one.
application_installed() {
    local dir dirs
    IFS=: read -r -a dirs <<< "${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:/var/lib/snapd/desktop"
    for dir in "${dirs[@]}"; do
        [ ! -f "$dir/applications/$1" ] || return 0
    done
    return 1
}

# gnome_ssh_agent - whether SSH uses an agent that keeps the passphrases in the
# keyring of GNOME. There are two, which work the same: the one of gcr, which
# Ubuntu uses, and that of the keyring itself, which Debian starts as well and
# which wins there.
gnome_ssh_agent() {
    [[ "${SSH_AUTH_SOCK:-}" == */gcr/ssh || "${SSH_AUTH_SOCK:-}" == */keyring/ssh ]]
}

# kernel_limit KEY - prints a setting of the kernel. Not with sysctl, which is
# in /usr/sbin: Debian does not have that on the PATH of a user.
kernel_limit() {
    cat "/proc/sys/${1//.//}"
}

# reboot_needed - whether an update asks for a reboot. Packages such as
# gnome-shell leave a file then. On Debian, a new kernel does not, so there it
# also goes by whether a newer one is installed than the one that runs.
reboot_needed() {
    local newest
    if [ -e /run/reboot-required ]; then
        return 0
    elif [ -e /usr/share/update-notifier/notify-reboot-required ]; then
        return 1
    fi
    newest="$(find /boot -maxdepth 1 -name 'vmlinuz-*' -printf '%f\n' 2> /dev/null | sort -V | tail -n 1)"
    [ -n "$newest" ] && [ "${newest#vmlinuz-}" != "$(uname -r)" ]
}

# git_config [OPTION...] KEY - reads a setting from the global configuration,
# with the files that it includes. In /, so that one for a single folder
# (includeIf) does not count.
git_config() {
    git -C / config --global --includes "$@"
}
# git_effective KEY - what Git uses outside of a repository.
git_effective() {
    git -C / config --get "$1"
}
# git_origin KEY - the file that is from.
git_origin() {
    git -C / config --show-origin --get "$1" | sed -n '1s/^file:\([^\t]*\)\t.*/\1/p'
}

# All four keys "git lfs install" writes: one with clean but no smudge or
# process would leave the checkout side of the filter unset.
lfs_registered() {
    local key
    for key in clean smudge process required; do
        [ -n "$(git_config --get "filter.lfs.$key" || true)" ] || return 1
    done
}

# git_attributes - prints the path of the global attributes file. 1 means that
# the key is not set. With anything else, Git may use another file.
git_attributes() {
    local file
    file="$(git_config --type=path --get core.attributesFile)" || [ $? -eq 1 ] || return 1
    printf '%s\n' "${file:-${XDG_CONFIG_HOME:-$HOME/.config}/git/attributes}"
}
# notebook_rule - prints what the global attributes say about the diff of
# notebooks: "ours", "other" for a rule of the user, or "none". The last rule
# counts. "git check-attr" only works in a repository.
notebook_rule() {
    local file rule
    file="$(git_attributes)" || return 1
    rule="$(grep -sE '^[[:space:]]*\*\.ipynb[[:space:]](.*[[:space:]])?[-!]?diff(=|[[:space:]]|$)' "$file" | tail -n 1 || true)"
    if [ -z "$rule" ]; then
        echo none
    elif [[ "$rule" =~ [[:space:]]diff=jupyternotebook([[:space:]]|$) ]]; then
        echo ours
    else
        echo other
    fi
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
    # The callers put this into a condition, where set -e does not count.
    url="$(fetch -I -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest")" || return 1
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

# used_sources FORMAT [OPTION...] - prints the FORMAT of each package source
# that apt uses, whatever file it is in: it is switched on, and its package
# lists have been read. With --no-release-info, also those whose lists have not
# been read yet. The fields are those of "apt-get indextargets".
used_sources() {
    apt-get indextargets "${@:2}" --format "$1" 'Created-By: Packages' | sort -u
}

# apt_source PACKAGE - prints the address and the suite the setup writes for a
# package of APT_SOURCES.
apt_source() {
    local entry urls suite
    for entry in "${APT_SOURCES[@]}"; do
        if [ "${entry%%|*}" = "$1" ]; then
            IFS='|' read -r _ urls suite <<< "$entry"
            printf '%s %s\n' "${urls%% *}" "${suite/<release>/$(release_name)}"
            return
        fi
    done
    echo "lists.sh has no package source for $1." >&2
    return 1
}
# UBUNTU_CODENAME rather than VERSION_CODENAME, which a derivative of Ubuntu
# has a name of its own in.
release_name() (
    # shellcheck disable=SC1091 # read on the target machine
    . /etc/os-release
    printf '%s\n' "${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
)

# missing_sources - prints the packages of APT_SOURCES that are installed, but
# whose source apt does not use, a line each: the package, and the suite the
# source needs where that is the name of the release. A version of the package
# from Ubuntu or Debian itself does not count. http and https are the same
# here.
missing_sources() {
    local entry package urls suite wanted url used found
    # shellcheck disable=SC2016 # apt replaces these
    used="$(used_sources '$(REPO_URI) $(RELEASE)' --no-release-info | sed -e 's|^http:|https:|' -e 's|/* | |')" || return 1
    for entry in "${APT_SOURCES[@]}"; do
        IFS='|' read -r package urls suite <<< "$entry"
        if [ "$(dpkg-query -W -f='${db:Status-Status}' "$package" 2> /dev/null || true)" != "installed" ]; then
            continue
        fi
        wanted="${suite/<release>/$(release_name)}"
        found=0
        for url in $urls; do
            ! grep -qxF -- "$url $wanted" <<< "$used" || found=1
        done
        if [ "$found" = "0" ] && [ "$wanted" = "$suite" ]; then
            printf '%s\n' "$package"
        elif [ "$found" = "0" ]; then
            printf '%s %s\n' "$package" "$wanted"
        fi
    done
}

# source_advice SUITE - what to do about such a package on a system the setup
# is not for, where setup-01-devtools.sh would refuse to run.
source_advice() {
    printf '%s' "switch it on in /etc/apt/sources.list.d by hand${1:+, with the suite $1}"
}

# unknown_fingerprints FILE FINGERPRINTS - prints the keys in a file that are
# not among the FINGERPRINTS. Fails when there is no key in it.
unknown_fingerprints() {
    local prints print
    rm -rf "$TMP_DIR/gnupg"
    mkdir -m 700 "$TMP_DIR/gnupg"
    prints="$(gpg --homedir "$TMP_DIR/gnupg" --batch --show-keys --with-colons "$1" 2> /dev/null |
        awk -F: '$1 == "pub" { primary = 1 } $1 == "fpr" && primary { print $10; primary = 0 }' || true)"
    [ -n "$prints" ] || return 1
    while IFS= read -r print; do
        [[ " $2 " == *" $print "* ]] || printf '%s\n' "$print"
    done <<< "$prints"
}

# Installs the signing key of a package source, or renews it: the name of the
# file, as in APT_KEYS of lists.sh. It may only hold keys that are listed
# there. apt takes armored (.asc) and binary (.gpg) keys alike.
#
# The key that is installed is looked at first: one whose fingerprint has been
# taken off the list is no longer to be trusted, and apt would go on using it.
install_apt_key() {
    local entry name url wanted unknown installed="/etc/apt/keyrings/$1" files
    for entry in "${APT_KEYS[@]}"; do
        IFS='|' read -r name url wanted <<< "$entry"
        [ "$name" != "$1" ] || break
    done
    if [ "$name" != "$1" ]; then
        echo "lists.sh has no key $1." >&2
        return 1
    fi
    need gpg
    # One without any key in it is replaced below.
    if [ -e "$installed" ] && unknown="$(unknown_fingerprints "$installed" "$wanted")" && [ -n "$unknown" ]; then
        echo "The key $installed is no longer trusted: APT_KEYS in lists.sh does not have" >&2
        echo "  ${unknown//$'\n'/$'\n'  }" >&2
        echo "apt goes on using it. This removes it, and the package sources that use it:" >&2
        # Those that are switched off too.
        files="$(grep -lsF -- "$installed" /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list | paste -sd ' ' || true)"
        echo "  sudo rm $installed${files:+ $files}" >&2
        if grep -qsF -- "$installed" /etc/apt/sources.list; then
            echo "Also remove the lines with it from /etc/apt/sources.list." >&2
        fi
        echo "setup-01-devtools.sh --force sets them up again, once lists.sh has the new key" >&2
        echo "of the vendor." >&2
        return 1
    fi
    download "$url" "$TMP_DIR/$name"
    if cmp -s "$TMP_DIR/$name" "$installed"; then
        return
    fi
    if ! unknown="$(unknown_fingerprints "$TMP_DIR/$name" "$wanted")"; then
        echo "$url did not return a key." >&2
        return 1
    fi
    if [ -n "$unknown" ]; then
        echo "$name has a key that is not known here, so it was not installed:" >&2
        echo "  ${unknown//$'\n'/$'\n'  }" >&2
        echo "If the vendor has announced it, add it to APT_KEYS in lists.sh." >&2
        return 1
    fi
    need_root
    sudo install -D -o root -g root -m 644 "$TMP_DIR/$name" "$installed"
    log "  Installed the key $name."
}

# used_apt_keys - prints the files in /etc/apt/keyrings that a source uses.
used_apt_keys() {
    # shellcheck disable=SC2016 # apt replaces it
    used_sources '$(SIGNED_BY)' | tr ',' '\n' | sed -n 's|^/etc/apt/keyrings/||p' | sort -u
}

# Renews the keys that a source uses, and puts back one that is missing. Before
# an apt update: with an outdated key, that fails for the source, and nothing
# else would ever replace it. Chrome's own source has a key that Chrome looks
# after, so the one from here is left alone then.
renew_apt_keys() {
    local entry
    gather "$TMP_DIR/used-keys" "the list of the keys of the package sources" used_apt_keys
    for entry in "${APT_KEYS[@]}"; do
        if grep -qxF -- "${entry%%|*}" "$TMP_DIR/used-keys"; then
            attempt "the key ${entry%%|*} of a package source" install_apt_key "${entry%%|*}"
        fi
    done
}

# untrusted_apt_keys - prints the keys of APT_KEYS that a source uses although
# they are missing, or not the ones of the list. apt keeps the package lists it
# has read from such a source before, and would install from them. A source of
# yours with a key of its own is not looked at.
untrusted_apt_keys() {
    local entry name used unknown
    need gpg || return 1
    used="$(used_apt_keys)" || return 1
    for entry in "${APT_KEYS[@]}"; do
        name="${entry%%|*}"
        if grep -qxF -- "$name" <<< "$used" &&
            { ! unknown="$(unknown_fingerprints "/etc/apt/keyrings/$name" "${entry##*|}")" || [ -n "$unknown" ]; }; then
            printf '%s\n' "$name"
        fi
    done
}

# completion_command NAME - prints the command with which a tool of COMPLETIONS
# prints its completions. Fails for any other.
completion_command() {
    local entry name arguments
    for entry in "${COMPLETIONS[@]}"; do
        IFS='|' read -r name arguments _ <<< "$entry"
        if [ "$name" = "$1" ]; then
            printf '%s %s\n' "$name" "$arguments"
            return
        fi
    done
    return 1
}
has_completion() {
    completion_command "$1" > /dev/null
}

# wanted_completions - prints the tools whose completions have to be there, a
# line each: those of COMPLETIONS, without one that was taken off GITHUB_TOOLS.
wanted_completions() {
    local entry name from
    for entry in "${COMPLETIONS[@]}"; do
        IFS='|' read -r name _ from <<< "$entry"
        if [ "$from" != "GITHUB_TOOLS" ] || listed "$name" "${GITHUB_TOOLS[@]}"; then
            printf '%s\n' "$name"
        fi
    done
}

# write_completion NAME - writes the completions of a tool for Zsh with the
# tool's own command, see COMPLETIONS in lists.sh. Written again after each
# update, so that they fit the version. When the command fails, the old file
# stays.
write_completion() {
    local name="$1" line command
    if ! line="$(completion_command "$name")"; then
        echo "COMPLETIONS in lists.sh does not have $name." >&2
        return 1
    fi
    read -r -a command <<< "$line"
    if [ ! -e "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]; then
        # Not written anyway, because the installer of Oh My Zsh would take the
        # directory for an installation.
        if [ -e "$STATE_DIR/setup-00-packages.done" ]; then
            failed "the completion of $name, because Oh My Zsh is missing - $(setup_command setup-00-packages --force)"
        else
            left_out "the completion of $name, because Oh My Zsh is not installed yet"
        fi
        return
    fi
    if "${command[@]}" > "$TMP_DIR/completion" && [ -s "$TMP_DIR/completion" ]; then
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
    local file dir
    mkdir -p "$SHELL_CONFIG"
    for file in "$SETUP_DIR"/config/shell/*.{sh,zsh}; do
        install -m 644 "$file" "$SHELL_CONFIG/${file##*/}"
    done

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

    need "$HOME/.zshrc"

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

# version_option NAME - prints the argument with which a tool names its
# version. The gitleaks of both systems rejects --version, and its "gitleaks
# version" only prints a placeholder of the build instead of a number.
version_option() {
    case "$1" in
        gitleaks | ovhcloud) echo version ;;
        *) echo --version ;;
    esac
}

# Installs the latest release of one of the tools below into /usr/local/bin, or
# moves the one there to it. Called with the tool's name. Every one of them is
# a single binary, on its own or in an archive, that neither apt nor the tool
# itself keeps current. %s in the file name stands for the version, and in the
# tag, which is v%s for most of them.
#
# Only the program with the tool's name is taken out of an archive. The one of
# ast-grep also has its short form sg, the name of a command of the system.
#
# A tool that is current is left alone, so a run with nothing to do downloads
# nothing. The installed version is the first number with a dot in what the
# tool prints about it, which holds for all of them: lazygit names Git's
# version too, but after its own. One that is missing or does not start has
# none and is installed again. Asked by the full path, because another copy,
# such as an older one from the archive, may come first on PATH or be the only
# one.
install_github_tool() {
    local name="$1" target="/usr/local/bin/$1" repo asset tag="v%s" latest installed option
    case "$name" in
        lazygit) repo=jesseduffield/lazygit asset=lazygit_%s_linux_x86_64.tar.gz ;;
        lazydocker) repo=jesseduffield/lazydocker asset=lazydocker_%s_Linux_x86_64.tar.gz ;;
        dive) repo=wagoodman/dive asset=dive_%s_linux_amd64.tar.gz ;;
        yq) repo=mikefarah/yq asset=yq_linux_amd64 ;;
        tree-sitter) repo=tree-sitter/tree-sitter asset=tree-sitter-linux-x64.gz ;;
        hadolint) repo=hadolint/hadolint asset=hadolint-linux-x86_64 ;;
        sqlcmd) repo=microsoft/go-sqlcmd asset=sqlcmd-linux-amd64.tar.bz2 ;;
        ast-grep) repo=ast-grep/ast-grep asset=app-x86_64-unknown-linux-gnu.zip tag=%s ;;
        ovhcloud) repo=ovh/ovhcloud-cli asset=ovhcloud-cli_Linux_x86_64.tar.gz ;;
        runpodctl) repo=runpod/runpodctl asset=runpodctl-linux-amd64.tar.gz ;;
        *)
            echo "install_github_tool does not know $name." >&2
            return 1
            ;;
    esac
    option="$(version_option "$name")"
    latest="$(github_latest "$repo")"
    installed="$("$target" "$option" 2> /dev/null | grep -Eo '[0-9]+(\.[0-9]+)+' | sed -n 1p || true)"
    if [ "$installed" = "$latest" ]; then
        log "$name $installed is up to date."
        return
    fi

    log "Installing $name $latest (installed: ${installed:-none})..."
    asset="${asset//%s/$latest}"
    need_root
    github_download "$repo" "${tag//%s/$latest}" "$asset" "$TMP_DIR/$asset"
    mkdir -p "$TMP_DIR/github-tool"
    case "$asset" in
        *.tar.*) tar -C "$TMP_DIR/github-tool" -xf "$TMP_DIR/$asset" "$name" ;;
        *.zip)
            need unzip
            unzip -q "$TMP_DIR/$asset" "$name" -d "$TMP_DIR/github-tool"
            ;;
        *.gz) gunzip -c "$TMP_DIR/$asset" > "$TMP_DIR/github-tool/$name" ;;
        *) cp "$TMP_DIR/$asset" "$TMP_DIR/github-tool/$name" ;;
    esac
    sudo install -m 0755 "$TMP_DIR/github-tool/$name" "$target"
    rm -rf "$TMP_DIR/github-tool" "${TMP_DIR:?}/$asset"
    # Ends the caller when the new one does not start.
    "$target" "$option" > /dev/null
}

# copy_state COPY FILE - prints what became of the COPY that a setup script has
# made of a FILE of this folder: "current", "old" for an earlier version that
# nobody has changed, "changed" or "missing". Unchanged is what Git has in its
# history as a version of the file. Without that history, as in a shallow
# clone, an old one counts as changed, and so stays as it is.
copy_state() {
    local copy="$1" file="$2" version versions
    if [ ! -e "$copy" ]; then
        echo missing
    elif cmp -s "$SETUP_DIR/$file" "$copy"; then
        echo current
    elif version="$(git hash-object --no-filters -- "$copy" 2> /dev/null)" &&
        versions="$(git -C "$SETUP_DIR" rev-list --all --objects -- "$file" 2> /dev/null)" &&
        grep -q "^$version " <<< "$versions"; then
        echo old
    else
        echo changed
    fi
}

# The copy setup-04-lazyvim.sh has made.
languages_state() {
    copy_state "${XDG_CONFIG_HOME:-$HOME/.config}/nvim/lua/plugins/languages.lua" \
        config/nvim/languages.lua
}

# The copy setup-agents.sh has made of the status line of Claude Code.
CLAUDE_STATUS_LINE="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/statusline-command.sh"
status_line_state() {
    copy_state "$CLAUDE_STATUS_LINE" config/claude/statusline-command.sh
}

# The same for the rule that has Codex ask before simple Docker commands.
CODEX_RULES="${CODEX_HOME:-$HOME/.codex}/rules/dev-workstation.rules"
codex_rules_state() {
    copy_state "$CODEX_RULES" config/codex/dev-workstation.rules
}

# codex_docker_decision COMMAND... - prints what the rules of Codex say about a
# command: allow, prompt or forbidden, or nothing when none is about it.
codex_docker_decision() {
    local file rules=()
    for file in "${CODEX_RULES%/*}"/*.rules; do
        [ ! -f "$file" ] || rules+=(--rules "$file")
    done
    [ ${#rules[@]} -gt 0 ] || return 0
    codex execpolicy check "${rules[@]}" -- "$@" 2> /dev/null | jq -r '.decision // empty'
}

# Prints the version of the installed Neovim, or nothing.
NVIM_PREFIX="/opt/nvim-linux-x86_64"
neovim_version() {
    "$NVIM_PREFIX/bin/nvim" --version 2> /dev/null | sed -n '1s/^NVIM v//p' || true
}

# Installs the latest Neovim release into /opt, or moves the one there to it.
# The version in the archive goes stale long before the next release. The
# new one is unpacked next to the old one and started once before it takes its
# place, so that a failure leaves the old one.
#
# The names .new and .old are fixed, unlike those of clone_into: only Neovim is
# in this place, and with a name from mktemp, each interrupted run would leave
# hundreds of megabytes that nothing removes.
#
# With UPDATE_NEOVIM=0, one that works stays as it is. After a yes, it is the
# version that offer named, even if another has come out since.
#
# It is linked into ~/.local/bin, next to uv, claude, herdr and the rest: one
# directory to put on PATH for whatever wants these - a shell, a hook, cron, an
# editor's settings.
install_neovim() {
    local latest="" installed archive=nvim-linux-x86_64.tar.gz link="$HOME/.local/bin/nvim"
    if ! check_link "$link" "$NVIM_PREFIX" Neovim; then
        failed "Neovim, because $link is another one"
        return
    fi
    installed="$(neovim_version)"
    if [ "${UPDATE_NEOVIM:-}" != "0" ] || [ -z "$installed" ]; then
        latest="${NEWER_NEOVIM:-}"
        [ -n "$latest" ] || latest="$(github_latest neovim/neovim)"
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
    ln -sfn "$NVIM_PREFIX/bin/nvim" "$link"
}

# Installs the fonts of NERD_FONTS in lists.sh, or moves them to a newer
# release. In the folder of each font, .files lists the files it has to have,
# and .release names the release, which the font files do not say. .release is
# written last, so a font without it is not complete.
#
# With UPDATE_FONTS=1, they are moved to the release that offer named, even if
# another has come out since. Otherwise a font stays at its release, and is
# only installed again when it is not complete.
FONTS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"

# font_state NAME - prints "complete", "missing", or one of these:
# - broken: files are missing, or the installation did not finish
# - foreign: not from the setup
font_state() {
    local dir="$FONTS_DIR/$1" file
    if [ ! -d "$dir" ]; then
        echo missing
    elif [ ! -s "$dir/.files" ]; then
        echo foreign
    else
        while IFS= read -r file; do
            if [ ! -s "$dir/$file" ]; then
                echo broken
                return
            fi
        done < "$dir/.files"
        [ -s "$dir/.release" ] && echo complete || echo broken
    fi
}

# nerd_fonts_version prints the oldest release of the fonts that are there, and
# nothing when there is none.
nerd_fonts_version() {
    local entry dir
    for entry in "${NERD_FONTS[@]}"; do
        IFS='|' read -r _ dir _ <<< "$entry"
        cat "$FONTS_DIR/$dir/.release" 2> /dev/null || true
    done | sort -V | sed -n 1p
}

# Puts the new font from TMP_DIR into place. It is copied to the file system of
# the fonts first, outside of their folder, because programs find fonts in all
# folders in there. The old font is only removed once the new one has taken its
# place. A subshell, whose trap puts it back otherwise.
swap_font() (
    dir="$1"
    stage="$(mktemp -d "$(dirname "$FONTS_DIR")/.fonts.dev-workstation.XXXXXX")"
    trap '{ [ ! -d "$stage/old" ] || [ -e "$dir" ] || mv -T "$stage/old" "$dir"; } && rm -rf "$stage"' EXIT
    trap 'exit 130' INT
    cp -r "$TMP_DIR/font" "$stage/new"
    if [ -e "$dir" ]; then
        mv -T "$dir" "$stage/old"
    fi
    mv -T "$stage/new" "$dir"
)
install_nerd_font() {
    local archive="$1" dir="$FONTS_DIR/$2" files="$3" state installed release
    state="$(font_state "$2")"
    installed="$(cat "$dir/.release" 2> /dev/null || true)"
    release="$installed"
    if [ "${UPDATE_FONTS:-}" = "1" ] || [ -z "$installed" ]; then
        release="${NEWER_FONTS:-}"
        [ -n "$release" ] || release="$(github_latest ryanoasis/nerd-fonts)"
    fi
    if [ "$state" = "complete" ] && dpkg --compare-versions "$installed" ge "$release"; then
        log "$2 stays at $installed."
        return
    fi
    log "Installing $2 $release..."
    github_download ryanoasis/nerd-fonts "v$release" "$archive" "$TMP_DIR/$archive"
    place_font "$2" "$TMP_DIR/$archive" "$files" "$release"
}

# place_font NAME ARCHIVE FILES RELEASE - installs the files from an archive as
# the font NAME, and deletes the archive.
place_font() {
    local dir="$FONTS_DIR/$1" archive="$2" files="$3" release="$4" state
    state="$(font_state "$1")"
    need unzip
    rm -rf "$TMP_DIR/font"
    unzip -oqj "$archive" "$files" -d "$TMP_DIR/font"
    (cd "$TMP_DIR/font" && find . -type f -printf '%P\n') > "$TMP_DIR/font-files"
    mv "$TMP_DIR/font-files" "$TMP_DIR/font/.files"
    mkdir -p "$FONTS_DIR"
    if [ "$state" = "foreign" ]; then
        move_aside "$dir" "$(dirname "$FONTS_DIR")"
    fi
    swap_font "$dir"
    # The archive has over 100 MB, and a reboot skips the cleanup at the end.
    rm -rf "$archive" "$TMP_DIR/font"
    fc-cache -f "$FONTS_DIR" > /dev/null
    replace_file "$dir/.release" <<< "$release"
}

# font_outdated NAME - whether a font is there in an older release than the one
# offer has found.
font_outdated() {
    [ -s "$FONTS_DIR/$1/.release" ] && [ -n "${NEWER_FONTS:-}" ] &&
        dpkg --compare-versions "$(cat "$FONTS_DIR/$1/.release")" lt "$NEWER_FONTS"
}

# install_nerd_fonts all|outdated
install_nerd_fonts() {
    local entry archive dir files
    for entry in "${NERD_FONTS[@]}"; do
        IFS='|' read -r archive dir files <<< "$entry"
        if [ "$1" = "all" ] || font_outdated "$dir"; then
            attempt "the font $dir" install_nerd_font "$archive" "$dir" "$files"
        fi
    done
}

# Installs the fonts of SYSTEM_FONTS, whose version is in the list. One that
# has another version is replaced without a question, because they are small
# and only change with the list.
install_system_fonts() {
    local entry name release url sum files
    for entry in "${SYSTEM_FONTS[@]}"; do
        IFS='|' read -r name release url sum files <<< "$entry"
        attempt "the font $name" install_system_font "$name" "$release" "$url" "$sum" "$files"
    done
}
install_system_font() {
    local name="$1" release="$2" archive="$TMP_DIR/$1.zip"
    if [ "$(font_state "$name")" = "complete" ] && [ "$(cat "$FONTS_DIR/$name/.release")" = "$release" ]; then
        log "$name stays at $release."
        return
    fi
    log "Installing $name $release..."
    download "$3" "$archive"
    verify_checksum "$archive" "$4"
    place_font "$name" "$archive" "$5" "$release"
}

# Selects nvm's default Node.js, which has the global packages: sourcing nvm.sh
# alone keeps the version that is active in the terminal. Without a default it
# fails, and need_node then ends every part that uses npm or npx. They must not
# fall back to the npm of a project.
#
# A default can also be the Node.js of the system, with "nvm alias default
# system". That one is not in a folder of nvm, which unsets NVM_BIN then, and
# it does not have the global packages either.
NODE_READY=""
load_node() {
    NODE_READY=""
    if [ ! -s "$NVM_DIR/nvm.sh" ]; then
        echo "nvm is not installed - setup-01-devtools.sh installs it." >&2
        return 1
    fi
    # shellcheck disable=SC1091 # created by install_nvm
    \. "$NVM_DIR/nvm.sh" --no-use
    if ! nvm use default > /dev/null 2>&1 || [ -z "${NVM_BIN:-}" ] ||
        [ ! -x "$NVM_BIN/node" ] || [ ! -x "$NVM_BIN/npm" ] || [ ! -x "$NVM_BIN/npx" ]; then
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
        echo "The default Node.js version is missing. setup-01-devtools.sh sets it." >&2
        printf 'the default Node.js version of setup-01-devtools.sh' > "$TMP_DIR/missing"
        return 1
    fi
}

# Installs Codex with the installer of OpenAI, or moves the one there to the
# latest version, which is the same command. The installer comes from the
# latest release on GitHub, where it has a checksum; the one at chatgpt.com,
# which OpenAI names, is the same file without one. It compares the download
# with a SHA-256 of OpenAI, and only replaces the old version after that. It
# keeps the versions under packages/standalone and links to one of them.
#
# It replaces whatever is in the place of its link, so something else there is
# left alone and counts as a failure.
#
# PATH is a short one, because the installer must not see a Codex from npm. It
# would leave that one first on PATH, and add a line to ~/.zshrc against it.
# Without CODEX_NON_INTERACTIVE, it asks in a terminal whether to start Codex.
install_codex() {
    local root="${CODEX_HOME:-$HOME/.codex}/packages/standalone" link="$HOME/.local/bin/codex"
    local tag
    if ! check_link "$link" "$root" Codex; then
        failed "Codex, because $link is not from its installer"
        return
    fi
    # Such as rust-v0.180.0: github_latest only takes off a "v" at the start.
    tag="$(github_latest openai/codex)"
    github_download openai/codex "$tag" install.sh "$TMP_DIR/codex-install.sh"
    PATH="$HOME/.local/bin:/usr/bin:/bin" CODEX_NON_INTERACTIVE=1 CODEX_INSTALL_DIR="$HOME/.local/bin" \
        sh "$TMP_DIR/codex-install.sh"
    # Without Node.js on PATH. Ends the caller when it does not start.
    env PATH=/usr/bin:/bin "$link" --version
}

# Installs the latest nvm release into NVM_DIR, or moves the one there to it;
# the caller sources nvm.sh afterwards. This is what nvm's own installer does,
# a checkout of the tag, but with its signature checked before, and without
# throwing away what somebody has changed in the folder.
install_nvm() {
    local version url=https://github.com/nvm-sh/nvm.git changes
    version="$(github_latest nvm-sh/nvm)"
    need git
    if [ ! -e "$NVM_DIR" ] || { [ -d "$NVM_DIR" ] && [ -z "$(ls -A "$NVM_DIR")" ]; }; then
        log "Installing nvm $version..."
        SIGNED_TAG="v$version ljharb" clone_into "$NVM_DIR" "$url" --quiet \
            -c advice.detachedHead=false --depth 1 --branch "v$version"
        return
    fi
    if [ ! -e "$NVM_DIR/.git" ] || ! git -C "$NVM_DIR" rev-parse --verify --quiet HEAD > /dev/null; then
        echo "$NVM_DIR is not a complete clone of nvm, so nothing is installed into it." >&2
        echo "If an earlier run was cut off there, delete the folder. Otherwise move it to" >&2
        echo "another place. Then run this again." >&2
        return 1
    fi
    if [ -s "$NVM_DIR/nvm.sh" ] && [ "$(git -C "$NVM_DIR" describe --tags --exact-match 2> /dev/null)" = "v$version" ]; then
        log "nvm $version is up to date."
        return
    fi
    changes="$(git -C "$NVM_DIR" status --porcelain --untracked-files=no)"
    if [ -n "$changes" ]; then
        echo "$NVM_DIR has changes, which the new version would replace:" >&2
        echo "$changes" >&2
        echo "Undo them with \"git -C $NVM_DIR checkout .\", or save them elsewhere first." >&2
        return 1
    fi
    log "Installing nvm $version..."
    git -C "$NVM_DIR" fetch --quiet --force --depth 1 "$url" "refs/tags/v$version:refs/tags/v$version"
    verify_tag "$NVM_DIR" "v$version" ljharb
    # Git refuses this when a file of the user is in the way.
    git -C "$NVM_DIR" -c advice.detachedHead=false checkout --quiet --no-overwrite-ignore "refs/tags/v$version"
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
# next run and never be retried. "nvm alias default 26" sets a floating one, so
# it is pinned to what it resolves to before the install - a no-op where it is
# exact already.
#
# The superseded version is NOT removed. Every open terminal has its bin
# directory on PATH - nvm puts the exact version there - and so has all that
# the desktop starts until the next login. Deleting it would leave node, npm
# and the global tools failing there, those of the commit hooks of an editor
# for example. The command to remove it is printed instead.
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
        log "Programs that are running still use the old version, and what the desktop"
        log "starts does until the next login. Log out and in once, then remove it with:"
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

# nuget_latest PACKAGE - prints the newest version of a package on nuget.org
# that is neither a preview nor withdrawn ("not listed"). The index has the
# versions in ascending order, split into pages. Those of a larger package have
# to be read one by one.
nuget_latest() {
    local index page version="" pages i
    index="$(fetch_text "https://api.nuget.org/v3/registration5-semver1/$1/index.json")" || return 1
    pages="$(jq '.items | length' <<< "$index")" || return 1
    for ((i = pages - 1; i >= 0; i--)); do
        page="$(jq --argjson i "$i" '.items[$i]' <<< "$index")" || return 1
        if [ "$(jq 'has("items")' <<< "$page")" != "true" ]; then
            page="$(fetch_text "$(jq -r '."@id"' <<< "$page")")" || return 1
        fi
        version="$(jq -r '[.items[].catalogEntry | select(.listed != false) | .version |
            select(contains("-") | not)] | last // empty' <<< "$page")" || return 1
        if [ -n "$version" ]; then
            printf '%s\n' "$version"
            return
        fi
    done
    echo "nuget.org names no version of $1." >&2
    return 1
}

# Installs the latest csharp-ls, or moves the one there to it. "dotnet tool"
# would take a package that somebody has changed, so it is downloaded here and
# its signature checked first. --source has it take the package from that
# folder and from nowhere else.
install_csharp_ls() {
    local version installed dir="$TMP_DIR/nuget"
    need dotnet jq
    version="$(nuget_latest csharp-ls)"
    installed="$(dotnet tool list --global | awk '$1 == "csharp-ls" { print $2 }')"
    if [ "$installed" = "$version" ] && csharp-ls --version > /dev/null 2>&1; then
        log "csharp-ls $version is up to date."
        return
    fi
    log "Installing csharp-ls $version (installed: ${installed:-none})..."
    rm -rf "$dir"
    mkdir "$dir"
    download "https://api.nuget.org/v3-flatcontainer/csharp-ls/$version/csharp-ls.$version.nupkg" \
        "$dir/csharp-ls.$version.nupkg"
    if ! dotnet nuget verify "$dir/csharp-ls.$version.nupkg"; then
        echo "csharp-ls $version has no valid signature, so it is not installed." >&2
        return 1
    fi
    if [ "$installed" = "$version" ]; then
        # There, but it does not start. An update to the same version would
        # leave it as it is.
        dotnet tool uninstall --global csharp-ls
    fi
    dotnet tool update --global csharp-ls --version "$version" --source "$dir"
    rm -rf "$dir"
}

# dotnet_releases - prints the versions of .NET that Microsoft supports, the
# newest first, a line each: the major version, its latest SDK and the address
# of the list with the downloads. Previews do not count.
dotnet_releases() {
    local index releases
    index="$(fetch_text https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json)" || return 1
    releases="$(jq -r '
        [."releases-index"[] | select(."support-phase" == "active" or ."support-phase" == "maintenance")]
            | sort_by(."channel-version" | tonumber) | reverse[]
            | "\(."channel-version" | split(".")[0]) \(."latest-sdk") \(."releases.json")"' <<< "$index")" || return 1
    if [[ ! "$releases" =~ ^[0-9]+\ [0-9]+\.[^\ ]+\ https:// ]]; then
        echo "Could not read the current .NET version from Microsoft's release index." >&2
        return 1
    fi
    printf '%s\n' "$releases"
}

# Installs the newest SDK of the latest .NET release into ~/.dotnet; a version
# already there and working is a no-op. Which one that is, the address and the
# checksum are read from Microsoft's index, so a new .NET is picked up without
# an edit here.
#
# One version is enough: projects are built in containers with the SDK they
# need. This one is for csharp-ls, the C# language server, which moves to a
# new .NET early (it needs the 11 SDK from 0.29 on) and also loads projects
# for older ones. An older version that is there stays, and update-all.sh
# updates it.
install_dotnet() {
    local releases version url
    releases="$(dotnet_releases)"
    read -r _ version url <<< "$releases"
    install_dotnet_version "$version" "$url"
}

# install_dotnet_version VERSION ADDRESS [older] - installs one SDK, with its
# runtime, from the list at that address, see dotnet_releases. This is what
# Microsoft's dotnet-install.sh does, except that it does not compare the
# checksum. With "older", for a major version before the latest, the files in
# ~/.dotnet itself stay: the program dotnet starts every older version, but
# none that is newer than itself.
#
# Unpacked straight into ~/.dotnet, an interrupted run would leave a broken SDK
# that nothing repairs, and update-all.sh would remove the working one before
# it. So it goes into a directory of its own, and is moved in only after a
# check, the SDK itself last: once that is there, everything it needs is too.
#
# That directory has a fixed name, unlike the copies of clone_into: only .NET
# is in ~/.dotnet, and with a name from mktemp, each interrupted run would
# leave hundreds of megabytes that nothing removes.
install_dotnet_version() {
    local version="$1" url="$2" root="$HOME/.dotnet" stage="$HOME/.dotnet/.new-sdk" checksum parts=()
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
    if [ "${3:-}" = "older" ]; then
        parts=(-type d)
    fi
    # Not over the files in place: a running dotnet could not be written to.
    find "$stage" -mindepth 1 -maxdepth 1 "${parts[@]}" ! -name complete-sdk \
        -exec cp -a --remove-destination -t "$root" {} +
    mv "$stage/complete-sdk" "$root/sdk/$version"
    rm -rf "$stage"
}

# Installs the latest Orca ADE release, or upgrades to it, from the .deb of its
# GitHub releases. Newer versions of that package also set up an apt source,
# orca-ide.sources, with a key of their own, so that "apt upgrade" updates Orca
# as well. This stays for the first installation, and for older versions that
# have no such source.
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

# Prints the newest version of the AWS CLI. Its repository has no releases,
# only tags, which previews and version 1 have as well.
aws_latest() {
    local tags version
    need git
    tags="$(git ls-remote --tags --refs https://github.com/aws/aws-cli.git 'refs/tags/2.*')" || return 1
    version="$(sed -nE 's|.*refs/tags/(2\.[0-9]+\.[0-9]+)$|\1|p' <<< "$tags" | sort -V | tail -1)"
    if [ -z "$version" ]; then
        echo "Could not find the latest version of the AWS CLI." >&2
        return 1
    fi
    printf '%s\n' "$version"
}

# Installs the latest AWS CLI, or moves the one there to it, with the installer
# of AWS. The packages of Ubuntu and Debian are too old for it: a new service
# needs a new version.
#
# The archive is signed. The key is in config/keys, copied from the guide of
# AWS, "Installing or updating to the latest version of the AWS CLI". Its
# fingerprint is FB5D B77F D5C1 18B8 0511 ADA8 A631 0ACC 4672 475C. It expires
# in July 2027, but a signature by it counts after that too, so the file only
# has to change when AWS takes another key.
#
# The installer puts each version into a folder of its own, with about 300 MB,
# and never deletes one. The one from before is kept, because an "aws" that is
# still running needs its files.
install_aws_cli() {
    local root=/usr/local/aws-cli target=/usr/local/bin/aws dir="$TMP_DIR/aws-cli"
    local latest installed url result
    need gpg unzip
    latest="$(aws_latest)"
    installed="$("$target" --version 2> /dev/null | sed -nE 's|^aws-cli/([0-9.]+) .*|\1|p' || true)"
    if [ "$installed" = "$latest" ]; then
        log "The AWS CLI $installed is up to date."
        return
    fi

    log "Installing the AWS CLI $latest (installed: ${installed:-none})..."
    need_root
    rm -rf "$dir"
    mkdir -m 700 "$dir" "$dir/keys"
    url="https://awscli.amazonaws.com/awscli-exe-linux-x86_64-$latest.zip"
    download "$url" "$dir/aws.zip"
    download "$url.sig" "$dir/aws.zip.sig"
    gpg --homedir "$dir/keys" --batch --quiet --import "$SETUP_DIR/config/keys/aws-cli.asc"
    result="$(gpg --homedir "$dir/keys" --batch --status-fd 1 \
        --verify "$dir/aws.zip.sig" "$dir/aws.zip" 2> /dev/null || true)"
    if ! grep -q '^\[GNUPG:\] VALIDSIG ' <<< "$result"; then
        rm -rf "$dir"
        echo "The AWS CLI $latest has no valid signature by AWS, so it is not installed." >&2
        return 1
    fi
    log "  The signature of the AWS CLI is valid."
    unzip -q "$dir/aws.zip" -d "$dir"
    # Left over from a run that was cut off, or broken. The installer would
    # take it for a complete one.
    sudo rm -rf "${root:?}/v2/$latest"
    sudo "$dir/aws/install" --install-dir "$root" --bin-dir "${target%/*}" --update
    rm -rf "$dir"
    # Ends the caller when the new one does not start.
    "$target" --version
    sudo find "$root/v2" -mindepth 1 -maxdepth 1 -type d \
        ! -name "$latest" ! -name "$installed" -exec rm -rf {} +
}

# Installs an extension of the Azure CLI, or updates the one that is there. It
# goes into ~/.azure/cliextensions, so it needs no root, and apt does not know
# it.
install_az_extension() {
    need az
    az extension add --upgrade --yes --name "$1"
}

# What setup_begin and run-setup.sh start with. The only argument is
# -f/--force; anything else stops the script with a usage line, so a typo
# cannot be taken for a plain run. A script's own FORCE=1 counts the same as
# the flag.
setup_arguments() {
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
    # upgrade to a newer release, and has the scripts for them do it.
    if [ "$CALLER" != "update-all" ]; then
        refuse_other_system
    fi
}

# Call at the top of a numbered script with the script's arguments.
setup_begin() {
    setup_arguments "$@"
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
# default on both systems, it cannot be restarted on its own. This is the last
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
