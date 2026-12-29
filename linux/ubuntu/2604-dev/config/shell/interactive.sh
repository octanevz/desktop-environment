# shellcheck shell=bash
# What interactive Zsh and Bash have in common; zsh.sh and bash.sh read it. It
# has to work in both.
#
# Installed by setup-00-packages.sh in ~/.config/dev-workstation and replaced
# by update-all.sh: put settings of your own into ~/.zshrc or ~/.bashrc.
_dw_dir="${XDG_CONFIG_HOME:-$HOME/.config}/dev-workstation"

# shellcheck source=env.sh
. "$_dw_dir/env.sh"

# eza instead of ls: icons, clickable file names and ISO dates. lf lists only
# files, ld only directories.
if command -v eza > /dev/null 2>&1; then
    alias l='eza --icons=always -la --color=always --hyperlink --time-style long-iso'
    alias lf='eza --icons=always -la --color=always --hyperlink --time-style long-iso --only-files'
    alias ld='eza --icons=always -la --color=always --hyperlink --time-style long-iso --only-dirs'
fi

# Muscle memory from the Windows command line.
alias cls='clear'

# location.sh sets DEV_WORKSTATION, the directory of the scripts. It is only
# looked up when an alias is used, so a space in it does no harm.
if [ -r "$_dw_dir/location.sh" ]; then
    # shellcheck source=/dev/null
    . "$_dw_dir/location.sh"
    alias update-sys='"$DEV_WORKSTATION/update-sys.sh"'
    alias update-all='"$DEV_WORKSTATION/update-all.sh"'
    alias clean-tmp='"$DEV_WORKSTATION/clean-tmp.sh"'
    alias check-setup='"$DEV_WORKSTATION/check-setup.sh"'
fi
unset _dw_dir

# nvm is loaded when it is first used. If the default is not an exact version,
# such as lts/*, only nvm itself can work out which one it is.
if [ -s "$NVM_DIR/nvm.sh" ]; then
    nvm() {
        unset -f nvm
        # shellcheck source=/dev/null
        . "$NVM_DIR/nvm.sh"
        # shellcheck source=/dev/null
        . "$NVM_DIR/bash_completion"
        nvm "$@"
    }
    case ":$PATH" in
        *":$NVM_DIR/versions/node/"*) ;;
        *) nvm use default > /dev/null 2>&1 ;;
    esac
fi

# fzf looks for files with fd instead of find, which respects .gitignore, and
# shows them with bat and eza.
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_CTRL_T_OPTS="--preview 'bat -n --color=always {}'"
export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
export FZF_ALT_C_OPTS="--preview 'eza --icons=always -la --color=always {}'"
