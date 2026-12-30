# Tools, settings and reasons

What the Ubuntu setup installs, how it is configured and why. Back to the [overview](../README.md).

The lists are in [`lists.sh`](../linux/ubuntu/2604-dev/lists.sh), the settings in [`config/`](../linux/ubuntu/2604-dev/config/). The comments there and in the scripts go into more detail. For shortcuts and commands, open [`cheatsheet.html`](../cheatsheet.html) in a browser.

Where a tool comes from depends on how fast it changes: from Ubuntu if its version there is good enough, otherwise from the publisher.

## Shell

Zsh is the default shell. Bash gets the same `PATH`, aliases, history and shortcuts, in case you switch back for a while. Only Oh My Zsh and its plugins, `fzf-tab` among them, do not exist there. The settings are in [`config/shell/`](../linux/ubuntu/2604-dev/config/shell/); put your own at the end of `~/.zshrc` or `~/.bashrc`.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Zsh, Oh My Zsh | The shell | Its question about updates is off, because `update-all` does them |
| `zsh-autosuggestions`, `zsh-syntax-highlighting` | Suggestions from the history, colours while typing | Defaults |
| `fzf-tab` | Tab completion in `fzf` | Shows the content of a directory when completing `cd` and `z` |
| `ble.sh` | Suggestions and highlighting in Bash | Also needed so that `atuin` records commands there |
| `atuin` | History search on `Ctrl+R` | One database for all terminals, so parallel ones do not overwrite each other's history. Commands with passwords or tokens are not recorded. The arrow key stays the plain "previous command". Nothing is sent anywhere |
| `fzf` | Fuzzy search: `Ctrl+T` for files, `Alt+C` for directories | Searches with `fd`, so ignored files stay out; previews with `bat` and `eza` |
| `zoxide` | `z name` jumps to a directory, `zi` asks | `cd` is unchanged |
| `direnv` | Variables per project from `.envrc` | Does nothing until you allow a file with `direnv allow` |
| `eza` | Replaces `ls` in the aliases `l`, `lf` (files) and `ld` (directories) | Icons, clickable names and ISO dates |
| `bat` | Shows files with colours | Also for man pages. Not an alias for `cat`, which would behave differently in scripts |

## Terminal

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Alacritty | Default terminal, fast and configured in one file | Built from source in a container, because there is no binary for Linux and Ubuntu's version is older. No title bar, which saves space; move it with `Super` and the mouse. Selecting copies |
| MesloLGM Nerd Font Mono | Font of the terminal | Has the icons that `eza`, Neovim and lazygit show |
| Nerd Font symbols, JetBrains Mono | Fonts for the editors | The symbols add the icons to any other font |
| herdr | Several terminals in one window, made for AI agents | The only terminal multiplexer here; it reopens the conversations of the agents after a restart. Prefix `Ctrl+Space`, movement with `h`, `j`, `k`, `l` as in Vim, a file picker on `Ctrl+F` |

## Command line tools

| Tool | What for |
|------|----------|
| `rg`, `fd` | Search in files, and for files. Fast, and they respect `.gitignore` |
| `jq`, `yq` | Read and change JSON and YAML. This is the Go version of `yq`, which most instructions mean |
| `xh`, `curl`, `wget` | Web requests and downloads |
| `btop`, `ncdu`, `duf`, `lsof` | Processes, disk use, free space, open files and ports. On a PC also `nvtop` for the graphics card |
| `tldr`, `glow` | Short examples for commands, Markdown in the terminal |
| `just`, `entr`, `hyperfine` | Run project commands, run something when files change, compare running times |
| `tree`, `rsync`, `fastfetch`, `nano` | Directory trees, copying, system overview, a simple editor |
| `ffmpeg`, `imagemagick` | Convert videos, sound and images |
| `wl-clipboard`, `xclip` | The clipboard for Neovim and scripts |

## Editors

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Neovim with LazyVim | Default editor, also for Git | LazyVim defaults plus extras for the languages in use; language servers, linters, formatters and debuggers are installed right away. `languages.lua` uses `csharp-ls`, like Claude Code, and turns on the Rust tools only where `rust-analyzer` exists, as in a container. Spelling is US English. PostgreSQL is the default SQL dialect |
| `tree-sitter` | Compiles the grammars for Neovim | Ubuntu's version is too old for that |
| Visual Studio Code | Editor with a window, for notebooks and Dev Containers | No settings: its own Settings Sync brings them, and the extensions |
| JetBrains Toolbox | Installs and updates the JetBrains IDEs | None |

## Containers

Projects are built, run and tested in containers. That keeps the machine small and projects apart.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Docker with Compose and Buildx | Containers | From Docker's own package source. The logs of a container are limited to about 100 MB, because the default lets them fill the disk. You can use it without `sudo`, which amounts to root rights. `docker login` stores passwords in the GNOME keyring, because Docker would otherwise write them almost readable into a file. That needs a session on the desktop; elsewhere, as over SSH, Docker works without your logins |
| `lazydocker`, `dive` | Manage containers, look into the layers of an image | Defaults |
| `hadolint` | Checks Dockerfiles | Neovim uses it as well |
| Dev Containers CLI | Starts the container of a project from the terminal | Uses the same `devcontainer.json` as Visual Studio Code |
| Images, optional | Ubuntu 26.04, PostgreSQL 18, Jupyter with SciPy and with PyTorch | About 3 GB, so the scripts ask before they pull or update them |

Two limits for programs that watch files are raised: 1024 programs instead of 128, and 524,288 files and directories instead of 65,536, which a project with `node_modules` can exceed. Containers share them with the machine, and the errors rarely name the cause.

## Languages

Only what editors and agents need runs on the machine itself.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Node.js LTS with `nvm` | Runs Codex, OpenCode and the language servers | `nvm` is only loaded when it is used, so a new terminal opens quickly |
| `prettier`, `markdownlint-cli2`, `markdown-tree-parser` | Format web files, check Markdown, split long Markdown files | From npm |
| `pyright`, `typescript-language-server` | Language servers for the agents | TypeScript stays on version 6, because the server does not work with 7 |
| `uv` | Python packages, environments and versions | Replaces `pip`, `venv` and `pyenv` in daily use |
| `ruff` | Checks and formats Python | A `uv` tool, so that editors find it |
| `nbdime`, `nbstripout` | Readable diffs of notebooks, commits without their outputs | `nbstripout` does nothing until you turn it on in a repository |
| .NET SDK, `csharp-ls` | Language server for C# | Only the newest SDK, straight from Microsoft, because the server needs it. Usage data is turned off |
| `gcc`, `cmake`, Python, SSL, ICU | Build and run other tools | From Ubuntu |

## AI agents

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Claude Code | Coding agent | Its sandbox is on, see [the guide](ubuntu.md#the-sandbox-of-the-agents). 13 official plugins, among them language servers, code review and commits, and `codex-debate`, which lets Claude and Codex discuss a question |
| Codex, OpenCode | Two more agents | Defaults. Codex turns its sandbox on by itself |
| Orca ADE | Several agents side by side, each in its own copy of the project | Its skills are installed for all three agents |
| `find-skills` | Lets the agents find and install more skills | |
| `bubblewrap`, `socat` | Needed by the sandboxes | |

## Git, cloud and databases

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| Git | Version control | See the next table |
| `delta` | Shows diffs | Line numbers, and `n` and `N` jump between files |
| `lazygit` | Git in the terminal | Shows diffs with `delta` as well |
| `git-absorb`, `git-lfs` | Put small corrections into the right commit, store large files | LFS is registered, or a clone would have placeholders instead of the files |
| `pre-commit`, `gitleaks`, `shellcheck`, `shfmt` | Checks before a commit: secrets and shell scripts | Set up per repository |
| GitHub CLI, Azure CLI | Work with GitHub and Azure | From their own package sources. The logins are optional |
| `psql`, `pgcli`, `sqlcmd`, `sqlite3` | PostgreSQL, SQL Server and SQLite | Neovim's database browser uses all but `pgcli` |

| Git setting | Reason |
|-------------|--------|
| `pull.rebase`, `rebase.autoStash` | No merge commits from a pull, and it works with uncommitted changes |
| `push.autoSetupRemote` | The first push of a branch needs no extra option |
| `push.useForceIfIncludes` | `--force-with-lease` also protects you when an editor fetches in the background |
| `rebase.autoSquash`, `rebase.updateRefs` | `fixup!` commits are merged in, stacked branches move along |
| `rerere.enabled` | A conflict you have solved once is solved the same way again |
| `merge.conflictstyle` `zdiff3` | A conflict also shows the original text |
| `diff.algorithm` `histogram`, `diff.colorMoved`, `diff.renames` | More readable diffs; moved and copied code is recognised |
| `fetch.prune`, `branch.sort` | Deleted remote branches disappear, the newest branches come first |
| `commit.verbose`, `help.autocorrect` `prompt` | Shows the diff while you write the message, asks when a command is mistyped |
| `init.defaultBranch` `main`, `core.editor` `nvim`, `log.date` `iso`, `column.ui` | Conventions of this setup |

## Desktop

| What | Settings and reasons |
|------|----------------------|
| Language | English interface, so that error messages can be searched for, with German formats and a German keyboard |
| Google Chrome | Default browser, because the logins of the tools open it. Firefox stays unless you ask for its removal |
| GIMP, Extension Manager, GNOME Tweaks | Images, extensions, more settings |
| Caffeine | Extension that keeps the screen on when you want |
| Tiling Shell | Extension that arranges windows in areas; one layout with narrow gaps |
| Look | Dark style with green accents, a dock at the bottom that hides behind windows and holds the installed programs |
| Behaviour | `Alt+Tab` switches windows instead of applications. No locking or sleep by itself, since the host does that for a virtual machine. Break reminders are on. Location, recent files and problem reports are off |
| VMware guest tools | Adapt the resolution and share the clipboard. On a PC, the recommended drivers are installed instead |

## Where the downloads are checked

Packages from apt are signed. The scripts compare the keys of the additional package sources with known fingerprints. Everything else is checked before it is installed, and is not installed if the check fails or is not possible:

| What | Check |
|------|-------|
| Tools and fonts from GitHub, Neovim, Orca, the installer of `uv` | SHA-256 from GitHub or the project |
| .NET SDK, JetBrains Toolbox, `rustup` | Checksum of the publisher |
| `nvm`, Alacritty | Signature of the maintainers |
| Claude Code, herdr, `uv`, Node.js | Their installers do it |

For the installer scripts of Oh My Zsh, Claude Code and herdr, the GNOME extensions, and what is cloned with Git without a signature (Zsh plugins, themes, the LazyVim starter and the Neovim plugins), nothing is published to compare. They come over an encrypted connection from their publisher.
