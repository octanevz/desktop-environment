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
# There is an alias for it, see config/shell/zsh.zsh, and update-all.sh
# runs it first.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
refuse_arguments "$@"
refuse_sudo
log_run "$@"
collect_failures

# Without the password, the steps that need it fail, see need_root.
if ! sudo_keepalive; then
    failed "what needs the password for sudo"
fi

# -----------------------------------------------------------------------------
# Update the Ubuntu packages
# -----------------------------------------------------------------------------
# apt update exits with 0 even when it could not reach a package source, and
# the packages from there would silently stay old; --error-on=any makes that a
# failure. The sources that were reached can still be updated, so the script
# goes on.
step "Update the Ubuntu packages"
renew_apt_keys
update_package_lists() {
    need_root
    sudo apt update -y --error-on=any ||
        failed "the package lists; packages from a source that failed may be out of date - sudo apt update --error-on=any"
}
attempt "the package lists - sudo apt update --error-on=any" update_package_lists
attempt "the Ubuntu packages - sudo apt upgrade" as_root apt upgrade -y
attempt "removing unused packages - sudo apt autoremove" as_root apt autoremove -y
attempt "removing outdated downloads of apt - sudo apt autoclean" as_root apt autoclean -y

# -----------------------------------------------------------------------------
# Refresh the snaps
# -----------------------------------------------------------------------------
# Ubuntu ships parts of the desktop as snaps.
step "Refresh the snaps"
if command -v snap > /dev/null 2>&1; then
    attempt "the snaps - sudo snap refresh" as_root snap refresh
fi

if ! show_results; then
    echo "The errors are further up. Run update-sys again to retry, or the command" >&2
    echo "after the dash." >&2
    exit 1
fi
