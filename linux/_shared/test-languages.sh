#!/bin/bash
set -euo pipefail

# =============================================================================
# This script tests whether Neovim still supports the languages in use, for
# example after an update of its plugins. It opens the files in test-languages/
# and compares three things with the list in config/nvim/test-languages.lua:
# - the language servers that attach
# - the parser that colours the file
# - the formatter that is available
#
# Run it on a machine where setup-04-lazyvim.sh has completed. It installs and
# repairs nothing. The servers start in a copy of the files, because some write
# into the folder of a project. It takes a few seconds, and half a minute when
# something is missing.
#
# When languages.lua or LAZYVIM_EXTRAS in lists.sh changes, change the
# list and the files, too. Neovim reads its installed configuration, so install
# the change before you run this.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
refuse_arguments "$@"
tmp_dir

# As in setup-04-lazyvim.sh.
export NVIM_APPNAME=nvim
NVIM_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
if ! is_there nvim || [ ! -f "$NVIM_CONFIG/lazyvim.json" ] || [ -e "$NVIM_CONFIG/.setup-04-unfinished" ]; then
    echo "LazyVim is not installed, or not completely. setup-04-lazyvim.sh does that." >&2
    exit 1
fi

# Called at the end, whatever the result is.
name_difference() {
    if [ "$(languages_state)" != "current" ]; then
        echo "Neovim has another languages.lua, or none. So this one was not tested:"
        echo "  $SETUP_DIR/config/nvim/languages.lua"
    fi
}

step "Test the languages of Neovim"
cp -r "$SETUP_DIR/test-languages" "$TMP_DIR/languages"
cd "$TMP_DIR/languages"
# Its messages are only of interest when something fails.
if ! timeout --kill-after=10 90 nvim --headless -n -i NONE \
    --cmd "luafile $SETUP_DIR/config/nvim/headless.lua" \
    "+luafile $SETUP_DIR/config/nvim/test-languages.lua" 2> "$TMP_DIR/messages"; then
    echo
    tail -n 20 "$TMP_DIR/messages" >&2
    echo "Something is missing or does not start. update-all installs what is missing;" >&2
    echo ":LspInfo, :ConformInfo and :InspectTree in the file say more." >&2
    name_difference >&2
    exit 1
fi
log "Neovim supports all of them."
name_difference
