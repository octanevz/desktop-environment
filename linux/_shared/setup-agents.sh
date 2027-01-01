#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Installs the Claude Code plugins from the official marketplace
# - Adds the octanevz marketplace and installs codex-debate from it, if that is
#   in lists.sh
# - Installs agent skills for Claude Code, Codex and OpenCode at once
# - Installs the herdr integrations of the three, so that herdr reopens their
#   conversations after a restart
# - Leaves OpenCode out when opencode-ai is not in lists.sh
# - Turns on the sandbox of Claude Code, has it ask before it uses Docker,
#   which runs outside of that, and checks that sandboxes work here
# - Gives Claude Code a status line, unless it has one
# - Stops at the first part that fails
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
refuse_arguments "$@"
refuse_sudo
refuse_git_variables
refuse_other_system

# -----------------------------------------------------------------------------
# Run from a directory no project can reach, and select the default Node.js
# -----------------------------------------------------------------------------
# As in update-all.sh, for the same reasons. npx reads a project .npmrc from
# the working directory, which could point the skills CLI at a registry that
# does not carry it, so the script runs from /, the one directory that cannot
# be inside a project. Nothing below depends on the working directory.
#
# npx has to be the one of nvm's default Node.js, and not that of a version the
# terminal has selected for a project.
cd /
stop_at_failure
if ! load_node; then
    echo "Run this first, it installs Node.js:" >&2
    echo "  $SETUP_DIR/setup-01-devtools.sh --force" >&2
    exit 1
fi

# -----------------------------------------------------------------------------
# Verify the prerequisites
# -----------------------------------------------------------------------------
need_from setup-00-packages bwrap jq socat
need_from setup-01-devtools claude codex herdr npx orca-ide

# Without a working bubblewrap, Claude Code runs the commands without a sandbox
# and only says so in /status. sandbox.failIfUnavailable would make it refuse
# to start; it is not set, because then it could not help to repair that
# either. SANDBOX_ADVICE is in distro.sh of the release.
if ! bwrap --ro-bind / / --dev /dev --proc /proc --unshare-user --unshare-pid --unshare-net true; then
    failed "the sandboxes - $SANDBOX_ADVICE"
fi
log "The sandboxes of Claude Code and Codex can start."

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
# codex-debate drives the Codex CLI, which setup-01-devtools.sh installs. A
# missing one is caught here rather than on the first debate.
install_codex_debate() {
    need claude codex
    claude plugin marketplace add octanevz/codex-debate
    claude plugin install codex-debate@octanevz
}
log "Installing the plugins from the own marketplace..."
if listed codex-debate@octanevz "${CLAUDE_PLUGINS[@]}"; then
    attempt "the plugin codex-debate" install_codex_debate
fi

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
SKILL_AGENTS=(-a claude-code -a codex)
ORCA_AGENTS="claude,codex"
if listed opencode-ai "${NPM_PACKAGES[@]}"; then
    SKILL_AGENTS+=(-a opencode)
    ORCA_AGENTS+=",opencode"
fi
install_find_skills() {
    need_node
    log "Installing find-skills..."
    npx -y skills add vercel-labs/skills -g -y "${SKILL_AGENTS[@]}" -s find-skills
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
    local skill source
    need orca-ide jq
    need_node
    SKILL_LOCK="$HOME/.agents/.skill-lock.json"
    for skill in computer-use "${ORCA_SKILLS[@]}"; do
        source=""
        if [ -f "$SKILL_LOCK" ]; then
            source="$(jq -r --arg skill "$skill" '.skills[$skill].source // empty' "$SKILL_LOCK")"
        fi
        if [ "$source" = "stablyai/orca" ]; then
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
    orca-ide skills install "${ORCA_ARGS[@]}" --agent "$ORCA_AGENTS" --force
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
mkdir -p "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" "${CODEX_HOME:-$HOME/.codex}"
if listed opencode-ai "${NPM_PACKAGES[@]}"; then
    mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
fi
install_integration() {
    need herdr
    herdr integration install "$1"
}
readarray -t AGENTS < <(herdr_agents)
for agent in "${AGENTS[@]}"; do
    attempt "the herdr integration for $agent" install_integration "$agent"
done

# -----------------------------------------------------------------------------
# Install the status line of Claude Code
# -----------------------------------------------------------------------------
# It shows the model with its effort, the version, how much of the context is
# left and how much of the weekly limit is used. In a repository, a second line
# has the worktree, the branch, and the numbers of changed files and of commits
# that are not pushed. Claude Code runs the script, and hands it the values as
# JSON.
#
# The settings below name the script. update-all.sh keeps it current. A copy
# with changes of your own stays.
install_status_line() {
    step "Install the status line of Claude Code"
    case "$(status_line_state)" in
        current) log "$CLAUDE_STATUS_LINE is up to date." ;;
        changed) log "$CLAUDE_STATUS_LINE has changes of your own - leaving it untouched." ;;
        *)
            replace_file "$CLAUDE_STATUS_LINE" < "$SETUP_DIR/config/claude/statusline-command.sh"
            log "Wrote $CLAUDE_STATUS_LINE."
            ;;
    esac
}
attempt "the status line of Claude Code" install_status_line

# -----------------------------------------------------------------------------
# Turn on the sandbox of Claude Code
# -----------------------------------------------------------------------------
# In it, the shell commands of Claude can only write to the project and to the
# package caches named in config/claude/settings.json, and ask before they
# reach a new host. It catches mistakes; it is no protection from a malicious
# repository. Codex has a sandbox of its own, which is on by default.
#
# Docker does not work in the sandbox. "excludedCommands" has Claude run it
# outside at once, and the rule under "ask" has it ask before that, in every
# permission mode. Whoever may use Docker is as good as root, since a container
# can mount the whole disk. "ask" goes before "allow", so the rule is not added
# for somebody whose own settings allow all of Docker: it would undo that.
#
# Only what is missing is added to the settings: a value that is there wins, so
# "enabled": false stays, a status line of your own too, and the two lists are
# joined with those that are there. /sandbox in Claude Code changes the sandbox for one project.
add_claude_settings() {
    step "Turn on the sandbox and the status line of Claude Code"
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
    if ! CLAUDE_MERGED="$(jq -s '
        def join_list(path; $ours; $theirs):
            if ($theirs | path | type) == "array"
            then path = ($theirs | path) + (($ours | path // []) - ($theirs | path)) else . end;
        if length == 2 then . else error end
            | .[1] as $theirs
            | (if [$theirs.permissions.allow[]?] | any(. == "Bash(docker *)" or . == "Bash(docker:*)")
                then .[0] | del(.permissions) else .[0] end) as $ours
            | $ours * $theirs
            | join_list(.permissions.ask; $ours; $theirs)
            | join_list(.sandbox.excludedCommands; $ours; $theirs)' \
        "$SETUP_DIR/config/claude/settings.json" "$TMP_DIR/claude-old.json" 2> /dev/null)"; then
        failed "the settings of Claude Code - $CLAUDE_SETTINGS is not valid JSON; correct it"
    elif [ "$(jq -S . <<< "$CLAUDE_MERGED")" = "$(jq -S . "$TMP_DIR/claude-old.json")" ]; then
        log "$CLAUDE_SETTINGS already has these settings."
    else
        if [ -s "$CLAUDE_SETTINGS" ]; then
            CLAUDE_BACKUP="$CLAUDE_SETTINGS.bak-$(date +%Y%m%d%H%M%S)"
            cp -p "$CLAUDE_SETTINGS" "$CLAUDE_BACKUP"
            log "Backed up $CLAUDE_SETTINGS -> $CLAUDE_BACKUP"
        fi
        replace_file "$CLAUDE_SETTINGS" <<< "$CLAUDE_MERGED"
        log "Added what was missing of the sandbox, the rules for Docker and the status line to $CLAUDE_SETTINGS."
    fi

    # A folder that does not exist when Claude Code starts cannot be written
    # to.
    mkdir -p "$HOME/.cache/uv" "$HOME/.npm/_cacache" "$HOME/.nuget/packages"
}
attempt "the settings of Claude Code" add_claude_settings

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

log "The plugins, skills and integrations of the agents are installed."
