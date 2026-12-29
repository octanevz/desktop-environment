#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Runs the scripts 02 to 06, one after the other
# - Carries on with the next one when one fails or ends as incomplete
# - Lists those that did, then logs out, on Enter
#
# 00 and 01 are not among them, because each ends with a reboot, and neither
# are the scripts with logins. A script that has completed is passed at once,
# so running this again only repeats what is missing.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
collect_failures

for script in "$SETUP_DIR"/setup-0[2-6]-*.sh; do
    status=0
    # setup-06-configs.sh leaves the log-out to this script.
    NO_LOGOUT=1 "$script" || status=$?
    # 130 is Ctrl+C, which is meant for all of them.
    if [ "$status" -eq 130 ]; then
        exit 130
    elif [ "$status" -ne 0 ]; then
        failed "$(basename "$script")"
    fi
done

STATUS=0
if show_failures "These scripts did not complete:"; then
    echo "Each one says further up what is missing. Run this again to retry, now or" >&2
    echo "after the next login; the scripts that have completed are skipped:" >&2
    echo "  $SETUP_DIR/$SETUP_NAME.sh" >&2
    STATUS=1
fi
offer_logout "$STATUS"
