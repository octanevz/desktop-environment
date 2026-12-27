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
# - Installs config/nvim/languages.lua: csharp-ls for C#, Rust without its
#   toolchain on this machine, SQL dialects, and CSV files shown as columns
# - Makes PostgreSQL the default SQL dialect of sqlfluff
# - Sets spelllang to en_us
# - Sets a longer git timeout and a lower headless concurrency in lazy.nvim,
#   so the sync completes on a slow link instead of failing plugin by plugin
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

# -----------------------------------------------------------------------------
# Verify the prerequisites
# -----------------------------------------------------------------------------
# All of these come from setup-00-packages.sh except nvim, tree-sitter,
# lazygit and node, which setup-01-devtools.sh installs (node is needed by the
# Copilot language server). As in setup-03-alacritty.sh, the script reports
# what is missing and stops.
step "Install LazyVim"
REQUIRED_COMMANDS=(
    cc
    curl
    fzf
    git
    lazygit
    node
    nvim
    python3
    rg
    tree-sitter
    unzip
)

log "Verifying the LazyVim prerequisites..."
MISSING_COMMANDS=()
for cmd in "${REQUIRED_COMMANDS[@]}"; do
    if ! command -v "$cmd" > /dev/null 2>&1; then
        MISSING_COMMANDS+=("$cmd")
    fi
done

# Ubuntu names the fd binary fdfind; setup-00-packages.sh also links it as fd.
if ! command -v fd > /dev/null 2>&1 && ! command -v fdfind > /dev/null 2>&1; then
    MISSING_COMMANDS+=("fd")
fi

# Either clipboard tool is enough - Wayland and X11 sessions want different
# ones.
if ! command -v wl-copy > /dev/null 2>&1 && ! command -v xclip > /dev/null 2>&1; then
    MISSING_COMMANDS+=("wl-copy or xclip")
fi

if [ "${#MISSING_COMMANDS[@]}" -gt 0 ]; then
    echo "Missing LazyVim prerequisites: ${MISSING_COMMANDS[*]}" >&2
    echo "They are installed by setup-00-packages.sh (nvim, tree-sitter," >&2
    echo "lazygit and node by setup-01-devtools.sh) - run those first, then" >&2
    echo "re-run this script." >&2
    exit 1
fi

# The Nerd Font is only needed for the icons, so a missing one is a warning
# rather than a reason to stop. grep reads fc-list to the end rather than
# quitting at the first match (-q): under pipefail an early quit sends fc-list
# SIGPIPE and the pipeline fails although the font is there.
if ! fc-list 2> /dev/null | grep -i "nerd font" > /dev/null; then
    log "Warning: no Nerd Font found. Icons will render as boxes."
    log "setup-00-packages.sh installs the Nerd Font symbols."
fi

nvim --version | head -1

# -----------------------------------------------------------------------------
# Move an existing configuration aside
# -----------------------------------------------------------------------------
# Only an existing configuration is a reason to stop. With --force all four
# directories are moved aside whether or not the configuration exists: LazyVim
# owns them all, and a leftover data or state directory would mix an old
# plugin state into the new configuration.
#
# Keeping the configuration is what this script is meant to do on a machine
# that has one, so that outcome is recorded as complete. Without the marker
# setup-05-gnome-extensions.sh would refuse to run, and the only way on would
# be --force - which replaces the very configuration this branch preserves.
if [ -e "$NVIM_CONFIG" ] && [ "$FORCE" != "1" ]; then
    log "$NVIM_CONFIG already exists - leaving it untouched."
    log "Re-run with --force to back it up and install LazyVim fresh."
    setup_end
    exit 0
fi

# Below the exit 0 for an existing configuration; the backup move just
# below (with --force) or the rename of the staged configuration further
# down is the first thing that touches the machine.
setup_invalidate

if [ "$FORCE" = "1" ]; then
    BACKUP_SUFFIX="bak-$(date +%Y%m%d%H%M%S)"
    log "Backing up the existing Neovim directories (.$BACKUP_SUFFIX)..."
    for dir in "$NVIM_CONFIG" "$NVIM_DATA" "$NVIM_STATE" "$NVIM_CACHE"; do
        if [ -e "$dir" ]; then
            mv "$dir" "$dir.$BACKUP_SUFFIX"
            log "  $dir -> $dir.$BACKUP_SUFFIX"
        fi
    done
fi

# -----------------------------------------------------------------------------
# Install the LazyVim starter
# -----------------------------------------------------------------------------
# The starter is cloned and edited in a staging directory and only renamed to
# $NVIM_CONFIG once every edit below has gone through. Cloning straight into
# place would leave a half-done configuration behind when a later step fails,
# and the next plain run would take that for a configuration of yours - the
# exit 0 above - and record the script as complete. The staging directory is
# created next to the destination, so the rename is a rename on one
# filesystem and cannot itself be interrupted halfway. A stage left by a run
# that died is removed first; a run never leaves one behind on purpose.
#
# The .git directory is removed so the configuration becomes yours to commit
# elsewhere, which is what the LazyVim installation instructions do.
NVIM_CONFIG_PARENT="$(dirname "$NVIM_CONFIG")"
mkdir -p "$NVIM_CONFIG_PARENT"
rm -rf "$NVIM_CONFIG_PARENT"/nvim.setup-04.*
NVIM_STAGE="$(mktemp -d "$NVIM_CONFIG_PARENT/nvim.setup-04.XXXXXX")"

log "Cloning the LazyVim starter into $NVIM_CONFIG..."
git clone "$LAZYVIM_STARTER" "$NVIM_STAGE"
rm -rf "$NVIM_STAGE/.git"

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

# -----------------------------------------------------------------------------
# Set the default SQL dialect
# -----------------------------------------------------------------------------
# sqlfluff refuses to work without a dialect. This is the one for files outside
# a project that names its own; a T-SQL project needs a .sqlfluff file with the
# same two lines and "dialect = tsql". An existing file is left alone.
SQLFLUFF_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/sqlfluff/.sqlfluff"
if [ -e "$SQLFLUFF_CONFIG" ]; then
    log "$SQLFLUFF_CONFIG already exists - leaving it untouched."
else
    log "Making PostgreSQL the default SQL dialect..."
    mkdir -p "$(dirname "$SQLFLUFF_CONFIG")"
    printf '[sqlfluff]\ndialect = postgres\n' > "$SQLFLUFF_CONFIG"
fi

# -----------------------------------------------------------------------------
# Set spelllang to en_us
# -----------------------------------------------------------------------------
# The only option overridden here. LazyVim defaults to { "en" }, which accepts
# both US and British spellings; this narrows it to US English.
log "Setting spelllang to en_us..."
cat >> "$NVIM_STAGE/lua/config/options.lua" << 'EOF'

-- US English only (LazyVim defaults to { "en" }, which also accepts en_gb)
vim.opt.spelllang = { "en_us" }
EOF

# -----------------------------------------------------------------------------
# Make lazy.nvim tolerate a slow link
# -----------------------------------------------------------------------------
# The plugin sync below is ~60 git clones from GitHub. lazy.nvim runs them all
# at once and kills any git process after two minutes, which on a slow link
# (a few KiB/s per clone was seen in a VM) means the larger plugins never
# finish and the sync reports them as failed. Two settings are added to the
# starter's lazy.nvim options: git.timeout goes up to fifteen minutes, and
# when Neovim is headless - this script's sync - at most four clones run at
# once, so each gets enough of the link to finish. Interactive use keeps
# lazy.nvim's default concurrency; the longer timeout only ever matters when
# something is slow.
#
# The lines go in after the "install = { colorscheme ..." option, which is
# checked for first so a changed starter fails loudly rather than silently
# skipping this.
LAZY_LUA="$NVIM_STAGE/lua/config/lazy.lua"
if ! grep -q '^  install = { colorscheme = ' "$LAZY_LUA"; then
    echo "The starter's lua/config/lazy.lua has changed shape - the" >&2
    echo "install = { colorscheme line is missing, so the slow-link settings" >&2
    echo "cannot be inserted. The staged clone is left in $NVIM_STAGE." >&2
    exit 1
fi
log "Setting the git timeout and the headless concurrency in lazy.lua..."
sed -i '/^  install = { colorscheme = /a\
  -- A slow link: give each git process fifteen minutes rather than the\
  -- default two, and when headless (the sync in setup-04-lazyvim.sh) run at\
  -- most four clones at once, so each gets enough of the link to finish.\
  git = { timeout = 900 },\
  concurrency = #vim.api.nvim_list_uis() == 0 and 4 or nil,' "$LAZY_LUA"
log "  Done."

# Every edit went through: the configuration takes its place in one rename.
mv "$NVIM_STAGE" "$NVIM_CONFIG"
log "Installed the configuration in $NVIM_CONFIG."

# -----------------------------------------------------------------------------
# Install the plugins
# -----------------------------------------------------------------------------
# "Lazy! sync" is lazy.nvim's documented headless entry point: it clones,
# updates and cleans every plugin in the spec without opening a UI. Without it
# the first interactive start spends its first minute cloning ~60 plugins.
#
# A clone that still hits the timeout above is retried once with
# "Lazy! install", which only touches plugins that are not installed - on a
# good link that pass returns at once. What is still missing after that is
# listed by name, from lazy.nvim's own plugin state.
#
# mason logging that it aborted an installation during this sync is expected
# and leaves nothing behind: its tools are installed in the next step. The same
# goes for copilot.lua's build step (:Copilot auth): it cannot complete without
# you, so it is repeated by hand on the first start.
#
# The output is verbose and mixes in those abort notices, so it goes to a log
# and is only shown if the sync actually fails. A failure is not fatal: the
# configuration is in place and ":Lazy sync" inside Neovim does the same job.
log "Installing the plugins (this takes a minute on a good link)..."
SYNC_LOG="$(mktemp)"
if nvim --headless "+Lazy! sync" +qa > "$SYNC_LOG" 2>&1; then
    log "Plugin sync finished."
    rm -f "$SYNC_LOG"
else
    log "The plugin sync failed - start nvim and run :Lazy sync by hand."
    log "Output follows:"
    cat "$SYNC_LOG"
    rm -f "$SYNC_LOG"
fi

log "Retrying any plugin the sync left uninstalled..."
nvim --headless "+Lazy! install" +qa > /dev/null 2>&1 || true

# lazy.nvim's own view of each plugin: _.installed is what :Lazy shows as
# installed. Printed to stderr so that Neovim's own messages, which go to
# stdout when headless, stay out of the list.
MISSING_PLUGINS="$(nvim --headless -c 'lua for _, p in pairs(require("lazy.core.config").plugins) do if not p._.installed then io.stderr:write(p.name .. "\n") end end' +qa 2>&1 > /dev/null || true)"
if [ -z "$MISSING_PLUGINS" ]; then
    log "Plugins installed."
else
    log "Still not installed - start nvim and run :Lazy sync to finish:"
    while IFS= read -r name; do
        log "  $name"
    done <<< "$MISSING_PLUGINS"
fi

# -----------------------------------------------------------------------------
# Install the language servers and the other tools
# -----------------------------------------------------------------------------
# Language servers, linters, formatters and debuggers, more than 25, which
# Neovim keeps to itself through mason.nvim. Left out, they would be downloaded
# at the first start instead, so a failure here is not fatal either. The
# treesitter parsers do come at the first start; they take a few seconds.
log "Installing the language servers and other tools (a few minutes)..."
if ! nvim --headless "+luafile $SETUP_DIR/config/nvim/mason-sync.lua"; then
    log "Not all of them could be installed - :Mason inside Neovim shows which."
fi

# -----------------------------------------------------------------------------
# Verify the installation
# -----------------------------------------------------------------------------
log "LazyVim installation completed successfully!"
log "Start nvim and run :checkhealth to confirm everything is in order,"
log "then :Copilot auth to sign in to GitHub Copilot."

setup_end
