#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Updates and cleans up the Ubuntu packages
# - Refreshes the snaps
#
# Registered as the update-sys alias by setup-01-devtools.sh, and run first by
# update-all.sh.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
log_run "$@"
sudo_keepalive

# Ctrl+C ends the script. Without this, a command that handles it itself would
# look like one that failed, and the next one would start.
trap 'exit 130' INT

# -----------------------------------------------------------------------------
# Update the Ubuntu packages
# -----------------------------------------------------------------------------
# apt update exits with 0 even when it could not reach a package source, and
# the packages from there would silently stay old; --error-on=any makes that a
# failure. The sources that were reached can still be updated, so the script
# goes on. When the upgrade fails, the cleanup after it is skipped, but not the
# snaps. What failed is listed at the end, with an exit status of 1, which
# update-all.sh looks at.
FAILED=()

step "Update the Ubuntu packages"
sudo apt update -y --error-on=any ||
    FAILED+=("Not every package source could be read; packages from there may be out of date.")
if ! { sudo apt upgrade -y && sudo apt autoremove -y && sudo apt autoclean -y; }; then
    FAILED+=("The Ubuntu packages could not all be updated or cleaned up.")
fi

# -----------------------------------------------------------------------------
# Refresh the snaps
# -----------------------------------------------------------------------------
# Ubuntu ships parts of the desktop as snaps.
step "Refresh the snaps"
if command -v snap > /dev/null 2>&1; then
    sudo snap refresh || FAILED+=("The snaps could not all be refreshed.")
fi

if [ "${#FAILED[@]}" -gt 0 ]; then
    echo >&2
    printf '%s\n' "${FAILED[@]}" >&2
    echo "The errors are further up. Run update-sys again to retry." >&2
    exit 1
fi
