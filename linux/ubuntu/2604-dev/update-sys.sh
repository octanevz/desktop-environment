#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Renews the signing keys of the package sources
# - Updates and cleans up the Ubuntu packages
# - Refreshes the snaps
# - Lists what became of each step, and exits with 1 when one failed. That does
#   not keep the others from running
#
# There is an alias for it, see config/shell/interactive.sh, and update-all.sh
# runs it first.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
log_run "$@"
collect_failures
sudo_keepalive

# -----------------------------------------------------------------------------
# Update the Ubuntu packages
# -----------------------------------------------------------------------------
# apt update exits with 0 even when it could not reach a package source, and
# the packages from there would silently stay old; --error-on=any makes that a
# failure. The sources that were reached can still be updated, so the script
# goes on.
step "Update the Ubuntu packages"
renew_apt_keys
attempt "the package lists - sudo apt update; packages from a source that failed may be out of date" \
    sudo apt update -y --error-on=any
attempt "the Ubuntu packages - sudo apt upgrade" sudo apt upgrade -y
attempt "removing unused packages - sudo apt autoremove" sudo apt autoremove -y
attempt "removing outdated downloads of apt - sudo apt autoclean" sudo apt autoclean -y

# -----------------------------------------------------------------------------
# Refresh the snaps
# -----------------------------------------------------------------------------
# Ubuntu ships parts of the desktop as snaps.
step "Refresh the snaps"
if command -v snap > /dev/null 2>&1; then
    attempt "the snaps - sudo snap refresh" sudo snap refresh
fi

if ! show_results; then
    echo "The errors are further up. Run update-sys again to retry." >&2
    exit 1
fi
