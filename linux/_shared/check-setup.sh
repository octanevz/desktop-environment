#!/bin/bash
# No -e: a check that fails is a result here, not a reason to stop.
set -uo pipefail

# =============================================================================
# This script checks whether what the setup scripts installed works. A
# completion marker only says that a script reached its end.
# - Asks a new Zsh for its PATH, aliases and integrations, and login shells of
#   Zsh and Bash for their PATH
# - Starts every command line tool from that PATH and shows its version
# - Checks the packages, language, fonts and applications
# - Checks Docker, its log settings, where it keeps logins, and the limits for
#   file watchers
# - Checks the plugins and tools of Neovim
# - Checks the Git settings and the SSH keys
# - Checks the agents, their plugins, skills, integrations and settings
# - Compares the configuration files and GNOME settings with config/
# - Shows which logins are missing
# - Lists the problems, each with the script that solves it, and then exits
#   with 1
#
# It installs nothing, changes no settings, needs no sudo and can run at any
# time. The tools it starts may write to their own logs and caches. What may
# well be intended, such as a configuration file of your own, is shown as a
# note and does not count as a problem.
#
# What has to be there is in lists.sh, which the setup scripts install from.
#
# There is an alias for it, see config/shell/zsh.zsh.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
refuse_arguments "$@"

# The Azure CLI writes a log for every call, and deletes older ones for it.
export AZURE_LOGGING_ENABLE_LOG_FILE=false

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

# check_tools SOLUTION NAME... - each has to be on PATH and to start. The
# gitleaks of both systems does not know --version; it only says that it has
# none.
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

# check_optional SOLUTION ENTRY COMMAND LIST... - the same for the COMMAND of
# an optional ENTRY, but only while that is on its LIST from lists.sh.
check_optional() {
    if listed "$2" "${@:4}"; then
        check_tools "$1" "$3"
    fi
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

# Prints one line for each thing that is there, and @ lines with values. The
# aliases to look for are its arguments.
ALIASES_WANTED=(l lf ld cls "${ALIAS_SCRIPTS[@]}")
# shellcheck disable=SC2016 # expands in the Zsh
ZSH_STATE="$(new_shell zsh -ic '
    for name in "$@"; do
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
    echo "@plugins $plugins"
    echo "@az $_comps[az]"
    echo "@search $(bindkey "^R")"
    echo "@files $(bindkey "^T")"' zsh "${ALIASES_WANTED[@]}")"
SHELL_WANTED="$(lines "${ALIASES_WANTED[@]}" z nvm _direnv_hook FZF_CTRL_T_COMMAND MANPAGER ATUIN_SESSION)"

# state NAME - the value of an @ line.
state() {
    sed -n "s/^@$1 //p" <<< "$ZSH_STATE" | tail -n 1
}

USER_PATH="$(state path)"
if [ -n "$USER_PATH" ]; then
    ok "Zsh starts"
    export PATH="$USER_PATH"
    check_list "Zsh has all aliases and integrations" "Missing in Zsh" "update-all" "$SHELL_WANTED" "$ZSH_STATE"
else
    problem "Zsh does not start with this .zshrc" "run: zsh -i"
fi
# What the programs of the desktop get, because GNOME starts its session
# through the login shell. One that is not interactive only reads ~/.zprofile,
# or ~/.profile in Bash. Without nvm, they only find a default Node.js that is
# an exact version, which is what the scripts set.
LOGIN_WANTED=(nvim claude uv dotnet)
if grep -qxE 'v?[0-9]+\.[0-9]+\.[0-9]+' "$NVM_DIR/alias/default" 2> /dev/null; then
    LOGIN_WANTED+=(node)
fi
for shell_name in zsh bash; do
    # shellcheck disable=SC2016 # expands in the login shell
    check_list "A login with ${shell_name^} finds the tools in your home directory" \
        "A login with ${shell_name^} does not find" "update-all" "$(lines "${LOGIN_WANTED[@]}")" \
        "$(new_shell "$shell_name" -lc 'for name in "$@"; do command -v "$name" > /dev/null && echo "$name"; done' \
            "$shell_name" "${LOGIN_WANTED[@]}")"
done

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
    if ! zsh_plugin_installed "$plugin"; then
        problem "$plugin is not completely installed" "setup-00-packages.sh --force"
    elif [[ " $(state plugins) " == *" $plugin "* ]]; then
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
# check_file NAME FILE SOLUTION - here and below, a solution that brings back
# the single file, because the script would replace other settings too.
check_file() {
    if [ -s "$2" ]; then
        ok "$1 is there"
    else
        problem "$1 is missing: $2" "$3"
    fi
}
# Its filter keeps some commands with passwords out of the history. When there
# is no file, atuin writes one with its defaults, which have no such filter, as
# soon as a shell starts. So that one counts as missing. Yours may differ.
ATUIN_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/atuin/config.toml"
if [ ! -s "$ATUIN_CONFIG" ] || [ "$(atuin default-config 2> /dev/null)" = "$(cat "$ATUIN_CONFIG")" ]; then
    problem "The configuration of atuin with the filter for passwords is missing: $ATUIN_CONFIG" \
        "run: install -D -m 644 $(printf '%q %q' "$SETUP_DIR/config/atuin/config.toml" "$ATUIN_CONFIG")"
elif ! grep -qE '^[[:space:]]*history_filter[[:space:]]*=' "$ATUIN_CONFIG"; then
    note "$ATUIN_CONFIG has no history_filter, so passwords on the command line get into the history"
else
    ok "atuin keeps commands with passwords out of the history"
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
COMPLETIONS_MISSING=""
while IFS= read -r name; do
    [ -s "$ZSH_COMPLETIONS/_$name" ] || COMPLETIONS_MISSING+=" $name"
done < <(wanted_completions)
# The one of az is no file, zsh.zsh takes it over from Bash.
if command -v az > /dev/null 2>&1 && [ -z "$(state az)" ]; then
    COMPLETIONS_MISSING+=" az"
fi
if [ -z "$COMPLETIONS_MISSING" ]; then
    ok "The completions are there"
else
    problem "Missing completions:$COMPLETIONS_MISSING" "update-all"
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
for name in "${APT_UNWANTED[@]}"; do
    [ -z "$(installed "$name")" ] || note "$name is installed, which setup-00-packages.sh --force removes"
done
if ! SOURCES_MISSING="$(missing_sources 2> /dev/null)"; then
    problem "apt cannot read its package sources" "sudo apt update says why"
elif [ -z "$SOURCES_MISSING" ]; then
    ok "The package sources outside of ${DISTRO_NAME%% *} are in use"
else
    while read -r package suite; do
        SOURCE_SOLUTION="setup-01-devtools.sh --force"
        supported_system || SOURCE_SOLUTION="$(source_advice "$suite")"
        problem "The package source of $package is missing or switched off, so it stays at its version" "$SOURCE_SOLUTION"
    done <<< "$SOURCES_MISSING"
fi
check_tools "setup-00-packages.sh --force" \
    git delta git-lfs gitleaks pre-commit shellcheck shfmt \
    bat eza fd fzf jq rg zoxide atuin direnv tldr
for entry in "btop|btop" "xh|xh" "postgresql-client|psql" "pgcli|pgcli"; do
    check_optional "setup-00-packages.sh --force" "${entry%%|*}" "${entry#*|}" "${APT_PACKAGES[@]}"
done
check "tldr has its pages" "tldr has no pages" "run: tldr --update" tldr --list
check_tools "setup-01-devtools.sh --force" \
    nvim code google-chrome gh az "${GITHUB_TOOLS[@]}" \
    node npm pyright tsc typescript-language-server prettier markdownlint-cli2 \
    uv ruff dotnet csharp-ls herdr
check_optional "setup-01-devtools.sh --force" nbstripout nbstripout "${UV_TOOLS[@]}"
check_optional "setup-01-devtools.sh --force" pytest pytest "${UV_TOOLS[@]}"
check_optional "setup-01-devtools.sh --force" @devcontainers/cli devcontainer "${NPM_PACKAGES[@]}"
check_list "All extensions of the Azure CLI are installed" "Missing extensions of the Azure CLI" "update-all" \
    "$(lines "${AZ_EXTENSIONS[@]}")" "$(timeout 30 az extension list --query '[].name' --output tsv 2> /dev/null < /dev/null)"
# The language server does not work with every major version of TypeScript.
for entry in "node|Node.js|$NODE_MAJOR" "tsc|TypeScript|$TYPESCRIPT_MAJOR"; do
    IFS='|' read -r tool name major <<< "$entry"
    version="$(timeout 30 "$tool" --version 2> /dev/null < /dev/null | grep -Eo '[0-9]+' | sed -n 1p)"
    if [ "$version" = "$major" ]; then
        ok "$name has the major version $major"
    elif [ -n "$version" ]; then
        problem "$name has the major version $version, not $major" "update-all"
    fi
done
# "nbdime --version" exits with 1, see setup-01-devtools.sh.
check_tools "setup-01-devtools.sh --force" nbshow
# By its path: a package of the system could be an older one.
check_tools "setup-03-alacritty.sh --force" /usr/local/bin/alacritty
ALACRITTY_MISSING="$(missing_alacritty_files | grep -vx /usr/local/bin/alacritty | paste -sd ' ')"
if [ -z "$ALACRITTY_MISSING" ]; then
    ok "Alacritty has its desktop entry, manual pages and completions"
else
    problem "Missing files of Alacritty: $ALACRITTY_MISSING" "setup-03-alacritty.sh --force"
fi
NPM_WANTED="$(lines "${NPM_PACKAGES[@]}" | sed 's/\(.\)@.*/\1/')"
check_list "All npm packages are installed" "Missing npm packages" "setup-01-devtools.sh --force" \
    "$NPM_WANTED" "$(npm ls -g --depth=0 --json 2> /dev/null | jq -r '.dependencies // {} | keys[]')"
check_list "All uv tools are installed" "Missing uv tools" "setup-01-devtools.sh --force" \
    "$(lines "${UV_TOOLS[@]}")" "$(uv tool list 2> /dev/null | awk '{ print $1 }')"

# -----------------------------------------------------------------------------
# Check the language, the fonts and the applications
# -----------------------------------------------------------------------------
step "Language, fonts and applications"
# Only a note, because other formats can be a choice.
LOCALE_FILE="$(cat /etc/locale.conf /etc/default/locale 2> /dev/null)"
LOCALE_OTHER=""
grep -qE "^LANG=\"?$UI_LOCALE" <<< "$LOCALE_FILE" || LOCALE_OTHER+=" LANG"
for name in "${FORMAT_CATEGORIES[@]}"; do
    grep -qE "^$name=\"?$FORMATS_LOCALE" <<< "$LOCALE_FILE" || LOCALE_OTHER+=" $name"
done
if [ -z "$LOCALE_OTHER" ]; then
    ok "The language is $UI_LOCALE, the formats are $FORMATS_LOCALE"
else
    note "Not $UI_LOCALE for the language or $FORMATS_LOCALE for the formats in /etc/locale.conf:$LOCALE_OTHER"
fi
# GNOME has its own setting for the formats, which wins on the desktop.
GNOME_REGION="$(dconf read /system/locale/region 2> /dev/null)"
if [ "$GNOME_REGION" = "'$FORMATS_LOCALE'" ]; then
    ok "GNOME uses the formats $FORMATS_LOCALE"
else
    note "GNOME uses the formats ${GNOME_REGION:-of the language}, not $FORMATS_LOCALE. They are in the settings under Region & Language"
fi
for name in "$UI_LOCALE" "$FORMATS_LOCALE"; do
    if [ -n "$(LC_ALL="$name" locale charmap 2>&1 > /dev/null)" ]; then
        problem "The locale $name is not available" "setup-00-packages.sh --force"
    fi
done
for name in $(printf '%s\n' "${NERD_FONTS[@]}" | cut -d'|' -f2) "${SYSTEM_FONTS[@]%%|*}"; do
    case "$(font_state "$name")" in
        complete) ok "The font $name is installed" ;;
        missing) problem "The font $name is missing" "setup-00-packages.sh --force" ;;
        *) problem "The font $name is not completely installed" "setup-00-packages.sh --force" ;;
    esac
done
if ! check_link "$HOME/.local/bin/jetbrains-toolbox" "$HOME/.local/share/JetBrains/Toolbox" "JetBrains Toolbox" 2> /dev/null; then
    problem "$HOME/.local/bin/jetbrains-toolbox is another command" "move it to another place, then setup-01-devtools.sh --force"
elif [ -x "$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox" ] &&
    [ -L "$HOME/.local/bin/jetbrains-toolbox" ]; then
    ok "JetBrains Toolbox is installed"
    # Toolbox writes it at its first start, which the script takes care of.
    check_file "The desktop entry of JetBrains Toolbox" \
        "${XDG_DATA_HOME:-$HOME/.local/share}/applications/jetbrains-toolbox.desktop" "setup-01-devtools.sh --force"
else
    problem "JetBrains Toolbox is missing" "setup-01-devtools.sh --force"
fi
case "$(systemd-detect-virt 2> /dev/null)" in
    vmware)
        check_list "The VMware tools are installed" "The VMware tools are missing" "setup-00-packages.sh --force" \
            open-vm-tools-desktop "$(installed open-vm-tools-desktop)"
        ;;
    none)
        check_list "nvtop is installed" "The monitor for the graphics card is missing" "setup-00-packages.sh --force" \
            nvtop "$(installed nvtop)"
        ;;
esac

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
DOCKER_HELPERS="$(jq -r '(.credHelpers // {}) | keys | join(", ")' "$DOCKER_CONFIG_FILE" 2> /dev/null)"
# For a file with helpers for single registries only. The setup leaves it as it
# is, so its --force would not help.
DOCKER_ADVICE='"credsStore": "keyring" in that file prevents this'
if [ -n "$DOCKER_LOGINS" ] && [ -z "$DOCKER_STORE" ] && [ -n "$DOCKER_HELPERS" ]; then
    note "Docker logins are readable in $DOCKER_CONFIG_FILE: $DOCKER_LOGINS. Only $DOCKER_HELPERS has a helper, and docker login to any other registry writes the password there. Run docker logout for each; then $DOCKER_ADVICE"
elif [ -n "$DOCKER_LOGINS" ]; then
    note "Docker logins are readable in $DOCKER_CONFIG_FILE: $DOCKER_LOGINS. Run docker logout for each, then setup-01-devtools.sh --force"
elif [ "$DOCKER_STORE" = "keyring" ]; then
    check "Docker keeps logins in the keyring" "The helper for Docker logins is missing" "setup-01-devtools.sh --force" \
        test -x /usr/local/bin/docker-credential-keyring -a -x /usr/bin/docker-credential-secretservice
elif [ -z "$DOCKER_STORE" ] && [ -n "$DOCKER_HELPERS" ]; then
    note "Only $DOCKER_HELPERS has a helper for Docker logins. docker login to any other registry writes the password almost readable into $DOCKER_CONFIG_FILE; $DOCKER_ADVICE"
elif [ -n "$DOCKER_STORE" ]; then
    note "Docker logins are kept where $DOCKER_CONFIG_FILE says, not in the keyring"
else
    problem "Docker would write logins into $DOCKER_CONFIG_FILE" "setup-01-devtools.sh --force"
fi
if [ -e /usr/local/bin/docker-credential-keyring ]; then
    check "The helper for Docker logins is current" "The helper for Docker logins is not the current one" "update-all" \
        cmp -s "$SETUP_DIR/config/docker/docker-credential-keyring" /usr/local/bin/docker-credential-keyring
fi
LOW_LIMITS=""
for entry in "${INOTIFY_LIMITS[@]}"; do
    IFS='|' read -r key value <<< "$entry"
    [ "$(kernel_limit "$key" 2> /dev/null || echo 0)" -ge "$value" ] || LOW_LIMITS+=" $key"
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
    # Without these two, the file cannot be right, and nothing would be
    # missing.
    if ! jq -e 'has("LazyVim") and has("lazy.nvim")' "$NVIM_LOCK" > /dev/null 2>&1; then
        problem "The list of the Neovim plugins is missing or incomplete: $NVIM_LOCK" "update-all"
    else
        check_list "All Neovim plugins are there" "Missing Neovim plugins" "open nvim, or update-all" \
            "$(jq -r 'keys[]' "$NVIM_LOCK")" "$(ls "$NVIM_DATA/lazy" 2> /dev/null)"
    fi
    # Only a note, because you may have turned one off.
    EXTRAS_MISSING="$(lines "${LAZYVIM_EXTRAS[@]}" |
        grep -vxF -f <(jq -r '.extras[]?' "$NVIM_CONFIG/lazyvim.json" 2> /dev/null | sed 's/^lazyvim\.plugins\.extras\.//') |
        paste -sd ' ')"
    if [ -z "$EXTRAS_MISSING" ]; then
        ok "All extras of LazyVim are turned on"
    else
        note "Extras of LazyVim that are not turned on: $EXTRAS_MISSING. To add them: :LazyExtras in Neovim"
    fi
    SQLFLUFF_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/sqlfluff/.sqlfluff"
    check_file "The configuration of sqlfluff" "$SQLFLUFF_CONFIG" \
        "run: mkdir -p $(printf '%q' "$(dirname "$SQLFLUFF_CONFIG")") && printf '[sqlfluff]\\ndialect = postgres\\n' > $(printf '%q' "$SQLFLUFF_CONFIG")"
    # Only a note when it differs: a configuration of your own can have a
    # lazyvim.json too, and changes of your own to this file.
    case "$(languages_state)" in
        current) ok "The settings for the languages are current" ;;
        old) problem "The settings for the languages are not the current version" "update-all" ;;
        *) note "$NVIM_CONFIG/lua/plugins/languages.lua is missing or has changes of your own, so update-all leaves it alone. To take over the one of the repository: cp $SETUP_DIR/config/nvim/languages.lua $NVIM_CONFIG/lua/plugins/" ;;
    esac
    # config/nvim/mason-sync.lua writes down what the configuration asks for.
    MASON_BROKEN="$(find "$NVIM_DATA/mason/bin" -xtype l -printf ' %f' 2> /dev/null)"
    if [ ! -s "$NVIM_DATA/mason/wanted-tools" ] || [ ! -s "$NVIM_DATA/mason/wanted-links" ]; then
        problem "The language servers and tools of Neovim were never completely installed" "update-all"
    elif [ -n "$MASON_BROKEN" ]; then
        problem "Broken language servers or tools of Neovim:$MASON_BROKEN" "update-all"
    else
        check_list "The language servers and tools are there" "Missing language servers or tools of Neovim" "update-all" \
            "$(cat "$NVIM_DATA/mason/wanted-tools")" "$(ls "$NVIM_DATA/mason/packages" 2> /dev/null)"
        check_list "Their commands are there" "Missing commands of language servers or tools of Neovim" "update-all" \
            "$(cat "$NVIM_DATA/mason/wanted-links")" "$(ls "$NVIM_DATA/mason/bin" 2> /dev/null)"
    fi
fi

# -----------------------------------------------------------------------------
# Check Git
# -----------------------------------------------------------------------------
step "Git"
# from_include KEY - says which file a setting is from, if that is one that
# ~/.gitconfig includes.
from_include() {
    local file
    file="$(git_origin "$1")"
    case "$file" in
        "" | "$HOME/.gitconfig" | "${XDG_CONFIG_HOME:-$HOME/.config}/git/config") ;;
        *) printf ' (from %s)' "$file" ;;
    esac
}
for key in user.name user.email; do
    if [ -n "$(git_config --get "$key")" ]; then
        ok "$key is set$(from_include "$key")"
    else
        problem "$key is not set" "setup-07-git.sh --force"
    fi
done
GIT_MISSING=""
GIT_DIFFERENT=()
for entry in "${GIT_SETTINGS[@]}" "${DELTA_SETTINGS[@]}"; do
    value="$(git_config --get "${entry%%|*}")"
    if [ -z "$value" ]; then
        GIT_MISSING+=" ${entry%%|*}"
    elif [ "$value" != "${entry#*|}" ]; then
        GIT_DIFFERENT+=("${entry%%|*} is $value, not ${entry#*|}$(from_include "${entry%%|*}")")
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
if lfs_registered; then
    ok "Git LFS is set up"
else
    problem "Git LFS is not completely set up" "setup-07-git.sh --force"
fi
NOTEBOOK_RULE="$(notebook_rule)"
if [ "$NOTEBOOK_RULE" = "other" ]; then
    note "A rule of your own in $(git_attributes) says how to compare notebooks"
elif [ "$NOTEBOOK_RULE" = "ours" ] && [ -n "$(git_config --get diff.jupyternotebook.textconv)" ]; then
    ok "Notebook diffs are set up"
else
    problem "Notebook diffs are not set up" "setup-07-git.sh --force"
fi

# -----------------------------------------------------------------------------
# Check the agents
# -----------------------------------------------------------------------------
step "Agents"
check_tools "setup-01-devtools.sh --force" claude codex
# One that was installed with npm comes first on PATH.
CODEX_STARTS="$(command -v codex)"
if [ -n "$CODEX_STARTS" ] && [ "$CODEX_STARTS" != "$HOME/.local/bin/codex" ]; then
    problem "codex starts $CODEX_STARTS, not $HOME/.local/bin/codex" \
        "remove the other one by hand: $CODEX_STARTS"
fi
check_optional "setup-01-devtools.sh --force" opencode-ai opencode "${NPM_PACKAGES[@]}"
# Not started: Orca is an application with a window.
check_present "setup-01-devtools.sh --force" orca-ide
PLUGIN_LIST="$(timeout 30 claude plugin list --json 2> /dev/null < /dev/null)"
check_list "All plugins of Claude Code are installed" "Missing plugins of Claude Code" "setup-agents.sh" \
    "$(lines "${CLAUDE_PLUGINS[@]}")" "$(jq -r '.[].id' <<< "$PLUGIN_LIST")"
# plugins_with CONDITION - the plugins of the list to which it applies.
plugins_with() {
    jq -r --args "[.[] | select(IN(.id; \$ARGS.positional[])) | select($1) | .id] | unique | join(\", \")" \
        "${CLAUDE_PLUGINS[@]}" <<< "$PLUGIN_LIST" 2> /dev/null
}
PLUGINS_BROKEN="$(plugins_with '((.errors // .error) // []) | length > 0')"
PLUGINS_OFF="$(plugins_with '.enabled == false')"
[ -z "$PLUGINS_BROKEN" ] || problem "Claude Code cannot load these plugins: $PLUGINS_BROKEN" "claude plugin list says why"
[ -z "$PLUGINS_OFF" ] || note "These plugins of Claude Code are switched off: $PLUGINS_OFF"
check_list "All agent skills are installed" "Missing agent skills" "setup-agents.sh" \
    "$(lines find-skills "${ORCA_SKILLS[@]}")" \
    "$(find -L "$HOME/.agents/skills" -mindepth 2 -maxdepth 2 -name SKILL.md -size +0 -printf '%h\n' 2> /dev/null | sed 's|.*/||')"
# Claude Code only looks here, where each skill is a link.
check_list "Claude Code finds the skills" "Skills that Claude Code does not find" "setup-agents.sh" \
    "$(lines find-skills "${ORCA_SKILLS[@]}")" \
    "$(find -L "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills" -mindepth 2 -maxdepth 2 -name SKILL.md -size +0 -printf '%h\n' 2> /dev/null | sed 's|.*/||')"
check_list "The herdr integrations are installed" "Missing herdr integrations" "setup-agents.sh" \
    "$(herdr_agents)" \
    "$(timeout 30 herdr integration status 2> /dev/null < /dev/null | awk -F: '!/: not installed/ { print $1 }')"
# codex-debate starts Codex in a read-only sandbox.
if listed codex-debate@octanevz "${CLAUDE_PLUGINS[@]}"; then
    if PROBE_ERROR="$(timeout 30 "${DEBATE_PROBE[@]}" 2>&1 < /dev/null)"; then
        ok "The sandbox for the debates with Codex works"
    else
        # Codex can write warnings before the error.
        problem "The sandbox for the debates with Codex does not work: $(tail -n 1 <<< "${PROBE_ERROR:-no message}")" "$SANDBOX_ADVICE"
    fi
fi
if bwrap_profile_replaced; then
    note "An earlier version of this setup has replaced Ubuntu's AppArmor profile for bwrap, which lifts a protection. Run setup-agents.sh, then setup-00-packages.sh --force, to bring it back"
fi

# The setup leaves the sandboxes and the automatic memory of both off. One that
# is on can be a decision.
CLAUDE_SETTINGS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
CODEX_SETTINGS="${CODEX_HOME:-$HOME/.codex}/config.toml"
if [ "$(jq -r '.sandbox.enabled' "$CLAUDE_SETTINGS" 2> /dev/null)" = "true" ]; then
    note "The sandbox of Claude Code is on, and logins such as those for Git do not work in it. To turn it off: setup-agents.sh, or if that leaves it on, \"enabled\": false under \"sandbox\" in $CLAUDE_SETTINGS"
else
    ok "The sandbox of Claude Code is off"
fi
case "$(timeout 30 codex doctor --json 2> /dev/null < /dev/null |
    jq -r '.checks["sandbox.helpers"].details["filesystem sandbox"] // empty' 2> /dev/null)" in
    unrestricted) ok "The sandbox of Codex is off" ;;
    "") note "Whether the sandbox of Codex is off could not be found out, see: codex doctor" ;;
    *) note "The sandbox of Codex is on, and logins such as those for Git do not work in it. To turn it off: setup-agents.sh, or if that leaves it on, sandbox_mode = \"danger-full-access\" in place of sandbox_mode or default_permissions in $CODEX_SETTINGS" ;;
esac
# Not "//", for which false is the same as missing.
if [ "$(jq -r '.autoMemoryEnabled' "$CLAUDE_SETTINGS" 2> /dev/null)" = "false" ]; then
    ok "Claude Code makes no notes by itself"
else
    note "Claude Code makes notes about your projects by itself. To turn that off: setup-agents.sh, or if that leaves it on, \"autoMemoryEnabled\": false in $CLAUDE_SETTINGS"
fi
if [ "$(timeout 30 codex features list 2> /dev/null < /dev/null | awk '$1 == "memories" { print $NF }')" = "true" ]; then
    note "Codex makes notes about your projects by itself. To turn that off: memories = false under [features] in $CODEX_SETTINGS"
else
    ok "Codex makes no notes by itself"
fi

# Only after a question, because Docker gives the rights of root. "deny" goes
# before "ask", and "ask" before "allow". A rule of your own that refuses or
# allows Docker is a decision.
claude_docker() {
    jq -e --arg kind "$1" '[.permissions[$kind][]?] |
        any(. == "Bash(docker *)" or . == "Bash(docker:*)")' "$CLAUDE_SETTINGS" > /dev/null 2>&1
}
if claude_docker deny; then
    ok "Claude Code may not use Docker, by a rule of your own"
elif claude_docker ask; then
    ok "Claude Code asks before it uses Docker"
elif claude_docker allow; then
    note "Claude Code uses Docker without a question, by a rule of your own in $CLAUDE_SETTINGS. That gives it the rights of root"
else
    note "Claude Code has no rule to ask before it uses Docker, which gives it the rights of root; setup-agents.sh adds it"
fi
case "$(codex_docker_decision docker)" in
    forbidden) ok "Codex may not use Docker, by a rule of your own" ;;
    prompt) ok "Codex asks before it uses Docker" ;;
    allow) note "Codex uses Docker without a question, by a rule of your own in ${CODEX_RULES%/*}. That gives it the rights of root" ;;
    *) note "Codex has no rule to ask before it uses Docker, which gives it the rights of root; setup-agents.sh adds it" ;;
esac

# Without one, or with another: that can be intended.
STATUS_LINE="$(jq -r '.statusLine.command // empty' "$CLAUDE_SETTINGS" 2> /dev/null)"
if [ -z "$STATUS_LINE" ]; then
    note "Claude Code has no status line; setup-agents.sh adds it"
elif [[ "$STATUS_LINE" != *statusline-command.sh* ]]; then
    note "Claude Code has a status line of your own"
else
    case "$(status_line_state)" in
        current) ok "The status line of Claude Code is current" ;;
        old) problem "The status line of Claude Code is not the current version" "update-all" ;;
        missing) problem "The script for the status line of Claude Code is missing: $CLAUDE_STATUS_LINE" "setup-agents.sh" ;;
        *) note "$CLAUDE_STATUS_LINE has changes of your own, so update-all leaves it alone. To take over the one of the repository: cp $SETUP_DIR/config/claude/statusline-command.sh $CLAUDE_STATUS_LINE" ;;
    esac
fi

# -----------------------------------------------------------------------------
# Check the settings
# -----------------------------------------------------------------------------
step "Settings"
# compare FILE TARGET [SOLUTION] - a copy that differs may be intended.
compare() {
    if [ ! -e "$2" ]; then
        problem "$2 is missing" "${3:-setup-06-configs.sh --force}"
    elif cmp -s "$(config_file "$1")" "$2"; then
        ok "$2 is current"
    else
        note "$2 differs from config/$1"
    fi
}
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
compare alacritty/alacritty.toml "$CONFIG_HOME/alacritty/alacritty.toml"
# The theme config/alacritty/alacritty.toml imports. Alacritty does not say on
# the screen that it is missing.
if alacritty_theme_installed; then
    ok "The theme of Alacritty is there"
else
    problem "The theme of Alacritty is missing: $ALACRITTY_THEME_DIR/$ALACRITTY_THEME" "setup-06-configs.sh --force"
fi
compare herdr/config.toml "$CONFIG_HOME/herdr/config.toml"
if [ -e "$CONFIG_HOME/herdr/config.toml" ]; then
    check "herdr accepts its configuration" "herdr does not accept its configuration" "run: herdr config check" \
        herdr config check
fi
compare lazygit/config.yml "$CONFIG_HOME/lazygit/config.yml"
compare xdg-terminals.list "$CONFIG_HOME/xdg-terminals.list"
for entry in "${RELEASE_FILES[@]}"; do
    compare "${entry%%|*}" "${XDG_DATA_HOME:-$HOME/.local/share}/${entry#*|}"
done
FILE_PICKER="$HOME/.local/bin/file-picker"
FILE_PICKER_SOLUTION="run: install -D -m 755 $(printf '%q %q' "$SETUP_DIR/config/bin/file-picker" "$FILE_PICKER")"
compare bin/file-picker "$FILE_PICKER" "$FILE_PICKER_SOLUTION"
if [ -e "$FILE_PICKER" ] && [ ! -x "$FILE_PICKER" ]; then
    problem "$FILE_PICKER is not executable" "$FILE_PICKER_SOLUTION"
fi

# dconf_differences FILE PATH - prints the keys whose value is not the one in
# the file.
dconf_differences() {
    local key value
    while IFS=$'\t' read -r key value; do
        if [ "$(dconf read "$key" 2> /dev/null)" != "$value" ]; then
            printf '      %s\n' "$key"
        fi
    done < <(read_dconf_file "$1" "$2")
}
for entry in "/|gnome-settings.ini" "/|gnome-release.ini" "${DCONF_SETTINGS[@]}"; do
    DIFFERENT="$(dconf_differences "${entry#*|}" "${entry%%|*}")"
    if [ -z "$DIFFERENT" ]; then
        ok "The settings in config/dconf/${entry#*|} are current"
    else
        note "These settings differ from config/dconf/${entry#*|}:"
        printf '%s\n' "$DIFFERENT"
    fi
done
while IFS= read -r path; do
    if [[ "$(dconf read "$CUSTOM_SHORTCUTS" 2> /dev/null)" != *"'$path'"* ]]; then
        note "GNOME does not use the shortcut $(basename "$path") of config/dconf/gnome-release.ini"
    fi
done < <(release_shortcuts)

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
    if [[ "$DOCK" != *"'$name'"* ]] && application_installed "$name"; then
        DOCK_MISSING+=" ${name%.desktop}"
    fi
done
if [ -z "$DOCK_MISSING" ]; then
    ok "All programs are in the dock"
else
    note "Not in the dock:$DOCK_MISSING"
fi

# Needs the running desktop, so there is nothing to say over SSH. An extension
# can be enabled and still not run, for example because it does not know a new
# version of GNOME.
if ENABLED_EXTENSIONS="$(timeout 10 gnome-extensions list --enabled 2> /dev/null)"; then
    ACTIVE_EXTENSIONS="$(timeout 10 gnome-extensions list --active 2> /dev/null)"
    for uuid in "${EXTENSION_UUIDS[@]}" "${APT_EXTENSIONS[@]}"; do
        if grep -qxF "$uuid" <<< "$ACTIVE_EXTENSIONS"; then
            ok "The extension $uuid runs"
        elif grep -qxF "$uuid" <<< "$ENABLED_EXTENSIONS"; then
            problem "The extension $uuid is enabled but does not run" \
                "log out and in again; if that does not help, look into Extension Manager"
        else
            problem "The extension $uuid is not enabled" \
                "look in Extension Manager whether extensions are turned off altogether; if not, setup-05-gnome-extensions.sh --force, which loads the settings again"
        fi
    done
else
    note "The GNOME extensions can only be checked in a terminal on the desktop"
fi

# -----------------------------------------------------------------------------
# Check the SSH keys
# -----------------------------------------------------------------------------
# Does not start ssh, which could ask for something or connect.
step "SSH keys"

# ssh_identities HOST - prints the keys ~/.ssh/config names in the blocks for
# the host, a line each. Fails when there is no such block.
ssh_identities() {
    awk -v host="$1" '
        { sub(/\r$/, ""); sub(/^[ \t]+/, ""); key = tolower($1) }
        key == "host" { block = 0; for (i = 2; i <= NF; i++) if ($i == host) block = found = 1 }
        key == "match" { block = 0 }
        block && key == "identityfile" {
            sub(/^[^ \t=]+[ \t=]+/, ""); sub(/[ \t]+$/, ""); gsub(/^"|"$/, ""); gsub(/%%/, "%"); print
        }
        END { exit !found }' "$SSH_DIR/config" 2> /dev/null
}

# ssh_print FILE - the fingerprint of a key. For a private one, through a link
# in a folder without its .pub file, which ssh-keygen would read instead.
tmp_dir
ssh_print() {
    ln -sfn "$1" "$TMP_DIR/ssh-key"
    ssh-keygen -lf "$TMP_DIR/ssh-key" 2> /dev/null < /dev/null | awk '{ print $2 }'
}

find_ssh_keys
for name in "${SSH_MISNAMED[@]}"; do
    problem "$(quoted "$SSH_DIR/$name") is a private key, but SSH uses this name for something else" \
        "give the key and its .pub file another name, then setup-ssh.sh"
done
for name in "${SSH_UNREADABLE[@]}"; do
    problem "You may not read $(quoted "$SSH_DIR/$name"), so SSH cannot use it either, if it is a key" \
        "correct its owner or permissions, then setup-ssh.sh"
done

# The keys that ~/.ssh/config names, also when no private key is left. Without
# the .pub file, the agent of GNOME does not find the key.
while read -r host; do
    if ! SSH_IDENTITIES="$(ssh_identities "$host")"; then
        continue
    fi
    while IFS= read -r file; do
        [ -n "$file" ] || continue
        file="${file/#\~/$HOME}"
        if [ ! -e "$file" ]; then
            problem "$(quoted "$file"), the key for $host, is missing" \
                "copy it there, or take it out of $SSH_DIR/config; then setup-ssh.sh"
        elif [ ! -e "$file.pub" ]; then
            problem "$(quoted "$file"), the key for $host, has no .pub file" "setup-ssh.sh"
        else
            # Empty for an encrypted key in an older format, which ssh-keygen
            # cannot read without the passphrase.
            SSH_PRINT="$(ssh_print "$file")"
            if [ -n "$SSH_PRINT" ] && [ "$SSH_PRINT" != "$(ssh_print "$file.pub")" ]; then
                problem "$(quoted "$file.pub") belongs to another key than the one for $host" \
                    "delete that file, then setup-ssh.sh, which makes it again"
            else
                ok "The key for $host has its .pub file"
            fi
        fi
    done <<< "$SSH_IDENTITIES"
    if ! ssh-keygen -F "$host" -f "$SSH_DIR/known_hosts" > /dev/null 2>&1; then
        note "SSH does not know the server $host yet, and asks at the first connection. setup-ssh.sh adds its key"
    fi
done < <(printf '%s\n' "${SSH_HOST_KEYS[@]%% *}" | sort -u)

if [ ${#SSH_KEYS[@]} -eq 0 ]; then
    note "There are no keys in $SSH_DIR. Copy yours there and run setup-ssh.sh, if you want to use some"
else
    SSH_OPEN=""
    for name in "" "${SSH_KEYS[@]}"; do
        if [ -n "$(find -L "$SSH_DIR/$name" -maxdepth 0 -perm /077 2> /dev/null)" ]; then
            SSH_OPEN+=" $(quoted "$SSH_DIR/$name")"
        fi
    done
    if [ -z "$SSH_OPEN" ]; then
        ok "Only you can read the SSH keys"
    else
        problem "Others can read, or have access to:$SSH_OPEN" "setup-ssh.sh"
    fi

    if [ -z "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || [ -n "${SSH_CONNECTION:-}" ]; then
        note "The SSH agent can only be checked in a terminal on the desktop"
    elif gnome_ssh_agent && [ -S "$SSH_AUTH_SOCK" ]; then
        ok "The SSH agent of GNOME is the active one"
    else
        problem "The SSH agent of GNOME is not the active one, so the keyring does not unlock the keys" \
            "log out and in again; if that does not help, look for what sets SSH_AUTH_SOCK, now '${SSH_AUTH_SOCK:-}'"
    fi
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
# Newer versions of gh renew a login that is about to expire. The time limit
# could cut that off and lose the login, so it is turned off where it exists.
GH_STATUS=(gh auth status --active --hostname github.com)
if [[ "$(gh auth status --help 2> /dev/null)" == *--no-refresh* ]]; then
    GH_STATUS+=(--no-refresh)
fi
if timeout 30 "${GH_STATUS[@]}" > /dev/null 2>&1 < /dev/null; then
    ok "GitHub"
    # Written by the login, unless the answer to its question about Git was no.
    if git_config --get-all credential.https://github.com.helper 2> /dev/null | grep -q 'gh auth git-credential'; then
        ok "Git uses the login to GitHub"
    else
        note "Git does not use the login to GitHub. If it should, for HTTPS remotes, run: gh auth setup-git --hostname github.com"
    fi
else
    note "GitHub: cannot be reached, or the login is missing or has expired. \"gh auth status\" says more, and renews the login if that is possible. Check the connection before you log in again with \"gh auth login\": gh also calls a login invalid when GitHub has a fault"
fi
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
# The checks name the setup scripts all the same, because they say what is
# missing.
if ! supported_system; then
    echo "This is not one of the systems the setup is for ($SUPPORTED_RELEASES"
    echo "on x86-64): run-setup.sh and every setup-*.sh named below refuse to run here."
    echo "update-all does, and still updates the Docker images and Alacritty."
    echo
fi
printf '\033[31m%s\033[0m\n' "Problems (${#PROBLEMS[@]}), each with what solves it:"
printf '  %s\n' "${PROBLEMS[@]}"
exit 1
