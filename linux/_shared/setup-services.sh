#!/bin/bash
set -euo pipefail

# =============================================================================
# This script asks for each of these services whether to log in, unless you
# already are:
# - GitHub, with its CLI as the credential helper for HTTPS remotes
# - Azure
#
# Every login is optional and opens the browser. One that fails does not keep
# the script from asking about the next. With no terminal to ask on, it logs
# in to nothing.
#
# Not part of the numbered sequence: it can be run at any time after
# setup-01-devtools.sh, which installs the command line tools, and it leaves no
# completion marker. So running it again asks about what was turned down
# before, and about a service that is new here.
#
# For another service, add a function at the end like the one for Azure, and a
# line to the logins in check-setup.sh. Its command line tool is installed by
# setup-01-devtools.sh. The SSH keys are not for here: setup-ssh.sh sets them
# up, once you have copied them into ~/.ssh.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
refuse_arguments "$@"
refuse_sudo
refuse_git_variables
refuse_other_system
need_from setup-00-packages git
need_from setup-01-devtools az gh
collect_failures

# offer_login NAME CHECK COMMAND... - asks whether to log in and runs the
# command, unless CHECK succeeds already. Whether the login went through is
# what CHECK says afterwards, not the command. Sets LOGGED_IN to 1 or 0.
offer_login() {
    local name="$1" check="$2"
    shift 2
    LOGGED_IN=0
    if "$check"; then
        log "Already logged in to $name."
        LOGGED_IN=1
    elif ask_yes_no "Log in to $name now?"; then
        "$@" || true
        if "$check"; then
            LOGGED_IN=1
        else
            failed "the login to $name, which did not go through"
        fi
    else
        left_out "the login to $name"
    fi
}

# -----------------------------------------------------------------------------
# GitHub
# -----------------------------------------------------------------------------
# The credential helper is what makes an HTTPS remote work without a password
# prompt or a personal access token in a file. It is only registered when gh is
# logged in: otherwise it would fail on every push.
#
# Every call names the host: a bare "gh auth status" reports on every account
# gh knows, so an unrelated expired login elsewhere would be taken for
# github.com being unauthenticated. --active leaves out a second account there,
# which may have expired.
#
# The login names the choices the wizard would otherwise ask about, except for
# one that has no option: whether Git may use the login. --git-protocol https,
# because "gh repo clone" goes by it, and there is no SSH key yet, or never.
# Who has one can switch gh to SSH later, see docs/setup.md.
github_logged_in() {
    gh auth status --active --hostname github.com > /dev/null 2>&1
}
github_login() {
    log "Press Enter when it asks about Git and your credentials: the answer"
    log "that is selected, to let Git use the login, is right."
    gh auth login --hostname github.com --git-protocol https --web
}
github() {
    offer_login GitHub github_logged_in github_login
    if [ "$LOGGED_IN" = "1" ]; then
        gh auth setup-git --hostname github.com
        log "HTTPS remotes on github.com authenticate through gh."
    fi
}
step "Log in to GitHub (optional)"
attempt "the login to GitHub" github

# -----------------------------------------------------------------------------
# Azure
# -----------------------------------------------------------------------------
# "az account show" only reads what the last login left behind, which may have
# expired since. A token proves that it is still valid: az gets a new one from
# Azure when the one it has is no longer good.
#
# "az login" opens the browser and then asks which subscription to use.
azure_logged_in() {
    if az account get-access-token --output none > /dev/null 2>&1; then
        return 0
    elif az account show > /dev/null 2>&1; then
        log "The last login to Azure is no longer valid, or Azure cannot be reached."
    fi
    return 1
}
azure_login() {
    log "If the browser is a problem, press Ctrl+C and run:"
    log "  az login --use-device-code"
    az login
}
azure() {
    offer_login Azure azure_logged_in azure_login
    if [ "$LOGGED_IN" = "1" ]; then
        log "The subscription is: $(az account show --query name --output tsv)"
    fi
}
step "Log in to Azure (optional)"
attempt "the login to Azure" azure

# -----------------------------------------------------------------------------
# Show the result
# -----------------------------------------------------------------------------
show_results || exit 1
if [ -n "$(results left)" ]; then
    log "For what was left out, run this again: $(own_command)"
fi
