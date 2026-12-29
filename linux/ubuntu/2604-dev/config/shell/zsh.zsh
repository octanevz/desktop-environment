# The interactive Zsh. ~/.zshrc reads this at its end: Oh My Zsh defines an l
# of its own, turns on Zsh's completion menu and starts the completion system,
# all of which has to be done before.
#
# Installed by setup-00-packages.sh in ~/.config/dev-workstation and replaced
# by update-all.sh: put settings of your own into ~/.zshrc.
. "${XDG_CONFIG_HOME:-$HOME/.config}/dev-workstation/interactive.sh"

# fzf-tab: Tab completion in fzf, with a preview of the directory for cd and z.
# Zsh's own menu would come up first. The [%d] names the groups.
zstyle ':completion:*:*:*:*:*' menu no
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':fzf-tab:complete:(cd|z):*' fzf-preview 'eza -1 --icons=always --color=always $realpath'

# fzf: Ctrl-T inserts a file path, Alt-C changes the directory. It binds Ctrl-R
# too, and the last one wins, so atuin has to come after it.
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
