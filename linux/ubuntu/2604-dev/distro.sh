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

# What to do when the sandboxes of the agents do not work, see allow_sandboxes.
SANDBOX_ADVICE="setup-00-packages.sh --force, which replaces the AppArmor profile of Ubuntu for bwrap"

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

# Ubuntu lets only programs with an AppArmor profile use a user namespace. Its
# own profile for bwrap takes the rights in it away from what bwrap starts, and
# with them those the helper of Claude Code needs: every command in the sandbox
# fails. An exception in /etc/apparmor.d/local does not help. So the profile
# from the documentation of Claude Code takes its place:
# https://code.claude.com/docs/en/sandbox-troubleshooting
#
# Ubuntu's has to be turned off for that. Both are called "bwrap", and which of
# them applies would be chance at every start. docs/setup.md says what this
# costs and how to undo it.
#
# Nothing is changed while the sandboxes work, or where there is no AppArmor,
# as in a container. A subshell, whose trap brings back Ubuntu's profile unless
# the sandboxes work at the end.
allow_sandboxes() (
    file=/etc/apparmor.d/bwrap
    old=/etc/apparmor.d/bwrap-userns-restrict
    disabled="/etc/apparmor.d/disable/${old##*/}"
    if "${SANDBOX_PROBE[@]}" 2> /dev/null; then
        log "The sandboxes of the agents work."
        return
    fi
    if [ ! -e /sys/kernel/security/apparmor/profiles ]; then
        left_out "the AppArmor profile for the sandboxes of the agents (there is no AppArmor here)"
        return
    fi
    cat > "$TMP_DIR/bwrap" << 'END'
# From dev-workstation, in place of bwrap-userns-restrict, with which the
# sandbox of Claude Code does not work.
abi <abi/4.0>,
include <tunables/global>

profile bwrap /usr/bin/bwrap flags=(unconfined) {
  userns,
  include if exists <local/bwrap>
}
END
    if [ -e "$file" ] && ! cmp -s "$TMP_DIR/bwrap" "$file"; then
        left_out "the AppArmor profile for the sandboxes of the agents, because $file is another one. They do not work with it"
        return
    fi
    need "$old"

    log "Replacing the AppArmor profile for bwrap, so that the sandboxes of the agents work..."
    # Every command of it has to run, also after one that fails.
    # shellcheck disable=SC2317,SC2329 # called by the trap
    undo() {
        set +e
        trap '' INT
        echo "That did not work. Putting back the profile of Ubuntu." >&2
        sudo rm -f "$file" "$disabled"
        sudo apparmor_parser -r "$old" ||
            echo "That failed. Until it is loaded, no sandbox starts: sudo apparmor_parser -r $old" >&2
    }
    trap undo EXIT
    trap 'exit 130' INT
    # The link first: with both files active after a power cut, the sandboxes
    # could work by chance, and the next run would leave it at that.
    sudo mkdir -p "${disabled%/*}"
    sudo ln -sfn "$old" "$disabled"
    sudo install -m 644 "$TMP_DIR/bwrap" "$file"
    # Fails when it is not loaded.
    sudo apparmor_parser -R "$old" || true
    sudo apparmor_parser -r "$file"
    "${SANDBOX_PROBE[@]}"
    trap - EXIT
)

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
