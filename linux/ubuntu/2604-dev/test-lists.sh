#!/bin/bash
# No -e: a check that fails is a result here, not a reason to stop.
set -uo pipefail

# =============================================================================
# This script checks that the setup, update and check scripts still go by
# lists.sh, so that nothing is installed that nobody updates or checks:
# - Every list is used by a setup script and by check-setup.sh
# - No script installs a package by name that is on no list
# - The names in the lists fit what the scripts, config/ and docs/tools.md have
#
# It reads the scripts and runs none of them, so it can run on any machine. The
# commit hook does, see .pre-commit-config.yaml.
# =============================================================================

cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
# shellcheck source=lists.sh
source lists.sh

DOCS=../../../docs/tools.md
ERRORS=0
wrong() {
    echo "$1" >&2
    ERRORS=$((ERRORS + 1))
}

# code FILE... - the files without their comments.
code() {
    sed 's/^ *#.*//' "$@"
}
CHECK="$(code check-setup.sh)"
SETUP="$(code setup-*.sh common.sh)"

# -----------------------------------------------------------------------------
# Every list is used
# -----------------------------------------------------------------------------
# Two are used in another way: TYPESCRIPT_MAJOR in NPM_PACKAGES, and the tools
# in GITHUB_TOOLS have a step each, see below. Not in check-setup.sh are the
# versions, which show in what it prints, and the keys, which update-sys needs.
mapfile -t LISTS < <(sed -n 's/^\([A-Z_]*\)=.*/\1/p' lists.sh)
for list in "${LISTS[@]}"; do
    case "$list" in
        TYPESCRIPT_MAJOR | GITHUB_TOOLS) ;;
        *) grep -qw "$list" <<< "$SETUP" || wrong "$list is used by no setup script." ;;
    esac
    case "$list" in
        NODE_MAJOR | TYPESCRIPT_MAJOR | APT_KEYS) ;;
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
    "csharp-ls|csharp-ls"
    "software-properties-common|" # only needed by setup-00-packages.sh itself
    "nvtop|"                      # only on a PC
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
    # variables and anything after the command are not names.
    code setup-0[0-24-9]-*.sh setup-agents.sh common.sh update-*.sh |
        grep -oE '^[^"]*\b(apt|npm|uv tool|dotnet tool) install .*' |
        sed 's/.* install //; s/[;|&)].*//' | tr ' ' '\n' |
        grep -E '^[a-z@][a-z0-9@/.+-]*$' | sort -u
)

# -----------------------------------------------------------------------------
# The names fit
# -----------------------------------------------------------------------------
KNOWN="$(code common.sh | sed -n '/^install_github_tool()/,/^}/p')"
for name in "${GITHUB_TOOLS[@]}"; do
    grep -q "^ *$name) repo=" <<< "$KNOWN" || wrong "install_github_tool does not know $name."
    grep -qE "install_(github_)?tool $name\$" <<< "$SETUP" || wrong "No setup script installs $name."
done
while read -r name; do
    [[ " ${GITHUB_TOOLS[*]} " == *" $name "* ]] || wrong "$name is not in GITHUB_TOOLS."
done < <(grep -oE 'install_(github_)?tool [a-z-]+$' <<< "$SETUP" | awk '{ print $2 }' | sort -u)

for name in "${ALIAS_SCRIPTS[@]}"; do
    [ -x "$name.sh" ] || wrong "There is no script $name.sh for the alias."
    grep -q "alias $name=" config/shell/interactive.sh || wrong "config/shell has no alias $name."
done
for entry in "${DCONF_SETTINGS[@]}"; do
    [ -f "config/dconf/${entry#*|}" ] || wrong "config/dconf/${entry#*|} is missing."
done

for name in "${GITHUB_TOOLS[@]}" "${UV_TOOLS[@]}" "${ZSH_PLUGINS[@]%%|*}" "${GIT_SETTINGS[@]%%|*}"; do
    grep -qF "\`$name\`" "$DOCS" || wrong "docs/tools.md does not mention $name."
done

if [ "$ERRORS" -gt 0 ]; then
    exit 1
fi
echo "The scripts agree with lists.sh."
