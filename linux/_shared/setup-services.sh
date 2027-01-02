#!/bin/bash
set -euo pipefail

# =============================================================================
# This script asks for each of these services whether to log in, unless you
# already are:
# - GitHub, for gh only: Git uses the SSH keys
# - Azure
#
# Every login is optional and opens the browser. One that fails stops the
# script; the next run asks about it again, and a no goes on to the next. With
# no terminal to ask on, it logs in to nothing.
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
stop_at_failure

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
# Every call names the host: a bare "gh auth status" reports on every account
# gh knows, so an unrelated expired login elsewhere would be taken for
# github.com being unauthenticated. --active leaves out a second account there,
# which may have expired.
#
# The login is for gh, such as pull requests and issues. Git does not get it:
# it uses the SSH keys from setup-ssh.sh, and Visual Studio Code would offer a
# login of Git inside dev containers too. --git-protocol ssh makes "gh repo
# clone" use the keys as well, and keeps gh from asking whether Git may use the
# login. --skip-ssh-key, because setup-ssh.sh takes care of the keys. Who wants
# no keys can give Git the login afterwards, see docs/setup.md.
github_logged_in() {
    gh auth status --active --hostname github.com > /dev/null 2>&1
}
github_login() {
    gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web
}
step "Log in to GitHub (optional)"
attempt "the login to GitHub" offer_login GitHub github_logged_in github_login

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
show_results
if [ -n "$(results left)" ]; then
    log "For what was left out, run this again: $(own_command)"
fi
