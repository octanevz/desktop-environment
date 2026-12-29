#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks whether to log in to Azure, unless the Azure CLI already is, and runs
#   "az login"
#
# The login is optional: a no completes the script like a yes does. Run it
# again with --force to change your mind.
#
# "az login" opens the browser and then asks which subscription to use. With no
# terminal to ask on, nothing happens.
#
# Run this AFTER setup-01-devtools.sh, which installs the Azure CLI.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
setup_begin "$@"

step "Log in to Azure (optional)"
if ! command -v az > /dev/null 2>&1; then
    echo "The Azure CLI is not installed. Run setup-01-devtools.sh --force." >&2
    exit 1
fi

# "az account show" only reads what the last login left behind, which may have
# expired since. A token proves that it is still valid: az gets a new one from
# Azure when the one it has is no longer good.
AZURE_LOGGED_IN=0
if az account get-access-token --output none > /dev/null 2>&1; then
    AZURE_LOGGED_IN=1
elif az account show > /dev/null 2>&1; then
    log "The last login to Azure is no longer valid, or Azure cannot be reached."
fi

if [ "$AZURE_LOGGED_IN" = "1" ]; then
    log "Already logged in to Azure: $(az account show --query name --output tsv)"
elif ask_yes_no "Log in to Azure now?"; then
    setup_invalidate
    if ! az login; then
        echo >&2
        echo "The login did not go through. Run $0 again to retry it." >&2
        echo "If the browser is the problem, use: az login --use-device-code" >&2
        exit 1
    fi
else
    log "Not logging in. To do it later: az login"
fi

setup_end
