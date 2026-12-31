#!/bin/bash
# shellcheck disable=SC2034 # used by lists.sh and the scripts

# =============================================================================
# What is different on Ubuntu 26.04 LTS (resolute): values, and the steps that
# another system does in another way. Sourced by common.sh before lists.sh, not
# run on its own. The functions may use everything common.sh has, because they
# are only called later. packages.sh has the packages.
#
# Every release has the same names in this file, see
# context/project-context.md for how to add one. test-lists.sh compares them.
# =============================================================================

DISTRO_NAME="Ubuntu 26.04"

# The image Alacritty is built in. It has to be the same release, see
# setup-03-alacritty.sh.
BUILD_IMAGE="ubuntu:26.04"

# The package sources of Docker and the Azure CLI, for APT_SOURCES in lists.sh.
DOCKER_REPO="https://download.docker.com/linux/ubuntu"
AZURE_SUITE="<release>"

# What Docker's own packages would get in the way of. apt fails for a name it
# does not know.
DOCKER_CONFLICTS=(docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc)

# What to look at when bubblewrap cannot start a sandbox. Ubuntu allows it what
# it needs through a profile in its apparmor package.
SANDBOX_ADVICE="check that /etc/apparmor.d/bwrap-userns-restrict exists and is loaded"

# universe carries btop, eza, ripgrep, the GNOME tweak tools and friends;
# everything else is in main. Ubuntu Desktop enables universe out of the box,
# so this is a no-op there; it matters on an install that was trimmed to main.
# -n skips the apt update add-apt-repository would otherwise run, because
# setup-00-packages.sh updates once for everything.
prepare_package_sources() {
    log "Enabling the universe component..."
    sudo apt install -y software-properties-common
    sudo add-apt-repository -y -n universe
}

# generate_locales NAME... - makes the locales available.
#
# Ubuntu locales come from language packs, not from /etc/locale.gen: each
# language-pack-XX-base registers its locales in /var/lib/locales/supported.d
# and compiles them, and GNOME's Formats list only offers regions whose
# language pack is installed. So the pack for each locale's language is
# installed first, which also brings the translations.
#
# Do NOT edit /etc/locale.gen and run a bare "locale-gen" instead. Ubuntu's
# locale-gen pipes that file through "sort -u", and under the en_US.UTF-8
# collation the template line "# de_DE.UTF-8 UTF-8" compares equal to the real
# entry "de_DE.UTF-8 UTF-8". sort keeps the first of the two - the comment -
# and the locale is silently never generated. Called with the locale names as
# arguments, locale-gen resolves them against /usr/share/i18n/SUPPORTED itself,
# compiles them and keeps the archive, which is the form used here after the
# packs, as a belt-and-braces step.
generate_locales() {
    local name packs=()
    for name in "$@"; do
        packs+=("language-pack-${name%%_*}-base")
    done
    log "  Installing the language packs (${packs[*]})..."
    sudo apt install -y "${packs[@]}"
    log "  Generating the locales..."
    sudo locale-gen "$@"
}

# The recommended drivers, for a machine that is not a virtual one.
# ubuntu-drivers ends with 0 whatever happened, so what it did has to be read
# from what it leaves: the list of the packages it installed, or a sentence
# when there was nothing to do. An "E:" of apt counts as well, because it goes
# on installing for some computers after it has written the list.
install_hardware_drivers() {
    local list="$TMP_DIR/drivers" output="$TMP_DIR/drivers.log"
    rm -f "$list"
    log "Installing the recommended proprietary drivers..."
    sudo ubuntu-drivers install --package-list "$list" 2>&1 | tee "$output"
    if grep -q '^E:' "$output" || {
        ! grep -q '[^[:space:]]' "$list" 2> /dev/null &&
            ! grep -q 'All the available drivers are already installed' "$output"
    }; then
        failed "the hardware drivers - sudo ubuntu-drivers install"
    fi
}

# Firefox is a snap here. Its profile goes with it.
uninstall_firefox() {
    local snaps
    # All of them: "snap list firefox" fails without it as with a broken snapd.
    snaps="$(snap list)"
    if grep -q '^firefox ' <<< "$snaps"; then
        sudo snap remove --purge firefox
    else
        log "The Firefox snap is not installed."
    fi
}
