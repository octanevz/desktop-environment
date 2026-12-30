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
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
trap 'exit 130' INT

SCRIPTS=()
for script in "$SETUP_DIR"/setup-0[2-6]-*.sh; do
    SCRIPTS+=("$script")
done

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
share_lock
if pending 03; then
    sudo_keepalive
fi

for i in "${!SCRIPTS[@]}"; do
    script="${SCRIPTS[i]}"
    status=0
    # setup-06-configs.sh leaves the log-out to this script.
    NO_LOGOUT=1 "$script" || status=$?
    # 130 is Ctrl+C, which is meant for all of them.
    if [ "$status" -eq 130 ]; then
        exit 130
    elif [ "$status" -ne 0 ]; then
        echo >&2
        error "$(basename "$script") did not complete, so the scripts after it were not started."
        if [ "${FORCE:-0}" != "1" ]; then
            echo "Run the command above first, then this for the rest:" >&2
            echo "  $(run_again "$SETUP_NAME")" >&2
        elif [ "$((i + 1))" -lt "${#SCRIPTS[@]}" ]; then
            # Not all of them again: that would replace the configuration of
            # Neovim once more. Without --force, those that have completed
            # before would do nothing.
            next=""
            for script in "${SCRIPTS[@]:i+1}"; do
                next+="${next:+ && }$(run_again "$(basename "$script" .sh)" --force)"
            done
            echo "Run the command above first, then this for the rest:" >&2
            echo "  $next" >&2
        fi
        exit 1
    fi
done
offer_logout
