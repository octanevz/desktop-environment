# The interactive Zsh. ~/.zshrc reads this at its end: Oh My Zsh defines an l
# of its own, turns on Zsh's completion menu and starts the completion system,
# all of which has to be done before.
#
# Installed by setup-00-packages.sh in ~/.config/dev-workstation and replaced
# by update-all.sh: put settings of your own into ~/.zshrc.
_dw_dir="${XDG_CONFIG_HOME:-$HOME/.config}/dev-workstation"
. "$_dw_dir/env.sh"

# eza instead of ls: icons, clickable file names and ISO dates. lf lists only
# files, ld only directories.
if (( $+commands[eza] )); then
    alias l='eza --icons=always -la --color=always --hyperlink --time-style long-iso'
    alias lf='eza --icons=always -la --color=always --hyperlink --time-style long-iso --only-files'
    alias ld='eza --icons=always -la --color=always --hyperlink --time-style long-iso --only-dirs'
fi

# command-not-found: says which package has a command that is missing. The file
# belongs to that package.
if [ -r /etc/zsh_command_not_found ]; then
    . /etc/zsh_command_not_found
fi

# Muscle memory from the Windows command line.
alias cls='clear'

# location.sh sets DEV_WORKSTATION, the directory of the scripts. It is only
# looked up when an alias is used, so a space in it does no harm.
if [ -r "$_dw_dir/location.sh" ]; then
    . "$_dw_dir/location.sh"
    alias update-sys='"$DEV_WORKSTATION/update-sys.sh"'
    alias update-all='"$DEV_WORKSTATION/update-all.sh"'
    alias clean-tmp='"$DEV_WORKSTATION/clean-tmp.sh"'
    alias check-setup='"$DEV_WORKSTATION/check-setup.sh"'
fi
unset _dw_dir

# nvm is loaded when it is first used. If the default is not an exact version,
# such as lts/*, only nvm itself can work out which one it is. Its file
# bash_completion makes the completions for Zsh as well.
if [ -s "$NVM_DIR/nvm.sh" ]; then
    nvm() {
        unset -f nvm
        . "$NVM_DIR/nvm.sh"
        . "$NVM_DIR/bash_completion"
        nvm "$@"
    }
    case ":$PATH" in
        *":$NVM_DIR/versions/node/"*) ;;
        *) nvm use default > /dev/null 2>&1 ;;
    esac
fi

# fzf-tab: Tab completion in fzf, with a preview of the directory for cd and z.
# Zsh's own menu would come up first. The [%d] names the groups.
zstyle ':completion:*:*:*:*:*' menu no
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':fzf-tab:complete:(cd|z):*' fzf-preview 'eza -1 --icons=always --color=always $realpath'

# az: its package has completions for Bash only, which bashcompinit makes work
# in Zsh. az itself answers each Tab, so that takes a moment.
if [ -r /etc/bash_completion.d/azure-cli ]; then
    autoload -U +X bashcompinit && bashcompinit
    . /etc/bash_completion.d/azure-cli
fi

# fzf: Ctrl-T inserts a file path, Alt-C changes the directory. It looks for
# files with fd instead of find, which respects .gitignore, and shows them with
# bat and eza. It binds Ctrl-R too, and the last one wins, so atuin has to come
# after it.
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_CTRL_T_OPTS="--preview 'bat -n --color=always {}'"
export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
export FZF_ALT_C_OPTS="--preview 'eza --icons=always -la --color=always {}'"
if (( $+commands[fzf] )); then
    source <(fzf --zsh)
fi

# atuin: Ctrl-R searches the history. The arrow key stays the plain "previous
# command"; without --disable-up-arrow it opens atuin as well.
if (( $+commands[atuin] )); then
    eval "$(atuin init zsh --disable-up-arrow)"
fi

# zoxide: z jumps to a directory by a part of its path, zi asks with fzf.
if (( $+commands[zoxide] )); then
    eval "$(zoxide init zsh)"
fi

# direnv: loads the .envrc of a directory that was allowed with "direnv allow".
# DIRENV_LOG_FORMAT="" in ~/.zshrc keeps it quiet.
if (( $+commands[direnv] )); then
    eval "$(direnv hook zsh)"
fi
