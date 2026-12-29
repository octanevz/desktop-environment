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
sudo_keepalive

# -----------------------------------------------------------------------------
# Update the Ubuntu packages
# -----------------------------------------------------------------------------
# One statement per line: set -e ignores a failure anywhere but the last link
# of an && chain, so a chain would exit 0 after a failed upgrade and
# update-all.sh could not tell.
#
# apt update exits with 0 even when it could not reach a package source, and
# the packages from there would silently stay old; --error-on=any makes that a
# failure. It does not stop the script, because the sources that were reached
# can still be updated: it is reported at the end, with an exit status of 1.
step "Update the Ubuntu packages"
SOURCES_OK=1
sudo apt update -y --error-on=any || SOURCES_OK=0
sudo apt upgrade -y
sudo apt autoremove -y
sudo apt autoclean -y

# -----------------------------------------------------------------------------
# Refresh the snaps
# -----------------------------------------------------------------------------
# Ubuntu ships parts of the desktop as snaps.
step "Refresh the snaps"
if command -v snap > /dev/null 2>&1; then
    sudo snap refresh
fi

if [ "$SOURCES_OK" = "0" ]; then
    echo >&2
    echo "Not every package source could be read - see the apt errors above. The" >&2
    echo "packages from there may be out of date. Run this again later." >&2
    exit 1
fi
