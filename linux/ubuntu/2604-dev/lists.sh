#!/bin/bash
# shellcheck disable=SC2034 # used by the scripts that source common.sh

# =============================================================================
# What gets installed and set, as lists. Sourced by common.sh - not run on its
# own. The setup scripts install from these lists, update-all.sh updates from
# them and check-setup.sh checks against them, so a line added here is enough
# for all three. How something is installed, and why, is in the scripts.
# test-lists.sh checks that none of them has gone its own way.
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

# setup-00-packages.sh. Some of them are for the other scripts, which install
# no packages of their own:
# - desktop-file-utils and the libraries libfontconfig1, libfreetype6,
#   libwayland-client0, libxcb-xfixes0 and libxkbcommon*: Alacritty
# - dconf-cli: the GNOME settings; git-delta: the pager of Git
# - gnupg: checks the keys of package sources and the signatures of releases
# - ble.sh: lets atuin record the commands in Bash
# - golang-docker-credential-helpers: keeps the logins of Docker in the keyring
#
# Ubuntu has the names of the 64-bit time_t transition, such as libfuse2t64
# instead of libfuse2. libicu-dev brings the matching libicu version along.
APT_PACKAGES=(
    atuin
    bash-completion
    bat
    ble.sh
    btop
    bubblewrap
    bzip2
    build-essential
    ca-certificates
    cmake
    curl
    dconf-cli
    desktop-file-utils
    direnv
    duf
    entr
    eza
    fastfetch
    fd-find
    ffmpeg
    fontconfig
    fonts-jetbrains-mono
    fzf
    gimp
    git
    git-absorb
    git-delta
    git-lfs
    gitleaks
    glow
    gnome-keyring
    gnome-shell-extension-manager
    gnome-shell-extensions
    gnome-tweaks
    gnupg
    golang-docker-credential-helpers
    hyperfine
    imagemagick
    jq
    just
    libfontconfig1
    libfreetype6
    libfuse2t64
    libicu-dev
    libjpeg-turbo8
    liblttng-ust1t64
    libsecret-1-0
    libsecret-1-dev
    libssl3t64
    libwayland-client0
    libxcb-xfixes0
    libxkbcommon0
    libxkbcommon-x11-0
    locales
    lsb-release
    lsof
    mesa-utils
    nano
    ncdu
    pgcli
    pkg-config
    postgresql-client
    pre-commit
    python3
    python3-venv
    ripgrep
    rsync
    shellcheck
    shfmt
    socat
    sqlite3
    tealdeer
    tree
    ubuntu-drivers-common
    unzip
    uuid-runtime
    wget
    wl-clipboard
    xclip
    xh
    zoxide
    zsh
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

# The signing keys of the package sources: file in /etc/apt/keyrings|address|
# fingerprints of the keys the file may hold. A key that is not listed is not
# installed: either the vendor has a new one, which it will have announced, or
# somebody else has put it there.
APT_KEYS=(
    "docker.asc|https://download.docker.com/linux/ubuntu/gpg|9DC858229FC7DD38854AE2D88D81803C0EBFCD88"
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
GITHUB_TOOLS=(lazygit lazydocker dive yq tree-sitter hadolint sqlcmd)

NPM_PACKAGES=(
    @openai/codex
    opencode-ai
    @kayvan/markdown-tree-parser
    prettier
    markdownlint-cli2
    pyright
    typescript-language-server
    @devcontainers/cli
    "typescript@$TYPESCRIPT_MAJOR"
)

UV_TOOLS=(ruff nbdime nbstripout)

# setup-agents.sh. find-skills comes from the skills CLI, the others from Orca.
CLAUDE_PLUGINS=(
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
    codex-debate@octanevz
)
ORCA_SKILLS=(orca-cli orca-computer-use orchestration)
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

# The scripts that get an alias, see config/shell/interactive.sh.
ALIAS_SCRIPTS=(update-sys update-all clean-tmp check-setup)
