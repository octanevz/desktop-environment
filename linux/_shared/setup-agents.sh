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
# - Has Claude Code and Codex ask before they use Docker, and turns off their
#   sandboxes and their automatic memory, unless you have set that yourself
# - Gives Claude Code a status line, unless it has one
# - Checks that the read-only sandbox works, which codex-debate starts Codex in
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
need_from setup-00-packages bwrap jq python3
need_from setup-01-devtools claude codex herdr npx orca-ide

# codex-debate starts Codex in a read-only sandbox, whatever its settings say.
# SANDBOX_ADVICE is in distro.sh of the release.
if listed codex-debate@octanevz "${CLAUDE_PLUGINS[@]}"; then
    if ! "${DEBATE_PROBE[@]}"; then
        failed "the sandbox for the debates with Codex - $SANDBOX_ADVICE"
    fi
    log "The sandbox for the debates with Codex works here."
fi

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
install_orca_skills() {
    local skill
    need orca-ide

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
# Add the settings of Claude Code
# -----------------------------------------------------------------------------
# Those of config/claude/settings.json. The rule under "ask" has Claude ask
# before it uses Docker, in every permission mode. Whoever may use Docker is as
# good as root, since a container can mount the whole disk. "ask" goes before
# "allow", so the rule is not added for somebody whose own settings allow all
# of Docker: it would undo that.
#
# The sandbox stays off, which is the default: the logins for Git, the Azure
# CLI and others do not work in it. Earlier versions of this script turned it
# on, always with the same three folders. Where all of them are there, what
# those versions have added is taken out again.
#
# Otherwise only what is missing is added to the settings: a value that is
# there wins, such as a status line of your own, and the list under "ask" is
# joined with the one that is there.
back_up_settings() {
    local backup
    if [ -s "$1" ]; then
        backup="$1.bak-$(date +%Y%m%d%H%M%S)"
        cp -p "$1" "$backup"
        log "Backed up $1 -> $backup"
    fi
}
add_claude_settings() {
    step "Add the settings of Claude Code"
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
        def drop(path; $empty): if path == $empty then del(path) else . end;
        def without_sandbox:
            ["~/.cache/uv", "~/.npm/_cacache", "~/.nuget/packages"] as $folders
            | ["docker *", "git fetch *", "git pull *", "git push *", "az *"] as $commands
            | if $folders - (.sandbox.filesystem.allowWrite // []) != [] then . else
                .sandbox.filesystem.allowWrite -= $folders
                | drop(.sandbox.enabled; true)
                | if .sandbox.excludedCommands then .sandbox.excludedCommands -= $commands else . end
                | drop(.sandbox.excludedCommands; [])
                | drop(.sandbox.filesystem.allowWrite; [])
                | drop(.sandbox.filesystem; {})
                | drop(.sandbox; {})
            end;
        if length == 2 then . else error end
            | (.[1] | without_sandbox) as $theirs
            | (if [$theirs.permissions.allow[]?] | any(. == "Bash(docker *)" or . == "Bash(docker:*)")
                then .[0] | del(.permissions) else .[0] end) as $ours
            | $ours * $theirs
            | if ($theirs.permissions.ask | type) == "array" then
                .permissions.ask = $theirs.permissions.ask + (($ours.permissions.ask // []) - $theirs.permissions.ask)
            else . end' \
        "$SETUP_DIR/config/claude/settings.json" "$TMP_DIR/claude-old.json" 2> /dev/null)"; then
        failed "the settings of Claude Code - $CLAUDE_SETTINGS is not valid JSON; correct it"
    elif [ "$(jq -S . <<< "$CLAUDE_MERGED")" = "$(jq -S . "$TMP_DIR/claude-old.json")" ]; then
        log "$CLAUDE_SETTINGS already has these settings."
    else
        back_up_settings "$CLAUDE_SETTINGS"
        replace_file "$CLAUDE_SETTINGS" <<< "$CLAUDE_MERGED"
        log "Added what was missing of these to $CLAUDE_SETTINGS: the rule for Docker, automatic memory off, the status line."
        if [ "$(jq -S .sandbox <<< "$CLAUDE_MERGED")" != "$(jq -S .sandbox "$TMP_DIR/claude-old.json")" ]; then
            log "Took out the sandbox that an earlier version of this setup had turned on."
        fi
    fi
}
attempt "the settings of Claude Code" add_claude_settings

# -----------------------------------------------------------------------------
# Add the settings of Codex
# -----------------------------------------------------------------------------
# - Its sandbox is off, for the same reason as that of Claude Code. It would be
#   on by default. sandbox_mode and default_permissions do not go together, so
#   either of them counts as a choice of your own
# - It makes no notes for later sessions. That is the default today, and
#   "codex features disable" writes nothing then, so this adds the line itself
#
# A value that is there stays. The lines are put into the text, because nothing
# here can write TOML and keep the comments. The result is then read and
# compared with what it should be.
add_codex_settings() {
    step "Add the settings of Codex"
    local config="${CODEX_HOME:-$HOME/.codex}/config.toml"
    need python3
    install -m 600 /dev/null "$TMP_DIR/codex-old.toml"
    if [ -e "$config" ]; then
        cat "$config" > "$TMP_DIR/codex-old.toml"
    fi
    install -m 600 /dev/null "$TMP_DIR/codex-new.toml"
    if ! python3 -I -c '
import copy, re, sys, tomllib

with open(sys.argv[1], encoding="utf-8", newline="") as file:
    text = file.read()
settings = tomllib.loads(text)
wanted = copy.deepcopy(settings)

if "memories" not in settings.get("features", {}):
    wanted.setdefault("features", {})["memories"] = False
    header = re.search(r"^[ \t]*\[[ \t]*features[ \t]*\][^\n]*\n", text, re.M)
    if header:
        text = text[: header.end()] + "memories = false\n" + text[header.end() :]
    elif "features" in settings:
        text = "features.memories = false\n" + text
    else:
        text = (text.rstrip("\n") + "\n\n" if text.strip() else "\n") + "[features]\nmemories = false\n"
# The first line is above every table.
if "sandbox_mode" not in settings and "default_permissions" not in settings:
    wanted["sandbox_mode"] = "danger-full-access"
    text = "sandbox_mode = \"danger-full-access\"\n" + text

if tomllib.loads(text) != wanted:
    sys.exit(1)
with open(sys.argv[2], "w", encoding="utf-8", newline="") as file:
    file.write(text)
' "$TMP_DIR/codex-old.toml" "$TMP_DIR/codex-new.toml" 2> /dev/null; then
        failed "the settings of Codex - $config cannot be read or changed; correct it, or add sandbox_mode = \"danger-full-access\" at the top and memories = false under [features] by hand"
    elif cmp -s "$TMP_DIR/codex-old.toml" "$TMP_DIR/codex-new.toml"; then
        log "$config already has these settings."
    else
        back_up_settings "$config"
        replace_file "$config" 600 < "$TMP_DIR/codex-new.toml"
        log "Added what was missing of these to $config: sandbox off, automatic memory off."
    fi
}
attempt "the settings of Codex" add_codex_settings

# Codex asks before it uses Docker as well, by a rule in a file of its own. The
# strictest rule wins there, so it is not added for somebody whose own rules
# allow all of Docker. A copy with changes of your own stays.
install_codex_rules() {
    need codex
    case "$(codex_rules_state)" in
        current) log "$CODEX_RULES is up to date." ;;
        changed) log "$CODEX_RULES has changes of your own - leaving it untouched." ;;
        *)
            if [ "$(codex_docker_decision docker)" = "allow" ]; then
                log "Your own rules allow Codex to use Docker - adding none."
                return
            fi
            mkdir -p "${CODEX_RULES%/*}"
            replace_file "$CODEX_RULES" < "$SETUP_DIR/config/codex/dev-workstation.rules"
            log "Wrote $CODEX_RULES."
            ;;
    esac
}
attempt "the rule of Codex for Docker" install_codex_rules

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
