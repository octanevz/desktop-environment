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
share_lock

for script in "$SETUP_DIR"/setup-0[2-6]-*.sh; do
    status=0
    # setup-06-configs.sh leaves the log-out to this script.
    NO_LOGOUT=1 "$script" || status=$?
    # 130 is Ctrl+C, which is meant for all of them.
    if [ "$status" -eq 130 ]; then
        exit 130
    elif [ "$status" -ne 0 ]; then
        echo >&2
        error "$(basename "$script") did not complete, so the scripts after it were not started."
        echo "To continue there, run this instead; those that have completed are skipped:" >&2
        echo "  $SETUP_DIR/$SETUP_NAME.sh" >&2
        exit 1
    fi
done
offer_logout
