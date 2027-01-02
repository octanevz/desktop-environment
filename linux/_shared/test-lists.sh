#!/bin/bash
# No -e: a check that fails is a result here, not a reason to stop.
set -uo pipefail

# =============================================================================
# This script checks that the setup, update and check scripts still go by
# lists.sh and the packages.sh of each release, so that nothing is installed
# that nobody updates or checks:
# - Every list is used by a setup script and by check-setup.sh, and by an
#   update script where the update does not come by itself
# - No script installs a package by name that is on no list
# - No script needs an optional entry
# - The names in the lists fit what the scripts, config/ and docs/tools.md have
# - The values docs/tools.md names for settings of Git and GNOME are the real
#   ones
# - Every release has a line in common.sh and the same names in its files
#
# It does so for every release, whatever system it runs on. It reads the
# scripts and runs none of them, so it can run on any machine. The commit hook
# does, see .pre-commit-config.yaml.
# =============================================================================

cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1

DOCS=../../docs/tools.md
ERRORS=0
wrong() {
    echo "$1" >&2
    ERRORS=$((ERRORS + 1))
}

# code FILE... - the files without their comments.
code() {
    sed 's/^ *#.*//' "$@"
}

# -----------------------------------------------------------------------------
# Every release
# -----------------------------------------------------------------------------
# Without an argument, the script starts itself for each release, and compares
# them.
if [ $# -eq 0 ]; then
    # names FILE - the variables and functions a file defines.
    names() {
        sed -nE 's/^([A-Za-z_]+)(\+?=|\(\)).*/\1/p' "$1" | sort
    }
    first=""
    for release in ../*/*/distro.sh; do
        release="$(dirname "$release")"
        "./$(basename "$0")" "$release" || ERRORS=$((ERRORS + 1))
        grep -qF "DISTRO_DIR=${release#../} ;;" common.sh || wrong "select_release in common.sh does not know $release."
        : "${first:=$release}"
        for file in distro.sh packages.sh; do
            diff <(names "$first/$file") <(names "$release/$file") >&2 ||
                wrong "$release/$file has other names than the one in $first."
        done
    done
    [ -n "$first" ] || wrong "There is no release."
    [ "$ERRORS" -eq 0 ] || exit 1
    echo "The scripts agree with the lists of every release."
    exit
fi
RELEASE="$1"
# shellcheck source=../ubuntu/2604-dev/distro.sh
source "$RELEASE/distro.sh"
# shellcheck source=lists.sh
source lists.sh
# shellcheck source=../ubuntu/2604-dev/packages.sh
source "$RELEASE/packages.sh"

CHECK="$(code check-setup.sh)"
SETUP="$(code setup-*.sh common.sh "$RELEASE/distro.sh")"
UPDATE="$(code update-*.sh)"

# -----------------------------------------------------------------------------
# Every list is used
# -----------------------------------------------------------------------------
# Two are used in another way: TYPESCRIPT_MAJOR in NPM_PACKAGES, and the tools
# in GITHUB_TOOLS have a step each, see below. Not in check-setup.sh are the
# keys, which update-sys needs, and ALACRITTY_LIBS, which are in APT_PACKAGES.
# APT_SOURCES, COMPLETIONS and HERDR_AGENTS go through a function.
mapfile -t LISTS < <(sed -n 's/^\([A-Z_]*\)=.*/\1/p' lists.sh "$RELEASE/packages.sh")
for list in "${LISTS[@]}"; do
    case "$list" in
        TYPESCRIPT_MAJOR | GITHUB_TOOLS) ;;
        *) grep -qw "$list" <<< "$SETUP" || wrong "$list is used by no setup script." ;;
    esac
    case "$list" in
        APT_KEYS | ALACRITTY_LIBS) ;;
        APT_SOURCES) grep -qw missing_sources <<< "$CHECK" || wrong "missing_sources is not used by check-setup.sh." ;;
        COMPLETIONS) grep -qw wanted_completions <<< "$CHECK" || wrong "wanted_completions is not used by check-setup.sh." ;;
        HERDR_AGENTS) grep -qw herdr_agents <<< "$CHECK" || wrong "herdr_agents is not used by check-setup.sh." ;;
        *) grep -qw "$list" <<< "$CHECK" || wrong "$list is not used by check-setup.sh." ;;
    esac
    # Only arrays can hold an entry twice.
    if [[ "$(declare -p "$list")" == "declare -a"* ]]; then
        declare -n entries="$list"
        while read -r name; do
            wrong "$list has $name twice."
        done < <(printf '%s\n' "${entries[@]}" | sort | uniq -d)
        unset -n entries
    fi
done

# What has to be in an update script: list|what. These need a step of their
# own there. The others come along: APT_PACKAGES with apt, UV_TOOLS with "uv
# tool upgrade --all". ZSH_PLUGINS and NERD_FONTS go through functions of
# common.sh, which read the list. NPM_PACKAGES, CLAUDE_PLUGINS, ORCA_SKILLS and
# HERDR_AGENTS are updated by what is installed. GNOME updates the extensions.
# The rest are settings, limits and versions.
UPDATERS=(
    "GITHUB_TOOLS|install_github_tool"
    "GITHUB_TOOLS|GITHUB_TOOLS"
    "APT_PACKAGES|apt upgrade"
    "APT_SOURCES|missing_sources"
    "APT_KEYS|renew_apt_keys"
    "NODE_MAJOR|install_node"
    "TYPESCRIPT_MAJOR|TYPESCRIPT_MAJOR"
    "NPM_PACKAGES|npm update -g"
    "UV_TOOLS|uv tool upgrade --all"
    "AZ_EXTENSIONS|install_az_extension"
    "ZSH_PLUGINS|ZSH_PLUGINS"
    "NERD_FONTS|install_nerd_fonts"
    "CLAUDE_PLUGINS|claude plugin update"
    "ORCA_SKILLS|orca-ide skills update"
    "HERDR_AGENTS|herdr integration install"
)
for entry in "${UPDATERS[@]}"; do
    grep -qF -- "${entry#*|}" <<< "$UPDATE" ||
        wrong "No update script has \"${entry#*|}\", which updates ${entry%%|*}."
done

# -----------------------------------------------------------------------------
# Nothing is installed past the lists
# -----------------------------------------------------------------------------
# What a setup script installs in a step of its own: package|what
# check-setup.sh has about it. Without the second part it is not checked, for
# the reason next to it.
OWN_STEPS=(
    "docker-ce|docker info"
    "docker-ce-cli|docker info"
    "containerd.io|docker info"
    "docker-buildx-plugin|docker buildx"
    "docker-compose-plugin|docker compose"
    "google-chrome-stable|google-chrome"
    "code|code"
    "gh|gh"
    "azure-cli|az"
    "open-vm-tools-desktop|open-vm-tools-desktop"
    "nvtop|nvtop"
    "csharp-ls|csharp-ls"
    "software-properties-common|" # only needed by the distro.sh of Ubuntu itself
)
for entry in "${OWN_STEPS[@]}"; do
    IFS='|' read -r name in_check <<< "$entry"
    [ -z "$in_check" ] || grep -qw -- "$in_check" <<< "$CHECK" ||
        wrong "check-setup.sh does not check $name."
done
while read -r name; do
    [[ " ${OWN_STEPS[*]%%|*} " == *" $name "* ]] ||
        wrong "A script installs $name by name: put it on a list, or into OWN_STEPS here."
done < <(
    # Without setup-03-alacritty.sh, which installs in a container. Options,
    # variables and anything after the command are not names, and neither is
    # what a message or the name of a step says: a quote is open there.
    code setup-0[0-24-9]-*.sh setup-agents.sh setup-services.sh common.sh update-*.sh "$RELEASE/distro.sh" |
        grep -oE '^([^"]|"[^"]*")*\b(apt|npm|uv tool|dotnet tool) install .*' |
        sed 's/.* install //; s/[;|&)].*//' | tr -d "\"'" | tr ' ' '\n' |
        grep -E '^[a-z@][a-z0-9@/.+-]*$' | sort -u
)

# Each package source is written by the setup, and each it writes is on the
# list.
for entry in "${APT_SOURCES[@]}"; do
    grep -qE "^ *write_source ${entry%%|*} " <<< "$SETUP" || wrong "No setup script writes the source of ${entry%%|*}."
done
while read -r name; do
    [[ " ${APT_SOURCES[*]%%|*} " == *" $name "* ]] || wrong "The source of $name is not in APT_SOURCES."
done < <(sed -n 's/^ *write_source \([a-z][a-z-]*\) .*/\1/p' <<< "$SETUP")

# -----------------------------------------------------------------------------
# Nothing needs an optional entry
# -----------------------------------------------------------------------------
# The entries below the comment "Optional" of each list, and the commands
# check_optional has for them. They can be removed, so check-setup.sh may only
# expect them through that function, and a setup script install them through
# install_tool, which looks at the list.
GROUPED=(APT_PACKAGES GITHUB_TOOLS NPM_PACKAGES UV_TOOLS CLAUDE_PLUGINS)
for list in "${GROUPED[@]}"; do
    sed -n "/^$list=(/,/^)/p" lists.sh | grep "^ *# Needed by other parts" > /dev/null ||
        wrong "$list has no group \"Needed by other parts\" in lists.sh."
done
sed -n '/^APT_PACKAGES+=(/,/^)/p' "$RELEASE/packages.sh" | grep "^ *# Needed by other parts" > /dev/null ||
    wrong "APT_PACKAGES has no group \"Needed by other parts\" in $RELEASE/packages.sh."
optional() {
    local list file
    for list in "${GROUPED[@]}"; do
        for file in lists.sh "$RELEASE/packages.sh"; do
            sed -n "/^$list+\{0,1\}=(/,/^)/p" "$file" | sed -n '/^ *# Optional/,$p' |
                sed -n 's/^ *"\{0,1\}\([a-z@][^ "$]*\).*/\1/p'
        done
    done
    grep -oE 'check_optional "[^"]*" [a-z@][^ ]* [a-z-]+' <<< "$CHECK" | awk '{ print $NF }'
    sed -n 's/^for entry in \("[a-z-]*|.*\); do$/\1/p' <<< "$CHECK" | tr -d '"' | tr ' ' '\n' | sed 's/.*|//'
}
# The names in the calls, which can go over several lines.
NEEDED="$(sed -e ':a' -e '/\\$/{N;s/\\\n//;ba' -e '}' <<< "$CHECK" | sed -n 's/^ *check_tools "[^"]*"//p')
$(grep -oE 'install_github_tool [a-z-]+' <<< "$SETUP" | awk '{ print $2 }')"
while read -r name; do
    if grep -qxF -- "$name" <<< "${NEEDED// /$'\n'}"; then
        wrong "$name is optional in lists.sh, but a script needs it."
    fi
done < <(optional | sort -u)

# -----------------------------------------------------------------------------
# The names fit
# -----------------------------------------------------------------------------
KNOWN="$(code common.sh | sed -n '/^install_github_tool()/,/^}/p')"
for name in "${GITHUB_TOOLS[@]}"; do
    grep -q "^ *$name) repo=" <<< "$KNOWN" || wrong "install_github_tool does not know $name."
    grep -qE "install_(github_)?tool $name( |\$)" <<< "$SETUP" || wrong "No setup script installs $name."
done
# install_tool is not looked at: an optional one may have been removed.
while read -r name; do
    [[ " ${GITHUB_TOOLS[*]} " == *" $name "* ]] || wrong "$name is not in GITHUB_TOOLS."
done < <(grep -oE 'install_github_tool [a-z-]+$' <<< "$SETUP" | awk '{ print $2 }' | sort -u)

# Each completion is written by the setup and by the update. Those of
# GITHUB_TOOLS go by the list in both, unless the setup has a step of its own
# for the tool.
for entry in "${COMPLETIONS[@]}"; do
    IFS='|' read -r name _ from <<< "$entry"
    if [ "$from" = "GITHUB_TOOLS" ]; then
        grep -qE "install_tool $name( |\$)|write_completion $name\$" <<< "$SETUP" ||
            wrong "No setup script writes the completion of $name."
    else
        grep -qE "write_completion $name\$" <<< "$SETUP" || wrong "No setup script writes the completion of $name."
        grep -qE "^completion_step $name\$" <<< "$UPDATE" || wrong "update-all.sh does not update the completion of $name."
    fi
done
while read -r name; do
    [[ " ${COMPLETIONS[*]%%|*} " == *" $name "* ]] || wrong "$name is not in COMPLETIONS."
done < <(grep -ohE '(write_completion|^completion_step) [a-z-]+$' <<< "$SETUP"$'\n'"$UPDATE" | awk '{ print $2 }' | sort -u)

for name in "${ALIAS_SCRIPTS[@]}"; do
    [ -x "$name.sh" ] || wrong "There is no script $name.sh for the alias."
    grep -q "alias $name=" config/shell/zsh.zsh || wrong "config/shell has no alias $name."
done
for entry in "${DCONF_SETTINGS[@]}"; do
    [ -f "config/dconf/${entry#*|}" ] || wrong "config/dconf/${entry#*|} is missing."
done

for entry in "${RELEASE_FILES[@]}"; do
    [ -f "$RELEASE/config/${entry%%|*}" ] || wrong "$RELEASE/config/${entry%%|*} is missing."
done

# A key that is in both files would change back and forth with every run.
# dconf_keys FILE - the keys in a file, with their sections.
dconf_keys() {
    awk '/^\[/ { section = $0; next } /^[a-z]/ { sub(/=.*/, ""); print section, $0 }' "$1"
}
while read -r name; do
    wrong "$name is twice in the GNOME settings of $RELEASE."
done < <({
    dconf_keys config/dconf/gnome-settings.ini
    dconf_keys "$RELEASE/config/dconf/gnome-release.ini"
} | sort | uniq -d)

# What distro.sh has is there for the scripts.
while read -r name; do
    code ./*.sh | grep -w "$name" > /dev/null || wrong "No script uses $name of $RELEASE/distro.sh."
done < <(sed -nE 's/^([A-Za-z_]+)(=|\(\)).*/\1/p' "$RELEASE/distro.sh")

# The guide has every name in backticks. Not the libraries, which only serve
# other programs. HERDR_AGENTS names programs from other lists, and the rest
# are keys, limits, settings and versions.
DOCUMENTED=(
    "${GITHUB_TOOLS[@]}" "${UV_TOOLS[@]}" "${ORCA_SKILLS[@]}" "${AZ_EXTENSIONS[@]}"
    "${ZSH_PLUGINS[@]%%|*}" "${GIT_SETTINGS[@]%%|*}"
    "${CLAUDE_PLUGINS[@]%%@*}" "${EXTENSION_UUIDS[@]%%@*}"
)
for name in "${APT_PACKAGES[@]}"; do
    [[ "$name" == lib* ]] || DOCUMENTED+=("$name")
done
# Without the version; the first character can be the @ of a scope.
for name in "${NPM_PACKAGES[@]}"; do
    DOCUMENTED+=("${name:0:1}$(cut -d@ -f1 <<< "${name:1}")")
done
for entry in "${NERD_FONTS[@]}"; do
    IFS='|' read -r _ name _ <<< "$entry"
    DOCUMENTED+=("$name")
done
DOCUMENTED+=("${SYSTEM_FONTS[@]%%|*}")
for name in "${DOCUMENTED[@]}"; do
    grep -qF "\`$name\`" "$DOCS" || wrong "docs/tools.md does not mention $name."
done

# The guide has the settings of Git with their values, and those of GNOME that
# only one release needs, as far as it names them.
for entry in "${GIT_SETTINGS[@]}" "${DELTA_SETTINGS[@]}"; do
    grep -qF "| \`${entry%%|*}\` | \`${entry#*|}\` |" "$DOCS" ||
        wrong "docs/tools.md does not have ${entry%%|*} with the value ${entry#*|}."
done
while read -r row; do
    wrong "docs/tools.md has a setting of GNOME that is in no file of config/dconf: $row"
done < <(
    # shellcheck disable=SC2016 # the backticks are those of the guide
    sed -nE 's/^\| `(\/[^`]*)` \| `([^`]*)` \|.*/\1=\2/p' "$DOCS" | grep -vxF -f <(
        awk '/^\[/ { section = substr($0, 2, length($0) - 2); next } /^[a-z]/ { print "/" section "/" $0 }' \
            config/dconf/gnome-settings.ini ../*/*/config/dconf/gnome-release.ini
    )
)

if [ "$ERRORS" -gt 0 ]; then
    exit 1
fi
echo "$DISTRO_NAME: the scripts agree with the lists."
