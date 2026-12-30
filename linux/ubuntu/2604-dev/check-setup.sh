#!/bin/bash
# No -e: a check that fails is a result here, not a reason to stop.
set -uo pipefail

# =============================================================================
# This script checks whether what the setup scripts installed works. A
# completion marker only says that a script reached its end.
# - Asks a new Zsh and a new Bash for their PATH, aliases and integrations
# - Starts every command line tool from that PATH and shows its version
# - Checks the packages, language, fonts and applications
# - Checks Docker, its log settings, where it keeps logins, and the limits for
#   file watchers
# - Checks the plugins and tools of Neovim
# - Checks the Git settings
# - Checks the agents, their plugins, skills and integrations, and whether
#   their sandboxes can start
# - Compares the configuration files and GNOME settings with config/
# - Shows which logins are missing
# - Lists the problems, each with the script that solves it, and then exits
#   with 1
#
# It installs and changes nothing, needs no sudo and can run at any time. What
# may well be intended, such as a configuration file of your own, is shown as
# a note and does not count as a problem.
#
# What has to be there is in lists.sh, which the setup scripts install from.
#
# There is an alias for it, see config/shell/interactive.sh.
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
            problem "$name is missing" "$solution"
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
            problem "$name is missing" "$solution"
        elif ! output="$(timeout 30 "$name" "$option" 2>&1 < /dev/null)"; then
            problem "$name does not start" "$solution"
        else
            version="$(grep -Eo '[0-9]+(\.[0-9]+)+[^ ,)]*' <<< "$output" | sed -n 1p)"
            ok "$name ${version:-(version unknown)}"
        fi
    done
}

# check_list GOOD BAD SOLUTION WANTED INSTALLED - both are lists with one entry
# per line; says GOOD, or reports what is missing as one problem.
check_list() {
    local missing
    missing="$(grep -vxF -f <(printf '%s\n' "$5") <<< "$4" | paste -sd ' ')"
    if [ -z "$missing" ]; then
        ok "$1"
    else
        problem "$2: $missing" "$3"
    fi
}

lines() {
    printf '%s\n' "$@"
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
# Asked of new shells that start with the PATH of a fresh login. With the
# environment of this terminal, a line missing from .zshrc would go unnoticed.
# The rest of the script then uses the PATH the Zsh ends up with.
step "Shell"
LOGIN_PATH="$(sed -n 's/^PATH="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/environment 2> /dev/null)"
new_shell() {
    env -i HOME="$HOME" USER="$(id -un)" LOGNAME="$(id -un)" TERM=xterm-256color \
        LANG="${LANG:-C.UTF-8}" PATH="${LOGIN_PATH:-/usr/local/bin:/usr/bin:/bin}" \
        timeout 30 "$@" 2> /dev/null < /dev/null
}

# Works in both. Prints one line for each thing that is there, and @ lines with
# values.
# shellcheck disable=SC2016 # expands in the shells
SHELL_PROBE='
    for name in l lf ld cls update-sys update-all clean-tmp check-setup; do
        if alias "$name" > /dev/null 2>&1; then echo "$name"; fi
    done
    for name in z nvm _direnv_hook; do
        if typeset -f "$name" > /dev/null 2>&1; then echo "$name"; fi
    done
    for name in FZF_CTRL_T_COMMAND MANPAGER ATUIN_SESSION; do
        if [ -n "$(printenv "$name")" ]; then echo "$name"; fi
    done
    echo "@path $PATH"
    echo "@editor $EDITOR"
    echo "@scripts $DEV_WORKSTATION"
'
SHELL_WANTED="$(lines l lf ld cls "${ALIAS_SCRIPTS[@]}" z nvm _direnv_hook FZF_CTRL_T_COMMAND MANPAGER ATUIN_SESSION)"
# shellcheck disable=SC2016 # expands in the Zsh
ZSH_STATE="$(new_shell zsh -ic "$SHELL_PROBE"'
    echo "@plugins $plugins"
    echo "@search $(bindkey "^R")"
    echo "@files $(bindkey "^T")"')"
BASH_STATE="$(new_shell bash -ic "$SHELL_PROBE")"

# state NAME [STATE] - the value of an @ line.
state() {
    sed -n "s/^@$1 //p" <<< "${2-$ZSH_STATE}" | tail -n 1
}

USER_PATH="$(state path)"
if [ -n "$USER_PATH" ]; then
    ok "Zsh starts"
    export PATH="$USER_PATH"
    check_list "Zsh has all aliases and integrations" "Missing in Zsh" "update-all" "$SHELL_WANTED" "$ZSH_STATE"
else
    problem "Zsh does not start with this .zshrc" "run: zsh -i"
fi
if [ -n "$(state path "$BASH_STATE")" ]; then
    ok "Bash starts"
    check_list "Bash has all aliases and integrations" "Missing in Bash" "update-all" "$SHELL_WANTED" "$BASH_STATE"
else
    problem "Bash does not start with this .bashrc" "run: bash -i"
fi
# A login shell that is not interactive only reads ~/.profile.
# shellcheck disable=SC2016 # expands in the Bash
check_list "A Bash login finds the tools in your home directory" "A Bash login does not find" "update-all" \
    "$(lines nvim claude uv node dotnet)" \
    "$(new_shell bash -lc 'for name in nvim claude uv node dotnet; do command -v "$name" > /dev/null && echo "$name"; done')"

SHELL_DIFFERENT=""
for file in "$SETUP_DIR"/config/shell/*.{sh,zsh}; do
    cmp -s "$file" "$SHELL_CONFIG/${file##*/}" || SHELL_DIFFERENT+=" ${file##*/}"
done
if [ -z "$SHELL_DIFFERENT" ]; then
    ok "The files in $SHELL_CONFIG are current"
else
    problem "Not the current version in $SHELL_CONFIG:$SHELL_DIFFERENT" "update-all"
fi
SCRIPTS_DIR="$(state scripts)"
if [ -x "$SCRIPTS_DIR/update-all.sh" ]; then
    ok "The aliases lead to $SCRIPTS_DIR"
else
    problem "The aliases lead to ${SCRIPTS_DIR:-nowhere}, where the scripts are not" "update-all.sh, started from this folder"
fi

if [ "$(getent passwd "$(id -un)" | cut -d: -f7 | xargs -r basename)" = "zsh" ]; then
    ok "Zsh is the login shell"
else
    problem "Zsh is not the login shell" "run: chsh -s \"\$(command -v zsh)\""
fi
for plugin in "${ZSH_PLUGINS[@]%%|*}"; do
    if [[ " $(state plugins) " == *" $plugin "* ]] &&
        [ -d "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/$plugin" ]; then
        ok "$plugin is enabled"
    else
        problem "$plugin is not enabled" "setup-00-packages.sh --force"
    fi
done
if [[ "$(state search)" == *atuin* ]]; then
    ok "Ctrl+R opens atuin"
else
    problem "Ctrl+R does not open atuin" "look in .zshrc for a line that binds it again"
fi
if [[ "$(state files)" == *fzf* ]]; then
    ok "Ctrl+T opens fzf"
else
    problem "Ctrl+T does not open fzf" "look in .zshrc for a line that binds it again"
fi
if [ "$(state editor)" = "nvim" ]; then
    ok "Neovim is the default editor"
else
    note "EDITOR is \"$(state editor)\", not nvim"
fi
COMPLETIONS=""
for name in yq uv uvx ruff herdr; do
    [ -s "$ZSH_COMPLETIONS/_$name" ] || COMPLETIONS+=" $name (Zsh)"
    [ -s "$BASH_COMPLETIONS/$name" ] || COMPLETIONS+=" $name (Bash)"
done
if [ -z "$COMPLETIONS" ]; then
    ok "The completions are there"
else
    problem "Missing completions:$COMPLETIONS" "update-all"
fi

# -----------------------------------------------------------------------------
# Check the command line tools
# -----------------------------------------------------------------------------
step "Command line tools"
# installed NAME... - prints those that dpkg has.
installed() {
    dpkg-query -W -f='${db:Status-Status} ${Package}\n' "$@" 2> /dev/null | sed -n 's/^installed //p' | sort -u
}
check_list "All ${#APT_PACKAGES[@]} packages of setup-00-packages.sh are installed" "Missing packages" \
    "setup-00-packages.sh --force" "$(lines "${APT_PACKAGES[@]}")" "$(installed "${APT_PACKAGES[@]}")"
check_tools "setup-00-packages.sh --force" \
    git delta git-lfs gitleaks pre-commit shellcheck shfmt \
    bat btop eza fd fzf jq rg xh zoxide atuin direnv tldr psql pgcli
check_tools "setup-01-devtools.sh --force" \
    nvim code google-chrome gh az "${GITHUB_TOOLS[@]}" \
    node npm pyright tsc typescript-language-server prettier markdownlint-cli2 devcontainer \
    uv ruff nbstripout dotnet csharp-ls herdr
# "nbdime --version" exits with 1, see setup-01-devtools.sh.
check_tools "setup-01-devtools.sh --force" nbshow
# By its path: Ubuntu brings an older one along.
check_tools "setup-03-alacritty.sh --force" /usr/local/bin/alacritty
NPM_WANTED="$(lines "${NPM_PACKAGES[@]}" | sed 's/\(.\)@.*/\1/')"
check_list "All npm packages are installed" "Missing npm packages" "setup-01-devtools.sh --force" \
    "$NPM_WANTED" "$(npm ls -g --depth=0 --json 2> /dev/null | jq -r '.dependencies // {} | keys[]')"
check_list "All uv tools are installed" "Missing uv tools" "setup-01-devtools.sh --force" \
    "$(lines "${UV_TOOLS[@]}")" "$(uv tool list 2> /dev/null | awk '{ print $1 }')"

# -----------------------------------------------------------------------------
# Check the language, the fonts and the applications
# -----------------------------------------------------------------------------
step "Language, fonts and applications"
LOCALE_FILE="$(cat /etc/locale.conf /etc/default/locale 2> /dev/null)"
if grep -qE "^LANG=\"?$UI_LOCALE" <<< "$LOCALE_FILE" && grep -qE "^LC_TIME=\"?$FORMATS_LOCALE" <<< "$LOCALE_FILE"; then
    ok "The language is $UI_LOCALE, the formats are $FORMATS_LOCALE"
else
    note "The language or formats are not $UI_LOCALE and $FORMATS_LOCALE, see /etc/locale.conf"
fi
for name in "$UI_LOCALE" "$FORMATS_LOCALE"; do
    if [ -n "$(LC_ALL="$name" locale charmap 2>&1 > /dev/null)" ]; then
        problem "The locale $name is not available" "setup-00-packages.sh --force"
    fi
done
for entry in "${NERD_FONTS[@]}"; do
    IFS='|' read -r _ name _ <<< "$entry"
    if [ -n "$(find "$FONTS_DIR/$name" -name '*.ttf' -print -quit 2> /dev/null)" ]; then
        ok "The font $name is installed"
    else
        problem "The font $name is missing" "setup-00-packages.sh --force"
    fi
done
if [ -x "$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox" ] &&
    [ -L "$HOME/.local/bin/jetbrains-toolbox" ]; then
    ok "JetBrains Toolbox is installed"
else
    problem "JetBrains Toolbox is missing" "setup-01-devtools.sh --force"
fi
if [ "$(systemd-detect-virt 2> /dev/null)" = "vmware" ]; then
    check "The VMware tools are installed" "The VMware tools are missing" "setup-00-packages.sh --force" \
        dpkg-query -W open-vm-tools-desktop
fi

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
DOCKER_CONFIG_FILE="${DOCKER_CONFIG:-$HOME/.docker}/config.json"
DOCKER_STORE="$(jq -r '.credsStore // ""' "$DOCKER_CONFIG_FILE" 2> /dev/null)"
DOCKER_LOGINS="$(jq -r "$DOCKER_FILE_LOGINS" "$DOCKER_CONFIG_FILE" 2> /dev/null)"
if [ -n "$DOCKER_LOGINS" ]; then
    note "Docker logins are readable in $DOCKER_CONFIG_FILE: $DOCKER_LOGINS. Run docker logout for each, then setup-01-devtools.sh --force"
elif [ "$DOCKER_STORE" = "keyring" ]; then
    check "Docker keeps logins in the keyring" "The helper for Docker logins is missing" "setup-01-devtools.sh --force" \
        test -x /usr/local/bin/docker-credential-keyring -a -x /usr/bin/docker-credential-secretservice
elif [ -n "$DOCKER_STORE" ] || jq -e '(.credHelpers // {}) != {}' "$DOCKER_CONFIG_FILE" > /dev/null 2>&1; then
    note "Docker logins are kept where $DOCKER_CONFIG_FILE says, not in the keyring"
else
    problem "Docker would write logins into $DOCKER_CONFIG_FILE" "setup-01-devtools.sh --force"
fi
LOW_LIMITS=""
for entry in "${INOTIFY_LIMITS[@]}"; do
    IFS='|' read -r key value <<< "$entry"
    [ "$(sysctl -n "$key" 2> /dev/null || echo 0)" -ge "$value" ] || LOW_LIMITS+=" $key"
done
if [ -z "$LOW_LIMITS" ]; then
    ok "The limits for file watchers are raised"
else
    problem "Limits for file watchers are too low:$LOW_LIMITS" "setup-01-devtools.sh --force"
fi

# -----------------------------------------------------------------------------
# Check Neovim
# -----------------------------------------------------------------------------
# Neovim itself is not started: LazyVim would install what is missing. A tool
# from Mason is a link, which leads nowhere when its installation broke off.
step "Neovim"
NVIM_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
NVIM_LOCK="$NVIM_CONFIG/lazy-lock.json"
NVIM_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
if [ ! -e "$NVIM_CONFIG" ]; then
    problem "Neovim has no configuration" "setup-04-lazyvim.sh --force"
elif [ -e "$NVIM_CONFIG/.setup-04-unfinished" ]; then
    problem "The installation of LazyVim is unfinished" "setup-04-lazyvim.sh, without --force"
elif [ ! -f "$NVIM_CONFIG/lazyvim.json" ]; then
    note "Neovim has a configuration of your own, which is not checked"
else
    check_list "All Neovim plugins are there" "Missing Neovim plugins" "open nvim, or update-all" \
        "$(jq -r 'keys[]' "$NVIM_LOCK" 2> /dev/null || echo "lazy-lock.json")" \
        "$(ls "$NVIM_DATA/lazy" 2> /dev/null)"
    # config/nvim/mason-sync.lua writes down what the configuration asks for.
    MASON_BROKEN="$(find "$NVIM_DATA/mason/bin" -xtype l -printf ' %f' 2> /dev/null)"
    if [ ! -s "$NVIM_DATA/mason/wanted-tools" ]; then
        problem "The language servers and tools of Neovim were never completely installed" "update-all"
    elif [ -n "$MASON_BROKEN" ]; then
        problem "Broken language servers or tools of Neovim:$MASON_BROKEN" "update-all"
    else
        check_list "The language servers and tools are there" "Missing language servers or tools of Neovim" "update-all" \
            "$(cat "$NVIM_DATA/mason/wanted-tools")" "$(ls "$NVIM_DATA/mason/packages" 2> /dev/null)"
    fi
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
GIT_MISSING=""
GIT_DIFFERENT=()
for entry in "${GIT_SETTINGS[@]}" "${DELTA_SETTINGS[@]}"; do
    value="$(git config --global --get "${entry%%|*}")"
    if [ -z "$value" ]; then
        GIT_MISSING+=" ${entry%%|*}"
    elif [ "$value" != "${entry#*|}" ]; then
        GIT_DIFFERENT+=("${entry%%|*} is $value, not ${entry#*|}")
    fi
done
if [ -n "$GIT_MISSING" ]; then
    problem "Missing Git settings:$GIT_MISSING" "setup-07-git.sh --force"
elif [ ${#GIT_DIFFERENT[@]} -eq 0 ]; then
    ok "The Git settings are current"
fi
if [ ${#GIT_DIFFERENT[@]} -gt 0 ]; then
    note "These Git settings differ from lists.sh:"
    printf '      %s\n' "${GIT_DIFFERENT[@]}"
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
check_list "All plugins of Claude Code are installed" "Missing plugins of Claude Code" "setup-agents.sh" \
    "$(lines "${CLAUDE_PLUGINS[@]}")" "$(timeout 30 claude plugin list --json 2> /dev/null < /dev/null | jq -r '.[].id')"
check_list "All agent skills are installed" "Missing agent skills" "setup-agents.sh" \
    "$(lines find-skills "${ORCA_SKILLS[@]}")" "$(ls "$HOME/.agents/skills" 2> /dev/null)"
check_list "The herdr integrations are installed" "Missing herdr integrations" "setup-agents.sh" \
    "$(lines "${HERDR_AGENTS[@]}")" \
    "$(timeout 30 herdr integration status 2> /dev/null < /dev/null | awk -F: '!/: not installed/ { print $1 }')"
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

# dconf_differences FILE PATH - prints the keys whose value is not the one in
# the file, which is described in setup-06-configs.sh. Its sections are below
# PATH.
dconf_differences() {
    local line path="$2"
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            "" | "#"*) ;;
            "[/]") path="$2" ;;
            "["*"]")
                path="${line#[}"
                path="$2${path%]}/"
                ;;
            *)
                if [ "$(dconf read "$path${line%%=*}" 2> /dev/null)" != "${line#*=}" ]; then
                    printf '      %s\n' "$path${line%%=*}"
                fi
                ;;
        esac
    done < "$SETUP_DIR/config/dconf/$1"
}
for entry in "/|gnome-settings.ini" "${DCONF_SETTINGS[@]}"; do
    DIFFERENT="$(dconf_differences "${entry#*|}" "${entry%%|*}")"
    if [ -z "$DIFFERENT" ]; then
        ok "The settings in config/dconf/${entry#*|} are current"
    else
        note "These settings differ from config/dconf/${entry#*|}:"
        printf '%s\n' "$DIFFERENT"
    fi
done

BROWSER=""
for type in "${BROWSER_TYPES[@]}"; do
    [ "$(xdg-mime query default "$type" 2> /dev/null)" = "google-chrome.desktop" ] || BROWSER+=" $type"
done
if [ -z "$BROWSER" ]; then
    ok "Chrome is the default browser"
else
    note "Chrome is not the default for:$BROWSER"
fi
DOCK="$(dconf read /org/gnome/shell/favorite-apps 2> /dev/null)"
DOCK_MISSING=""
for name in "${DOCK_FAVORITES[@]}"; do
    [[ "$DOCK" == *"'$name'"* ]] || DOCK_MISSING+=" ${name%.desktop}"
done
if [ -z "$DOCK_MISSING" ]; then
    ok "All programs are in the dock"
else
    note "Not in the dock:$DOCK_MISSING"
fi

# Needs the running desktop, so there is nothing to say over SSH.
if ENABLED_EXTENSIONS="$(timeout 10 gnome-extensions list --enabled 2> /dev/null)"; then
    for uuid in "${EXTENSION_UUIDS[@]}"; do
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
