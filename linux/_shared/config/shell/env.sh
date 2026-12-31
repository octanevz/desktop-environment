# shellcheck shell=sh
# PATH and variables for every shell. The login shells read it, also those that
# are not interactive: Zsh from ~/.zprofile, Bash and sh from ~/.profile. So do
# the programs of the desktop, because GNOME starts its session through the
# login shell. zsh.zsh reads it again for every terminal. So it has to work in
# a plain sh, prints nothing and can be read twice.
#
# Installed by setup-00-packages.sh in ~/.config/dev-workstation and replaced
# by update-all.sh: put settings of your own into ~/.zshrc.

# Puts a directory at the front of PATH, also when it is on it already: a line
# in another file may have added it at the end, where a program of the system
# would come first.
_dw_path() {
    _dw_rest="$PATH:"
    _dw_kept=""
    while [ -n "$_dw_rest" ]; do
        _dw_entry="${_dw_rest%%:*}"
        _dw_rest="${_dw_rest#*:}"
        [ "$_dw_entry" = "$1" ] || _dw_kept="$_dw_kept:$_dw_entry"
    done
    PATH="$1$_dw_kept"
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
# update-all.sh and "nvm alias default".
#
# The desktop hands the version of its login on to every terminal, which may be
# an old one by now. So a version that is on PATH already is taken off, except
# the one NVM_BIN names: "nvm use" sets that, and a shell started after it
# keeps the choice. When the default is not an exact version, such as lts/*,
# none is left, and zsh.zsh has nvm find it.
export NVM_DIR="$HOME/.nvm"
if [ -r "$NVM_DIR/alias/default" ]; then
    _dw_node="$NVM_DIR/versions/node/$(cat "$NVM_DIR/alias/default")/bin"
    case "${NVM_BIN:-}" in
        "$NVM_DIR/versions/node/"*) [ ! -d "$NVM_BIN" ] || _dw_node="$NVM_BIN" ;;
    esac
    _dw_rest="$PATH:"
    _dw_kept=""
    while [ -n "$_dw_rest" ]; do
        _dw_entry="${_dw_rest%%:*}"
        _dw_rest="${_dw_rest#*:}"
        case "$_dw_entry" in
            "$_dw_node") _dw_kept="$_dw_kept:$_dw_entry" ;;
            "$NVM_DIR/versions/node/"*) ;;
            *) _dw_kept="$_dw_kept:$_dw_entry" ;;
        esac
    done
    PATH="${_dw_kept#:}"
    if [ -d "$_dw_node" ]; then
        _dw_path "$_dw_node"
    fi
fi

# When the finished package of a version cannot be downloaded, nvm would
# compile it, which takes very long and hides what went wrong.
export NVM_NO_SOURCE_FALLBACK=1

export PATH
unset -f _dw_path
unset _dw_node _dw_rest _dw_kept _dw_entry

# What programs open when they want something edited: Claude Code on Ctrl-G,
# Ctrl-X Ctrl-E at the prompt, crontab -e. Git has its own setting.
if [ -x "$HOME/.local/bin/nvim" ]; then
    export EDITOR=nvim
fi

# bat colours the headings and options of man pages.
if [ -x "$HOME/.local/bin/bat" ]; then
    export MANPAGER='bat -plman'
fi
