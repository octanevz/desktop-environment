#!/bin/bash
# No -e: a check that fails is a result here, not a reason to stop.
set -uo pipefail

# =============================================================================
# This script checks whether what the setup scripts installed works. A
# completion marker only says that a script reached its end.
# - Asks a new Zsh for its PATH, plugins, keys and aliases
# - Starts every command line tool from that PATH and shows its version
# - Checks Docker, its log settings and the limit for file watchers
# - Checks the plugins and tools of Neovim
# - Checks the Git settings
# - Checks the agents and whether their sandboxes can start
# - Compares the configuration files and GNOME settings with config/
# - Shows which logins are missing
# - Lists the problems, each with the script that solves it, and then exits
#   with 1
#
# It installs and changes nothing, needs no sudo and can run at any time. What
# may well be intended, such as a configuration file of your own, is shown as
# a note and does not count as a problem.
#
# Registered as the check-setup alias by setup-01-devtools.sh.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# No project's settings, such as an .npmrc or .envrc, may influence the checks.
cd / || exit 1

PROBLEMS=()

ok() {
    printf '  \033[32m✓\033[0m %s\n' "$1"
}

note() {
    printf '  \033[33m–\033[0m %s\n' "$1"
}

# What is wrong, and what solves it.
problem() {
    printf '  \033[31m✗ %s\033[0m\n' "$1"
    PROBLEMS+=("$1 - $2")
}

# check GOOD BAD SOLUTION COMMAND... - says GOOD if the command succeeds, and
# otherwise reports BAD as a problem. The time limit and the empty input are
# for a tool that waits for something.
check() {
    local good="$1" bad="$2" solution="$3"
    shift 3
    if timeout 30 "$@" > /dev/null 2>&1 < /dev/null; then
        ok "$good"
    else
        problem "$bad" "$solution"
    fi
}

# check_present SOLUTION NAME... - each has to be on PATH, but is not started.
check_present() {
    local solution="$1" name
    shift
    for name in "$@"; do
        if command -v "$name" > /dev/null 2>&1; then
            ok "$name is installed"
        else
            problem "$name is not on PATH" "$solution"
        fi
    done
}

# check_tools SOLUTION NAME... - each has to be on PATH and to start. Ubuntu's
# gitleaks does not know --version; it only says that it has none.
check_tools() {
    local solution="$1" name output version option
    shift
    for name in "$@"; do
        option=--version
        if [ "$name" = "gitleaks" ]; then
            option=version
        fi
        if ! command -v "$name" > /dev/null 2>&1; then
            problem "$name is not on PATH" "$solution"
        elif ! output="$(timeout 30 "$name" "$option" 2>&1 < /dev/null)"; then
            problem "$name does not start" "$solution"
        else
            version="$(grep -Eo '[0-9]+(\.[0-9]+)+[^ ,)]*' <<< "$output" | sed -n 1p)"
            ok "$name ${version:-(version unknown)}"
        fi
    done
}

# -----------------------------------------------------------------------------
# Check the setup scripts
# -----------------------------------------------------------------------------
step "Setup scripts"
for script in "$SETUP_DIR"/setup-[0-9]*.sh; do
    name="$(basename "$script" .sh)"
    if [ -e "$STATE_DIR/$name.done" ]; then
        ok "$name has completed"
    else
        problem "$name has not completed" "$name.sh"
    fi
done

# -----------------------------------------------------------------------------
# Check the shell
# -----------------------------------------------------------------------------
# Asked of a new Zsh that starts with the PATH of a fresh login. With the
# environment of this terminal, a line missing from .zshrc would go unnoticed.
# The rest of the script then uses the PATH this Zsh ends up with.
step "Shell"
LOGIN_PATH="$(sed -n 's/^PATH="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/environment 2> /dev/null)"
# shellcheck disable=SC2016 # expands in the Zsh
ZSH_STATE="$(env -i HOME="$HOME" USER="$(id -un)" LOGNAME="$(id -un)" TERM=xterm-256color \
    LANG="${LANG:-C.UTF-8}" PATH="${LOGIN_PATH:-/usr/local/bin:/usr/bin:/bin}" \
    timeout 30 zsh -ic '
        print -r -- "@path $PATH"
        print -r -- "@plugins $plugins"
        print -r -- "@editor $EDITOR"
        print -r -- "@search $(bindkey "^R")"
        for name in update-sys update-all clean-tmp check-setup; do
            print -r -- "@$name ${(Q)aliases[$name]}"
        done' 2> /dev/null < /dev/null)"

zsh_state() {
    sed -n "s/^@$1 //p" <<< "$ZSH_STATE" | tail -n 1
}

USER_PATH="$(zsh_state path)"
if [ -n "$USER_PATH" ]; then
    ok "Zsh starts"
    export PATH="$USER_PATH"
else
    problem "Zsh does not start with this .zshrc" "run: zsh -i"
fi
if [ "$(getent passwd "$(id -un)" | cut -d: -f7 | xargs -r basename)" = "zsh" ]; then
    ok "Zsh is the login shell"
else
    problem "Zsh is not the login shell" "run: chsh -s \"\$(command -v zsh)\""
fi
for plugin in fzf-tab zsh-autosuggestions zsh-syntax-highlighting; do
    if [[ " $(zsh_state plugins) " == *" $plugin "* ]] &&
        [ -d "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/$plugin" ]; then
        ok "$plugin is enabled"
    else
        problem "$plugin is not enabled" "setup-00-packages.sh --force"
    fi
done
if [[ "$(zsh_state search)" == *atuin* ]]; then
    ok "Ctrl+R opens atuin"
else
    problem "Ctrl+R does not open atuin" "setup-00-packages.sh --force"
fi
if [ "$(zsh_state editor)" = "nvim" ]; then
    ok "Neovim is the default editor"
else
    note "EDITOR is \"$(zsh_state editor)\", not nvim"
fi
for name in update-sys update-all clean-tmp check-setup; do
    target="$(zsh_state "$name")"
    if [ -z "$target" ]; then
        problem "The alias $name is missing" "setup-01-devtools.sh --force"
    elif [ ! -x "$target" ]; then
        problem "The alias $name leads to $target, which cannot be run" "update-all.sh, started from this folder"
    else
        ok "The alias $name works"
    fi
done

# -----------------------------------------------------------------------------
# Check the command line tools
# -----------------------------------------------------------------------------
step "Command line tools"
check_tools "setup-00-packages.sh --force" \
    git delta git-lfs gitleaks pre-commit shellcheck shfmt \
    bat btop eza fd fzf jq rg xh zoxide atuin direnv tldr psql pgcli
check_tools "setup-01-devtools.sh --force" \
    nvim code google-chrome gh az sqlcmd \
    lazygit lazydocker dive yq tree-sitter hadolint \
    node npm pyright tsc typescript-language-server prettier markdownlint-cli2 devcontainer \
    uv ruff nbstripout dotnet csharp-ls herdr
# "nbdime --version" exits with 1, see setup-01-devtools.sh.
check_tools "setup-01-devtools.sh --force" nbshow
check_tools "setup-03-alacritty.sh --force" alacritty

# -----------------------------------------------------------------------------
# Check Docker
# -----------------------------------------------------------------------------
step "Docker"
use_local_docker
if DOCKER_LOGS="$(timeout 30 docker info --format '{{.LoggingDriver}}' 2> /dev/null)" && [ -n "$DOCKER_LOGS" ]; then
    ok "Docker answers without sudo"
    if [ "$DOCKER_LOGS" = "local" ]; then
        ok "The container logs are limited in size"
    else
        note "The container logs use the driver $DOCKER_LOGS, whose size may not be limited"
    fi
else
    problem "Docker does not answer" "run: docker info; after the installation, log out and in once"
fi
check "Docker Compose works" "Docker Compose does not work" "setup-01-devtools.sh --force" docker compose version
check "Docker Buildx works" "Docker Buildx does not work" "setup-01-devtools.sh --force" docker buildx version
if [ "$(sysctl -n fs.inotify.max_user_instances 2> /dev/null || echo 0)" -ge 1024 ]; then
    ok "The limit for file watchers is raised"
else
    problem "The limit for file watchers is too low" "setup-01-devtools.sh --force"
fi

# -----------------------------------------------------------------------------
# Check Neovim
# -----------------------------------------------------------------------------
# Neovim itself is not started: LazyVim would install what is missing. A tool
# from Mason is a link, which leads nowhere when its installation broke off.
step "Neovim"
NVIM_LOCK="${XDG_CONFIG_HOME:-$HOME/.config}/nvim/lazy-lock.json"
NVIM_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
if NVIM_PLUGINS="$(jq -r 'keys[]' "$NVIM_LOCK" 2> /dev/null)" && [ -n "$NVIM_PLUGINS" ]; then
    MISSING=""
    while IFS= read -r plugin; do
        [ -d "$NVIM_DATA/lazy/$plugin" ] || MISSING+=" $plugin"
    done <<< "$NVIM_PLUGINS"
    if [ -z "$MISSING" ]; then
        ok "All $(wc -l <<< "$NVIM_PLUGINS") plugins are there"
    else
        problem "Missing plugins:$MISSING" "open nvim, or update-all"
    fi
else
    problem "LazyVim is not set up" "setup-04-lazyvim.sh --force"
fi
MASON_TOOLS="$(find "$NVIM_DATA/mason/bin" -mindepth 1 2> /dev/null | wc -l)"
MASON_BROKEN="$(find "$NVIM_DATA/mason/bin" -xtype l -printf ' %f' 2> /dev/null)"
if [ "$MASON_TOOLS" -eq 0 ]; then
    problem "No language servers are installed" "setup-04-lazyvim.sh --force"
elif [ -n "$MASON_BROKEN" ]; then
    problem "Broken language servers or tools:$MASON_BROKEN" "update-all"
else
    ok "The language servers and tools are there ($MASON_TOOLS commands)"
fi

# -----------------------------------------------------------------------------
# Check Git
# -----------------------------------------------------------------------------
step "Git"
for key in user.name user.email; do
    if [ -n "$(git config --global --get "$key")" ]; then
        ok "$key is set"
    else
        problem "$key is not set" "setup-07-git.sh --force"
    fi
done
if [ "$(git config --global --get core.pager)" = "delta" ]; then
    ok "Diffs are shown with delta"
else
    note "Diffs are not shown with delta"
fi
check "Git LFS is set up" "Git LFS is not set up" "setup-07-git.sh --force" git config --global --get filter.lfs.process
check "Notebook diffs are set up" "Notebook diffs are not set up" "setup-07-git.sh --force" \
    git config --global --get diff.jupyternotebook.textconv

# -----------------------------------------------------------------------------
# Check the agents
# -----------------------------------------------------------------------------
step "Agents"
check_tools "setup-01-devtools.sh --force" claude codex opencode
# Not started: Orca is an application with a window.
check_present "setup-01-devtools.sh --force" orca-ide
if [ -d "$HOME/.agents/skills" ] && [ -n "$(ls -A "$HOME/.agents/skills")" ]; then
    ok "Agent skills are installed"
else
    problem "No agent skills are installed" "setup-agents.sh"
fi
check_present "setup-00-packages.sh --force" socat
check "The sandboxes can start" "The sandboxes cannot start" "setup-agents.sh says more" \
    bwrap --ro-bind / / --dev /dev --proc /proc --unshare-user --unshare-pid --unshare-net true
if [ "$(jq -r '.sandbox.enabled' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json" 2> /dev/null)" = "true" ]; then
    ok "The sandbox of Claude Code is on"
else
    note "The sandbox of Claude Code is off; setup-agents.sh turns it on unless the settings say no"
fi

# -----------------------------------------------------------------------------
# Check the settings
# -----------------------------------------------------------------------------
step "Settings"
# compare FILE TARGET - a copy that differs may be intended.
compare() {
    if [ ! -e "$2" ]; then
        problem "$2 is missing" "setup-06-configs.sh --force"
    elif cmp -s "$SETUP_DIR/config/$1" "$2"; then
        ok "$2 is current"
    else
        note "$2 differs from config/$1"
    fi
}
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
compare alacritty/alacritty.toml "$CONFIG_HOME/alacritty/alacritty.toml"
compare herdr/config.toml "$CONFIG_HOME/herdr/config.toml"
compare lazygit/config.yml "$CONFIG_HOME/lazygit/config.yml"
compare xdg-terminals.list "$CONFIG_HOME/xdg-terminals.list"
compare bin/file-picker "$HOME/.local/bin/file-picker"

# The file is described in setup-06-configs.sh.
GNOME_DIFFERENT=()
DCONF_PATH=""
while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
        "" | "#"*) ;;
        "["*"]")
            DCONF_PATH="${line#[}"
            DCONF_PATH="/${DCONF_PATH%]}/"
            ;;
        *)
            if [ "$(dconf read "$DCONF_PATH${line%%=*}" 2> /dev/null)" != "${line#*=}" ]; then
                GNOME_DIFFERENT+=("$DCONF_PATH${line%%=*}")
            fi
            ;;
    esac
done < "$SETUP_DIR/config/dconf/gnome-settings.ini"
if [ ${#GNOME_DIFFERENT[@]} -eq 0 ]; then
    ok "The GNOME settings are current"
else
    note "These GNOME settings differ from config/dconf/gnome-settings.ini:"
    printf '      %s\n' "${GNOME_DIFFERENT[@]}"
fi

# Needs the running desktop, so there is nothing to say over SSH.
if ENABLED_EXTENSIONS="$(timeout 10 gnome-extensions list --enabled 2> /dev/null)"; then
    for uuid in caffeine@patapon.info tilingshell@ferrarodomenico.com; do
        if grep -qxF "$uuid" <<< "$ENABLED_EXTENSIONS"; then
            ok "The extension $uuid is enabled"
        else
            problem "The extension $uuid is not enabled" "setup-05-gnome-extensions.sh --force"
        fi
    done
else
    note "The GNOME extensions can only be checked in a terminal on the desktop"
fi

# -----------------------------------------------------------------------------
# Check the logins
# -----------------------------------------------------------------------------
# Only notes, because each of them is optional.
step "Logins"
# login NAME COMMAND-TO-LOG-IN COMMAND...
login() {
    local name="$1" how="$2"
    shift 2
    if timeout 30 "$@" > /dev/null 2>&1 < /dev/null; then
        ok "$name"
    else
        note "$name: not logged in, or not reachable. Run: $how"
    fi
}
login GitHub "gh auth login" gh auth status
login Azure "az login" az account get-access-token --output none
login "Claude Code" "claude auth login" bash -c 'claude auth status | grep "\"loggedIn\": *true"'
login Codex "codex login" codex login status

# -----------------------------------------------------------------------------
# Show the result
# -----------------------------------------------------------------------------
step "Result"
if [ ${#PROBLEMS[@]} -eq 0 ]; then
    log "Everything that was checked works."
    exit 0
fi
printf '\033[31m%s\033[0m\n' "Problems (${#PROBLEMS[@]}), each with what solves it:"
printf '  %s\n' "${PROBLEMS[@]}"
exit 1
