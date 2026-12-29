#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Renews the signing keys of the package sources
# - Updates and cleans up the Ubuntu packages
# - Refreshes the snaps
# - Lists what could not be updated, and then exits with 1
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
attempt "a package source; packages from there may be out of date - sudo apt update" \
    sudo apt update -y --error-on=any

update_packages() {
    sudo apt upgrade -y
    sudo apt autoremove -y
    sudo apt autoclean -y
}
attempt "the Ubuntu packages - sudo apt upgrade" update_packages

# -----------------------------------------------------------------------------
# Refresh the snaps
# -----------------------------------------------------------------------------
# Ubuntu ships parts of the desktop as snaps.
step "Refresh the snaps"
if command -v snap > /dev/null 2>&1; then
    attempt "the snaps - sudo snap refresh" sudo snap refresh
fi

if show_failures "Not everything could be updated:"; then
    echo "The errors are further up. Run update-sys again to retry." >&2
    exit 1
fi
