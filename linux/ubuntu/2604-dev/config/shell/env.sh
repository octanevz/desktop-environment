# shellcheck shell=sh
# PATH and variables for every shell. ~/.profile reads this for login shells,
# also those that are not interactive, and interactive.sh for Zsh and Bash. So
# it has to work in a plain sh, prints nothing and can be read twice.
#
# Installed by setup-00-packages.sh in ~/.config/dev-workstation and replaced
# by update-all.sh: put settings of your own into ~/.zshrc or ~/.bashrc.

# Adds a directory at the front, unless it is on PATH already.
_dw_path() {
    case ":$PATH:" in
        *":$1:"*) ;;
        *) PATH="$1:$PATH" ;;
    esac
}

_dw_path "$HOME/.local/bin"

# ~/.dotnet goes before /usr/bin, not behind it as Microsoft's instructions
# have it: a dotnet-host from apt, which some other program may bring along,
# would answer every "dotnet" there, find no SDK and fail.
if [ -d "$HOME/.dotnet" ]; then
    export DOTNET_ROOT="$HOME/.dotnet"
    export DOTNET_CLI_TELEMETRY_OPTOUT=1
    _dw_path "$HOME/.dotnet/tools"
    _dw_path "$HOME/.dotnet"
fi

# The default Node.js goes on PATH directly, because loading nvm takes about
# 0.3 seconds. The file is read when the shell starts, so it follows
# update-all.sh and "nvm alias default". A version that is on PATH already
# stays, so that a shell started after "nvm use" keeps it - unless it has been
# removed in the meantime.
export NVM_DIR="$HOME/.nvm"
if [ -r "$NVM_DIR/alias/default" ]; then
    _dw_node="${PATH#*"$NVM_DIR/versions/node/"}"
    if [ "$_dw_node" = "$PATH" ] || [ ! -d "$NVM_DIR/versions/node/${_dw_node%%:*}" ]; then
        _dw_node="$NVM_DIR/versions/node/$(cat "$NVM_DIR/alias/default")/bin"
        if [ -d "$_dw_node" ]; then
            _dw_path "$_dw_node"
        fi
    fi
    unset _dw_node
fi

export PATH
unset -f _dw_path

# What programs open when they want something edited: Claude Code on Ctrl-G,
# Ctrl-X Ctrl-E at the prompt, crontab -e. Git has its own setting.
if [ -x "$HOME/.local/bin/nvim" ]; then
    export EDITOR=nvim
fi

# bat colours the headings and options of man pages.
if [ -x "$HOME/.local/bin/bat" ]; then
    export MANPAGER='bat -plman'
fi
