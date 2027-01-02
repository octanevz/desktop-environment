#!/bin/bash
# shellcheck disable=SC2034 # used by the scripts that source common.sh

# =============================================================================
# The packages only Debian 13 needs, or has under another name. Sourced by
# common.sh after lists.sh, which has all the others.
# =============================================================================

# Most of these are part of Ubuntu's desktop: the extensions for the dock, the
# desktop icons and the tray icons, the theme Yaru with its sounds,
# systemd-oomd, and xdg-terminal-exec, which starts the default terminal.
# config/dconf/gnome-release.ini sets them up.
#
# - gnome-backgrounds has the wallpaper, in a format GNOME needs
#   libjxl-gdk-pixbuf for.
# - gnome-shell-extension-user-theme gives the top bar the theme.
# - python3-nautilus runs config/nautilus/open-terminal.py.
APT_PACKAGES+=(
    # Needed by other parts
    gnome-backgrounds
    gnome-shell-extension-appindicator
    gnome-shell-extension-dashtodock
    gnome-shell-extension-desktop-icons-ng
    gnome-shell-extension-user-theme
    libjpeg62-turbo
    libjxl-gdk-pixbuf
    python3-nautilus
    systemd-oomd
    xdg-terminal-exec
    yaru-theme-gnome-shell
    yaru-theme-gtk
    yaru-theme-icon
    yaru-theme-sound
)

# The GNOME extensions that come from apt and only have to be switched on.
APT_EXTENSIONS=(
    dash-to-dock@micxgx.gmail.com
    ding@rastersoft.com
    ubuntu-appindicators@ubuntu.com
    user-theme@gnome-shell-extensions.gcampax.github.com
)

# What the setup removes. This one is the "Open in Terminal" of GNOME Terminal
# in the file manager, next to the one of RELEASE_FILES. GNOME Terminal itself
# stays.
APT_UNWANTED=(
    nautilus-extension-gnome-terminal
)

# The fonts of the desktop: name|version|address|SHA-256|files to take out.
# Debian has none of them in main. There is no newer version to look for: the
# files are the same as in the package fonts-ubuntu of Ubuntu 26.04, which is
# where the checksums were compared, because the publisher names none.
SYSTEM_FONTS=(
    "UbuntuSans|1.006|https://github.com/canonical/Ubuntu-Sans-fonts/releases/download/v1.006/UbuntuSans-fonts-1.006.zip|20aa7af47beaa6d64327782f7bf60df375edeedbdee2fe407e0bf9721890fb83|UbuntuSans-fonts-1.006/variable/*.ttf"
    "UbuntuSansMono|1.006|https://github.com/canonical/Ubuntu-Sans-Mono-fonts/releases/download/v1.006/UbuntuSansMono-fonts-1.006.zip|8c43ba57ee00d3d0226ee4de839e9b419321ac5a6d5fcd59c813e70873d99fc1|UbuntuSansMono-fonts-1.006/variable/*.ttf"
)

# The files of config/ that only this release needs: file|where it goes, below
# ~/.local/share.
RELEASE_FILES=(
    "nautilus/open-terminal.py|nautilus-python/extensions/open-terminal.py"
)
