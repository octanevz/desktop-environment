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
# - Applies the GNOME desktop settings from config/dconf/gnome-settings.ini
# - Pins the installed applications to the GNOME dock
# - Logs out, on Enter, so the shell loads the extensions of setup-05
#
# Run this AFTER setup-00-packages.sh (fzf, fd, git, delta),
# setup-01-devtools.sh (herdr, lazygit) and setup-03-alacritty.sh (Alacritty,
# whose configuration and default-terminal entry are deployed here). What is
# missing nevertheless is listed at the end; the rest is still set up.
#
# Nothing is ever overwritten in place: every file that already exists is
# kept as <name>.bak-<timestamp> before the new one is written, and the
# script reports exactly what it backed up. The same goes for the desktop
# settings: the previous value of every key that changes is saved to a file
# "dconf load /" can put back.
#
# The script records itself as complete only when nothing was left undone:
# a step that could not reach dconf - over SSH, say - or a herdr configuration
# that herdr rejects is listed with what to do by hand, and the next plain run
# retries it without --force.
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

# The theme clone is the one path that stays under $HOME/.config whatever
# XDG_CONFIG_HOME says: alacritty.toml imports it by that literal path, and
# Alacritty expands only "~" in an import, not environment variables.
ALACRITTY_THEME_DIR="$HOME/.config/alacritty/themes/alacritty-theme"

TIMESTAMP="$(date +%Y%m%d%H%M%S)"

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
setup_begin "$@"
collect_failures

# The files to install, next to this script.
CONFIG_DIR="$SETUP_DIR/config"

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
    if [ -d "$ALACRITTY_THEME_DIR/.git" ]; then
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
        git clone --quiet "$ALACRITTY_THEME_REPO" "$ALACRITTY_THEME_DIR"
        log "  Cloned at $(git -C "$ALACRITTY_THEME_DIR" rev-parse --short HEAD)."
    fi

    # Alacritty skips an import it cannot find without a word on the screen, so
    # a theme that was renamed upstream is pointed out here.
    if [ ! -f "$ALACRITTY_THEME_DIR/themes/horizon_dark.toml" ]; then
        log "  The horizon_dark theme is missing - Alacritty uses its default colours."
        failed "the Alacritty theme - horizon_dark is not in $ALACRITTY_THEME_DIR; name another one in config/alacritty/alacritty.toml"
    fi
}
attempt "the Alacritty themes" install_alacritty_themes

# -----------------------------------------------------------------------------
# Make Alacritty the default terminal
# -----------------------------------------------------------------------------
# Ubuntu 26.04 no longer names the terminal in a gsettings key: Ctrl+Alt+T
# (Ubuntu's gnome-settings-daemon patch), "Open in Terminal" and Terminal=true
# desktop entries all go through xdg-terminal-exec, which picks the first
# installed entry in the xdg-terminals.list files - ~/.config first, then
# Ubuntu's own list in /usr/share/xdg-terminal-exec/, where Ptyxis comes first.
# Writing the user file is the whole change; nothing is written to dconf.
#
# Alacritty's desktop entry has the TerminalEmulator category the spec asks
# for and no X-TerminalArgExec, for which xdg-terminal-exec assumes "-e" -
# which is what Alacritty takes.
set_default_terminal() {
    log "Installing the xdg-terminal-exec terminal list..."
    install_config "$CONFIG_DIR/xdg-terminals.list" "$CONFIG_HOME/xdg-terminals.list"

    if command -v xdg-terminal-exec > /dev/null 2>&1; then
        if [ -f /usr/local/share/applications/Alacritty.desktop ]; then
            log "  Ctrl+Alt+T and \"Open in Terminal\" now open Alacritty."
        else
            log "  Alacritty's desktop entry is missing; the list takes effect as soon"
            log "  as it exists."
            failed "Alacritty as the default terminal - setup-03-alacritty.sh installs it"
        fi
    else
        log "  xdg-terminal-exec is not installed - the list is in place for when"
        log "  it is."
    fi
}
attempt "the default terminal" set_default_terminal

# -----------------------------------------------------------------------------
# Make Chrome the default browser
# -----------------------------------------------------------------------------
# The logins of GitHub, Azure and the agents open the default browser, which
# on Ubuntu is Firefox. xdg-mime writes the choice to mimeapps.list, where
# GNOME Settings keeps it too, and needs no desktop session for it.
set_default_browser() {
    step "Make Chrome the default browser"
    BROWSER_TYPES=(x-scheme-handler/http x-scheme-handler/https text/html)
    if [ ! -f /usr/share/applications/google-chrome.desktop ]; then
        log "Google Chrome is not installed - leaving the default browser alone."
        failed "Chrome as the default browser - setup-01-devtools.sh installs it"
    else
        BROWSER_CHANGES=()
        for type in "${BROWSER_TYPES[@]}"; do
            if [ "$(xdg-mime query default "$type")" != "google-chrome.desktop" ]; then
                BROWSER_CHANGES+=("$type")
            fi
        done
        if [ ${#BROWSER_CHANGES[@]} -eq 0 ]; then
            log "Chrome is the default browser already."
        else
            if [ -f "$CONFIG_HOME/mimeapps.list" ]; then
                cp -p "$CONFIG_HOME/mimeapps.list" "$CONFIG_HOME/mimeapps.list.bak-$TIMESTAMP"
                log "  Backed up mimeapps.list -> $CONFIG_HOME/mimeapps.list.bak-$TIMESTAMP"
            fi
            mkdir -p "$CONFIG_HOME"
            xdg-mime default google-chrome.desktop "${BROWSER_CHANGES[@]}"
            log "Links now open in Chrome."
        fi
    fi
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

    if command -v herdr > /dev/null 2>&1; then
        if herdr config check > /dev/null 2>&1; then
            log "  herdr config check: ok."
        else
            # The file is in place but herdr rejects it - a key it no longer
            # knows, most likely. Fixable in the repo, so it is retried by a
            # plain re-run rather than recorded as done.
            log "  herdr config check failed - run it by hand to see why."
            failed "the herdr configuration - 'herdr config check' rejects it; fix config/herdr/config.toml"
        fi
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
# gnome-settings.ini is in "dconf dump" format: a [section] per dconf path and
# a key=value line per key. It is applied key by key rather than with one
# "dconf load /", so that the script can tell which keys actually change,
# back up exactly those, and leave an up-to-date desktop alone. "dconf read"
# prints a value in the same GVariant notation the dump uses, so a plain
# string comparison decides.
#
# Comments in the file are the script's own convention; dconf would not
# accept them in a load, which is another reason the keys are written one at
# a time. The backup is written without them, in load format, so it can be
# put back with "dconf load / < <backup>".
#
# dconf read works from the database file alone, but writing needs the dconf
# service on the session bus, which is not there over SSH. The first failed
# write ends the loop, and the script asks to be run again on the desktop.
apply_gnome_settings() {
    step "Configure GNOME"
    need dconf
    GNOME_SETTINGS="$CONFIG_DIR/dconf/gnome-settings.ini"
    # Under the state directory common.sh keeps the completion markers in, like
    # the dock backup below and the one setup-05-gnome-extensions.sh takes.
    GNOME_SETTINGS_BACKUP="$STATE_DIR/gnome-settings/gnome-settings.ini.bak-$TIMESTAMP"

    if [ ! -f "$GNOME_SETTINGS" ]; then
        echo "Missing $GNOME_SETTINGS - is the repo complete?" >&2
        return 1
    fi

    log "Applying the GNOME settings..."
    DCONF_PATH=""
    BACKUP_SECTION=""
    CHANGED=0
    UNREACHABLE=0
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            "" | "#"*)
                continue
                ;;
            "["*"]")
                DCONF_PATH="${line#[}"
                DCONF_PATH="/${DCONF_PATH%]}/"
                BACKUP_SECTION="$line"
                continue
                ;;
        esac

        key="${line%%=*}"
        wanted="${line#*=}"
        current="$(dconf read "$DCONF_PATH$key")"

        if [ "$current" = "$wanted" ]; then
            continue
        fi

        if [ "$UNREACHABLE" = "1" ]; then
            continue
        fi

        # Backed up BEFORE the write, so a backup that cannot be written (set
        # -e ends the function on it) never leaves a changed key without its
        # old value. A key that was never set has nothing to put back, and is
        # not backed up; "dconf reset" is how to unset it again. Should the
        # write below then fail, the backup carries a value that never changed,
        # which is harmless - loading it back is a no-op.
        if [ -n "$current" ]; then
            mkdir -p "$(dirname "$GNOME_SETTINGS_BACKUP")"
            if [ -n "$BACKUP_SECTION" ]; then
                printf '%s\n' "$BACKUP_SECTION" >> "$GNOME_SETTINGS_BACKUP"
                BACKUP_SECTION=""
            fi
            printf '%s=%s\n' "$key" "$current" >> "$GNOME_SETTINGS_BACKUP"
        fi

        if ! dconf write "$DCONF_PATH$key" "$wanted" 2> /dev/null; then
            UNREACHABLE=1
            continue
        fi

        log "  $DCONF_PATH$key: ${current:-<unset>} -> $wanted"
        CHANGED=$((CHANGED + 1))
    done < "$GNOME_SETTINGS"

    if [ "$UNREACHABLE" = "1" ]; then
        # Not a "dconf load" to paste: only this script backs up the old
        # values.
        log "  Could not reach dconf - run this script again in a terminal on the desktop."
        failed "the GNOME settings - run this script again in a terminal on the desktop"
    elif [ "$CHANGED" = "0" ]; then
        log "  GNOME settings are already up to date."
    else
        if [ -f "$GNOME_SETTINGS_BACKUP" ]; then
            log "  Backed up the previous values -> $GNOME_SETTINGS_BACKUP"
        fi
        log "  Changed $CHANGED GNOME settings."
    fi
}
attempt "the GNOME settings" apply_gnome_settings

# -----------------------------------------------------------------------------
# Pin the applications to the dock
# -----------------------------------------------------------------------------
# The dock shows org.gnome.shell favorite-apps, in list order. The list below
# REPLACES the Ubuntu default set (Firefox, Thunderbird, App Center and so on);
# edit it to taste. Only entries whose .desktop file exists are pinned, so a
# program that is missing leaves no dead icon behind. JetBrains Toolbox writes
# its .desktop file on its first launch, not at install, so its icon appears
# only after a re-run of this script with --force (the completion marker
# stops a plain re-run).
DOCK_FAVORITES=(
    org.gnome.Nautilus.desktop   # Files
    Alacritty.desktop            # setup-03-alacritty.sh
    com.microsoft.VSCode.desktop # Visual Studio Code
    orca-ide.desktop             # Orca ADE
    jetbrains-toolbox.desktop    # setup-01-devtools.sh, after first launch
    google-chrome.desktop
    gimp.desktop
    org.gnome.Settings.desktop
)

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

    # The previous favourites are saved before they are replaced, like every
    # other file this script touches, and an unchanged dock is left alone. The
    # write goes through dconf rather than gsettings set because gsettings
    # exits 0 even when it could not reach dconf (see setup-00-packages.sh);
    # without the session bus, as over SSH, the command to run inside the
    # desktop is printed instead.
    if command -v gsettings > /dev/null 2>&1 &&
        gsettings list-schemas 2> /dev/null | grep -x "org.gnome.shell" > /dev/null; then
        # gsettings get prints an empty list as "@as []" and a populated one
        # without the type prefix, so the prefix is stripped for the
        # comparison; the write always carries it, because dconf cannot infer
        # the type of a bare [].
        CURRENT_FAVORITES="$(gsettings get org.gnome.shell favorite-apps)"
        if [ "${CURRENT_FAVORITES#@as }" = "[$FAVORITES]" ]; then
            log "  Dock is already up to date."
        else
            DOCK_BACKUP="$STATE_DIR/gnome-dock/favorite-apps.bak-$TIMESTAMP"
            mkdir -p "$(dirname "$DOCK_BACKUP")"
            printf '%s\n' "$CURRENT_FAVORITES" > "$DOCK_BACKUP"
            log "  Backed up the previous dock -> $DOCK_BACKUP"
            if dconf write /org/gnome/shell/favorite-apps "@as [$FAVORITES]" 2> /dev/null; then
                log "  Dock: $FAVORITES"
            else
                log "  Could not reach dconf."
                failed "the dock - inside a desktop session, run: gsettings set org.gnome.shell favorite-apps \"[$FAVORITES]\""
            fi
        fi
    else
        log "  No GNOME Shell schema found - skipping the dock."
    fi
}
attempt "the dock" pin_dock_favorites

log "Alacritty and herdr pick their configuration up on the next start."
log "The GNOME settings are applied at once; the running desktop picks them up."

STATUS=0
setup_end || STATUS=1

# -----------------------------------------------------------------------------
# Log out to load the extensions
# -----------------------------------------------------------------------------
# Not for this script's own changes - those are live already - but for the
# extensions setup-05-gnome-extensions.sh installed, so it also follows when
# something here failed. Doing it here rather than there lets both scripts run
# in one go. run-setup.sh sets NO_LOGOUT, because it still has to say what went
# wrong in the scripts before this one, and logs out itself.
#
# Not a question, as with the reboots in setup-00 and setup-01: Enter logs
# out; Ctrl-C is the way out for whoever wants to log out later.
offer_logout "$STATUS"
