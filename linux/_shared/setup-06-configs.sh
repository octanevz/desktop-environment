#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Installs the Alacritty configuration and the theme it imports
# - Installs the herdr configuration
# - Installs the lazygit configuration, which shows diffs with delta
# - Installs the file-picker helper herdr binds
# - Makes Alacritty the default terminal (Ctrl+Alt+T, "Open in Terminal")
# - Makes Chrome the default browser
# - Applies the GNOME desktop settings from config/dconf/gnome-settings.ini and
#   from the gnome-release.ini of the release
# - Pins the installed applications to the GNOME dock
# - Logs out, on Enter, so the shell loads the extensions of setup-05
#
# Run this AFTER setup-00-packages.sh (fzf, fd, git, delta),
# setup-01-devtools.sh (herdr, lazygit) and setup-03-alacritty.sh (Alacritty,
# whose configuration and default-terminal entry are deployed here).
#
# Nothing is ever overwritten in place: every file that already exists is
# kept as <name>.bak-<timestamp> before the new one is written, and the
# script reports exactly what it backed up. For the desktop settings, it writes
# a file of commands that puts every key back that it changes, see set_dconf in
# common.sh.
#
# The script stops at the first thing that fails, such as a setting that dconf
# rejects, or a herdr configuration that herdr rejects. It says what to do, and
# the next plain run continues from there.
#
# To capture your own desktop settings, change them in Settings or Tweaks
# and dump them on the machine:
#
#   dconf dump / > gnome-settings-dump.ini
#
# then paste the sections you mean to keep into config/dconf/gnome-settings.ini
# - the dump also holds window sizes, timestamps and other state the desktop
# rewrites on its own, which does not belong in the repo.
# =============================================================================

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
ALACRITTY_THEME_REPO="https://github.com/alacritty/alacritty-theme.git"

# Where the configuration files go: XDG_CONFIG_HOME with its default, the way
# setup-00-packages.sh places the atuin config and setup-04-lazyvim.sh the
# Neovim one. Alacritty, herdr and xdg-terminal-exec all look there first.
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

TIMESTAMP="$(date +%Y%m%d%H%M%S)"

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
setup_begin "$@"
stop_at_failure

# The files to install, next to this script.
CONFIG_DIR="$SETUP_DIR/config"

# -----------------------------------------------------------------------------
# Verify the prerequisites
# -----------------------------------------------------------------------------
need_from setup-00-packages dconf git
need_from setup-01-devtools herdr /usr/share/applications/google-chrome.desktop
need_from setup-03-alacritty /usr/local/share/applications/Alacritty.desktop
for name in gsettings xdg-mime xdg-terminal-exec; do
    if ! is_there "$name"; then
        echo "$name is missing. It is part of the desktop. On Debian, setup-00-packages.sh" >&2
        echo "installs xdg-terminal-exec." >&2
        exit 1
    fi
done
# On its own, so that a gsettings that fails is noticed.
SCHEMAS="$(gsettings list-schemas)"
if ! grep -qx "org.gnome.shell" <<< "$SCHEMAS"; then
    echo "The settings of GNOME Shell are missing (org.gnome.shell), so the dock cannot" >&2
    echo "be set. They are part of the GNOME desktop, in the package gnome-shell-common." >&2
    exit 1
fi
need_desktop

# -----------------------------------------------------------------------------
# Install one configuration file
# -----------------------------------------------------------------------------
# Backs up whatever is already there, then copies the repo's version in. An
# identical file is left alone so that re-running does not produce a pile of
# backups that are all the same.
#
# A symbolic link, to a dotfiles repository for example, is moved aside as it
# is and replaced with a file. Copying onto it would change the file it leads
# to.
install_config() {
    local source=$1 target=$2

    if [ ! -f "$source" ]; then
        echo "Missing $source - is the repo complete?" >&2
        exit 1
    fi

    mkdir -p "$(dirname "$target")"

    if [ -e "$target" ] || [ -L "$target" ]; then
        if cmp -s "$source" "$target"; then
            log "  $target is already up to date."
            return
        fi
        mv "$target" "$target.bak-$TIMESTAMP"
        log "  Backed up $target -> $target.bak-$TIMESTAMP"
    fi

    cp "$source" "$target"
    log "  Installed $target"
}

# Nothing above changes the machine - only the helper definitions - and the
# first install_config call is just below.
setup_invalidate

# -----------------------------------------------------------------------------
# Install the file picker
# -----------------------------------------------------------------------------
# herdr binds this, so it goes in first. It needs fzf and fd, which
# setup-00-packages.sh installs.
install_file_picker() {
    step "Install the file picker"
    log "Installing the file picker..."
    install_config "$CONFIG_DIR/bin/file-picker" "$HOME/.local/bin/file-picker"
    chmod +x "$HOME/.local/bin/file-picker"
}
attempt "the file picker" install_file_picker

# -----------------------------------------------------------------------------
# Install the Alacritty configuration
# -----------------------------------------------------------------------------
configure_alacritty() {
    step "Configure Alacritty"
    log "Installing the Alacritty configuration..."
    install_config "$CONFIG_DIR/alacritty/alacritty.toml" \
        "$CONFIG_HOME/alacritty/alacritty.toml"
}
attempt "the Alacritty configuration" configure_alacritty

# The configuration imports a theme from this repository; without it, Alacritty
# starts in its default colours. Cloned rather than vendored so themes can be
# switched by editing the import path alone, and left tracking master rather
# than pinned to a commit, so a --force re-run - and update-all.sh, which pulls
# it too - picks up themes added upstream.
install_alacritty_themes() {
    if [ -e "$ALACRITTY_THEME_DIR" ] && {
        [ ! -d "$ALACRITTY_THEME_DIR/themes" ] ||
            ! git -C "$ALACRITTY_THEME_DIR" rev-parse --quiet --verify HEAD > /dev/null
    }; then
        log "The Alacritty themes are not complete."
        move_aside "$ALACRITTY_THEME_DIR"
    fi
    if [ -d "$ALACRITTY_THEME_DIR/.git" ]; then
        # A file that somebody has deleted does not come back with a pull.
        if [ ! -s "$ALACRITTY_THEME_DIR/$ALACRITTY_THEME" ] &&
            git -C "$ALACRITTY_THEME_DIR" cat-file -e "HEAD:$ALACRITTY_THEME" 2> /dev/null; then
            git -C "$ALACRITTY_THEME_DIR" checkout --quiet HEAD -- "$ALACRITTY_THEME"
            log "  Restored $ALACRITTY_THEME."
        fi
        THEME_BEFORE="$(git -C "$ALACRITTY_THEME_DIR" rev-parse --short HEAD)"
        git -C "$ALACRITTY_THEME_DIR" pull --ff-only --quiet
        THEME_AFTER="$(git -C "$ALACRITTY_THEME_DIR" rev-parse --short HEAD)"

        if [ "$THEME_BEFORE" = "$THEME_AFTER" ]; then
            log "  Alacritty themes are already up to date ($THEME_AFTER)."
        else
            log "  Updated the Alacritty themes ($THEME_BEFORE -> $THEME_AFTER)."
        fi
    else
        log "Cloning the Alacritty themes..."
        clone_into "$ALACRITTY_THEME_DIR" "$ALACRITTY_THEME_REPO" --quiet
        log "  Cloned at $(git -C "$ALACRITTY_THEME_DIR" rev-parse --short HEAD)."
    fi

    # Alacritty skips an import it cannot find without a word on the screen, so
    # a theme that was renamed upstream is pointed out here.
    if [ ! -s "$ALACRITTY_THEME_DIR/$ALACRITTY_THEME" ]; then
        failed "the Alacritty theme - $ALACRITTY_THEME is not in $ALACRITTY_THEME_DIR; name another one in config/alacritty/alacritty.toml"
    fi
}
attempt "the Alacritty themes" install_alacritty_themes

# -----------------------------------------------------------------------------
# Make Alacritty the default terminal
# -----------------------------------------------------------------------------
# GNOME no longer names the terminal in a gsettings key: Ctrl+Alt+T and
# Terminal=true desktop entries go through xdg-terminal-exec, which picks the
# first installed entry in the xdg-terminals.list files - ~/.config first, then
# the list of the system in /usr/share/xdg-terminal-exec/, where Ptyxis or
# GNOME Terminal comes first. "Open in Terminal" in the file manager goes that
# way too. Writing the user file is the whole change on Ubuntu; Debian also
# needs the shortcut, see its gnome-release.ini, and the entry in the file
# manager, see RELEASE_FILES.
#
# Alacritty's desktop entry has the TerminalEmulator category the spec asks
# for and no X-TerminalArgExec, for which xdg-terminal-exec assumes "-e" -
# which is what Alacritty takes.
set_default_terminal() {
    log "Installing the xdg-terminal-exec terminal list..."
    install_config "$CONFIG_DIR/xdg-terminals.list" "$CONFIG_HOME/xdg-terminals.list"
    log "  Ctrl+Alt+T opens Alacritty."
}
attempt "the default terminal" set_default_terminal

# On Debian, this is "Open in Terminal" for the file manager.
install_release_files() {
    local entry
    for entry in "${RELEASE_FILES[@]}"; do
        install_config "$(config_file "${entry%%|*}")" "${XDG_DATA_HOME:-$HOME/.local/share}/${entry#*|}"
    done
}
if [ ${#RELEASE_FILES[@]} -gt 0 ]; then
    attempt "the files only this release needs" install_release_files
fi

# -----------------------------------------------------------------------------
# Make Chrome the default browser
# -----------------------------------------------------------------------------
# The logins of GitHub, Azure and the agents open the default browser, which
# is Firefox at first. xdg-mime writes the choice to mimeapps.list, where
# GNOME Settings keeps it too, and needs no desktop session for it.
other_browser_types() {
    BROWSER_CHANGES=()
    for type in "${BROWSER_TYPES[@]}"; do
        if [ "$(xdg-mime query default "$type")" != "google-chrome.desktop" ]; then
            BROWSER_CHANGES+=("$type")
        fi
    done
}
set_default_browser() {
    step "Make Chrome the default browser"
    other_browser_types
    if [ ${#BROWSER_CHANGES[@]} -eq 0 ]; then
        log "Chrome is the default browser already."
        return
    fi
    if [ -f "$CONFIG_HOME/mimeapps.list" ]; then
        cp -p "$CONFIG_HOME/mimeapps.list" "$CONFIG_HOME/mimeapps.list.bak-$TIMESTAMP"
        log "  Backed up mimeapps.list -> $CONFIG_HOME/mimeapps.list.bak-$TIMESTAMP"
    fi
    mkdir -p "$CONFIG_HOME"
    xdg-mime default google-chrome.desktop "${BROWSER_CHANGES[@]}"
    # It ends with 0 even when it could not write its file.
    other_browser_types
    if [ ${#BROWSER_CHANGES[@]} -gt 0 ]; then
        failed "Chrome as the default browser for ${BROWSER_CHANGES[*]}, see $CONFIG_HOME/mimeapps.list"
    fi
    log "Links now open in Chrome."
}
attempt "the default browser" set_default_browser

# -----------------------------------------------------------------------------
# Install the herdr configuration
# -----------------------------------------------------------------------------
# This is a complete config.toml rather than a merge: it carries the settings
# herdr writes itself (onboarding, theme, ui) plus a [keys] section. An
# existing file is backed up, so anything changed on this machine is
# recoverable from the backup.
#
# | is written shift+backslash in it, because herdr rejects the character.
configure_herdr() {
    step "Install the herdr configuration"
    log "Installing the herdr configuration..."
    install_config "$CONFIG_DIR/herdr/config.toml" "$CONFIG_HOME/herdr/config.toml"

    if herdr config check > /dev/null 2>&1; then
        log "  herdr config check: ok."
    else
        # The file is in place but herdr rejects it - a key it no longer
        # knows, most likely.
        failed "the herdr configuration - 'herdr config check' says why; fix config/herdr/config.toml"
    fi
}
attempt "the herdr configuration" configure_herdr

# -----------------------------------------------------------------------------
# Install the lazygit configuration
# -----------------------------------------------------------------------------
configure_lazygit() {
    step "Install the lazygit configuration"
    log "Installing the lazygit configuration..."
    install_config "$CONFIG_DIR/lazygit/config.yml" "$CONFIG_HOME/lazygit/config.yml"
}
attempt "the lazygit configuration" configure_lazygit

# -----------------------------------------------------------------------------
# Apply the GNOME settings
# -----------------------------------------------------------------------------
# gnome-settings.ini is in the format of "dconf dump /": a [section] for each
# path and a key=value line for each key. It is applied key by key rather than
# with one "dconf load /", so that only the keys that change are written, and
# noted for the way back.
apply_gnome_settings() {
    step "Configure GNOME"
    need dconf
    log "Applying the GNOME settings..."
    apply_dconf_file gnome-settings.ini /
    apply_dconf_file gnome-release.ini /
    # GNOME only looks at the shortcuts in this list. Yours stay in it.
    local current path
    while IFS= read -r path; do
        current="$(dconf read "$CUSTOM_SHORTCUTS")"
        case "$current" in
            *"'$path'"*) ;;
            "" | "@as []") set_dconf "$CUSTOM_SHORTCUTS" "['$path']" ;;
            *) set_dconf "$CUSTOM_SHORTCUTS" "${current%]}, '$path']" ;;
        esac
    done < <(release_shortcuts)
}
attempt "the GNOME settings" apply_gnome_settings

# -----------------------------------------------------------------------------
# Pin the applications to the dock
# -----------------------------------------------------------------------------
# The dock shows org.gnome.shell favorite-apps, in list order. The list in
# lists.sh REPLACES the default set of the system (Firefox, the software store
# and so on); edit it to taste. Only entries whose .desktop file exists are
# pinned, so a program that is missing leaves no dead icon behind. JetBrains
# Toolbox writes its .desktop file on its first launch, not at install, which is
# why setup-01-devtools.sh starts it and waits for the file.
pin_dock_favorites() {
    # Where .desktop files live: the user's own, then the system directories
    # (/usr/local/share for Alacritty, /usr/share for packages) and the snap
    # dir, which is on XDG_DATA_DIRS inside a session but not over SSH.
    APPLICATION_DIRS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
    IFS=: read -r -a data_dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for dir in "${data_dirs[@]}" /var/lib/snapd/desktop; do
        APPLICATION_DIRS="$APPLICATION_DIRS:$dir/applications"
    done

    log "Pinning the installed applications to the dock..."
    FAVORITES=""
    for app in "${DOCK_FAVORITES[@]}"; do
        found=0
        IFS=: read -r -a app_dirs <<< "$APPLICATION_DIRS"
        for dir in "${app_dirs[@]}"; do
            if [ -f "$dir/$app" ]; then
                found=1
                break
            fi
        done

        if [ "$found" = "1" ]; then
            FAVORITES="$FAVORITES${FAVORITES:+, }'$app'"
        else
            log "  $app is not installed - not pinned."
        fi
    done

    # What counts is the list in effect, which can be the default.
    #
    # gsettings get prints an empty list as "@as []" and a populated one
    # without the type prefix, so the prefix is stripped for the comparison;
    # the write always carries it, because dconf cannot infer the type of a
    # bare [].
    CURRENT_FAVORITES="$(gsettings get org.gnome.shell favorite-apps)"
    if [ "${CURRENT_FAVORITES#@as }" = "[$FAVORITES]" ]; then
        log "  Dock is already up to date."
    else
        set_dconf /org/gnome/shell/favorite-apps "@as [$FAVORITES]"
    fi
}
attempt "the dock" pin_dock_favorites

log "Alacritty and herdr pick their configuration up on the next start."
log "The GNOME settings are applied at once; the running desktop picks them up."
say_dconf_undo

setup_end

# -----------------------------------------------------------------------------
# Log out to load the extensions
# -----------------------------------------------------------------------------
# Not for this script's own changes - those are live already - but for the
# extensions setup-05-gnome-extensions.sh installed. Doing it here rather than
# there lets both scripts run in one go. run-setup.sh sets NO_LOGOUT and logs
# out itself.
#
# Not a question, as with the reboots in setup-00 and setup-01: Enter logs
# out; Ctrl-C is the way out for whoever wants to log out later.
offer_logout
