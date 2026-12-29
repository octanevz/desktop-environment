#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Verifies that Claude Code and the Codex CLI are installed
# - Installs the Claude Code plugins from the official marketplace
# - Adds the octanevz marketplace and installs codex-debate from it
# - Installs agent skills for Claude Code, Codex and OpenCode at once
# - Installs the herdr integrations of the three, so that herdr reopens their
#   conversations after a restart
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
# Put the user-local tools on PATH, and run from a directory no project can
# reach
# -----------------------------------------------------------------------------
# The same two measures update-all.sh takes, for the same reasons. claude
# lives in ~/.local/bin and codex under nvm, and the PATH entries
# setup-01-devtools.sh writes for them only reach an interactive zsh: started
# from a bash shell, cron or "ssh host setup-agents.sh" this script would
# report an installed agent as missing. So the entries are made here, and
# nvm's default - the version setup-01-devtools.sh installed codex under -
# is selected outright. And npx reads a project .npmrc from the working
# directory, which could point the skills CLI at a registry that does not
# carry it, so the script runs from /, the one directory that cannot be
# inside a project. Nothing below depends on the working directory.
cd /
export PATH="$HOME/.local/bin:$PATH"
export NVM_DIR="$HOME/.nvm"
# shellcheck disable=SC1091 # created by the nvm installer in setup-01
if [ -s "$NVM_DIR/nvm.sh" ]; then
    \. "$NVM_DIR/nvm.sh"
    if ! nvm use default > /dev/null 2>&1; then
        echo "nvm has no default Node.js version - run setup-01-devtools.sh first." >&2
        exit 1
    fi
fi

# -----------------------------------------------------------------------------
# Verify the agents are installed
# -----------------------------------------------------------------------------
# codex-debate drives the Codex CLI, and the skills below are installed for
# Codex too, so a missing one is caught here rather than on the first debate.
step "Verify the agents are installed"
for agent in claude codex; do
    if ! command -v "$agent" > /dev/null 2>&1; then
        echo "$agent is not installed - run setup-01-devtools.sh first." >&2
        exit 1
    fi
done
log "Claude Code and the Codex CLI are installed."

# -----------------------------------------------------------------------------
# Install Claude Code Plugins (official marketplace)
# -----------------------------------------------------------------------------
# The three *-lsp plugins only wrap a language server: csharp-ls, pyright and
# typescript-language-server, all installed by setup-01-devtools.sh.
step "Install the Claude Code plugins"
log "Installing the plugins from the official marketplace..."
claude plugin install claude-code-setup@claude-plugins-official
claude plugin install code-simplifier@claude-plugins-official
claude plugin install commit-commands@claude-plugins-official
claude plugin install context7@claude-plugins-official
claude plugin install csharp-lsp@claude-plugins-official
claude plugin install feature-dev@claude-plugins-official
claude plugin install frontend-design@claude-plugins-official
claude plugin install hookify@claude-plugins-official
claude plugin install playground@claude-plugins-official
claude plugin install pyright-lsp@claude-plugins-official
claude plugin install security-guidance@claude-plugins-official
claude plugin install skill-creator@claude-plugins-official
claude plugin install typescript-lsp@claude-plugins-official

# -----------------------------------------------------------------------------
# Install Claude Code Plugins (own marketplace)
# -----------------------------------------------------------------------------
# codex-debate drives the Codex CLI, which setup-01-devtools.sh installs via
# npm install -g @openai/codex - so run this script after setup-01-devtools.sh.
log "Installing the plugins from the own marketplace..."
claude plugin marketplace add octanevz/codex-debate
claude plugin install codex-debate@octanevz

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
log "Installing find-skills..."
npx -y skills add vercel-labs/skills -g -y -a claude-code -a codex -a opencode -s find-skills

# The Orca skills come from Orca itself. It carries the versions that match the
# app and only updates copies it recognizes as its own; the skills CLI would
# fetch the newest ones from GitHub, which Orca then leaves alone.
#
# Earlier versions of this script did use the skills CLI. What it recorded as
# Orca's is removed first, or its next "skills update" would overwrite the
# copies from Orca. computer-use is the former name of orca-computer-use.
ORCA_SKILLS=(orca-cli orca-computer-use orchestration)
if command -v orca-ide > /dev/null 2>&1; then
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
else
    log "Orca ADE is not installed, so its skills are left out."
fi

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
for agent in claude codex opencode; do
    herdr integration install "$agent"
done

log "Claude Code plugins, agent skills and herdr integrations installed successfully!"

# -----------------------------------------------------------------------------
# Point out the missing logins
# -----------------------------------------------------------------------------
# Only a reminder: the agents ask for the login themselves when they are first
# started. "claude auth status" prints JSON with a loggedIn field, "codex login
# status" exits with 0 when logged in and 1 otherwise.
if ! claude auth status 2> /dev/null | grep '"loggedIn": *true' > /dev/null; then
    log "Claude Code is not logged in yet. Run: claude auth login"
fi
if ! codex login status > /dev/null 2>&1; then
    log "Codex is not logged in yet. Run: codex login"
fi
