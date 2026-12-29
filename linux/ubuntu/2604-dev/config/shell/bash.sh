# shellcheck shell=bash
# The interactive Bash, as close to the Zsh as it gets: Oh My Zsh with its
# plugins and fzf-tab only exist there. ~/.bashrc reads this at its end.
#
# Installed by setup-00-packages.sh in ~/.config/dev-workstation and replaced
# by update-all.sh: put settings of your own into ~/.bashrc.

# ble.sh gives Bash suggestions and highlighting, and atuin the hooks it needs
# to record commands. It wants a terminal.
if [ -t 0 ] && [ -t 1 ] && [ -r /usr/share/blesh/ble.sh ]; then
    # shellcheck source=/dev/null
    . /usr/share/blesh/ble.sh
fi

# shellcheck source=interactive.sh
. "${XDG_CONFIG_HOME:-$HOME/.config}/dev-workstation/interactive.sh"

# fzf: Ctrl-T inserts a file path, Alt-C changes the directory. ble.sh has its
# own way to bind these keys. fzf takes Ctrl-R too, and the last one wins, so
# atuin has to come after it.
if command -v fzf > /dev/null 2>&1; then
    if [ -n "${BLE_VERSION:-}" ]; then
        ble-import -d integration/fzf-completion
        ble-import -d integration/fzf-key-bindings
    else
        eval "$(fzf --bash)"
    fi
fi

# atuin: Ctrl-R searches the history, which both shells share.
if command -v atuin > /dev/null 2>&1; then
    eval "$(atuin init bash --disable-up-arrow)"
fi

# zoxide: z jumps to a directory by a part of its path, zi asks with fzf.
if command -v zoxide > /dev/null 2>&1; then
    eval "$(zoxide init bash)"
fi

# direnv: loads the .envrc of a directory that was allowed with "direnv allow".
if command -v direnv > /dev/null 2>&1; then
    eval "$(direnv hook bash)"
fi
