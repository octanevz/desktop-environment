#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Installs the Claude Code plugins from the official marketplace
# - Adds the octanevz marketplace and installs codex-debate from it
# - Installs agent skills for Claude Code, Codex and OpenCode at once
# - Installs the herdr integrations of the three, so that herdr reopens their
#   conversations after a restart
# - Turns on the sandbox of Claude Code, and checks that sandboxes work here
# - Lists what failed. A part that fails does not keep the others from running
# - Says which of the two agents still needs a login
#
# Not part of the numbered sequence: it can be run at any time after
# setup-01-devtools.sh (Claude Code, the Codex CLI and the language servers
# the plugins wrap), before or after the logins: nothing here needs an account.
# Re-running it is harmless - an installed plugin is reported as such and
# left alone.
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# -----------------------------------------------------------------------------
# Run from a directory no project can reach, and select the default Node.js
# -----------------------------------------------------------------------------
# As in update-all.sh, for the same reasons. npx reads a project .npmrc from
# the working directory, which could point the skills CLI at a registry that
# does not carry it, so the script runs from /, the one directory that cannot
# be inside a project. Nothing below depends on the working directory.
#
# common.sh puts nvm's default Node.js, which has codex, on PATH. nvm itself is
# only needed for a default that is not an exact version.
cd /
if ! command -v codex > /dev/null 2>&1 && [ -s "$NVM_DIR/nvm.sh" ]; then
    # shellcheck disable=SC1091 # created by the nvm installer in setup-01
    \. "$NVM_DIR/nvm.sh"
    nvm use default > /dev/null 2>&1 || true
fi
collect_failures

# -----------------------------------------------------------------------------
# Install Claude Code Plugins (official marketplace)
# -----------------------------------------------------------------------------
# The three *-lsp plugins only wrap a language server: csharp-ls, pyright and
# typescript-language-server, all installed by setup-01-devtools.sh.
step "Install the Claude Code plugins"
install_plugin() {
    need claude
    claude plugin install "$1"
}
log "Installing the plugins from the official marketplace..."
for plugin in "${CLAUDE_PLUGINS[@]}"; do
    if [[ "$plugin" == *@claude-plugins-official ]]; then
        attempt "the plugin $plugin" install_plugin "$plugin"
    fi
done

# -----------------------------------------------------------------------------
# Install Claude Code Plugins (own marketplace)
# -----------------------------------------------------------------------------
# codex-debate drives the Codex CLI, which setup-01-devtools.sh installs via
# npm install -g @openai/codex. A missing one is caught here rather than on the
# first debate.
install_codex_debate() {
    need claude codex
    claude plugin marketplace add octanevz/codex-debate
    claude plugin install codex-debate@octanevz
}
log "Installing the plugins from the own marketplace..."
attempt "the plugin codex-debate" install_codex_debate

# -----------------------------------------------------------------------------
# Install agent skills for Claude Code, Codex and OpenCode
# -----------------------------------------------------------------------------
# Skills are shared between the agents: each is stored once under
# ~/.agents/skills, which Codex and OpenCode read directly, and linked into
# ~/.claude/skills for Claude Code.
#
# find-skills finds and installs more of them. It comes through its own skills
# CLI (https://skills.sh), run through npx so nothing has to be installed or
# updated - update-all.sh runs "skills update" the same way.
step "Install the agent skills"
install_find_skills() {
    need npx
    log "Installing find-skills..."
    npx -y skills add vercel-labs/skills -g -y -a claude-code -a codex -a opencode -s find-skills
}
attempt "the skill find-skills" install_find_skills

# The Orca skills come from Orca itself. It carries the versions that match the
# app and only updates copies it recognizes as its own; the skills CLI would
# fetch the newest ones from GitHub, which Orca then leaves alone.
#
# Earlier versions of this script did use the skills CLI. What it recorded as
# Orca's is removed first, or its next "skills update" would overwrite the
# copies from Orca. computer-use is the former name of orca-computer-use.
install_orca_skills() {
    need orca-ide npx
    SKILL_LOCK="$HOME/.agents/.skill-lock.json"
    for skill in computer-use "${ORCA_SKILLS[@]}"; do
        if [ -f "$SKILL_LOCK" ] &&
            [ "$(jq -r --arg skill "$skill" '.skills[$skill].source // empty' "$SKILL_LOCK")" = "stablyai/orca" ]; then
            log "Removing the $skill skill the skills CLI installed..."
            npx -y skills remove -g -y -s "$skill"
        fi
    done

    # --force also replaces a copy that differs from Orca's. Orca keeps the old
    # one in ~/.agents/.orca-skill-backups.
    log "Installing the Orca skills..."
    ORCA_ARGS=()
    for skill in "${ORCA_SKILLS[@]}"; do
        ORCA_ARGS+=(--skill "$skill")
    done
    orca-ide skills install "${ORCA_ARGS[@]}" --agent claude,codex,opencode --force
}
attempt "the Orca skills" install_orca_skills

# -----------------------------------------------------------------------------
# Install the herdr integrations
# -----------------------------------------------------------------------------
# After a restart herdr brings its panes back, and with these also the agents
# in them, each with the conversation it had. An integration is a small hook
# the agent runs to tell herdr which conversation is open; it is added to the
# agent's settings, next to what is there. Installing one again replaces it,
# and update-all.sh renews them together with herdr.
#
# herdr wants the settings directory of each agent to exist, and an agent that
# was never started may not have made its own yet.
step "Install the herdr integrations"
mkdir -p "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" "${CODEX_HOME:-$HOME/.codex}" \
    "${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
install_integration() {
    need herdr
    herdr integration install "$1"
}
for agent in "${HERDR_AGENTS[@]}"; do
    attempt "the herdr integration for $agent" install_integration "$agent"
done

# -----------------------------------------------------------------------------
# Turn on the sandbox of Claude Code
# -----------------------------------------------------------------------------
# In it, the shell commands of Claude can only write to the project and to the
# package caches named in config/claude/settings.json, and ask before they
# reach a new host. It catches mistakes; it is no protection from a malicious
# repository. Codex has a sandbox of its own, which is on by default.
#
# Docker is left out on purpose. Whoever may use it is as good as root, since a
# container can mount the whole disk. In the sandbox it does not work, so
# Claude asks to run such a command outside. To be asked less often in one
# project, add "docker compose *" to sandbox.excludedCommands in its settings.
#
# Only what is missing is added to the settings: a value that is there wins, so
# "enabled": false stays. /sandbox in Claude Code changes it for one project.
turn_on_sandbox() {
    step "Turn on the sandbox of Claude Code"
    need jq
    CLAUDE_SETTINGS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
    # jq reads the file itself. As an argument, the settings could be seen in
    # the list of processes, and they can hold tokens.
    if [ ! -s "$CLAUDE_SETTINGS" ]; then
        install -m 600 /dev/null "$TMP_DIR/claude-old.json"
        echo '{}' > "$TMP_DIR/claude-old.json"
    else
        cp -p "$CLAUDE_SETTINGS" "$TMP_DIR/claude-old.json"
    fi
    if ! CLAUDE_MERGED="$(jq -s 'if length == 2 then .[0] * .[1] else error end' \
        "$SETUP_DIR/config/claude/settings.json" "$TMP_DIR/claude-old.json" 2> /dev/null)"; then
        log "$CLAUDE_SETTINGS is not valid JSON - leaving it alone."
        failed "the sandbox of Claude Code - correct $CLAUDE_SETTINGS"
    elif [ "$(jq -S . <<< "$CLAUDE_MERGED")" = "$(jq -S . "$TMP_DIR/claude-old.json")" ]; then
        log "$CLAUDE_SETTINGS already has these settings."
    else
        if [ -s "$CLAUDE_SETTINGS" ]; then
            CLAUDE_BACKUP="$CLAUDE_SETTINGS.bak-$(date +%Y%m%d%H%M%S)"
            cp -p "$CLAUDE_SETTINGS" "$CLAUDE_BACKUP"
            log "Backed up $CLAUDE_SETTINGS -> $CLAUDE_BACKUP"
        fi
        printf '%s\n' "$CLAUDE_MERGED" > "$CLAUDE_SETTINGS"
        log "Added the sandbox to $CLAUDE_SETTINGS."
    fi

    # A folder that does not exist when Claude Code starts cannot be written
    # to.
    mkdir -p "$HOME/.cache/uv" "$HOME/.npm/_cacache" "$HOME/.nuget/packages"
}
attempt "the sandbox of Claude Code" turn_on_sandbox

# Without a working bubblewrap, Claude Code runs the commands without a sandbox
# and only says so in /status. sandbox.failIfUnavailable would make it refuse
# to start; it is not set, because then it could not help to repair that
# either. Ubuntu allows bubblewrap what it needs through a profile in its
# apparmor package.
if ! command -v bwrap > /dev/null 2>&1 || ! command -v socat > /dev/null 2>&1; then
    failed "the sandboxes, which do not work yet - sudo apt install bubblewrap socat"
elif ! bwrap --ro-bind / / --dev /dev --proc /proc --unshare-user --unshare-pid --unshare-net true; then
    log "The sandboxes do not work: bubblewrap cannot start, see above."
    failed "the sandboxes - check that /etc/apparmor.d/bwrap-userns-restrict exists and is loaded"
else
    log "The sandboxes of Claude Code and Codex can start."
fi

# -----------------------------------------------------------------------------
# Point out the missing logins
# -----------------------------------------------------------------------------
# Only a reminder: the agents ask for the login themselves when they are first
# started. "claude auth status" prints JSON with a loggedIn field, "codex login
# status" exits with 0 when logged in and 1 otherwise.
if command -v claude > /dev/null 2>&1 &&
    ! claude auth status 2> /dev/null | grep '"loggedIn": *true' > /dev/null; then
    log "Claude Code is not logged in yet. Run: claude auth login"
fi
if command -v codex > /dev/null 2>&1 && ! codex login status > /dev/null 2>&1; then
    log "Codex is not logged in yet. Run: codex login"
fi

if show_failures "Not everything could be set up:"; then
    echo "The errors are further up. Run this again to retry:" >&2
    echo "  $SETUP_DIR/$SETUP_NAME.sh" >&2
    exit 1
fi
log "The plugins, skills and integrations of the agents are installed."
