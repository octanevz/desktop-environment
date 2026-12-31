#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Detects the running GNOME Shell version
# - Downloads Caffeine and Tiling Shell from extensions.gnome.org for exactly
#   that shell version
# - Installs them per-user and enables them, and those of APT_EXTENSIONS, which
#   make the desktop of Debian like the one of Ubuntu
# - Loads their settings from config/dconf
#
# Run this AFTER setup-00-packages.sh, which installs curl, python3, dconf-cli
# and gnome-shell-extension-manager (for managing and configuring the
# extensions from a GUI afterwards); this script verifies they are there.
# gnome-shell and its gnome-extensions tool are required and expected to be
# present already; the script stops if they are not.
#
# Extension builds are per shell version, so the shell version is detected at
# runtime rather than hardcoded, and the script refuses to install anything
# that is not published for it.
#
# The settings for both extensions ARE carried over: they are deployed from
# config/dconf/*.ini. To capture your own, configure the
# extensions through Extension Manager and re-dump them into the repo:
#
#   dconf dump /org/gnome/shell/extensions/caffeine/ \
#       > config/dconf/caffeine.ini
#   dconf dump /org/gnome/shell/extensions/tilingshell/ \
#       > config/dconf/tiling-shell.ini
#
# Each key that changes is noted before, with its old value, in a file of
# commands that puts it back, see set_dconf in common.sh.
#
# The script stops at the first thing that fails: an extension that has no
# release for this shell, or a setting dconf rejects. The next plain run
# continues from there.
# =============================================================================

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
EGO_URL="https://extensions.gnome.org"

# Where "gnome-extensions install" puts them: the XDG user data directory,
# resolved with its default the way setup-06-configs.sh resolves the
# application directories.
EXTENSIONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions"

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# Already-installed extensions are skipped. --force (or FORCE=1), parsed by
# setup_begin, re-downloads and reinstalls them, which also picks up a newer
# release.
setup_begin "$@"
stop_at_failure

# -----------------------------------------------------------------------------
# Verify the prerequisites
# -----------------------------------------------------------------------------
step "Install the GNOME extensions"
log "Verifying the prerequisites..."
need_from setup-00-packages curl dconf python3

if ! command -v gnome-shell > /dev/null 2>&1; then
    echo "gnome-shell was not found. This script only makes sense on a GNOME" >&2
    echo "desktop." >&2
    exit 1
fi

# gnome-extensions ships with gnome-shell and does the installing here, so it
# is a hard requirement rather than something to work around. So are gsettings
# and the settings of the shell, for enabling the extensions.
SCHEMAS=""
if command -v gsettings > /dev/null 2>&1; then
    SCHEMAS="$(gsettings list-schemas)"
fi
if ! command -v gnome-extensions > /dev/null 2>&1 || ! grep -qx "org.gnome.shell" <<< "$SCHEMAS"; then
    echo "gnome-extensions, gsettings or the settings of GNOME Shell are missing." >&2
    echo "They come with gnome-shell, so this is an incomplete GNOME installation" >&2
    echo "- fix that and re-run." >&2
    exit 1
fi

need_desktop

# Extension Manager, for configuring the extensions afterwards. Its command has
# had two names.
if ! is_there gnome-extensions-app; then
    need_from setup-00-packages extension-manager
fi

# -----------------------------------------------------------------------------
# Detect the GNOME Shell version
# -----------------------------------------------------------------------------
# "gnome-shell --version" prints e.g. "GNOME Shell 50.1"; extensions are
# published against the major version ("50"), which is what the API expects.
SHELL_VERSION="$(gnome-shell --version | awk '{ print $3 }')"
SHELL_MAJOR="${SHELL_VERSION%%.*}"

log "Detected GNOME Shell $SHELL_VERSION (extensions for shell $SHELL_MAJOR)."

# -----------------------------------------------------------------------------
# Install the extensions
# -----------------------------------------------------------------------------
# The extension-info API is queried per extension. Its shell_version_map is
# the authoritative answer - it maps each supported shell version to the
# release built for it, and that entry's "pk" is the version_tag the download
# URL needs. The top-level download_url is not used: for an unsupported shell
# version it falls back to some other build instead of failing.
#
# Below every prerequisite and shell-version check, so the marker goes now.
log "Installing the extensions..."
setup_invalidate

# An installed extension is skipped only when its metadata.json lists the
# running shell version: a home directory restored from an older
# installation carries builds for the shell of that time, which the running
# one would refuse to load, and those are reinstalled like a missing one.
install_extension() {
    local uuid="$1"
    METADATA="$EXTENSIONS_DIR/$uuid/metadata.json"
    # What the shell loads. Without it, the installation is not complete.
    CODE="$EXTENSIONS_DIR/$uuid/extension.js"
    if [ -f "$METADATA" ] && [ -s "$CODE" ] && [ "$FORCE" != "1" ] &&
        python3 -c '
import json, sys
metadata = json.load(open(sys.argv[1]))
sys.exit(0 if sys.argv[2] in map(str, metadata.get("shell-version", [])) else 1)
' "$METADATA" "$SHELL_MAJOR"; then
        log "$uuid is already installed for GNOME Shell $SHELL_MAJOR. Skipping (use --force to reinstall)."
        return
    fi

    log "Querying extensions.gnome.org for $uuid..."
    INFO="$(fetch_text "$EGO_URL/extension-info/?uuid=$uuid")"

    # Prints "<pk> <version>" for the matching shell, or nothing at all.
    RELEASE="$(printf '%s' "$INFO" | python3 -c "
import json, sys
info = json.load(sys.stdin)
release = (info.get('shell_version_map') or {}).get('$SHELL_MAJOR')
if release:
    print(release['pk'], release['version'])
")"

    if [ -z "$RELEASE" ]; then
        echo "$uuid has no release for GNOME Shell $SHELL_MAJOR." >&2
        echo "Refusing to install a build for a different shell version." >&2
        echo "Check $EGO_URL for its supported versions. To do without it, remove it" >&2
        echo "from EXTENSION_UUIDS in lists.sh." >&2
        return 1
    fi

    VERSION_TAG="${RELEASE% *}"
    EXTENSION_VERSION="${RELEASE#* }"

    log "Downloading $uuid version $EXTENSION_VERSION..."
    ZIP="$TMP_DIR/$uuid.shell-extension.zip"
    # The site publishes no checksums, so there is nothing to compare.
    download "$EGO_URL/download-extension/$uuid.shell-extension.zip?version_tag=$VERSION_TAG" "$ZIP"

    gnome-extensions install --force "$ZIP"
    need "$METADATA" "$CODE"

    log "Installed $uuid version $EXTENSION_VERSION."
}
for uuid in "${EXTENSION_UUIDS[@]}"; do
    attempt "the extension $uuid" install_extension "$uuid"
done

# -----------------------------------------------------------------------------
# Enable the extensions
# -----------------------------------------------------------------------------
# "gnome-extensions enable" is not used: it first asks the running shell
# whether the extension exists, and a freshly unzipped extension is unknown to
# the shell until the next login, so it fails with "does not exist" and the
# extensions stayed disabled. Enabling is only the enabled-extensions key in
# org.gnome.shell, so that key is written directly - the shell reads it when
# it next starts. The UUIDs are appended to whatever is already enabled and
# dropped from disabled-extensions, which takes precedence over it.
#
enable_extensions() {
    log "Enabling the extensions..."
    for key in enabled-extensions disabled-extensions; do
        CURRENT="$(gsettings get org.gnome.shell "$key")"

        # Prints the list with the UUIDs added (enabled) or removed (disabled)
        # as a GVariant literal, or nothing when it is unchanged. The type
        # prefix is always carried, because dconf cannot infer the type of a
        # bare [].
        WANTED="$(python3 -c "
import ast, sys
key, current = sys.argv[1], sys.argv[2]
uuids = sys.argv[3:]
items = ast.literal_eval(current.removeprefix('@as '))
if key == 'enabled-extensions':
    new = items + [u for u in uuids if u not in items]
else:
    new = [u for u in items if u not in uuids]
if new != items:
    print('@as [' + ', '.join(repr(u) for u in new) + ']')
" "$key" "$CURRENT" "${EXTENSION_UUIDS[@]}" "${APT_EXTENSIONS[@]}")"

        if [ -z "$WANTED" ]; then
            log "$key is already up to date."
        else
            set_dconf "/org/gnome/shell/$key" "$WANTED"
        fi
    done
}
attempt "enabling the extensions" enable_extensions

# -----------------------------------------------------------------------------
# Load the extension settings
# -----------------------------------------------------------------------------
# Only the keys that are in the files; anything else under that path stays. This
# overwrites changes made through Extension Manager since the files were
# written. Tiling Shell rewrites some of the keys itself (selected-layouts,
# last-version-name-installed), so expect changes on most runs.
#
# This works with or without a running shell - dconf is only a database, and
# the extensions read it when the shell next starts them.
#
# last-version-name-installed in tiling-shell.ini is written by the extension
# and suppresses its "what's new" screen; it is carried over as dumped.
log "Loading the extension settings..."
for entry in "${DCONF_SETTINGS[@]}"; do
    attempt "the settings in ${entry##*|}" apply_dconf_file "${entry##*|}" "${entry%%|*}"
done
say_dconf_undo

# -----------------------------------------------------------------------------
# Verify the installation
# -----------------------------------------------------------------------------
log "Verifying the installation..."
for uuid in "${EXTENSION_UUIDS[@]}"; do
    METADATA="$EXTENSIONS_DIR/$uuid/metadata.json"
    if [ -f "$METADATA" ] && [ -s "$EXTENSIONS_DIR/$uuid/extension.js" ]; then
        INSTALLED="$(python3 -c '
import json, sys
print(json.load(open(sys.argv[1])).get("version", "unknown"))
' "$METADATA")"
        log "$uuid: version $INSTALLED"
    else
        failed "the extension $uuid, which is not completely installed"
    fi
done

# -----------------------------------------------------------------------------
# Log out to load the extensions
# -----------------------------------------------------------------------------
# Enabling an extension does not load it into the running shell. On X11 the
# shell can be restarted with Alt+F2 r, but both systems default to Wayland,
# where that does not exist - the session has to be ended and started again.
# That is left to setup-06-configs.sh, the next script, which ends by logging
# out - so the extensions and the desktop settings arrive in one new session.
step "Log out to load the extensions"
# This can be a choice, so it is not changed.
if [ "$(gsettings get org.gnome.shell disable-user-extensions)" = "true" ]; then
    log "GNOME has all extensions switched off, so they do not load at the next login"
    log "either. To switch them on:"
    log "  gsettings set org.gnome.shell disable-user-extensions false"
else
    log "The extensions load at the next login. setup-06-configs.sh, the next"
    log "script, logs out when it is done - run it now and log back in after it."
fi
log ""
log "After changing anything in Extension Manager, re-dump it into the repo"
log "so the next machine gets it - see the comment at the top of this script."

setup_end
