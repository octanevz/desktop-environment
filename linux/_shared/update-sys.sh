#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Renews the signing keys of the package sources
# - Updates and cleans up the packages of apt. Asks first when that would end
#   running containers, because there is a newer Docker
# - Says when a package source outside of Ubuntu and Debian is missing or
#   switched off
# - Refreshes the snaps, where there are any
# - Lists what became of each step, and exits with 1 when one failed. That does
#   not keep the others from running
#
# UPDATE_DOCKER=1 or 0 answers the question about Docker beforehand. With no
# terminal to ask on and the variable unset, the answer is no.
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
use_local_docker

# Without the password, the steps that need it fail, see need_root.
if ! sudo_keepalive; then
    failed "what needs the password for sudo"
fi

# -----------------------------------------------------------------------------
# Update the packages
# -----------------------------------------------------------------------------
# apt update exits with 0 even when it could not reach a package source, and
# the packages from there would silently stay old; --error-on=any makes that a
# failure. The sources that were reached can still be updated, so the script
# goes on.
step "Update the packages"
renew_apt_keys
update_package_lists() {
    need_root
    sudo apt update -y --error-on=any ||
        failed "the package lists; packages from a source that failed may be out of date - sudo apt update --error-on=any"
}
attempt "the package lists - sudo apt update --error-on=any" update_package_lists
# The package of Docker restarts its service, which ends every running
# container, and most do not start again by themselves. So this asks when there
# is a newer Docker and containers are running, or Docker does not say whether
# they are. Sets DOCKER_KEPT to the installed version if that is to stay.
ask_about_docker() {
    local policy installed candidate running question
    DOCKER_KEPT=""
    policy="$(LC_ALL=C apt-cache policy docker-ce)"
    installed="$(sed -n 's/^  Installed: //p' <<< "$policy")"
    candidate="$(sed -n 's/^  Candidate: //p' <<< "$policy")"
    if [ "${installed:-(none)}" = "(none)" ] || ! dpkg --compare-versions "$installed" lt "$candidate"; then
        return 0
    fi
    if ! running="$(timeout 10 docker ps --format '{{.Names}}')"; then
        question="Docker does not answer. Update it too, which ends containers that may be running?"
    elif [ -n "$running" ]; then
        question="Update Docker too, which ends the running containers (${running//$'\n'/, })?"
    else
        return 0
    fi
    ask_once UPDATE_DOCKER "$question"
    if [ "$UPDATE_DOCKER" = "0" ]; then
        DOCKER_KEPT="$installed"
    fi
}
# Not from a source whose key is no longer trusted. All or nothing, because apt
# cannot leave out a single source.
#
# To try again, the list names update-sys and not "sudo apt upgrade", which
# would update Docker without asking.
upgrade_packages() {
    local untrusted
    need_root
    untrusted="$(untrusted_apt_keys | paste -sd ' ')"
    if [ -n "$untrusted" ]; then
        failed "the packages, because a package source uses a key that is missing or not in lists.sh: $untrusted"
        return
    fi
    ask_about_docker
    if [ -n "$DOCKER_KEPT" ]; then
        # Before the upgrade, so that it is in the list if that fails.
        left_out "Docker, because an update ends the running containers"
        # Naming the installed version keeps apt from updating this package.
        sudo apt upgrade -y "docker-ce=$DOCKER_KEPT"
        succeeded "the packages"
    else
        sudo apt upgrade -y
    fi
}
attempt "the packages - update-sys" upgrade_packages
attempt "removing unused packages - sudo apt autoremove" as_root apt autoremove -y
attempt "removing outdated downloads of apt - sudo apt autoclean" as_root apt autoclean -y

# A source that is missing or switched off is no failure for apt. Each package
# from there just stays at its version.
check_sources() {
    local missing package suite what
    missing="$(missing_sources)"
    while read -r package suite; do
        [ -n "$package" ] || continue
        what="the package source of $package, which apt does not use, so that $package stays at its version"
        if supported_system; then
            failed "$what - $(setup_command setup-01-devtools --force)"
        else
            failed "$what - $(source_advice "$suite")"
        fi
    done <<< "$missing"
}
attempt "the package sources" check_sources

# -----------------------------------------------------------------------------
# Refresh the snaps
# -----------------------------------------------------------------------------
# Ubuntu ships parts of the desktop as snaps. Debian has none.
if command -v snap > /dev/null 2>&1; then
    step "Refresh the snaps"
    attempt "the snaps - sudo snap refresh" as_root snap refresh
fi

if ! show_results; then
    echo "The errors are further up. Run update-sys again to retry, or the command" >&2
    echo "after the dash." >&2
    exit 1
fi
