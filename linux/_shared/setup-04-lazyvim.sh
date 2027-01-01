#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Verifies Neovim and the LazyVim prerequisites installed by
#   setup-00-packages.sh and setup-01-devtools.sh
# - Installs the LazyVim starter into ~/.config/nvim
# - Enables the LazyVim extras for Python, C#, Rust, TypeScript, React,
#   Angular, Tailwind, SQL, Solidity, Docker, JSON, YAML, TOML and Markdown,
#   the debugger, ESLint and Prettier, and the ones LazyVim recommends
# - Installs config/nvim/languages.lua: csharp-ls for C#, HTML, CSS, Rust
#   without its toolchain on this machine, SQL dialects, and CSV files shown as
#   columns
# - Makes PostgreSQL the default SQL dialect of sqlfluff
# - Sets spelllang to en_us
# - Sets a longer git timeout and a lower headless concurrency in lazy.nvim,
#   so a slow link is enough to install them instead of failing one by one
# - Installs the plugins, the language servers and the other tools headlessly,
#   so the first real start is ready to go
#
# Run this AFTER setup-00-packages.sh, which installs the LazyVim
# prerequisites (git, curl, unzip, ripgrep, fd, fzf, a C compiler, python3,
# the clipboard tools and a Nerd Font), and setup-01-devtools.sh, which
# installs Neovim itself, the tree-sitter CLI that compiles the parsers,
# lazygit for LazyVim's lazygit integration and Node.js for the Copilot
# language server; this script verifies they are there.
#
# Everything is left at LazyVim defaults apart from the extras, languages.lua,
# spelllang and the two lazy.nvim settings for a slow link. The extras are a
# plugin SELECTION rather than configuration: without them the tooling for the
# languages, Copilot and the rest are not installed at all.
#
# Notebooks are left to VS Code and to JupyterLab in the Docker images: the
# Neovim plugins for them need a kernel on this machine and a terminal that
# shows images, which Alacritty does not.
#
# Copilot still has to be signed in once by hand: start nvim and run
# :Copilot auth, which shows a device code to enter on GitHub.
#
# The plugins are installed at the end by running Neovim headlessly, so the
# first interactive start does not drop you into a cloning progress screen.
# When a plugin, a language server or another tool is missing afterwards, the
# script stops there, and the next plain run picks up at that point.
# =============================================================================

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
LAZYVIM_STARTER="https://github.com/LazyVim/starter"

# The four directories Neovim uses, resolved the way Neovim itself resolves
# them - from the XDG variables, with their defaults - so that the headless
# runs below, which inherit the same environment, install into the directory
# this script wrote and the --force backups move the directories Neovim
# actually uses.
#
# NVIM_APPNAME would have Neovim use other directories, so it is set to what it
# is without it.
export NVIM_APPNAME=nvim
NVIM_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
NVIM_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
NVIM_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/nvim"
NVIM_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/nvim"

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# By default an existing Neovim configuration is left completely alone. With
# --force (or FORCE=1), parsed by setup_begin, the four Neovim directories
# are moved aside to timestamped backups and LazyVim is installed fresh.
setup_begin "$@"
log_run "$@"
stop_at_failure

# -----------------------------------------------------------------------------
# Verify the prerequisites
# -----------------------------------------------------------------------------
# All of these come from setup-00-packages.sh except nvim, tree-sitter,
# lazygit and node, which setup-01-devtools.sh installs (node is needed by the
# Copilot language server). As in setup-03-alacritty.sh, the script reports
# what is missing and stops.
step "Install LazyVim"
log "Verifying the LazyVim prerequisites..."
PACKAGE_COMMANDS=(cc curl fzf git python3 rg unzip)

# Debian and Ubuntu name the fd binary fdfind; setup-00-packages.sh also links
# it as fd.
if ! is_there fdfind; then
    PACKAGE_COMMANDS+=(fd)
fi

# Either clipboard tool is enough - Wayland and X11 sessions want different
# ones.
if ! is_there xclip; then
    PACKAGE_COMMANDS+=(wl-copy)
fi
need_from setup-00-packages "${PACKAGE_COMMANDS[@]}"
need_from setup-01-devtools lazygit node nvim tree-sitter

# For the icons. grep reads fc-list to the end rather than quitting at the first
# match (-q): under pipefail an early quit sends fc-list SIGPIPE and the
# pipeline fails although the font is there.
if ! fc-list 2> /dev/null | grep -i "nerd font" > /dev/null; then
    echo "There is no Nerd Font, which the icons of Neovim need. Run this first:" >&2
    echo "  $SETUP_DIR/setup-00-packages.sh --force" >&2
    exit 1
fi

nvim --version | head -1

# -----------------------------------------------------------------------------
# Leave an existing configuration alone
# -----------------------------------------------------------------------------
# Only an existing configuration is a reason to stop. With --force it is moved
# aside, but not before the new one is ready - see further down.
#
# Keeping the configuration is what this script is meant to do on a machine
# that has one, so that outcome is recorded as complete.
#
# The exception is a configuration this script put there without getting to its
# end, which the file UNFINISHED in it tells. That one is kept as it is, with
# whatever has been changed in it since, and only the plugins and tools are
# installed.
UNFINISHED=".setup-04-unfinished"
RESUME=0
if [ -e "$NVIM_CONFIG" ] && [ "$FORCE" != "1" ]; then
    if [ -e "$NVIM_CONFIG/$UNFINISHED" ]; then
        log "Continuing the unfinished installation in $NVIM_CONFIG."
        RESUME=1
    else
        log "$NVIM_CONFIG already exists - leaving it untouched."
        log "Re-run with --force to back it up and install LazyVim fresh."
        setup_end
        exit 0
    fi
fi

# -----------------------------------------------------------------------------
# Install the LazyVim starter
# -----------------------------------------------------------------------------
# The starter is cloned and edited in a staging directory and only renamed to
# $NVIM_CONFIG once every edit below has gone through. Cloning straight into
# place would leave a half-done configuration behind when a later step fails,
# and the next plain run would take that for a configuration of yours - the
# exit 0 above - and record the script as complete. This and the edits are
# functions, called further down unless a run is continued. The staging
# directory is created next to the destination, so the rename is a rename on
# one filesystem and cannot itself be interrupted halfway. common.sh removes it
# when the script ends early; one that a power cut left does no harm.
#
# The .git directory is removed so the configuration becomes yours to commit
# elsewhere, which is what the LazyVim installation instructions do.
clone_starter() {
    NVIM_CONFIG_PARENT="$(dirname "$NVIM_CONFIG")"
    mkdir -p "$NVIM_CONFIG_PARENT"
    NVIM_STAGE="$(mktemp -d "$NVIM_CONFIG_PARENT/nvim.setup-04.XXXXXX")"
    # shellcheck disable=SC2034 # common_cleanup in common.sh reads it
    STAGE="$NVIM_STAGE"

    log "Cloning the LazyVim starter into $NVIM_CONFIG..."
    if ! git clone "$LAZYVIM_STARTER" "$NVIM_STAGE"; then
        echo "Could not download the LazyVim starter. An existing Neovim configuration" >&2
        echo "is unchanged." >&2
        exit 1
    fi
    rm -rf "$NVIM_STAGE/.git"
}

# -----------------------------------------------------------------------------
# Enable the LazyVim extras
# -----------------------------------------------------------------------------
# lazyvim.json is the file :LazyExtras writes. What the extras bring:
#
#   ai.copilot             GitHub Copilot suggestions (needs :Copilot auth)
#   coding.yanky           yank history with a picker and put cycling
#   dap.core               the debugger, with its keymaps under <leader>d; the
#                          language extras add the adapter for each language
#   editor.dial            <C-a>/<C-x> on dates, booleans, semver and more
#   editor.inc-rename      incremental LSP rename with a live preview
#   editor.snacks_explorer the snacks.nvim file explorer
#   editor.snacks_picker   the snacks.nvim picker for files, grep and more
#   formatting.prettier    Prettier for web files, JSON and YAML
#   lang.angular           Angular templates
#   lang.docker            Dockerfiles and Compose files, with hadolint
#   lang.dotnet            C#: debugger, CSharpier, tests (see languages.lua)
#   lang.python            Pyright, Ruff, debugger, pytest, virtualenv picker
#   lang.rust              Rust: crate versions in Cargo.toml; language server,
#                          debugger and tests only where rust-analyzer is
#                          installed (see languages.lua)
#   lang.solidity          Solidity; formats with Foundry's forge if installed
#   lang.sql               a database browser under <leader>D, for PostgreSQL,
#                          SQL Server, SQLite and others, and sqlfluff
#   lang.tailwind          Tailwind CSS classes, in projects that use it
#   lang.typescript        TypeScript, JavaScript and React
#   lang.json, .markdown, .toml, .yaml
#                          with schemas for the well-known JSON and YAML files
#   linting.eslint         ESLint, in projects that configure it
#   test.core              neotest and its keymaps under <leader>t
#   util.dot               dotfile support (bash, zsh, tmux, ... treesitter)
#   util.mini-hipatterns   highlights color codes like #ff0000 in their color
#
# snacks_explorer and snacks_picker are what LazyVim picks by default when no
# other explorer or picker extra is enabled; listing them pins that choice.
# Everything else stays at the LazyVim default selection.
#
# The "version" field is NOT optional. LazyVim compares it against its own
# schema version and runs a migration when they differ, and the migration for
# a missing version prefixes every entry with "lazyvim.plugins.extras.". A
# file without it would therefore be rewritten to
# "lazyvim.plugins.extras.lazyvim.plugins.extras.lang.json" and the extras
# would silently not load. 8 is the current schema version; a later LazyVim
# simply migrates it forward.
enable_extras() {
    log "Enabling the LazyVim extras..."
    cat > "$NVIM_STAGE/lazyvim.json" << 'EOF'
{
  "extras": [
    "lazyvim.plugins.extras.ai.copilot",
    "lazyvim.plugins.extras.coding.yanky",
    "lazyvim.plugins.extras.dap.core",
    "lazyvim.plugins.extras.editor.dial",
    "lazyvim.plugins.extras.editor.inc-rename",
    "lazyvim.plugins.extras.editor.snacks_explorer",
    "lazyvim.plugins.extras.editor.snacks_picker",
    "lazyvim.plugins.extras.formatting.prettier",
    "lazyvim.plugins.extras.lang.angular",
    "lazyvim.plugins.extras.lang.docker",
    "lazyvim.plugins.extras.lang.dotnet",
    "lazyvim.plugins.extras.lang.json",
    "lazyvim.plugins.extras.lang.markdown",
    "lazyvim.plugins.extras.lang.python",
    "lazyvim.plugins.extras.lang.rust",
    "lazyvim.plugins.extras.lang.solidity",
    "lazyvim.plugins.extras.lang.sql",
    "lazyvim.plugins.extras.lang.tailwind",
    "lazyvim.plugins.extras.lang.toml",
    "lazyvim.plugins.extras.lang.typescript",
    "lazyvim.plugins.extras.lang.yaml",
    "lazyvim.plugins.extras.linting.eslint",
    "lazyvim.plugins.extras.test.core",
    "lazyvim.plugins.extras.util.dot",
    "lazyvim.plugins.extras.util.mini-hipatterns"
  ],
  "version": 8
}
EOF

    log "Installing languages.lua..."
    cp "$SETUP_DIR/config/nvim/languages.lua" "$NVIM_STAGE/lua/plugins/languages.lua"
}

# -----------------------------------------------------------------------------
# Set the default SQL dialect
# -----------------------------------------------------------------------------
# sqlfluff refuses to work without a dialect. This is the one for files outside
# a project that names its own; a T-SQL project needs a .sqlfluff file with the
# same two lines and "dialect = tsql". An existing file is left alone.
SQLFLUFF_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/sqlfluff/.sqlfluff"
if [ -s "$SQLFLUFF_CONFIG" ]; then
    log "$SQLFLUFF_CONFIG already exists - leaving it untouched."
else
    log "Making PostgreSQL the default SQL dialect..."
    mkdir -p "$(dirname "$SQLFLUFF_CONFIG")"
    replace_file "$SQLFLUFF_CONFIG" <<< $'[sqlfluff]\ndialect = postgres'
fi

# -----------------------------------------------------------------------------
# Set spelllang to en_us
# -----------------------------------------------------------------------------
# The only option overridden here. LazyVim defaults to { "en" }, which accepts
# both US and British spellings; this narrows it to US English.
set_spelllang() {
    log "Setting spelllang to en_us..."
    cat >> "$NVIM_STAGE/lua/config/options.lua" << 'EOF'

-- US English only (LazyVim defaults to { "en" }, which also accepts en_gb)
vim.opt.spelllang = { "en_us" }
EOF
}

# -----------------------------------------------------------------------------
# Make lazy.nvim tolerate a slow link
# -----------------------------------------------------------------------------
# The installation below is ~60 git clones from GitHub. lazy.nvim runs them all
# at once and kills any git process after two minutes, which on a slow link
# (a few KiB/s per clone was seen in a VM) means the larger plugins never
# finish and are reported as failed. Two settings are added to the
# starter's lazy.nvim options: git.timeout goes up to fifteen minutes, and
# when Neovim is headless - as in this script - at most four clones run at
# once, so each gets enough of the link to finish. Interactive use keeps
# lazy.nvim's default concurrency; the longer timeout only ever matters when
# something is slow.
#
# The lines go in after the "install = { colorscheme ..." option, which is
# checked for first so a changed starter fails loudly rather than silently
# skipping this.
allow_slow_link() {
    LAZY_LUA="$NVIM_STAGE/lua/config/lazy.lua"
    if ! grep -q '^  install = { colorscheme = ' "$LAZY_LUA"; then
        echo "The starter's lua/config/lazy.lua has changed shape - the" >&2
        echo "install = { colorscheme line is missing, so the slow-link settings" >&2
        echo "cannot be inserted." >&2
        exit 1
    fi
    log "Setting the git timeout and the headless concurrency in lazy.lua..."
    sed -i '/^  install = { colorscheme = /a\
  -- A slow link: give each git process fifteen minutes rather than the\
  -- default two, and when headless (as in setup-04-lazyvim.sh) run at\
  -- most four clones at once, so each gets enough of the link to finish.\
  git = { timeout = 900 },\
  concurrency = #vim.api.nvim_list_uis() == 0 and 4 or nil,' "$LAZY_LUA"
    log "  Done."
}

# -----------------------------------------------------------------------------
# Put the configuration in place
# -----------------------------------------------------------------------------
# Once every edit went through, it takes its place in one rename - marked as
# unfinished, because the plugins are still to come.
#
# With --force the old directories are moved aside just before that, so that a
# failed download leaves them, and the completion marker, as they were. All
# four are moved whether or not the configuration exists: LazyVim owns them
# all, and a leftover data or state directory would mix an old plugin state
# into the new configuration.
move_old_aside() {
    local suffix dir
    suffix="bak-$(date +%Y%m%d%H%M%S)"
    log "Backing up the existing Neovim directories (.$suffix)..."
    for dir in "$NVIM_CONFIG" "$NVIM_DATA" "$NVIM_STATE" "$NVIM_CACHE"; do
        if [ -e "$dir" ]; then
            mv "$dir" "$dir.$suffix"
            log "  $dir -> $dir.$suffix"
        fi
    done
}

if [ "$RESUME" != "1" ]; then
    clone_starter
    enable_extras
    set_spelllang
    allow_slow_link
    echo "Removed by setup-04-lazyvim.sh once all plugins are installed." > "$NVIM_STAGE/$UNFINISHED"

    setup_invalidate
    if [ "$FORCE" = "1" ]; then
        move_old_aside
    fi
    mv "$NVIM_STAGE" "$NVIM_CONFIG"
    STAGE=""
    # --force again would replace the configuration once more.
    setup_continues
    log "Installed the configuration in $NVIM_CONFIG."
fi

# -----------------------------------------------------------------------------
# Install the plugins
# -----------------------------------------------------------------------------
# Without this, the first interactive start spends its first minute cloning
# ~60 plugins.
#
# lazy.nvim comes first, as in the starter, which would clone it otherwise. A
# folder without its main file is what is left of a clone that broke off.
#
# Then LazyVim alone: it brings the list of the other plugins, which Neovim
# only reads at its next start. Until then, Neovim prints an error there.
#
# config/nvim/lazy-install.lua clones what is missing, and tries again once
# when that hits the timeout above for example. What still fails is named, and
# so is a plugin whose build step failed, which a continued run repeats. The
# treesitter parsers are compiled and checked there too, because LazyVim does
# that in the background and would be cut off. The program of the Markdown
# preview is started to see whether its download, which lazy.nvim does not
# watch, went through.
#
# mason logging that it aborted an installation meanwhile is expected and
# leaves nothing behind: its tools are installed in the next step. The same
# goes for copilot.lua's build step (:Copilot auth): it cannot complete without
# you, so it is repeated by hand on the first start.
#
# The output is verbose and mixes in those notices, so it is only shown after a
# failure.
LAZY_DIR="$NVIM_DATA/lazy/lazy.nvim"
NVIM_HEADLESS=(nvim --headless --cmd "luafile $SETUP_DIR/config/nvim/headless.lua")

# install_plugins [NAME] - installs one plugin, or all of them.
install_plugins() {
    local failures="$TMP_DIR/plugins-failed" names
    rm -f "$failures"
    if without_lock env ${1:+"PLUGIN=$1"} REBUILD="$RESUME" FAILURES="$failures" \
        "${NVIM_HEADLESS[@]}" "+luafile $SETUP_DIR/config/nvim/lazy-install.lua" \
        > "$TMP_DIR/plugins.log" 2>&1; then
        return
    fi
    cat "$TMP_DIR/plugins.log"
    echo
    names="all, because Neovim did not start properly - see above"
    if [ -s "$failures" ]; then
        names="$(paste -sd , "$failures")"
    fi
    failed "the Neovim plugins: ${names//,/, }"
}

log "Installing the plugins (this takes a minute on a good link)..."
if [ ! -f "$LAZY_DIR/lua/lazy/init.lua" ]; then
    rm -rf "$LAZY_DIR"
    clone_into "$LAZY_DIR" https://github.com/folke/lazy.nvim.git \
        --filter=blob:none --branch=stable
fi
if [ ! -d "$NVIM_DATA/lazy/LazyVim" ] || [ -e "$NVIM_DATA/lazy/LazyVim.cloning" ]; then
    install_plugins LazyVim
fi
install_plugins
log "Plugins installed."

# -----------------------------------------------------------------------------
# Install the language servers and the other tools
# -----------------------------------------------------------------------------
# Language servers, linters, formatters and debuggers, more than 25, which
# Neovim keeps to itself through mason.nvim. Left out, they would be downloaded
# at the first start instead.
log "Installing the language servers and other tools (a few minutes)..."
if ! without_lock "${NVIM_HEADLESS[@]}" "+luafile $SETUP_DIR/config/nvim/mason-sync.lua"; then
    failed "the language servers and other tools - :Mason inside Neovim shows which are missing"
fi

# -----------------------------------------------------------------------------
# Finish
# -----------------------------------------------------------------------------
# The file goes first: a marker next to it would have update-all.sh leave the
# plugins alone for good.
rm -f "$NVIM_CONFIG/$UNFINISHED"
setup_end

log "LazyVim installation completed successfully!"
log "Start nvim and run :checkhealth to confirm everything is in order,"
log "then :Copilot auth to sign in to GitHub Copilot."
