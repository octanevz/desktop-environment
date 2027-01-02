# Tools, settings and reasons

What the setup installs, how it is configured and why. Back to the [overview](../README.md).

The lists are in [`lists.sh`](../linux/_shared/lists.sh), the settings in [`config/`](../linux/_shared/config/). The comments there and in the scripts go into more detail. What `lists.sh` calls optional can be removed before the setup, see [the guide](setup.md#choose-what-gets-installed). For shortcuts and commands, open [`cheatsheet.html`](../cheatsheet.html) in a browser.

Where a tool comes from depends on how fast it changes: from Ubuntu or Debian if the version there is good enough, otherwise from the publisher. So the tools from apt are a little older on Debian; the others are the same.

## Shell

Zsh is the shell to work in. Bash only runs scripts: it gets the same `PATH` and variables, but no aliases, shortcuts or history. The settings are in [`config/shell/`](../linux/_shared/config/shell/); put your own at the end of `~/.zshrc`.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| `zsh`, Oh My Zsh | The shell | Its question about updates is off, because `update-all` does them |
| `zsh-autosuggestions`, `zsh-syntax-highlighting` | Suggestions from the history, colours while typing | Defaults |
| `fzf-tab` | Tab completion in `fzf` | Shows the content of a directory when completing `cd` and `z` |
| `atuin` | History search on `Ctrl+R` | One database for all terminals, so parallel ones do not overwrite each other's history. It leaves out some commands with passwords, see [below](#secrets-on-the-command-line). The arrow key stays the plain "previous command". Nothing is sent anywhere |
| `fzf` | Fuzzy search: `Ctrl+T` for files, `Alt+C` for directories | Searches with `fd`, so ignored files stay out; previews with `bat` and `eza` |
| `zoxide` | `z name` jumps to a directory, `zi` asks | `cd` is unchanged |
| `command-not-found` | Says which package has a command that is missing | Its index makes the package lists of apt larger, on Debian by about 50 MB |
| `direnv` | Variables per project from `.envrc` | Does nothing until you allow a file with `direnv allow` |
| `eza` | Replaces `ls` in the aliases `l`, `lf` (files) and `ld` (directories) | Icons, clickable names and ISO dates |
| `bat` | Shows files with colours | Also for man pages. Not an alias for `cat`, which would behave differently in scripts |

### Secrets on the command line

Passwords and tokens do not belong on the command line. What you type there is kept in two places: in the database of `atuin`, and in `~/.zsh_history`, which Zsh writes itself.

- `atuin` does not record what matches its filters: `curl` and `xh` with a word such as `token`, `password` or `authorization`, variables whose name has such a word in it, options such as `--password` and `--token`, and the usual tokens of GitHub, AWS and some others. Everything else is recorded, for example `tool login -p secret`. The filters are in `~/.config/atuin/config.toml`.
- `~/.zsh_history` has no filters: it keeps those commands as well. Histories from before the setup are imported into `atuin`.
- A space before the command keeps it out of both.

To delete a command with a secret, start each of these commands **with a space** too, as shown. Otherwise, the secret in them is stored again.

1. Search for a part of the secret that only has letters and digits, because some other characters have a meaning of their own here. Look whether the list has only what has to go:

   ```bash
    atuin search --search-mode full-text 'PART'
   ```

2. Delete what it has listed:

   ```bash
    atuin search --search-mode full-text --delete 'PART'
   ```

3. Delete the line in the other history. `--clean -n` keeps Neovim from saving a copy of it:

   ```bash
    nvim --clean -n ~/.zsh_history
   ```

If the secret was real, change it all the same: traces can stay in the files of `atuin` and in backups.

## Terminal

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Alacritty | Default terminal, fast and configured in one file | Built from source in a container, because there is no binary for Linux and the packaged version is older. No title bar, which saves space; move it with `Super` and the mouse. Selecting copies. The bell flashes instead of making a sound, the cursor is hollow while another window is active, and changes to [`alacritty.toml`](../linux/_shared/config/alacritty/alacritty.toml) apply at once. The theme is Horizon Dark, from a clone of the Alacritty themes, so another one only takes a different name |
| MesloLGM Nerd Font Mono (`MesloLGMNerdFontMono`) | Font of the terminal | Has the icons that `eza`, Neovim and lazygit show |
| Nerd Font symbols (`SymbolsNerdFont`), JetBrains Mono (`fonts-jetbrains-mono`) | Fonts for the editors | The symbols add the icons to any other font |
| herdr | Several terminals in one window, made for AI agents | The only terminal multiplexer here; it reopens the conversations of the agents after a restart. Prefix `Ctrl+Space`: Zsh sets a mark with it and Neovim selects by syntax, both rarely needed. Pressed twice, the keys go to the program inside. Movement with `h`, `j`, `k`, `l` as in Vim, a file picker on `Ctrl+F`. `r` loads the configuration again and `R` resizes panes, the other way round than in herdr itself. It uses the colours of the terminal, puts agents that wait for you first, names them on their borders and makes no sound. See [`config.toml`](../linux/_shared/config/herdr/config.toml) |

## Command line tools

| Tool | What for |
|------|----------|
| `rg` (`ripgrep`), `fd` (`fd-find`) | Search in files, and for files. Fast, and they respect `.gitignore` |
| `ast-grep` | Searches and changes code by its structure, such as every call of a function with two arguments. Without its short form `sg`, because the system has another command with that name |
| `jq`, `yq` | Read and change JSON and YAML. This is the Go version of `yq`, which most instructions mean |
| `xh`, `curl`, `wget` | Web requests and downloads |
| `btop`, `ncdu`, `duf`, `lsof` | Processes, disk use, free space, open files and ports. On a PC also `nvtop` for the graphics card |
| `tldr` (`tealdeer`), `glow` | Short examples for commands, Markdown in the terminal |
| `just`, `entr`, `hyperfine` | Run project commands, run something when files change, compare running times |
| `tree`, `rsync`, `fastfetch`, `nano` | Directory trees, copying, system overview, a simple editor |
| `ffmpeg`, `imagemagick` | Convert videos, sound and images |
| `wl-clipboard`, `xclip` | The clipboard for Neovim and scripts |
| `git`, `unzip`, `bzip2`, `gnupg`, `ca-certificates`, `python3` | What the setup itself needs: clones, archives, signatures and encrypted connections |
| `lsb-release`, `uuid-runtime` | Say which system this is, and make unique names; some installers and scripts expect them |

## Editors

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Neovim with LazyVim | Default editor, also for Git | LazyVim defaults plus the extras below; language servers, linters, formatters, debuggers and the parsers for the highlighting are installed right away, so that none is missing without a network. CSV files are shown in columns. Spelling is US English. Git has more time for a slow connection |
| `tree-sitter`, `build-essential` | Compile the grammars for Neovim | The packaged version of `tree-sitter` is too old for that |
| Visual Studio Code | Editor with a window, for notebooks and Dev Containers | No settings: its own Settings Sync brings them, and the extensions |
| JetBrains Toolbox | Installs the JetBrains IDEs, and updates them by hand | None |

The extras of LazyVim, each with the tools it needs. All of them keep their defaults; what they leave open for these languages is in [`languages.lua`](../linux/_shared/config/nvim/languages.lua).

| Extras | What for |
|--------|----------|
| None, only `languages.lua` | HTML, CSS and SCSS, with completion and checks. CSS rules the language server does not know are not marked, because Tailwind has its own, such as `@apply` |
| `lang.python`, `lang.typescript`, `lang.angular`, `lang.tailwind`, `linting.eslint` | Python, TypeScript and React, Angular, Tailwind CSS, ESLint. The last three only in projects that use them |
| `lang.dotnet`, `lang.rust` | C# and Rust. `csharp-ls` takes the place of the language server of the extra, because Claude Code uses it too. Without `rust-analyzer`, only highlighting and the versions in `Cargo.toml` work. A project for Solana is not checked with all features at once, because they exclude each other |
| `lang.sql` | A database browser and `sqlfluff`, which goes by the `.sqlfluff` of a project or else by PostgreSQL |
| `lang.docker`, `lang.json`, `lang.yaml`, `lang.toml`, `lang.markdown`, `util.dot` | Data and configuration files, with schemas for the well-known ones, and a preview for Markdown |
| `formatting.prettier` | Formats web files, JSON and YAML the way the projects do |
| `dap.core`, `test.core` | Debugger and tests, with the same keys in every language |
| `ai.copilot` | Suggestions of GitHub Copilot, after a login. It leaves out files such as `.env`, `.env.local`, `.envrc` and `prod.env`, because it sends the content of a file along and these often hold passwords and keys |
| `coding.yanky`, `editor.dial`, `editor.inc-rename` | A history for copied text, counting up dates and versions, renaming with a preview |
| `editor.snacks_explorer`, `editor.snacks_picker` | Explorer and search. They are the default; naming them keeps it that way |
| `util.mini-hipatterns` | Shows colour codes in their colour |

For a project with SQL Server, put a file `.sqlfluff` into its folder. Without it, `sqlfluff` reads T-SQL such as `SELECT TOP 5 name` as PostgreSQL and reports mistakes that are none:

```ini
[sqlfluff]
dialect = tsql
```

## Containers

Projects are built, run and tested in containers. That keeps the machine small and projects apart.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Docker with Compose and Buildx | Containers | From Docker's own package source. The logs of a container are limited to about 100 MB, because the default lets them fill the disk. You can use it without `sudo`, which amounts to root rights. `docker login` stores passwords in the GNOME keyring, because Docker would otherwise write them almost readable into a file. `golang-docker-credential-helpers` and `gnome-keyring` do that. It needs a session on the desktop; elsewhere, as over SSH, Docker works without your logins |
| `lazydocker`, `dive` | Manage containers, look into the layers of an image | Defaults |
| `hadolint` | Checks Dockerfiles | Neovim uses it as well |
| Dev Containers CLI (`@devcontainers/cli`) | Starts the container of a project from the terminal | Uses the same `devcontainer.json` as Visual Studio Code |
| Images, optional | Ubuntu 26.04 or Debian 13, the same as the machine, PostgreSQL 18, Jupyter with SciPy and with PyTorch | About 3 GB, so the scripts ask before they pull or update them |

Two limits for programs that watch files are raised: 1024 programs instead of 128, and 524,288 files and directories instead of 65,536, which a project with `node_modules` can exceed. Containers share them with the machine, and the errors rarely name the cause.

## Languages

Only what editors and agents need runs on the machine itself.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Node.js LTS with `nvm` | Runs OpenCode and the language servers | `nvm` is only loaded when it is used, so a new terminal opens quickly. Node.js is never compiled: if the finished package cannot be downloaded, `nvm install` fails, and you try again later |
| `prettier`, `markdownlint-cli2`, `@kayvan/markdown-tree-parser` | Format web files, check Markdown, split long Markdown files | From npm. The last one brings the command `md-tree` |
| `pyright`, `typescript-language-server`, `typescript` | Language servers for the agents | `typescript` stays on version 6, because the server does not work with 7 |
| `uv` | Python packages, environments and versions | Replaces `pip`, `venv` and `pyenv` in daily use |
| `ruff` | Checks and formats Python | A `uv` tool, so that editors find it |
| `pytest` | Runs Python tests outside of a project | A `uv` tool with an environment of its own, so it does not find the packages of a project. There, `uv run pytest` runs the one of the project |
| `nbdime`, `nbstripout` | Readable diffs of notebooks, commits without their outputs | `nbstripout` does nothing until you turn it on in a repository |
| .NET SDK, `csharp-ls` | Language server for C# | One SDK, the newest, straight from Microsoft, because the server needs it. When a new major version comes out, the older one stays, because a project may need it. `update-all` updates it too, as long as Microsoft supports it, and then names it with the command that deletes it. Only the latest SDK of each major version is kept, so a project that pins one in `global.json` needs `"rollForward": "latestFeature"` there. That needs an installed SDK of the same major version: if there is none, build the project in its container. A project that only targets an older version, without a `global.json`, builds here. Usage data is turned off |
| `build-essential`, `pkg-config`, `cmake`, `python3-venv`, and the libraries `lib*` | Build and run other tools | From apt |

## AI agents

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Claude Code | Coding agent | Asks before it uses `docker`, which gives the rights of root. Its sandbox is off, because logins do not work in it, see [the guide](setup.md#what-the-agents-may-do). Makes no [notes by itself](#no-automatic-memory). [Its status line](../linux/_shared/config/claude/statusline-command.sh) shows the model with its effort, the version, how much of the context is left and how much of the weekly limit is used, and in a repository the worktree, the branch, and how many files are changed and commits not pushed. One of your own stays. Its plugins are in the next table |
| Codex | Coding agent | From the installer of OpenAI, so that it needs no Node.js and starts whichever version a terminal has selected. Asks before it uses `docker`, has no sandbox and makes no notes by itself, for the same reasons as Claude Code; otherwise defaults |
| OpenCode (`opencode-ai`) | Coding agent | Defaults. Without `opencode-ai` in the list, nothing is set up for it |
| Orca ADE | Several agents side by side, each in its own copy of the project | Its skills are installed for all agents: `orca-cli` lets them use its terminals and copies, `orchestration` hand work to each other, and `orca-computer-use` operate windows |
| `find-skills` | Lets the agents find and install more skills | |
| `bubblewrap` | Makes the read-only sandbox in which `codex-debate` starts Codex | On Ubuntu, its own AppArmor profile for `bwrap` is enough for that |

The plugins of Claude Code are the official ones, except for `codex-debate`. They keep their defaults:

| Plugin | What for |
|--------|----------|
| `csharp-lsp`, `pyright-lsp`, `typescript-lsp` | Let Claude use the language servers: definitions, references and errors instead of searching for text |
| `feature-dev`, `code-simplifier`, `security-guidance` | Plan and build a feature, simplify code, warn about risky patterns |
| `commit-commands` | Commits and pull requests with one command |
| `frontend-design`, `playground` | Design web pages, and try things out in a page of their own |
| `context7` | Current documentation of libraries |
| `claude-code-setup`, `hookify`, `skill-creator` | Suggest settings for a project, write hooks and skills |
| `codex-debate` | Has Claude and Codex discuss a question. `/review-setup` in this repository needs it |

### No automatic memory

Claude Code would write notes about your projects by itself and read them in later sessions. That is turned off with `"autoMemoryEnabled": false` in `~/.claude/settings.json`, and for Codex, where it is off by default, with `memories = false` under `[features]` in `~/.codex/config.toml`. What an agent should know about a project belongs into its `CLAUDE.md` or `AGENTS.md`, where you can see it. A value you have set yourself stays.

Notes that are there already are not deleted: those of Claude Code are in `~/.claude/projects/<project>/memory/`, those of Codex in `~/.codex/memories/`.

## Git, cloud and databases

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Git | Version control | See the next table |
| `delta` (`git-delta`) | Shows diffs | Line numbers that link to the file, and `n` and `N` jump between files |
| `lazygit` | Git in the terminal | Shows diffs with `delta` as well, which it does not take from the Git settings; the character `\|` switches to its own display. See [`config.yml`](../linux/_shared/config/lazygit/config.yml) |
| `git-absorb`, `git-lfs` | Put small corrections into the right commit, store large files | LFS is registered, or a clone would have placeholders instead of the files |
| `pre-commit`, `gitleaks`, `shellcheck`, `shfmt` | Checks before a commit: secrets and shell scripts | Set up per repository |
| `openssh-client`, `gcr4` | SSH, and the agent of GNOME for its keys | The agent keeps the passphrases in the GNOME keyring, so that you enter each of them once. `setup-ssh.sh` sets up the keys you copy into `~/.ssh`, and tells SSH which one is for GitHub and which for Azure DevOps, which refuses the repository when it is offered the wrong one first. The keys of the two servers come from [GitHub](https://api.github.com/meta) and [Microsoft](https://learn.microsoft.com/en-us/azure/devops/repos/git/use-ssh-keys-to-authenticate) |
| GitHub CLI, Azure CLI | Work with GitHub and Azure | From their own package sources. The logins are optional. `az` has completions for Bash only, which [`zsh.zsh`](../linux/_shared/config/shell/zsh.zsh) makes work in Zsh, so `Tab` completes its commands and options. That takes a moment, because `az` itself answers |
| [AWS CLI](https://github.com/aws/aws-cli) (`aws`), [OVHcloud CLI](https://github.com/ovh/ovhcloud-cli) (`ovhcloud`), [Runpod CLI](https://github.com/runpod/runpodctl) (`runpodctl`) | Work with AWS, OVHcloud and Runpod | Only installed: the setup neither configures them nor logs in. The AWS CLI comes from the installer of AWS, because the packages of Ubuntu and Debian are too old for new services. It takes about 300 MB, and twice that after an update, because the version before is kept for commands that are still running. The two others come from GitHub and are optional |
| `azure-devops` | Extension of the Azure CLI for pull requests in Azure DevOps (`az repos pr`) | Installed right away, because the Azure CLI would ask at the first command, which an agent cannot answer. It uses the login of `az login`, so you need no personal access token; [guest users may need one](https://learn.microsoft.com/en-us/azure/devops/cli/log-in-via-pat). The Azure CLI keeps that login in `~/.azure`, [unencrypted on Linux](https://learn.microsoft.com/en-us/cli/azure/msal-based-azure-cli). The extension takes the organization, project and repository from `origin` |
| `psql` (`postgresql-client`), `pgcli`, `sqlcmd`, `sqlite3` | PostgreSQL, SQL Server and SQLite | Neovim's database browser uses all but `pgcli` |

| Git setting | Reason |
|-------------|--------|
| `pull.rebase`, `rebase.autoStash` | No merge commits from a pull, and it works with uncommitted changes |
| `push.autoSetupRemote` | The first push of a branch needs no extra option |
| `push.useForceIfIncludes` | `--force-with-lease` also protects you when an editor fetches in the background |
| `rebase.autoSquash`, `rebase.updateRefs` | `fixup!` commits are merged in, stacked branches move along |
| `rerere.enabled` | A conflict you have solved once is solved the same way again |
| `merge.conflictstyle` `zdiff3` | A conflict also shows the original text |
| `diff.algorithm` `histogram`, `diff.colorMoved`, `diff.renames` | More readable diffs; moved and copied code is recognised |
| `fetch.prune`, `branch.sort`, `tag.sort` | Deleted remote branches disappear, the newest branches come first, and so does the highest version in `git tag` |
| `commit.verbose`, `help.autocorrect` `prompt` | Shows the diff while you write the message, asks when a command is mistyped |
| `init.defaultBranch` `main`, `core.editor` `nvim`, `log.date` `iso`, `column.ui` | Conventions of this setup |

## Desktop

| What | Settings and reasons |
|------|----------------------|
| Language | English interface, so that error messages can be searched for, with German formats and a German keyboard. `locales` brings both |
| Google Chrome | Default browser, because the logins of the tools open it. Firefox stays unless you ask for its removal |
| GIMP (`gimp`), Extension Manager (`gnome-shell-extension-manager`), GNOME Tweaks (`gnome-tweaks`) | Images, extensions, more settings |
| `gnome-shell-extensions` | More extensions of GNOME, all of them off until you turn one on |
| Caffeine (`caffeine`) | Extension that keeps the screen on when you want. It remembers its state after a restart, and has a command to switch it |
| Tiling Shell (`tilingshell`) | Extension that arranges windows in areas. There are six layouts with narrow gaps; the first, with a wide area in the middle, is selected |
| Look | Dark style with green accents, the theme Yaru, a wallpaper of the system, a dock at the bottom that hides behind windows and holds the installed programs |
| Behaviour | `Alt+Tab` switches windows instead of applications, and `Ctrl+Super` with the left or right arrow switches workspaces, which leaves `Ctrl+Alt` and the arrows to the JetBrains IDEs. No locking or sleep by itself, since the host does that for a virtual machine. Reminders to take a break are prepared, but off; turn them on in the GNOME settings under Wellbeing. Location, recent files and problem reports are off, and notifications do not show on the lock screen. The night light, if you turn it on, goes by fixed times, since the location is off. A touchpad scrolls with two fingers |
| Calendar and file dialogs | Weeks start on Monday and have their numbers. Folders come before files |
| Terminal Ptyxis, only on Ubuntu | **Its profiles are replaced by a single one** with the colours Horizon, as in Alacritty. |
| Text editor | Line numbers, an overview map, a line at the right margin, the current line highlighted, the colours Cobalt, four spaces instead of a tab. No spell check and no line wrapping |
| Calculator | Starts in the advanced mode |
| Desktop icons | Large, sorted by name and starting at the top left, as on Windows; Ubuntu would start at the bottom right. No icons for the home folder, the trash and drives, which the file manager shows |
| VMware guest tools | Adapt the resolution and share the clipboard. On a PC with Ubuntu, `ubuntu-drivers-common` finds the recommended drivers, and they are installed instead. Debian has the drivers in its kernel, except for those of NVIDIA, which [you install yourself](https://wiki.debian.org/NvidiaGraphicsDrivers) |
| `dconf-cli`, `desktop-file-utils`, `fontconfig`, `mesa-utils` | Load the GNOME settings, register Alacritty as a program and the fonts, show whether graphics are accelerated (`glxinfo -B`) |

### What Debian gets to match Ubuntu

Ubuntu changes GNOME in many places. On Debian, the setup does the same, so that both look alike and have the same shortcuts:

| What | Settings and reasons |
|------|----------------------|
| `gnome-shell-extension-dashtodock` | The dock. The one of Ubuntu is made from it and has the same settings |
| `gnome-shell-extension-desktop-icons-ng`, `gnome-shell-extension-appindicator` | Icons on the desktop, and those of programs such as JetBrains Toolbox in the top bar |
| `yaru-theme-gtk`, `yaru-theme-icon`, `yaru-theme-sound` | Windows, icons, the mouse pointer and the sounds as in Ubuntu |
| `yaru-theme-gnome-shell`, `gnome-shell-extension-user-theme` | The same for the top bar and its menus. The extension is what lets GNOME use the theme there |
| Ubuntu Sans (`UbuntuSans`), Ubuntu Sans Mono (`UbuntuSansMono`) | The fonts of the desktop. Debian has no package for them, so they come from Canonical on GitHub, in the version of Ubuntu 26.04 |
| `gnome-backgrounds` | The wallpaper Amber, in a light and a dark version |
| `xdg-terminal-exec` | Starts the default terminal |
| `python3-nautilus` | Runs [`open-terminal.py`](../linux/debian/13-trixie-dev/config/nautilus/open-terminal.py), with which "Open in Terminal" in the file manager opens Alacritty. The entry that opens GNOME Terminal is removed (`nautilus-extension-gnome-terminal`); GNOME Terminal itself stays |
| `systemd-oomd` | Ends a program that uses up the memory, before the whole system stops responding |
| Shortcuts | `Ctrl+Alt+T` opens Alacritty, `Super+D` shows the desktop, and the shortcuts for workspaces also work on the number pad. `Alt+F1` is free |
| Behaviour | Windows have buttons to minimize and maximize, the power button asks, "Log Out" is always in the menu, the corner at the top left does nothing, and the middle mouse button does not paste |

These stay different: `Super` with the number pad, which arranges windows only on Ubuntu, because its Tiling Assistant would get in the way of Tiling Shell; snaps, which Debian does not need; and automatic security updates, which Ubuntu brings along. On Debian, `update-all` does them.

## Where the downloads are checked

Packages from apt are signed, and the snaps of Ubuntu too. The scripts compare the keys of the package sources they add with known fingerprints, each time they install or update something. Two programs look after a source and its key themselves, and nobody compares these keys: Chrome, which replaces the source of the setup with its own when it is installed, and Orca, whose package brings one.

These downloads are checked as well, and not installed if the check fails or is not possible:

| What | Check |
|------|-------|
| Tools and fonts from GitHub, Neovim, Orca | SHA-256 from GitHub or the project |
| The fonts of the desktop on Debian | SHA-256 in `packages.sh`. Canonical names none, so the files were compared with those in the signed package of Ubuntu |
| `uv` and Codex, also when they are updated | SHA-256 of their installers from GitHub; the installer then compares the program |
| .NET SDK, JetBrains Toolbox, `rustup`, the Rust toolchain for Alacritty | Checksum of the publisher |
| AWS CLI | Signature of AWS, with the key in [`config/keys/`](../linux/_shared/config/keys/aws-cli.asc) |
| `nvm`, Alacritty | Signature of the maintainers. The libraries Alacritty is built with have their checksums in its source code |
| Claude Code, herdr, Node.js | Their installers, or `nvm`, compare a checksum. For Claude Code, nobody compares the signature that Anthropic publishes for its list of checksums |
| Packages from npm, the `uv` tools | npm and `uv` compare them with the checksum in the registry |
| The extension of the Azure CLI | The Azure CLI compares it with the SHA-256 in the list of Microsoft |
| `csharp-ls` | Signature of NuGet, with `dotnet nuget verify`, because `dotnet tool` would install a changed package |
| Docker images | Docker compares the content with the checksum the registry names |

For the rest, nobody compares anything. It comes over an encrypted connection from its publisher:

- the installer scripts of Oh My Zsh, Claude Code and herdr, and the GNOME extensions;
- what is cloned with Git without a signature: the Zsh plugins, the themes, the LazyVim starter, the Neovim plugins and what they download themselves, such as the program for the Markdown preview;
- the parsers of Neovim, which are compiled here from their source code;
- the tools Mason installs in Neovim, except for those from npm and PyPI;
- the agent skills and the plugins of Claude Code, which are text and scripts from GitHub;
- the tldr pages. Their checksums are published, but the pages are only shown and never run.
