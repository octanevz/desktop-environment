#!/bin/bash
# shellcheck disable=SC2034 # used by the scripts that source common.sh

# =============================================================================
# What gets installed and set, as lists. Sourced by common.sh - not run on its
# own. The setup scripts install from these lists, update-all.sh updates from
# them and check-setup.sh checks against them, so a line added here is enough
# for all three. How something is installed, and why, is in the scripts.
# test-lists.sh checks that none of them has gone its own way.
#
# These lists are for every release. What only one needs, or has under another
# name, is in its packages.sh, such as ../debian/13-trixie-dev/packages.sh.
#
# Some lists have two groups. What is "needed by other parts" has to stay: a
# script, a file in config/ or a commit hook uses it. What is "optional" can be
# removed before the setup, and nothing else notices. Removing it later
# uninstalls nothing. test-lists.sh reads the comments of the groups.
#
# Not in this file are the large applications, which are always installed:
# Google Chrome, Visual Studio Code, Orca, JetBrains Toolbox, the GitHub CLI
# (gh) and the Azure CLI (az). Nor are Claude Code and Codex, which have
# installers of their own. The Docker images are in DOCKER_IMAGES of
# setup-02-docker-images.sh.
# =============================================================================

# The versions that are held. NODE_MAJOR is the current Node.js LTS line.
# Raising it is all a move to the next one takes: update-all.sh installs it,
# carries the global packages over, and says when a newer one is out.
#
# TypeScript stays on 6: typescript-language-server drives the tsserver.js
# that TypeScript 7, the native port, no longer ships, and refuses to start
# without it. Its README asks for typescript@6 for the same reason.
#
# .NET is not here: install_dotnet looks up which version is current.
NODE_MAJOR=26
TYPESCRIPT_MAJOR=6

# The interface language and the formats, which GNOME's Region & Language panel
# calls "Language" and "Formats".
UI_LOCALE="en_US.UTF-8"
FORMATS_LOCALE="de_DE.UTF-8"
# What follows FORMATS_LOCALE. The others stay with the language, see
# setup-00-packages.sh.
FORMAT_CATEGORIES=(
    LC_ADDRESS
    LC_MEASUREMENT
    LC_MONETARY
    LC_NUMERIC
    LC_PAPER
    LC_TELEPHONE
    LC_TIME
)

# The libraries Alacritty needs to run. setup-00-packages.sh installs them with
# APT_PACKAGES, and setup-03-alacritty.sh checks that they are there.
ALACRITTY_LIBS=(
    libfontconfig1
    libfreetype6
    libwayland-client0
    libxcb-xfixes0
    libxkbcommon0
    libxkbcommon-x11-0
)

# setup-00-packages.sh. Some of them are for the other scripts, which install
# no packages of their own:
# - desktop-file-utils: Alacritty, like the libraries in ALACRITTY_LIBS
# - dconf-cli: the GNOME settings; git-delta: the pager of Git
# - gnupg: checks the keys of package sources and the signatures of releases
# - golang-docker-credential-helpers: keeps the logins of Docker in the keyring
# - openssh-client and gcr4, which has the SSH agent of GNOME: setup-ssh.sh
# - pre-commit, gitleaks, shellcheck and shfmt: the commit hooks here
#
# The names are those of the 64-bit time_t transition, such as libfuse2t64
# instead of libfuse2. libicu-dev brings the matching libicu version along.
APT_PACKAGES=(
    # Needed by other parts
    "${ALACRITTY_LIBS[@]}"
    atuin
    bat
    bubblewrap
    build-essential
    bzip2
    ca-certificates
    curl
    dconf-cli
    desktop-file-utils
    direnv
    eza
    fd-find
    fontconfig
    fzf
    gcr4
    git
    git-delta
    git-lfs
    gitleaks
    gnome-keyring
    gnome-shell-extension-manager
    gnupg
    golang-docker-credential-helpers
    jq
    libfuse2t64
    libicu-dev
    liblttng-ust1t64
    libsecret-1-0
    libssl3t64
    locales
    openssh-client
    pre-commit
    python3
    python3-venv
    ripgrep
    shellcheck
    shfmt
    socat
    tealdeer
    unzip
    wl-clipboard
    xclip
    zoxide
    zsh

    # Optional. The database browser of Neovim runs psql and sqlite3, which
    # postgresql-client and sqlite3 bring.
    btop
    cmake
    command-not-found
    duf
    entr
    fastfetch
    ffmpeg
    fonts-jetbrains-mono
    gimp
    git-absorb
    glow
    gnome-shell-extensions
    gnome-tweaks
    hyperfine
    imagemagick
    just
    libsecret-1-dev
    lsb-release
    lsof
    mesa-utils
    nano
    ncdu
    pgcli
    pkg-config
    postgresql-client
    rsync
    sqlite3
    tree
    uuid-runtime
    wget
    xh
)

# The plugins of Oh My Zsh: name|repository. They are turned on in this order.
# fzf-tab has to come before the two others, which wrap the keys it binds.
ZSH_PLUGINS=(
    "fzf-tab|https://github.com/Aloxaf/fzf-tab"
    "zsh-autosuggestions|https://github.com/zsh-users/zsh-autosuggestions"
    "zsh-syntax-highlighting|https://github.com/zsh-users/zsh-syntax-highlighting"
)

# The fonts of the Nerd Fonts release: archive|directory|files to take out.
#
# - MesloLGM Nerd Font Mono is the terminal face alacritty.toml uses. Only its
#   four faces are taken: the archive has 72, with over 100 MB.
# - The symbols alone are the fallback for icons where text is shown in some
#   other font, fonts-jetbrains-mono in the editors, for one.
NERD_FONTS=(
    "Meslo.zip|MesloLGMNerdFontMono|MesloLGMNerdFontMono-*.ttf"
    "NerdFontsSymbolsOnly.zip|SymbolsNerdFont|*.ttf"
)

# The package sources outside of Ubuntu and Debian: package|addresses|suite.
# Without its source, a package stays at its version, and neither apt nor
# anything else says so. A release upgrade of Ubuntu switches such sources off.
# The first address is the one the setup writes. <release> stands for the name
# of the release, such as resolute or trixie. DOCKER_REPO and AZURE_SUITE are
# in distro.sh.
#
# Orca brings a source of its own, see install_orca in common.sh.
APT_SOURCES=(
    "docker-ce|$DOCKER_REPO|<release>"
    "google-chrome-stable|https://dl.google.com/linux/chrome-stable/deb https://dl.google.com/linux/chrome/deb|stable"
    "code|https://packages.microsoft.com/repos/code|stable"
    "gh|https://cli.github.com/packages|stable"
    "azure-cli|https://packages.microsoft.com/repos/azure-cli|$AZURE_SUITE"
)

# The signing keys of the package sources: file in /etc/apt/keyrings|address|
# fingerprints of the keys the file may hold. A key that is not listed is not
# installed: either the vendor has a new one, which it will have announced, or
# somebody else has put it there.
#
# To withdraw a key that is no longer to be trusted, remove its fingerprint,
# not its line: then update-sys names it, and upgrades nothing while a source
# still uses it. Without the line, nobody would look at the key any more.
APT_KEYS=(
    "docker.asc|$DOCKER_REPO/gpg|9DC858229FC7DD38854AE2D88D81803C0EBFCD88"
    "google-chrome.asc|https://dl.google.com/linux/linux_signing_key.pub|EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"
    "microsoft.asc|https://packages.microsoft.com/keys/microsoft.asc|BC528686B50D79E339D3721CEB3E94ADBE1229CF"
    "githubcli-archive-keyring.gpg|https://cli.github.com/packages/githubcli-archive-keyring.gpg|2C6106201985B60E6C7AC87323F3D4EA75716059 7F38BBB59D064DBCB3D84D725612B36462313325"
)

# The limits for programs that watch files, per user ID: key|value. The reasons
# are in setup-01-devtools.sh.
INOTIFY_LIMITS=(
    "fs.inotify.max_user_instances|1024"
    "fs.inotify.max_user_watches|524288"
)

# The tools install_github_tool knows.
GITHUB_TOOLS=(
    # Needed by other parts
    lazygit
    tree-sitter
    yq

    # Optional. The database browser of Neovim runs sqlcmd for SQL Server.
    ast-grep
    dive
    hadolint
    lazydocker
    sqlcmd
)

# The language servers are for the plugins of Claude Code.
NPM_PACKAGES=(
    # Needed by other parts
    markdownlint-cli2
    prettier
    pyright
    typescript-language-server
    "typescript@$TYPESCRIPT_MAJOR"

    # Optional. Without opencode-ai, setup-agents.sh leaves OpenCode out.
    @devcontainers/cli
    @kayvan/markdown-tree-parser
    opencode-ai
)

UV_TOOLS=(
    # Needed by other parts
    nbdime
    ruff

    # Optional
    nbstripout
    pytest
)

# The tools that print their own completions for Zsh: tool|arguments for it.
# The ones with GITHUB_TOOLS behind it are in that list, and wanted as long as
# they are. Alacritty has its completions in its source code instead.
COMPLETIONS=(
    "codex|completion zsh"
    "dive|completion zsh|GITHUB_TOOLS"
    "dotnet|completions script zsh"
    "herdr|completion zsh"
    "ruff|generate-shell-completion zsh"
    "sqlcmd|completion zsh|GITHUB_TOOLS"
    "tree-sitter|complete --shell zsh|GITHUB_TOOLS"
    "uv|generate-shell-completion zsh"
    "uvx|--generate-shell-completion zsh"
    "yq|shell-completion zsh|GITHUB_TOOLS"
)

# setup-04-lazyvim.sh. The extras of LazyVim, without the
# "lazyvim.plugins.extras." in front of their names:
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
LAZYVIM_EXTRAS=(
    ai.copilot
    coding.yanky
    dap.core
    editor.dial
    editor.inc-rename
    editor.snacks_explorer
    editor.snacks_picker
    formatting.prettier
    lang.angular
    lang.docker
    lang.dotnet
    lang.json
    lang.markdown
    lang.python
    lang.rust
    lang.solidity
    lang.sql
    lang.tailwind
    lang.toml
    lang.typescript
    lang.yaml
    linting.eslint
    test.core
    util.dot
    util.mini-hipatterns
)

# The host keys of the two servers setup-ssh.sh sets up: host, type and key.
# With them, SSH need not ask at the first connection whether the key is right.
# They have to be changed here when the services change theirs:
# - GitHub publishes the keys at https://api.github.com/meta
# - Microsoft publishes the fingerprints, which "ssh-keygen -lf" prints, at
#   https://learn.microsoft.com/en-us/azure/devops/repos/git/use-ssh-keys-to-authenticate
SSH_HOST_KEYS=(
    "github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl"
    "github.com ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBEmKSENjQEezOmxkZMy7opKgwFB9nkt5YRrYMjNuG5N87uRgg6CLrbo5wAdT/y6v0mKV0U2w0WZ2YB/++Tpockg="
    "github.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCj7ndNxQowgcQnjshcLrqPEiiphnt+VTTvDP6mHBL9j1aNUkY4Ue1gvwnGLVlOhGeYrnZaMgRK6+PKCUXaDbC7qtbW8gIkhL7aGCsOr/C56SJMy/BCZfxd1nWzAOxSDPgVsmerOBYfNqltV9/hWCqBywINIR+5dIg6JTJ72pcEpEjcYgXkE2YEFXV1JHnsKgbLWNlhScqb2UmyRkQyytRLtL+38TGxkxCflmO+5Z8CSSNY7GidjMIZ7Q4zMjA2n1nGrlTDkzwDCsw+wqFPGQA179cnfGWOWRVruj16z6XyvxvjJwbz0wQZ75XK5tKSb7FNyeIEs4TT4jk+S4dhPeAUC5y+bDYirYgM4GC7uEnztnZyaVWQ7B381AK4Qdrwt51ZqExKbQpTUNn+EjqoTwvqNj4kqx5QUCI0ThS/YkOxJCXmPUWZbhjpCg56i+2aB6CmK2JGhn57K5mj0MNdBXA4/WnwH6XoPWJzK5Nyu2zB3nAZp+S5hpQs+p1vN1/wsjk="
    "ssh.dev.azure.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC7Hr1oTWqNqOlzGJOfGJ4NakVyIzf1rXYd4d7wo6jBlkLvCA4odBlL0mDUyZ0/QUfTTqeu+tm22gOsv+VrVTMk6vwRU75gY/y9ut5Mb3bR5BV58dKXyq9A9UeB5Cakehn5Zgm6x1mKoVyf+FFn26iYqXJRgzIZZcZ5V6hrE0Qg39kZm4az48o0AUbf6Sp4SLdvnuMa2sVNwHBboS7EJkm57XQPVU3/QpyNLHbWDdzwtrlS+ez30S3AdYhLKEOxAG8weOnyrtLJAUen9mTkol8oII1edf7mWWbWVf0nBmly21+nZcmCTISQBtdcyPaEno7fFQMDD26/s0lfKob4Kw8H"
)

# The extensions of the Azure CLI.
AZ_EXTENSIONS=(azure-devops)

# setup-agents.sh. find-skills comes from the skills CLI, the others from Orca.
CLAUDE_PLUGINS=(
    # Needed by other parts: /review-setup in this repository has Claude and
    # Codex discuss their findings with it. No script needs it, so it is only
    # installed when it is here.
    codex-debate@octanevz

    # Optional
    claude-code-setup@claude-plugins-official
    code-simplifier@claude-plugins-official
    commit-commands@claude-plugins-official
    context7@claude-plugins-official
    csharp-lsp@claude-plugins-official
    feature-dev@claude-plugins-official
    frontend-design@claude-plugins-official
    hookify@claude-plugins-official
    playground@claude-plugins-official
    pyright-lsp@claude-plugins-official
    security-guidance@claude-plugins-official
    skill-creator@claude-plugins-official
    typescript-lsp@claude-plugins-official
)
ORCA_SKILLS=(orca-cli orca-computer-use orchestration)
# opencode only counts when opencode-ai is in NPM_PACKAGES.
HERDR_AGENTS=(claude codex opencode)

# setup-05-gnome-extensions.sh.
EXTENSION_UUIDS=(
    caffeine@patapon.info
    tilingshell@ferrarodomenico.com
)

# Where the settings of the extensions live, and which file has them.
DCONF_SETTINGS=(
    "/org/gnome/shell/extensions/caffeine/|caffeine.ini"
    "/org/gnome/shell/extensions/tilingshell/|tiling-shell.ini"
)

# setup-06-configs.sh. The dock, in this order; a program that is not installed
# is left out.
DOCK_FAVORITES=(
    org.gnome.Nautilus.desktop   # Files
    Alacritty.desktop            # setup-03-alacritty.sh
    com.microsoft.VSCode.desktop # Visual Studio Code
    orca-ide.desktop             # Orca ADE
    jetbrains-toolbox.desktop    # setup-01-devtools.sh, after first launch
    google-chrome.desktop
    gimp.desktop
    org.gnome.Settings.desktop
)
BROWSER_TYPES=(x-scheme-handler/http x-scheme-handler/https text/html)

# setup-07-git.sh: key|value.
GIT_SETTINGS=(
    # Branch and remote handling
    "init.defaultBranch|main"
    "core.editor|nvim"

    # A pull is a rebase, never an implicit merge commit; autostash lets it run
    # with a dirty tree, which is how a pull is usually reached for.
    "pull.rebase|true"
    "rebase.autoStash|true"

    # "git push" on a new branch creates it on the remote instead of failing
    # with the "--set-upstream" hint. push.default is deliberately NOT set:
    # "simple" has been Git's own default since 2.0, so setting it would only
    # be dead config.
    "push.autoSetupRemote|true"

    # --force-with-lease refuses to overwrite commits this clone has not
    # fetched. An editor that fetches in the background defeats that, so it
    # also has to find them in the local branch's own history.
    "push.useForceIfIncludes|true"

    # "fixup!" commits, which git-absorb makes too, are squashed into the
    # commit they belong to by every interactive rebase. Branches stacked on
    # the way move along with any rebase, except one that is checked out in
    # another worktree.
    "rebase.autoSquash|true"
    "rebase.updateRefs|true"

    # The diff is shown below the message while it is being written.
    "commit.verbose|true"

    # Remote-tracking branches for branches deleted upstream are cleared on
    # every fetch, which is what keeps clean_gone-style cleanups honest. Only
    # the remote-tracking refs: fetch.pruneTags is deliberately NOT set,
    # because it also deletes local tags that are not on the remote - including
    # one just created and not yet pushed.
    "fetch.prune|true"

    # Branches are listed most recently worked on first rather than
    # alphabetically.
    "branch.sort|-committerdate"

    # Tags are listed by version, the highest first: v1.10 comes before v1.9.
    # A prerelease such as v2.0-rc1 comes before v2.0.
    "tag.sort|-version:refname"

    # Conflict resolutions are recorded and replayed, so the same conflict in a
    # rebased or repeatedly merged branch only has to be solved once. A
    # replayed resolution is left unstaged: rerere.autoUpdate is deliberately
    # NOT set, so what rerere reapplies is reviewed before it goes into a
    # commit.
    "rerere.enabled|true"

    # Diff and merge output: histogram produces markedly more readable hunks
    # than the default myers for code that was moved or re-indented, and
    # colorMoved distinguishes a block that moved from one that was rewritten.
    "diff.algorithm|histogram"
    "diff.colorMoved|zebra"
    "diff.renames|copies"

    # zdiff3 shows the common ancestor in a conflict, without the noise diff3
    # leaves in; it is what makes a conflict readable without opening a merge
    # tool.
    "merge.conflictstyle|zdiff3"

    # Dates in the ISO form the eza aliases already use.
    "log.date|iso"
    "column.ui|auto"

    # Mistyped subcommands are listed rather than run: 0.1s would auto-execute
    # the guess, "prompt" asks first.
    "help.autocorrect|prompt"
)

# Only set when delta is installed. navigate binds n and N inside the pager to
# jump between files.
DELTA_SETTINGS=(
    "core.pager|delta"
    "interactive.diffFilter|delta --color-only"
    "delta.navigate|true"
    "delta.line-numbers|true"
    "delta.hyperlinks|true"
)

# The scripts that get an alias, see config/shell/zsh.zsh.
ALIAS_SCRIPTS=(update-sys update-all clean-tmp check-setup)
