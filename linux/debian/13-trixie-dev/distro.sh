#!/bin/bash
# shellcheck disable=SC2034 # used by lists.sh and the scripts

# =============================================================================
# What is different on Debian 13 (trixie): values, and the steps that another
# system does in another way. Sourced by common.sh before lists.sh, not run on
# its own. The functions may use everything common.sh has, because they are
# only called later. packages.sh has the packages.
#
# Every release has the same names in this file, see
# context/project-context.md for how to add one. test-lists.sh compares them.
# =============================================================================

DISTRO_NAME="Debian 13"

# The image Alacritty is built in. It has to be the same release, see
# setup-03-alacritty.sh.
BUILD_IMAGE="debian:13"

# The package sources of Docker and the Azure CLI, for APT_SOURCES in lists.sh.
# Microsoft has no suite for trixie. The packages for bookworm bring their own
# Python and work here.
DOCKER_REPO="https://download.docker.com/linux/debian"
AZURE_SUITE="bookworm"

# What Docker's own packages would get in the way of. apt fails for a name it
# does not know.
DOCKER_CONFLICTS=(docker.io docker-doc docker-compose podman-docker containerd runc)

# What to do when the sandbox for the debates with Codex does not work. Debian
# allows it to every user, unless somebody has turned that off.
SANDBOX_ADVICE="check that the first value is 1 and the second more than 0: /usr/sbin/sysctl kernel.unprivileged_userns_clone user.max_user_namespaces"

# Nothing to do: all packages are in main, which every installation has.
prepare_package_sources() {
    :
}

# Nothing to do: only Ubuntu had its AppArmor profile for bwrap replaced.
bwrap_profile_replaced() {
    false
}
restore_bwrap_profile() {
    :
}

# generate_locales NAME... - makes the locales available. locale-gen takes no
# names here. It goes by /etc/locale.gen, where each has to have a line that is
# not a comment. The translations are in the packages of the programs.
generate_locales() {
    local name line
    for name in "$@"; do
        # The name and its character set.
        line="$(grep -m 1 "^${name//./\\.} " /usr/share/i18n/SUPPORTED || true)"
        if [ -z "$line" ]; then
            echo "Debian has no locale $name, see /usr/share/i18n/SUPPORTED." >&2
            return 1
        fi
        if ! grep -qxF -- "$line" /etc/locale.gen; then
            echo "$line" | sudo tee -a /etc/locale.gen > /dev/null
        fi
    done
    log "  Generating the locales..."
    sudo locale-gen
}

# Debian has no tool that finds drivers. Its installer has set up the firmware,
# and the drivers are in the kernel, except those of NVIDIA. They need more
# package sources and, with Secure Boot, a key of your own, so that is left to
# you.
install_hardware_drivers() {
    if grep -qsx 0x10de /sys/bus/pci/devices/*/vendor; then
        left_out "the driver of NVIDIA, see https://wiki.debian.org/NvidiaGraphicsDrivers"
    else
        log "The kernel has the drivers already."
    fi
}

# The profile in the home folder stays, as apt does not touch that.
uninstall_firefox() {
    if [ "$(dpkg-query -W -f='${db:Status-Status}' firefox-esr 2> /dev/null || true)" = "installed" ]; then
        sudo apt purge -y firefox-esr
    else
        log "Firefox is not installed."
    fi
}
