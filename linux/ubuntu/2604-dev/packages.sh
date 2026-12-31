#!/bin/bash
# shellcheck disable=SC2034 # used by the scripts that source common.sh

# =============================================================================
# The packages only Ubuntu 26.04 needs, or has under another name. Sourced by
# common.sh after lists.sh, which has all the others.
# =============================================================================

APT_PACKAGES+=(
    # Needed by other parts
    libjpeg-turbo8
    ubuntu-drivers-common
)

# The GNOME extensions that come from apt and only have to be switched on. The
# session of Ubuntu has its dock, desktop icons and tray icons already.
APT_EXTENSIONS=()

# What the setup removes, the fonts of the desktop, and files of config/ that
# only this release needs. Ubuntu has it all as it should be; the packages.sh
# of Debian 13 says how the entries look.
APT_UNWANTED=()
SYSTEM_FONTS=()
RELEASE_FILES=()
