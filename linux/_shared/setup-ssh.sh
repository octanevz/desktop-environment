#!/bin/bash
set -euo pipefail

# =============================================================================
# This script sets up the SSH keys you have copied into ~/.ssh, whatever their
# names are:
# - Asks which key is for GitHub and which for Azure DevOps
# - Sets the permissions of ~/.ssh and of the private keys
# - Makes the .pub file of a key that has none
# - Has GNOME ask for the passphrase of every key and keep it in its keyring
# - Tests the chosen keys with the two services
# - Creates ~/.ssh/config and adds the keys of the two servers to known_hosts
# - Switches this clone from HTTPS to SSH
# - Offers to delete the copies VMware keeps of the private keys after drag and
#   drop
#
# It never shows, copies or changes a private key, and leaves alone what is in
# ~/.ssh from somebody else: a configuration that differs from its own stays
# as it is, and so does an entry in known_hosts.
#
# Which key belongs to which service is your choice alone. The script infers
# nothing from names, types or answers. SSH has to know the key, because Azure
# DevOps accepts the first RSA key it is offered, also a wrong one, and then
# refuses the repository.
#
# Not part of the numbered sequence: run it once your keys are there, and again
# after you have added one. It needs setup-00-packages.sh and a new login after
# that, which starts the agent of GNOME.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
refuse_arguments "$@"
refuse_sudo
refuse_git_variables
refuse_other_system
# The agent may then be one on the machine you come from.
if [ -n "${SSH_CONNECTION:-}" ]; then
    echo "This is a session over SSH. Start it in a terminal on the desktop." >&2
    exit 1
fi
need_desktop
need_from setup-00-packages git ssh ssh-add ssh-keygen

# No project's settings, and no repository, may influence the tests.
cd /

# -----------------------------------------------------------------------------
# Look for the copies of VMware
# -----------------------------------------------------------------------------
# With drag and drop, VMware keeps a copy of the files, also after a restart:
# https://github.com/vmware/open-vm-tools/issues/589
#
# Named first, because much can end this script before it asks whether to
# delete them. This only reads.
VMWARE_COPIES="$HOME/.cache/vmware/drag_and_drop"
COPIES=()
UNREAD=()
# is_key_copy FILE - whether it has the content of one of the private keys. 2
# when it cannot be read.
is_key_copy() {
    local name status
    for name in "${SSH_KEYS[@]}" "${SSH_MISNAMED[@]}"; do
        status=0
        cmp -s "$1" "$SSH_DIR/$name" || status=$?
        [ "$status" -eq 1 ] || return "$status"
    done
    return 1
}
find_copies() {
    local file status
    [ -d "$VMWARE_COPIES" ] || return 0
    tmp_dir
    # What it cannot look into comes from the second search.
    find "$VMWARE_COPIES" -type f -print0 > "$TMP_DIR/copies" 2> /dev/null || true
    while IFS= read -r -d '' file; do
        status=0
        is_key_copy "$file" || status=$?
        case "$status" in
            0) COPIES+=("$file") ;;
            1) ;;
            *) UNREAD+=("$file") ;;
        esac
    done < "$TMP_DIR/copies"
    find "$VMWARE_COPIES" -type d ! '(' -readable -executable ')' -print0 > "$TMP_DIR/copies" 2> /dev/null || true
    while IFS= read -r -d '' file; do
        UNREAD+=("$file")
    done < "$TMP_DIR/copies"
}
find_ssh_keys
find_copies
if [ ${#COPIES[@]} -gt 0 ]; then
    echo "VMware has kept these copies of your private keys from drag and drop:"
    for file in "${COPIES[@]}"; do
        echo "  $(quoted "$file")"
    done
    echo "At its end, this script asks whether to delete them. If it ends before that,"
    echo "delete them by hand."
fi
if [ ${#UNREAD[@]} -gt 0 ]; then
    echo "You may not read this, so there may be copies of your private keys left in it:"
    for file in "${UNREAD[@]}"; do
        echo "  $(quoted "$file")"
    done
fi

# -----------------------------------------------------------------------------
# Check the clone and the agent
# -----------------------------------------------------------------------------
CLONE="$(git -C "$SETUP_DIR" rev-parse --show-toplevel 2> /dev/null || true)"
if [ -z "$CLONE" ] || [ ! "$CLONE/linux/_shared" -ef "$SETUP_DIR" ]; then
    echo "$SETUP_DIR is not in a clone of its repository. Nothing was changed." >&2
    exit 1
fi

# Only the agent of GNOME keeps the passphrases in the keyring. ssh-add ends
# with 2 when it finds no agent, and with 1 when that has no keys.
AGENT_STATUS=0
ssh-add -l > /dev/null 2>&1 || AGENT_STATUS=$?
if ! gnome_ssh_agent || [ "$AGENT_STATUS" -eq 2 ]; then
    echo "The SSH agent of GNOME is not the active one here. Log out and in again, then" >&2
    echo "start this in a new terminal. If that does not help, look for something that" >&2
    echo "sets SSH_AUTH_SOCK, now '${SSH_AUTH_SOCK:-}', and at:" >&2
    echo "  systemctl --user status gcr-ssh-agent.socket" >&2
    echo "Nothing was changed." >&2
    exit 1
fi

stop_at_failure

# fail_later WHAT - for something that failed and nothing after it needs. The
# script goes on, and ends with 1.
fail_later() {
    printf 'failed|%s\n' "$1" >> "$RESULTS"
    error "This failed: $1"
}

# -----------------------------------------------------------------------------
# Find the keys
# -----------------------------------------------------------------------------
# find_ssh_keys in common.sh says what counts as one.
step "Find the keys"
CONFIG="$SSH_DIR/config"
KNOWN_HOSTS="$SSH_DIR/known_hosts"
for name in "${SSH_MISNAMED[@]}"; do
    echo "$(quoted "$SSH_DIR/$name") is a private key, but SSH uses this name for something else." >&2
    echo "Give the key another name, and its .pub file too." >&2
done
if [ ${#SSH_MISNAMED[@]} -gt 0 ]; then
    failed "a private key has a name that is taken, see above. Nothing was changed"
fi
if { [ -e "$KNOWN_HOSTS" ] || [ -L "$KNOWN_HOSTS" ]; } && [ ! -f "$KNOWN_HOSTS" ]; then
    failed "$KNOWN_HOSTS is not a file. Nothing was changed"
fi
for name in "${SSH_UNREADABLE[@]}"; do
    left_out "$(quoted "$SSH_DIR/$name"), which you may not read. If it is a key, correct that and run this again"
done
if [ ${#SSH_KEYS[@]} -eq 0 ]; then
    # setup-00-packages.sh creates it too, but not in an older setup.
    [ -d "$SSH_DIR" ] || mkdir -m 700 "$SSH_DIR"
    echo "There is no private key in $SSH_DIR. Copy yours there, each with its .pub file" >&2
    echo "if you have it, for example with:" >&2
    echo "  cp -i <your keys> ~/.ssh/" >&2
    failed "no private key found"
fi

# ssh-keygen refuses every private key others can read, so this comes first.
chmod 700 "$SSH_DIR"
for name in "${SSH_KEYS[@]}"; do
    chmod 600 "$SSH_DIR/$name"
done

# The fingerprint and the type come from the private key itself, which needs no
# passphrase for that. ssh-keygen would prefer a .pub file next to it, which
# may be the wrong one, so it gets a link in a folder without any. It cannot
# read an encrypted key in an older format; then both stay empty.
fingerprint() {
    ssh-keygen -lf "$1" 2> /dev/null < /dev/null | awk '{ print $2, $NF }' | tr -d '()'
}
PRINTS=()
TYPES=()
for i in "${!SSH_KEYS[@]}"; do
    ln -s "$SSH_DIR/${SSH_KEYS[i]}" "$TMP_DIR/key-$i"
    read -r print type <<< "$(fingerprint "$TMP_DIR/key-$i" || true)" || true
    PRINTS+=("${print:-}")
    TYPES+=("${type:-}")
done
log "${#SSH_KEYS[@]} found in $SSH_DIR. The permissions are set."

# -----------------------------------------------------------------------------
# Ask which key is for which service
# -----------------------------------------------------------------------------
# choose_key SERVICE HOST - sets CHOSEN to the number of the key, or to nothing
# for "none". Without a terminal, it is none.
choose_key() {
    local service="$1" host="$2" answer i
    CHOSEN=""
    if [ ! -t 0 ]; then
        echo "$service: none, because there is no terminal to ask on."
        return
    fi
    echo "Which key is for $service ($host)?"
    for i in "${!SSH_KEYS[@]}"; do
        printf '  %d) %s, %s\n' $((i + 1)) "$(quoted "${SSH_KEYS[i]}")" "${TYPES[i]:-type unknown}"
    done
    echo "  0) none"
    while true; do
        if ! read -r -p "Number: " answer; then
            echo
            failed "no key was chosen for $service"
        fi
        # At most three digits, so that the shell can count with it.
        if [[ ! "$answer" =~ ^[0-9]{1,3}$ ]] || ((10#$answer > ${#SSH_KEYS[@]})); then
            echo "Enter a number from 0 to ${#SSH_KEYS[@]}."
            continue
        fi
        if ((10#$answer == 0)); then
            echo
            return
        fi
        i=$((10#$answer - 1))
        # A type that is not known comes out when the key is checked.
        case "$host:${TYPES[i]}" in
            ssh.dev.azure.com:RSA | *:) ;;
            ssh.dev.azure.com:*)
                echo "Azure DevOps only takes RSA keys, and this one is ${TYPES[i]}. Choose another one."
                continue
                ;;
            github.com:DSA)
                echo "GitHub takes no DSA keys any more. Choose another one."
                continue
                ;;
        esac
        CHOSEN="$i"
        echo
        return
    done
}

step "Choose the keys"
choose_key "GitHub" github.com
GITHUB_KEY="$CHOSEN"
choose_key "Azure DevOps" ssh.dev.azure.com
AZURE_KEY="$CHOSEN"

# Azure DevOps answers every RSA key in the same way, also one it does not
# know. Only access to a repository shows whether it is the right one.
AZURE_REPO=""
if [ -n "$AZURE_KEY" ]; then
    echo "To test the key for Azure DevOps, enter the SSH address of one of your"
    echo "repositories there: Clone, then SSH. Enter alone skips this test."
    while true; do
        read -r -p "Address: " AZURE_REPO || AZURE_REPO=""
        [ -n "$AZURE_REPO" ] || break
        [[ "$AZURE_REPO" != "git@ssh.dev.azure.com:v3/"* ]] || break
        echo "It has to start with git@ssh.dev.azure.com:v3/"
    done
fi

# The chosen keys first, each of them once.
ORDER=()
for i in $GITHUB_KEY $AZURE_KEY "${!SSH_KEYS[@]}"; do
    listed "$i" "${ORDER[@]}" || ORDER+=("$i")
done

# -----------------------------------------------------------------------------
# Prepare the keys
# -----------------------------------------------------------------------------
# What is wrong with a chosen key ends the script. Any other key is left out,
# and named at the end.
#
# reject NUMBER REASON - the reason says what to do.
REJECTED=()
reject() {
    local what
    what="the key $(quoted "$SSH_DIR/${SSH_KEYS[$1]}"): $2"
    if [ "$1" = "$GITHUB_KEY" ] || [ "$1" = "$AZURE_KEY" ]; then
        failed "$what"
    fi
    left_out "$what"
    REJECTED+=("$1")
}

# All pairs are checked before anything is made or unlocked. The agent goes by
# the .pub file, and "ssh-add -T" is content with a wrong one.
check_pair() {
    local key="$SSH_DIR/${SSH_KEYS[$1]}" first public
    if [ -z "${PRINTS[$1]}" ]; then
        first="$(first_line "$key")"
        if [[ "$first" == *$'\r' ]]; then
            reject "$1" "it has the line ends of Windows. To correct them: sed -i 's/\\r\$//' $(quoted "$key")"
        else
            reject "$1" "it is encrypted in an older format, or damaged. This converts it; enter the existing passphrase again to keep it: ssh-keygen -p -f $(quoted "$key")"
        fi
        return
    fi
    if [ -e "$key.pub" ] || [ -L "$key.pub" ]; then
        read -r public _ <<< "$(fingerprint "$key.pub" || true)" || true
        if [ "$public" != "${PRINTS[$1]}" ]; then
            reject "$1" "$(quoted "$key.pub") does not belong to it. Put the right file there, or move this one away and run the script again, which then makes the right one"
        fi
    fi
}

# put_in_place FILE MODE - gives a new file the content from standard input,
# and never replaces one that has appeared in the meantime, as replace_file
# would.
put_in_place() {
    STAGE="$(mktemp "$SSH_DIR/.dev-workstation.XXXXXX")" || return 1
    if ! cat > "$STAGE" || ! chmod "$2" "$STAGE" || ! ln -T "$STAGE" "$1"; then
        rm -f "$STAGE"
        STAGE=""
        return 1
    fi
    rm -f "$STAGE"
    STAGE=""
}

# Without a .pub file, the agent of GNOME does not find the key.
make_public() {
    local key="$SSH_DIR/${SSH_KEYS[$1]}" public="$TMP_DIR/public-$1"
    if [ -e "$key.pub" ] || [ -L "$key.pub" ]; then
        return
    fi
    # Works without a question when the key is not encrypted.
    if ! ssh-keygen -y -P "" -f "$key" > "$public" 2> /dev/null < /dev/null; then
        if [ ! -t 0 ]; then
            reject "$1" "it has no .pub file, and making one needs its passphrase. Run this in a terminal"
            return
        fi
        echo "$(quoted "$key") has no .pub file. Making one needs its passphrase, here in the terminal:"
        for _ in 1 2 3; do
            ! SSH_ASKPASS_REQUIRE=never ssh-keygen -y -f "$key" > "$public" || break
            : > "$public"
        done
    fi
    if [ ! -s "$public" ]; then
        reject "$1" "its .pub file could not be made. Run this again, with the right passphrase"
    elif ! put_in_place "$key.pub" 644 < "$public"; then
        reject "$1" "$(quoted "$key.pub") could not be written. Run this again"
    else
        log "Made $(quoted "$key.pub")"
    fi
}

# Has the agent sign something. If the passphrase is not in the keyring yet,
# GNOME opens a window for it. "ssh-add <key>" would ask in the terminal, save
# nothing in the keyring, and so ask again after the next login.
unlock() {
    local key="$SSH_DIR/${SSH_KEYS[$1]}"
    log "$(quoted "$key")"
    # The agent only looks for new files when the time of the folder has
    # changed, which it compares in whole seconds. So it can miss one that was
    # made right after it has looked.
    for _ in 1 2 3; do
        ! ssh-add -l 2> /dev/null | grep -F -- " ${PRINTS[$1]} " > /dev/null || break
        sleep 1.1
        touch "$SSH_DIR"
    done
    if ! ssh-add -T "$key.pub" < /dev/null; then
        reject "$1" "it was not unlocked. Run this again, and enter its passphrase in the window of GNOME"
    fi
}

# each_key FUNCTION - calls it for every key that is not rejected yet.
each_key() {
    local i
    for i in "${ORDER[@]}"; do
        listed "$i" "${REJECTED[@]}" || "$1" "$i"
    done
}

step "Prepare the keys"
each_key check_pair
each_key make_public
log "GNOME now asks for the passphrase of every key it does not have yet. In each"
log "window, tick \"Automatically unlock this key whenever I'm logged in\", which is"
log "not ticked at first. Otherwise it asks again after every login."
each_key unlock
UNLOCKED=$((${#SSH_KEYS[@]} - ${#REJECTED[@]}))
printf 'done|%s\n' "$UNLOCKED of ${#SSH_KEYS[@]} keys can be used" >> "$RESULTS"

# -----------------------------------------------------------------------------
# Test the chosen keys
# -----------------------------------------------------------------------------
# No configuration of yours is used, and nothing is asked, accepted or changed.
# Each service sees no other key than the one chosen for it.
#
# ssh_value PATH - for the configuration of SSH: in quotes because of spaces,
# and with "%" doubled, which SSH would otherwise replace.
ssh_value() {
    printf '"%s"' "${1//%/%%}"
}

# add_server FILE HOST - adds the keys of a server from lists.sh, unless the
# file has an entry for it. That one stays, and the test goes by it.
add_server() {
    local entry lines=""
    if [ -s "$1" ]; then
        if ssh-keygen -F "$2" -f "$1" > /dev/null 2>&1; then
            return
        fi
        # The last line may have no end.
        [ -z "$(tail -c 1 "$1")" ] || lines=$'\n'
    fi
    for entry in "${SSH_HOST_KEYS[@]}"; do
        [ "${entry%% *}" != "$2" ] || lines+="$entry"$'\n'
    done
    printf '%s' "$lines" >> "$1"
}
TEST_HOSTS="$TMP_DIR/known_hosts"
if [ -e "$KNOWN_HOSTS" ]; then
    cat "$KNOWN_HOSTS" > "$TEST_HOSTS"
fi

# test_command NUMBER - sets TEST_SSH. The key is named through a copy of its
# .pub file, and the agent signs. So the name of a file of yours never gets
# into a command that Git hands to a shell.
test_command() {
    cp "$SSH_DIR/${SSH_KEYS[$1]}.pub" "$TMP_DIR/test-$1"
    chmod 600 "$TMP_DIR/test-$1"
    TEST_SSH=(ssh -F none -i "$TMP_DIR/test-$1"
        -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=20
        -o StrictHostKeyChecking=yes -o UpdateHostKeys=no
        -o "UserKnownHostsFile=$(ssh_value "$TEST_HOSTS")")
}

# try COMMAND... - sets ANSWER to what it prints and STATUS to how it ends. The
# answer comes from a server, so it loses what could control the terminal.
try() {
    STATUS=0
    ANSWER="$("$@" 2>&1 < /dev/null)" || STATUS=$?
    ANSWER="$(tr -d '\000-\010\013-\037\177' <<< "$ANSWER")"
}

# test_failed SERVICE NUMBER WHAT-A-REFUSAL-MEANS
test_failed() {
    local key
    key="$(quoted "$SSH_DIR/${SSH_KEYS[$2]}")"
    printf '%s\n' "$ANSWER" >&2
    case "$ANSWER" in
        *"Host key verification failed"*)
            failed "the test of $1: the server does not have the key that $KNOWN_HOSTS or lists.sh names. Do not connect before you know why"
            ;;
        *"Permission denied"* | *"authentication failed"*) failed "the test of $1: it refuses the key $key. $3" ;;
        *) failed "the test of $1 with the key $key, see above" ;;
    esac
}

# test_git ADDRESS - without the settings of Git, because a rule there can turn
# an SSH address into an HTTPS one.
test_git() {
    local command
    printf -v command '%q ' "${TEST_SSH[@]}"
    try env -u GIT_CONFIG_COUNT -u GIT_CONFIG_PARAMETERS -u GIT_SSH -u GIT_SSH_VARIANT \
        GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_TERMINAL_PROMPT=0 \
        GIT_SSH_COMMAND="$command" git ls-remote -- "$1"
}

if [ -n "$GITHUB_KEY$AZURE_KEY" ]; then
    step "Test the chosen keys"
fi
if [ -n "$GITHUB_KEY" ]; then
    add_server "$TEST_HOSTS" github.com
    test_command "$GITHUB_KEY"
    try "${TEST_SSH[@]}" -T git@github.com
    if [ "$STATUS" -ne 1 ] || [[ "$ANSWER" != *"successfully authenticated"* ]]; then
        test_failed GitHub "$GITHUB_KEY" "Add the content of its .pub file at https://github.com/settings/keys, or choose another key"
    fi
    ACCOUNT="an account it does not name"
    if [[ "$ANSWER" =~ Hi\ ([A-Za-z0-9._/-]+)! ]]; then
        ACCOUNT="${BASH_REMATCH[1]}"
    fi
    log "GitHub knows the key as $ACCOUNT."
    printf 'done|%s\n' "GitHub, as $ACCOUNT" >> "$RESULTS"
fi
if [ -n "$AZURE_KEY" ]; then
    add_server "$TEST_HOSTS" ssh.dev.azure.com
    test_command "$AZURE_KEY"
    try "${TEST_SSH[@]}" -T git@ssh.dev.azure.com
    if [ "$STATUS" -ne 255 ] || [[ "$ANSWER" != *"Shell access is not supported"* ]]; then
        test_failed "Azure DevOps" "$AZURE_KEY" "Add the content of its .pub file in Azure DevOps, under User settings, SSH public keys, or choose another key"
    fi
    if [ -n "$AZURE_REPO" ]; then
        test_git "$AZURE_REPO"
        if [ "$STATUS" -ne 0 ]; then
            test_failed "Azure DevOps" "$AZURE_KEY" "Check the address, and that the key is under User settings, SSH public keys"
        fi
        log "Azure DevOps gives access to the repository."
        printf 'done|%s\n' "Azure DevOps" >> "$RESULTS"
    else
        left_out "the test of the key for Azure DevOps: the server can be reached, but nothing shows yet that it knows the key"
    fi
fi

# -----------------------------------------------------------------------------
# Write the configuration
# -----------------------------------------------------------------------------
# config_block HOST NUMBER - fails for a name that cannot be written there: SSH
# has no way to quote these characters, or replaces what follows them.
config_block() {
    local name="${SSH_KEYS[$2]}"
    if [[ "$name" == *[\"\\\$[:cntrl:]]* ]]; then
        return 1
    fi
    # shellcheck disable=SC2088 # SSH replaces the "~"
    printf 'Host %s\n    IdentityFile %s\n    IdentitiesOnly yes\n' "$1" "$(ssh_value "~/.ssh/$name")"
}

# 1 once ~/.ssh/config has exactly what this script writes.
CONFIGURED=0
if [ -n "$GITHUB_KEY$AZURE_KEY" ]; then
    step "Write the configuration"
    BLOCKS=()
    UNWRITABLE=""
    for entry in "github.com:$GITHUB_KEY" "ssh.dev.azure.com:$AZURE_KEY"; do
        if [ -z "${entry#*:}" ]; then
            continue
        fi
        if block="$(config_block "${entry%%:*}" "${entry#*:}")"; then
            BLOCKS+=("$block")
        else
            UNWRITABLE="${SSH_KEYS[${entry#*:}]}"
        fi
    done
    if [ ${#BLOCKS[@]} -gt 0 ]; then
        printf '%s\n\n' "${BLOCKS[@]}" | sed '$d' > "$TMP_DIR/config"
    fi
    if [ -n "$UNWRITABLE" ]; then
        fail_later "$CONFIG: the name $(quoted "$UNWRITABLE") has a character that SSH does not take there. Give the key and its .pub file another name and run this again"
    elif cmp -s "$TMP_DIR/config" "$CONFIG"; then
        CONFIGURED=1
        log "$CONFIG already has these settings."
    elif [ -e "$CONFIG" ] || [ -L "$CONFIG" ]; then
        echo "There is a $CONFIG already, which stays as it is. This belongs into it:"
        echo
        cat "$TMP_DIR/config"
        echo
        left_out "$CONFIG, because there is one with other content. What belongs into it is above"
    else
        if ! put_in_place "$CONFIG" 600 < "$TMP_DIR/config"; then
            failed "writing $CONFIG"
        fi
        CONFIGURED=1
        log "Created $CONFIG"
        printf 'done|%s\n' "$CONFIG" >> "$RESULTS"
    fi

    # New ones only for you, as SSH makes it.
    (
        umask 077
        [ -z "$GITHUB_KEY" ] || add_server "$KNOWN_HOSTS" github.com
        [ -z "$AZURE_KEY" ] || add_server "$KNOWN_HOSTS" ssh.dev.azure.com
    )
    log "$KNOWN_HOSTS has the keys of the servers."
fi

# -----------------------------------------------------------------------------
# Switch this clone to SSH
# -----------------------------------------------------------------------------
# Here the settings of Git count, unlike in the tests: Git has to connect in
# the way that was tested, now and later. Sets ORIGIN to the new address, or
# WHY to the reason why the old one stays.
find_origin() {
    local addresses key value
    ORIGIN=""
    mapfile -t addresses < <(git -C "$CLONE" config --get-all remote.origin.url)
    if [[ "${addresses[0]:-}" == "git@github.com:"* ]]; then
        WHY="it uses SSH already"
        return
    fi
    if [ "$CONFIGURED" -ne 1 ]; then
        WHY="$CONFIG is not the one of this script"
        return
    fi
    if [ ${#addresses[@]} -ne 1 ] || git -C "$CLONE" config --get-all remote.origin.pushurl > /dev/null; then
        WHY="it has several addresses, or one of its own for pushing"
        return
    fi
    if [[ ! "${addresses[0]}" =~ ^https://github\.com/([A-Za-z0-9_-]+)/([A-Za-z0-9._-]+)$ ]]; then
        WHY="its address is not https://github.com/<owner>/<name>"
        return
    fi
    if [ -n "${GIT_SSH_COMMAND:-}${GIT_SSH:-}" ] || git -C "$CLONE" config --get core.sshCommand > /dev/null; then
        WHY="GIT_SSH_COMMAND, GIT_SSH or core.sshCommand is set, so Git connects in another way than the test"
        return
    fi
    ORIGIN="git@github.com:${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}.git"
    while IFS=$'\n' read -r -d '' key value; do
        if [[ "$ORIGIN" == "$value"* ]]; then
            ORIGIN=""
            WHY="the setting $key would change the new address"
            return
        fi
    done < <(git -C "$CLONE" config -z --get-regexp '^url\..*\.(push)?insteadof$')
    try env GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=20" GIT_TERMINAL_PROMPT=0 \
        git -C "$CLONE" ls-remote -- "$ORIGIN"
    if [ "$STATUS" -ne 0 ]; then
        printf '%s\n' "$ANSWER" >&2
        WHY="$ORIGIN cannot be reached, see above"
        ORIGIN=""
        UNREACHABLE=1
    fi
}
if [ -n "$GITHUB_KEY" ]; then
    step "Switch this clone to SSH"
    UNREACHABLE=0
    find_origin
    if [ -n "$ORIGIN" ]; then
        git -C "$CLONE" remote set-url origin "$ORIGIN"
        log "$CLONE now uses $ORIGIN"
        printf 'done|%s\n' "this clone uses SSH" >> "$RESULTS"
    elif [ "$WHY" = "it uses SSH already" ]; then
        log "$CLONE uses SSH already."
    elif [ "$UNREACHABLE" = "1" ]; then
        fail_later "the address of $CLONE, which stays: $WHY"
    else
        left_out "the address of $CLONE, which stays: $WHY"
    fi
fi

# -----------------------------------------------------------------------------
# Delete the copies of VMware
# -----------------------------------------------------------------------------
# Found at the start. Compared once more, because a file may have changed
# since.
if [ ${#COPIES[@]} -gt 0 ]; then
    step "Delete the copies of VMware"
    echo "VMware has kept these copies of your private keys from drag and drop:"
    for file in "${COPIES[@]}"; do
        echo "  $(quoted "$file")"
    done
    if ask_yes_no "Delete them?"; then
        for file in "${COPIES[@]}"; do
            if is_key_copy "$file"; then
                rm -f -- "$file"
                log "Deleted $(quoted "$file")"
            elif [ -e "$file" ]; then
                left_out "$(quoted "$file"), which has changed since the start and is no copy of a key any more"
            fi
        done
    else
        left_out "the copies of your private keys in $VMWARE_COPIES"
    fi
fi
for file in "${UNREAD[@]}"; do
    left_out "$(quoted "$file"), which you may not read, so there may be copies of your private keys left"
done

if ! show_results; then
    # Not the message of common_cleanup: nothing was skipped.
    ON_FAILURE=""
    echo "The errors are further up. Run this again once the cause is gone:" >&2
    echo "  $(own_command)" >&2
    exit 1
fi
