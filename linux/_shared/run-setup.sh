#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Runs the scripts 02 to 06, one after the other
# - Stops when one fails, because the ones after it may need it
# - Logs out at the end, on Enter
#
# 00 and 01 are not among them, because each ends with a reboot, and neither
# are the scripts with logins. A script that has completed is passed at once,
# so running this again continues with the one that failed.
#
# With --force (or FORCE=1), all of them run again. That replaces the Neovim
# configuration with its plugins, the settings of the GNOME extensions, the
# configuration of Alacritty, herdr and lazygit, the GNOME settings and the
# dock, each after saving the old state. When it is interrupted, it prints the
# commands to go on with: --force once more would replace all of it again.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

for arg in "$@"; do
    case "$arg" in
        -f | --force) FORCE=1 ;;
        *)
            echo "Unknown argument: $arg" >&2
            echo "Usage: $0 [--force]" >&2
            exit 1
            ;;
    esac
done
# For the scripts below.
export FORCE="${FORCE:-0}"
# For the command that starts this again.
# shellcheck disable=SC2034 # own_command in common.sh reads it
RETRY_FORCED="$FORCE"

refuse_sudo
if [ "$FORCE" = "1" ]; then
    refuse_git_variables --force
else
    refuse_git_variables
fi
refuse_other_system

# Exactly one for each number: a copy that somebody keeps next to a changed
# script would run as well.
SCRIPTS=()
for number in 02 03 04 05 06; do
    FOUND=()
    for script in "$SETUP_DIR/setup-$number-"*.sh; do
        [ ! -e "$script" ] || FOUND+=("$script")
    done
    if [ ${#FOUND[@]} -ne 1 ]; then
        echo "There has to be one script setup-$number-*.sh in $SETUP_DIR, not ${#FOUND[@]}." >&2
        [ ${#FOUND[@]} -eq 0 ] || printf '  %s\n' "${FOUND[@]}" >&2
        echo "Nothing was started." >&2
        exit 1
    elif [ ! -x "${FOUND[0]}" ]; then
        echo "${FOUND[0]} is not executable. Nothing was started." >&2
        exit 1
    fi
    SCRIPTS+=("${FOUND[0]}")
done

# say_rest NUMBER - after the script with this index has not completed. Its
# own command is printed above.
say_rest() {
    local script next=""
    if [ "$FORCE" != "1" ]; then
        echo "Run the command above first, then this for the rest:" >&2
        echo "  $(run_again "$SETUP_NAME")" >&2
    elif [ "$(($1 + 1))" -lt "${#SCRIPTS[@]}" ]; then
        # Not all of them again: that would replace the configuration of Neovim
        # once more. Without --force, those that have completed before would do
        # nothing.
        for script in "${SCRIPTS[@]:$1+1}"; do
            next+="${next:+ && }$(run_again "$(basename "$script" .sh)" --force)"
        done
        echo "Run the command above first, then this for the rest:" >&2
        echo "  $next" >&2
    fi
}

# Bash runs this once the script that Ctrl+C has ended as well is gone.
CURRENT=""
interrupted() {
    if [ -n "$CURRENT" ]; then
        say_rest "$CURRENT"
    fi
    exit 130
}
trap interrupted INT

# pending NUMBER... - whether one of these scripts still has something to do.
pending() {
    local number script
    for number in "$@"; do
        for script in "$SETUP_DIR/setup-$number-"*.sh; do
            if setup_pending "$(basename "$script" .sh)"; then
                return 0
            fi
        done
    done
    return 1
}

# What the last scripts need is asked for before the first one starts, which
# downloads for a while. In one log, because sudo asks for the password again
# in every terminal, and a log is one.
if pending 05 06; then
    need_desktop
fi
log_run "$@"
if [ "$FORCE" = "1" ]; then
    log "Running the scripts 02 to 06 again. This replaces, after saving the old state:"
    log "- the Neovim configuration with its plugins"
    log "- the settings of the GNOME extensions"
    log "- the configuration of Alacritty, herdr and lazygit, the file picker of herdr,"
    log "  the GNOME settings and the dock, and on Debian the entry \"Open in Terminal\""
    log "- the default terminal and browser, which are Alacritty and Chrome again"
fi
take_lock
if pending 03; then
    offer_alacritty
    # The answer and the version it is about, for the script.
    export UPDATE_ALACRITTY="${UPDATE_ALACRITTY:-}" ALACRITTY_VERSION="${ALACRITTY_VERSION:-}"
    sudo_keepalive
fi

for i in "${!SCRIPTS[@]}"; do
    script="${SCRIPTS[i]}"
    status=0
    CURRENT="$i"
    # setup-06-configs.sh leaves the log-out to this script. This one keeps the
    # lock for all of them.
    DEV_WORKSTATION_CALLER=run-setup NO_LOGOUT=1 without_lock "$script" || status=$?
    # 130 is Ctrl+C, which is meant for all of them.
    if [ "$status" -eq 130 ]; then
        interrupted
    elif [ "$status" -ne 0 ]; then
        echo >&2
        error "$(basename "$script") did not complete, so the scripts after it were not started."
        say_rest "$i"
        exit 1
    fi
done
CURRENT=""
offer_logout
