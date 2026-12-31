"""Adds "Open in Terminal" to the file manager, for the default terminal.

Ubuntu has this in its version of the file manager, and the one of Debian comes
from GNOME Terminal and only opens that. Installed by setup-06-configs.sh in
~/.local/share/nautilus-python/extensions; the package python3-nautilus runs
it. xdg-terminal-exec starts the first terminal of ~/.config/xdg-terminals.list.
"""

import subprocess

from gi.repository import GObject, Nautilus


class OpenTerminal(GObject.GObject, Nautilus.MenuProvider):
    # The names have to differ: with one name for both, the entry of a folder
    # opened the folder around it.
    def _items(self, folder, name):
        # A folder on another computer may have no path here.
        path = folder.get_location().get_path()
        if path is None:
            return []
        item = Nautilus.MenuItem(
            name=f"DevWorkstation::{name}", label="Open in Terminal"
        )
        item.connect("activate", self._open, path)
        return [item]

    def _open(self, _item, path):
        subprocess.Popen(["xdg-terminal-exec"], cwd=path, start_new_session=True)

    def get_background_items(self, folder):
        return self._items(folder, "OpenTerminalHere")

    def get_file_items(self, files):
        if len(files) != 1 or not files[0].is_directory():
            return []
        return self._items(files[0], "OpenTerminalInFolder")
