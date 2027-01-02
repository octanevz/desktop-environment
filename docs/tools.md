# Tools, settings and reasons

What the setup installs, how it is configured and why. Back to the [overview](../README.md).

The lists are in [`lists.sh`](../linux/_shared/lists.sh), the settings in [`config/`](../linux/_shared/config/). The comments there and in the scripts go into more detail. What `lists.sh` calls optional can be removed before the setup, see [the guide](setup.md#choose-what-gets-installed). For shortcuts and commands, open [`cheatsheet.html`](../cheatsheet.html) in a browser. The names of the tools link to their projects, on GitHub where they are there.

Where a tool comes from depends on how fast it changes: from Ubuntu or Debian if the version there is good enough, otherwise from the publisher. So the tools from apt are a little older on Debian; the others are the same.

## Shell

Zsh is the shell to work in. Bash only runs scripts: it gets the same `PATH` and variables, but no aliases, shortcuts or history. The settings are in [`config/shell/`](../linux/_shared/config/shell/); put your own at the end of `~/.zshrc`.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| [`zsh`](https://github.com/zsh-users/zsh), [Oh My Zsh](https://github.com/ohmyzsh/ohmyzsh) | The shell | Its question about updates is off, because `update-all` does them |
| [`zsh-autosuggestions`](https://github.com/zsh-users/zsh-autosuggestions), [`zsh-syntax-highlighting`](https://github.com/zsh-users/zsh-syntax-highlighting) | Suggestions from the history, colors while typing | Defaults |
| [`fzf-tab`](https://github.com/Aloxaf/fzf-tab) | Tab completion in `fzf` | Shows the content of a directory when completing `cd` and `z` |
| [`atuin`](https://github.com/atuinsh/atuin) | History search on `Ctrl+R` | One database for all terminals, so parallel ones do not overwrite each other's history. It leaves out some commands with passwords, see [below](#secrets-on-the-command-line). The arrow key stays the plain "previous command". Nothing is sent anywhere |
| [`fzf`](https://github.com/junegunn/fzf) | Fuzzy search: `Ctrl+T` for files, `Alt+C` for directories | Searches with `fd`, so ignored files stay out; previews with `bat` and `eza` |
| [`zoxide`](https://github.com/ajeetdsouza/zoxide) | `z name` jumps to a directory, `zi` asks | `cd` is unchanged |
| [`command-not-found`](https://salsa.debian.org/jak/command-not-found) | Says which package has a command that is missing | Its index makes the package lists of apt larger, on Debian by about 50 MB |
| [`direnv`](https://github.com/direnv/direnv) | Variables per project from `.envrc` | Does nothing until you allow a file with `direnv allow` |
| [`eza`](https://github.com/eza-community/eza) | Replaces `ls` in the aliases `l`, `lf` (files) and `ld` (directories) | Icons, clickable names and ISO dates |
| [`bat`](https://github.com/sharkdp/bat) | Shows files with colors | Also for man pages. Not an alias for `cat`, which would behave differently in scripts |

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
| [Alacritty](https://github.com/alacritty/alacritty) | Default terminal, fast and configured in one file | Built from source in a container, because there is no binary for Linux and the packaged version is older. No title bar, which saves space; move it with `Super` and the mouse. Selecting copies. The bell flashes instead of making a sound, the cursor is hollow while another window is active, and changes to [`alacritty.toml`](../linux/_shared/config/alacritty/alacritty.toml) apply at once. The theme is Horizon Dark, from a clone of the Alacritty themes, so another one only takes a different name |
| [MesloLGM Nerd Font Mono](https://github.com/ryanoasis/nerd-fonts) (`MesloLGMNerdFontMono`) | Font of the terminal | Has the icons that `eza`, Neovim and lazygit show |
| [Nerd Font symbols](https://github.com/ryanoasis/nerd-fonts) (`SymbolsNerdFont`), [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono) (`fonts-jetbrains-mono`) | Fonts for the editors | The symbols add the icons to any other font |
| [herdr](https://github.com/herdrdev/herdr) | Several terminals in one window, made for AI agents | The only terminal multiplexer here; it reopens the conversations of the agents after a restart. Prefix `Ctrl+Space`: Zsh sets a mark with it and Neovim selects by syntax, both rarely needed. Pressed twice, the keys go to the program inside. Movement with `h`, `j`, `k`, `l` as in Vim, a file picker on `Ctrl+F`. `r` loads the configuration again and `R` resizes panes, the other way round than in herdr itself. It uses the colors of the terminal, puts agents that wait for you first, names them on their borders and makes no sound. See [`config.toml`](../linux/_shared/config/herdr/config.toml) |

## Command line tools

| Tool | What for |
|------|----------|
| [`rg`](https://github.com/BurntSushi/ripgrep) (`ripgrep`), [`fd`](https://github.com/sharkdp/fd) (`fd-find`) | Search in files, and for files. Fast, and they respect `.gitignore` |
| [`ast-grep`](https://github.com/ast-grep/ast-grep) | Searches and changes code by its structure, such as every call of a function with two arguments. Without its short form `sg`, because the system has another command with that name |
| [`jq`](https://github.com/jqlang/jq), [`yq`](https://github.com/mikefarah/yq) | Read and change JSON and YAML. This is the Go version of `yq`, which most instructions mean |
| [`xh`](https://github.com/ducaale/xh), [`curl`](https://github.com/curl/curl), [`wget`](https://www.gnu.org/software/wget/) | Web requests and downloads |
| [`btop`](https://github.com/aristocratos/btop), [`ncdu`](https://dev.yorhel.nl/ncdu), [`duf`](https://github.com/muesli/duf), [`lsof`](https://github.com/lsof-org/lsof) | Processes, disk use, free space, open files and ports. On a PC also [`nvtop`](https://github.com/Syllo/nvtop) for the graphics card |
| [`tldr`](https://github.com/tealdeer-rs/tealdeer) (`tealdeer`), [`glow`](https://github.com/charmbracelet/glow) | Short examples for commands, Markdown in the terminal |
| [`just`](https://github.com/casey/just), [`entr`](https://github.com/eradman/entr), [`hyperfine`](https://github.com/sharkdp/hyperfine) | Run project commands, run something when files change, compare running times |
| [`tree`](https://gitlab.com/OldManProgrammer/unix-tree), [`rsync`](https://github.com/RsyncProject/rsync), [`fastfetch`](https://github.com/fastfetch-cli/fastfetch), [`nano`](https://www.nano-editor.org/) | Directory trees, copying, system overview, a simple editor |
| [`ffmpeg`](https://github.com/FFmpeg/FFmpeg), [`imagemagick`](https://github.com/ImageMagick/ImageMagick) | Convert videos, sound and images |
| [`wl-clipboard`](https://github.com/bugaevc/wl-clipboard), [`xclip`](https://github.com/astrand/xclip) | The clipboard for Neovim and scripts |
| [`git`](https://github.com/git/git), [`unzip`](https://infozip.sourceforge.net/UnZip.html), [`bzip2`](https://sourceware.org/bzip2/), [`gnupg`](https://gnupg.org/), [`ca-certificates`](https://salsa.debian.org/debian/ca-certificates), [`python3`](https://github.com/python/cpython) | What the setup itself needs: clones, archives, signatures and encrypted connections |
| [`lsb-release`](https://salsa.debian.org/gioele/lsb-release-minimal), [`uuid-runtime`](https://github.com/util-linux/util-linux) | Say which system this is, and make unique names; some installers and scripts expect them |

## Editors

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| [Neovim](https://github.com/neovim/neovim) with [LazyVim](https://github.com/LazyVim/LazyVim) | Default editor, also for Git | LazyVim defaults plus the extras below; language servers, linters, formatters, debuggers and the parsers for the highlighting are installed right away, so that none is missing without a network. CSV files are shown in columns. Spelling is US English. Git has more time for a slow connection |
| [`tree-sitter`](https://github.com/tree-sitter/tree-sitter), `build-essential` | Compile the grammars for Neovim | The packaged version of `tree-sitter` is too old for that |
| [Visual Studio Code](https://github.com/microsoft/vscode) | Development, Jupyter notebooks, Dev Containers | No settings: its own Settings Sync brings them, and the extensions. For notebooks, it needs the extensions **Python** and **Jupyter** |
| [JetBrains Toolbox](https://www.jetbrains.com/toolbox-app/) | Installs the JetBrains IDEs, and updates them by hand | None |

[The extras of LazyVim](https://www.lazyvim.org/extras), each with the tools it needs. All of them keep their defaults; what they leave open for these languages is in [`languages.lua`](../linux/_shared/config/nvim/languages.lua).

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
| `util.mini-hipatterns` | Shows color codes in their color |

For a project with SQL Server, put a file `.sqlfluff` into its folder. Without it, `sqlfluff` reads T-SQL such as `SELECT TOP 5 name` as PostgreSQL and reports mistakes that are none:

```ini
[sqlfluff]
dialect = tsql
```

## Containers

Projects are built, run and tested in containers. That keeps the machine small and projects apart.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| [Docker](https://github.com/moby/moby) with [Compose](https://github.com/docker/compose) and [Buildx](https://github.com/docker/buildx) | Containers | From Docker's own package source. The logs of a container are limited to about 100 MB, because the default lets them fill the disk. You can use it without `sudo`, which amounts to root rights. `docker login` stores passwords in the GNOME keyring, because Docker would otherwise write them almost readable into a file. `golang-docker-credential-helpers` and `gnome-keyring` do that. It needs a session on the desktop; elsewhere, as over SSH, Docker works without your logins |
| [`lazydocker`](https://github.com/jesseduffield/lazydocker), [`dive`](https://github.com/wagoodman/dive) | Manage containers, look into the layers of an image | Defaults |
| [`hadolint`](https://github.com/hadolint/hadolint) | Checks Dockerfiles | Neovim uses it as well |
| [Dev Containers CLI](https://github.com/devcontainers/cli) (`@devcontainers/cli`) | Starts the container of a project from the terminal | Uses the same `devcontainer.json` as Visual Studio Code |
| Images, optional | Ubuntu 26.04 or Debian 13, the same as the machine, [PostgreSQL](https://github.com/docker-library/postgres) 18, [Jupyter](https://github.com/jupyter/docker-stacks) with SciPy and with PyTorch | About 3 GB, so the scripts ask before they pull or update them |

Two limits for programs that watch files are raised: 1024 programs instead of 128, and 524,288 files and directories instead of 65,536, which a project with `node_modules` can exceed. Containers share them with the machine, and the errors rarely name the cause.

## Languages

Only what editors and agents need runs on the machine itself.

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| [Node.js LTS](https://github.com/nodejs/node) with [`nvm`](https://github.com/nvm-sh/nvm) | Runs OpenCode and the language servers | `nvm` is only loaded when it is used, so a new terminal opens quickly. Node.js is never compiled: if the finished package cannot be downloaded, `nvm install` fails, and you try again later |
| [`prettier`](https://github.com/prettier/prettier), [`markdownlint-cli2`](https://github.com/DavidAnson/markdownlint-cli2), [`@kayvan/markdown-tree-parser`](https://github.com/ksylvan/markdown-tree-parser) | Format web files, check Markdown, split long Markdown files | From npm. The last one brings the command `md-tree` |
| [`pyright`](https://github.com/microsoft/pyright), [`typescript-language-server`](https://github.com/typescript-language-server/typescript-language-server), [`typescript`](https://github.com/microsoft/TypeScript) | Language servers for the agents | `typescript` stays on version 6, because the server does not work with 7 |
| [`uv`](https://github.com/astral-sh/uv) | Python packages, environments and versions | Replaces `pip`, `venv` and `pyenv` in daily use |
| [`ruff`](https://github.com/astral-sh/ruff) | Checks and formats Python | A `uv` tool, so that editors find it |
| [`pytest`](https://github.com/pytest-dev/pytest) | Runs Python tests outside of a project | A `uv` tool with an environment of its own, so it does not find the packages of a project. There, `uv run pytest` runs the one of the project |
| [`nbdime`](https://github.com/jupyter/nbdime), [`nbstripout`](https://github.com/kynan/nbstripout) | Readable diffs of notebooks, commits without their outputs | `nbstripout` does nothing until you turn it on in a repository |
| [.NET SDK](https://github.com/dotnet/sdk), [`csharp-ls`](https://github.com/razzmatazz/csharp-language-server) | Language server for C# | One SDK, the newest, straight from Microsoft, because the server needs it. When a new major version comes out, the older one stays, because a project may need it. `update-all` updates it too, as long as Microsoft supports it, and then names it with the command that deletes it. Only the latest SDK of each major version is kept, so a project that pins one in `global.json` needs `"rollForward": "latestFeature"` there. That needs an installed SDK of the same major version: if there is none, build the project in its container. A project that only targets an older version, without a `global.json`, builds here. Usage data is turned off |
| `build-essential`, [`pkg-config`](https://github.com/pkgconf/pkgconf), [`cmake`](https://github.com/Kitware/CMake), `python3-venv`, and the libraries `lib*` | Build and run other tools | From apt |

## AI agents

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| [Claude Code](https://github.com/anthropics/claude-code) | Coding agent | Asks before it uses `docker`, which gives the rights of root. Its sandbox is off, because logins do not work in it, see [the guide](setup.md#what-the-agents-may-do). Makes no [notes by itself](#no-automatic-memory). [Its status line](../linux/_shared/config/claude/statusline-command.sh) shows the model with its effort, the version, how much of the context is left and how much of the weekly limit is used, and in a repository the worktree, the branch, and how many files are changed and commits not pushed. One of your own stays. Its plugins are in the next table |
| [Codex](https://github.com/openai/codex) | Coding agent | From the installer of OpenAI, so that it needs no Node.js and starts whichever version a terminal has selected. Asks before simple `docker` commands, [but not before all of them](setup.md#the-agents-and-docker). Has no sandbox and makes no notes by itself, for the same reasons as Claude Code; otherwise defaults |
| [OpenCode](https://github.com/anomalyco/opencode) (`opencode-ai`) | Coding agent | Defaults. Without `opencode-ai` in the list, nothing is set up for it |
| [Orca ADE](https://github.com/stablyai/orca) | Several agents side by side, each in its own copy of the project | Its skills are installed for all agents: `orca-cli` lets them use its terminals and copies, `orchestration` hand work to each other, and `orca-computer-use` operate windows |
| [`find-skills`](https://github.com/vercel-labs/skills) | Lets the agents find and install more skills | |
| [`bubblewrap`](https://github.com/containers/bubblewrap) | Makes the read-only sandbox in which [`codex-debate`](https://github.com/octanevz/codex-debate) starts Codex | On Ubuntu, its own AppArmor profile for `bwrap` is enough for that |

The plugins of Claude Code are [the official ones](https://github.com/anthropics/claude-plugins-official), except for [`codex-debate`](https://github.com/octanevz/codex-debate), which is my own. They keep their defaults:

| Plugin | What for |
|--------|----------|
| [`csharp-lsp`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/csharp-lsp), [`pyright-lsp`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/pyright-lsp), [`typescript-lsp`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/typescript-lsp) | Let Claude use the language servers: definitions, references and errors instead of searching for text |
| [`feature-dev`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/feature-dev), [`code-simplifier`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/code-simplifier), [`security-guidance`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/security-guidance) | Plan and build a feature, simplify code, warn about risky patterns |
| [`commit-commands`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/commit-commands) | Commits and pull requests with one command |
| [`frontend-design`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/frontend-design), [`playground`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/playground) | Design web pages, and try things out in a page of their own |
| [`context7`](https://github.com/upstash/context7) | Current documentation of libraries |
| [`claude-code-setup`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/claude-code-setup), [`hookify`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/hookify), [`skill-creator`](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/skill-creator) | Suggest settings for a project, write hooks and skills |
| [`codex-debate`](https://github.com/octanevz/codex-debate) | Has Claude and Codex discuss a question. `/review-setup` in this repository needs it |

### No automatic memory

Claude Code would write notes about your projects by itself and read them in later sessions. That is turned off with `"autoMemoryEnabled": false` in `~/.claude/settings.json`, and for Codex, where it is off by default, with `memories = false` under `[features]` in `~/.codex/config.toml`. What an agent should know about a project belongs into its `CLAUDE.md` or `AGENTS.md`, where you can see it. A value you have set yourself stays.

Notes that are there already are not deleted: those of Claude Code are in `~/.claude/projects/<project>/memory/`, those of Codex in `~/.codex/memories/`.

## Git, cloud and databases

| Tool | What for | Settings and reasons |
|------|----------|----------------------|
| [Git](https://github.com/git/git) | Version control | See the next table |
| [`delta`](https://github.com/dandavison/delta) (`git-delta`) | Shows diffs | Line numbers that link to the file, and `n` and `N` jump between files |
| [`lazygit`](https://github.com/jesseduffield/lazygit) | Git in the terminal | Shows diffs with `delta` as well, which it does not take from the Git settings; the character `\|` switches to its own display. See [`config.yml`](../linux/_shared/config/lazygit/config.yml) |
| [`git-absorb`](https://github.com/tummychow/git-absorb), [`git-lfs`](https://github.com/git-lfs/git-lfs) | Put small corrections into the right commit, store large files | LFS is registered, or a clone would have placeholders instead of the files |
| [`pre-commit`](https://github.com/pre-commit/pre-commit), [`gitleaks`](https://github.com/gitleaks/gitleaks), [`shellcheck`](https://github.com/koalaman/shellcheck), [`shfmt`](https://github.com/mvdan/sh) | Checks before a commit: secrets and shell scripts | Set up per repository |
| [`openssh-client`](https://github.com/openssh/openssh-portable), [`gcr4`](https://gitlab.gnome.org/GNOME/gcr) | SSH, and the agent of GNOME for its keys | The agent keeps the passphrases in the GNOME keyring, so that you enter each of them once. `setup-ssh.sh` sets up the keys you copy into `~/.ssh`, and tells SSH which one is for GitHub and which for Azure DevOps, which refuses the repository when it is offered the wrong one first. The keys of the two servers come from [GitHub](https://api.github.com/meta) and [Microsoft](https://learn.microsoft.com/en-us/azure/devops/repos/git/use-ssh-keys-to-authenticate) |
| [GitHub CLI](https://github.com/cli/cli), [Azure CLI](https://github.com/Azure/azure-cli) | Work with GitHub and Azure | From their own package sources. The logins are optional. `az` has completions for Bash only, which [`zsh.zsh`](../linux/_shared/config/shell/zsh.zsh) makes work in Zsh, so `Tab` completes its commands and options. That takes a moment, because `az` itself answers |
| [AWS CLI](https://github.com/aws/aws-cli) (`aws`), [OVHcloud CLI](https://github.com/ovh/ovhcloud-cli) (`ovhcloud`), [Runpod CLI](https://github.com/runpod/runpodctl) (`runpodctl`) | Work with AWS, OVHcloud and Runpod | Only installed: the setup neither configures them nor logs in. The AWS CLI comes from the installer of AWS, because the packages of Ubuntu and Debian are too old for new services. It takes about 300 MB, and twice that after an update, because the version before is kept for commands that are still running. The two others come from GitHub and are optional |
| [`azure-devops`](https://github.com/Azure/azure-devops-cli-extension) | Extension of the Azure CLI for pull requests in Azure DevOps (`az repos pr`) | Installed right away, because the Azure CLI would ask at the first command, which an agent cannot answer. It uses the login of `az login`, so you need no personal access token; [guest users may need one](https://learn.microsoft.com/en-us/azure/devops/cli/log-in-via-pat). The Azure CLI keeps that login in `~/.azure`, [unencrypted on Linux](https://learn.microsoft.com/en-us/cli/azure/msal-based-azure-cli). The extension takes the organization, project and repository from `origin` |
| [`psql`](https://github.com/postgres/postgres) (`postgresql-client`), [`pgcli`](https://github.com/dbcli/pgcli), [`sqlcmd`](https://github.com/microsoft/go-sqlcmd), [`sqlite3`](https://sqlite.org/) | PostgreSQL, SQL Server and SQLite | Neovim's database browser uses all but `pgcli` |

The settings of Git, with the values the setup sets. `git config --global --list` shows what is in place:

| Git setting | Value | Reason |
|-------------|-------|--------|
| `init.defaultBranch` | `main` | A new repository starts with this branch |
| `core.editor` | `nvim` | Neovim for commit messages |
| `pull.rebase` | `true` | No merge commits from a pull |
| `rebase.autoStash` | `true` | A pull also works with uncommitted changes |
| `push.autoSetupRemote` | `true` | The first push of a branch needs no extra option |
| `push.useForceIfIncludes` | `true` | `--force-with-lease` also protects you when an editor fetches in the background |
| `rebase.autoSquash` | `true` | `fixup!` commits are merged into the commit they belong to |
| `rebase.updateRefs` | `true` | Stacked branches move along with a rebase |
| `commit.verbose` | `true` | Shows the diff while you write the message |
| `fetch.prune` | `true` | Branches that were deleted on the remote disappear here too |
| `branch.sort` | `-committerdate` | The branches you worked on last come first |
| `tag.sort` | `-version:refname` | The highest version comes first in `git tag` |
| `rerere.enabled` | `true` | A conflict you have solved once is solved the same way again |
| `diff.algorithm` | `histogram` | More readable diffs |
| `diff.colorMoved` | `zebra` | Moved code has a color of its own |
| `diff.renames` | `copies` | Copied files are recognized, not only renamed ones |
| `merge.conflictstyle` | `zdiff3` | A conflict also shows the original text |
| `log.date` | `iso` | Dates such as `2026-12-31`, as `eza` shows them |
| `column.ui` | `auto` | Lists such as `git branch` use the width of the terminal |
| `help.autocorrect` | `prompt` | Asks when a command is mistyped, instead of only naming the right one |
| `core.pager` | `delta` | Shows all diffs with `delta` |
| `interactive.diffFilter` | `delta --color-only` | The same for `git add -p` |
| `delta.navigate` | `true` | `n` and `N` jump between files |
| `delta.line-numbers` | `true` | Shows line numbers |
| `delta.hyperlinks` | `true` | The line numbers link to the file |

## Desktop

| What | Settings and reasons |
|------|----------------------|
| Language | English interface, so that error messages can be searched for, with German formats and a German keyboard. `locales` brings both |
| [Google Chrome](https://www.google.com/chrome/) | Default browser, because the logins of the tools open it. Firefox stays unless you ask for its removal |
| [GIMP](https://gitlab.gnome.org/GNOME/gimp) (`gimp`), [Extension Manager](https://github.com/mjakeman/extension-manager) (`gnome-shell-extension-manager`), [GNOME Tweaks](https://gitlab.gnome.org/GNOME/gnome-tweaks) (`gnome-tweaks`) | Images, extensions, more settings |
| [`gnome-shell-extensions`](https://gitlab.gnome.org/GNOME/gnome-shell-extensions) | More extensions of GNOME, all of them off until you turn one on |
| [Caffeine](https://github.com/eonpatapon/gnome-shell-extension-caffeine) (`caffeine`) | Extension that keeps the screen on when you want. It remembers its state after a restart, and has a command to switch it |
| [Tiling Shell](https://github.com/domferr/tilingshell) (`tilingshell`) | Extension that arranges windows in areas. There are six layouts with narrow gaps; the first, with a wide area in the middle, is selected |
| Look | Dark style with green accents, the theme Yaru, a wallpaper of the system, a dock at the bottom that hides behind windows and holds the installed programs |
| Behavior | [Shortcuts as on Windows](#the-same-shortcuts-as-on-windows). No locking or sleep by itself, since the host does that for a virtual machine. Reminders to take a break are prepared, but off; turn them on in the GNOME settings under Wellbeing. Location, recent files and problem reports are off, and notifications do not show on the lock screen. The night light, if you turn it on, goes by fixed times, since the location is off. A touchpad scrolls with two fingers |
| Calendar and file dialogs | Weeks start on Monday and have their numbers. Folders come before files |
| Terminal [Ptyxis](https://gitlab.gnome.org/chergert/ptyxis), only on Ubuntu | **Its profiles are replaced by a single one** with the colors Horizon, as in Alacritty. |
| Text editor | Line numbers, an overview map, a line at the right margin, the current line highlighted, the colors Cobalt, four spaces instead of a tab. No spell check and no line wrapping |
| Calculator | Starts in the advanced mode |
| Desktop icons | Large, and starting at the top left, as on Windows; Ubuntu would start at the bottom right. They stay where you put them; the menu of the desktop, with a right click, sorts them by name. No icons for the home folder, the trash and drives, which the file manager shows |
| [VMware guest tools](https://github.com/vmware/open-vm-tools) | Adapt the resolution and share the clipboard. On a PC with Ubuntu, `ubuntu-drivers-common` finds the recommended drivers, and they are installed instead. Debian has the drivers in its kernel, except for those of NVIDIA, which [you install yourself](https://wiki.debian.org/NvidiaGraphicsDrivers) |
| [`dconf-cli`](https://gitlab.gnome.org/GNOME/dconf), [`desktop-file-utils`](https://gitlab.freedesktop.org/xdg/desktop-file-utils), [`fontconfig`](https://gitlab.freedesktop.org/fontconfig/fontconfig), [`mesa-utils`](https://gitlab.freedesktop.org/mesa/demos) | Load the GNOME settings, register Alacritty as a program and the fonts, show whether graphics are accelerated (`glxinfo -B`) |

### The same shortcuts as on Windows

**The shortcuts for windows and workspaces are those of Windows, on purpose.** Who works with both systems every day does not have to memorize two shortcuts for the same task:

| Task | Shortcut on both | Here it comes from |
|------|------------------|--------------------|
| Switch between windows | `Alt+Tab` | The setup. GNOME would switch between applications, which is on `Super+Tab` |
| Previous or next workspace, on Windows a virtual desktop | `Ctrl+Super+←`, `Ctrl+Super+→` | The setup. This also leaves `Ctrl+Alt` and the arrows to the JetBrains IDEs |
| Move a window to one side | `Super` and an arrow | Tiling Shell |
| Show the desktop | `Super+D` | Ubuntu; on Debian, the setup |
| Lock the screen | `Super+L` | GNOME |

`Super` is the Windows key. All shortcuts are in [`cheatsheet.html`](../cheatsheet.html).

### What Debian gets to match Ubuntu

Ubuntu changes GNOME in many places. On Debian, the setup does the same, so that both look alike and have the same shortcuts:

| What | Settings and reasons |
|------|----------------------|
| [`gnome-shell-extension-dashtodock`](https://github.com/ubuntu/dash-to-dock) | The dock. The one of Ubuntu is made from it and has the same settings |
| [`gnome-shell-extension-desktop-icons-ng`](https://gitlab.com/rastersoft/desktop-icons-ng), [`gnome-shell-extension-appindicator`](https://github.com/ubuntu/gnome-shell-extension-appindicator) | Icons on the desktop, and those of programs such as JetBrains Toolbox in the top bar |
| [`yaru-theme-gtk`](https://github.com/ubuntu/yaru), [`yaru-theme-icon`](https://github.com/ubuntu/yaru), [`yaru-theme-sound`](https://github.com/ubuntu/yaru) | Windows, icons, the mouse pointer and the sounds as in Ubuntu |
| [`yaru-theme-gnome-shell`](https://github.com/ubuntu/yaru), [`gnome-shell-extension-user-theme`](https://gitlab.gnome.org/GNOME/gnome-shell-extensions) | The same for the top bar and its menus. The extension is what lets GNOME use the theme there |
| [Ubuntu Sans](https://github.com/canonical/Ubuntu-Sans-fonts) (`UbuntuSans`), [Ubuntu Sans Mono](https://github.com/canonical/Ubuntu-Sans-Mono-fonts) (`UbuntuSansMono`) | The fonts of the desktop. Debian has no package for them, so they come from Canonical on GitHub, in the version of Ubuntu 26.04 |
| [`gnome-backgrounds`](https://gitlab.gnome.org/GNOME/gnome-backgrounds) | The wallpaper Amber, in a light and a dark version |
| [`xdg-terminal-exec`](https://github.com/Vladimir-csp/xdg-terminal-exec) | Starts the default terminal |
| [`python3-nautilus`](https://gitlab.gnome.org/GNOME/nautilus-python) | Runs [`open-terminal.py`](../linux/debian/13-trixie-dev/config/nautilus/open-terminal.py), with which "Open in Terminal" in the file manager opens Alacritty. The entry that opens GNOME Terminal is removed (`nautilus-extension-gnome-terminal`); GNOME Terminal itself stays |
| [`systemd-oomd`](https://github.com/systemd/systemd) | Ends a program that uses up the memory, before the whole system stops responding |

These are the settings for it, with their exact values. `dconf read` and the name of a setting shows what is in place. They are in [`gnome-release.ini`](../linux/debian/13-trixie-dev/config/dconf/gnome-release.ini):

| Setting | Value | What it does |
|---------|-------|--------------|
| `/org/gnome/desktop/background/picture-uri` | `'file:///usr/share/backgrounds/gnome/amber-l.jxl'` | The wallpaper, in its light version |
| `/org/gnome/desktop/background/picture-uri-dark` | `'file:///usr/share/backgrounds/gnome/amber-d.jxl'` | The wallpaper with the dark style, which is on |
| `/org/gnome/desktop/screensaver/picture-uri` | `'file:///usr/share/backgrounds/gnome/amber-l.jxl'` | The same picture for the lock screen |
| `/org/gnome/desktop/interface/cursor-theme` | `'Yaru'` | The mouse pointer |
| `/org/gnome/desktop/interface/document-font-name` | `'Sans 11'` | Font of documents |
| `/org/gnome/desktop/interface/enable-hot-corners` | `false` | The corner at the top left does nothing |
| `/org/gnome/desktop/interface/font-antialiasing` | `'rgba'` | Smoother text on flat screens |
| `/org/gnome/desktop/interface/font-name` | `'Ubuntu Sans 11'` | Font of the desktop |
| `/org/gnome/desktop/interface/gtk-enable-primary-paste` | `false` | The middle mouse button does not paste |
| `/org/gnome/desktop/interface/monospace-font-name` | `'Ubuntu Sans Mono 11'` | Font for code outside of the terminal |
| `/org/gnome/desktop/peripherals/touchpad/click-method` | `'default'` | The touchpad decides itself what a right click is |
| `/org/gnome/desktop/sound/input-feedback-sounds` | `true` | Sounds for clicks and keys |
| `/org/gnome/desktop/sound/theme-name` | `'Yaru'` | The sounds of Ubuntu |
| `/org/gnome/desktop/wm/keybindings/move-to-workspace-left` | `['<Super><Shift>Page_Up', '<Super><Shift>KP_Prior', '<Super><Shift><Alt>Left', '<Control><Shift><Alt>Left']` | Takes the window along to the previous workspace, also with the number pad |
| `/org/gnome/desktop/wm/keybindings/move-to-workspace-right` | `['<Super><Shift>Page_Down', '<Super><Shift>KP_Next', '<Super><Shift><Alt>Right', '<Control><Shift><Alt>Right']` | The same for the next workspace |
| `/org/gnome/desktop/wm/keybindings/panel-main-menu` | `@as []` | No shortcut, so that `Alt+F1` is free |
| `/org/gnome/desktop/wm/keybindings/show-desktop` | `['<Primary><Super>d', '<Primary><Alt>d', '<Super>d']` | Shows the desktop, with `Super+D` as on Windows |
| `/org/gnome/desktop/wm/preferences/action-middle-click-titlebar` | `'lower'` | The middle mouse button on a title bar puts the window behind the others |
| `/org/gnome/desktop/wm/preferences/button-layout` | `':minimize,maximize,close'` | Buttons to minimize and maximize, not only to close |
| `/org/gnome/desktop/wm/preferences/titlebar-font` | `'Ubuntu Sans Bold 11'` | Font of title bars |
| `/org/gnome/desktop/wm/preferences/titlebar-uses-system-font` | `false` | Uses the font above |
| `/org/gnome/nautilus/icon-view/default-zoom-level` | `'small'` | Smaller icons in the file manager |
| `/org/gnome/nautilus/preferences/open-folder-on-dnd-hover` | `false` | A folder does not open while you hold a file over it |
| `/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/terminal/binding` | `'<Primary><Alt>t'` | The shortcut for the terminal |
| `/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/terminal/command` | `'xdg-terminal-exec'` | What it starts: the default terminal, which is Alacritty |
| `/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/terminal/name` | `'Terminal'` | Its name in the GNOME settings |
| `/org/gnome/settings-daemon/plugins/power/power-button-action` | `'interactive'` | The power button asks, where GNOME would suspend |
| `/org/gnome/shell/always-show-log-out` | `true` | "Log Out" is always in the menu |
| `/org/gnome/shell/extensions/dash-to-dock/click-action` | `'focus-or-appspread'` | A click on a program with several windows shows them all |
| `/org/gnome/shell/extensions/dash-to-dock/custom-theme-shrink` | `true` | Less space around the icons |
| `/org/gnome/shell/extensions/dash-to-dock/disable-overview-on-startup` | `true` | The desktop shows after the login, not the overview |
| `/org/gnome/shell/extensions/dash-to-dock/icon-size-fixed` | `true` | The icons keep their size when there are many |
| `/org/gnome/shell/extensions/dash-to-dock/intellihide-mode` | `'ALL_WINDOWS'` | The dock hides behind every window, not only the active one |
| `/org/gnome/shell/extensions/dash-to-dock/middle-click-action` | `'launch'` | The middle mouse button opens a new window |
| `/org/gnome/shell/extensions/dash-to-dock/running-indicator-style` | `'DOTS'` | A dot for each open window |
| `/org/gnome/shell/extensions/dash-to-dock/scroll-action` | `'switch-workspace'` | The mouse wheel switches workspaces |
| `/org/gnome/shell/extensions/dash-to-dock/shift-click-action` | `'launch'` | `Shift` and a click open a new window |
| `/org/gnome/shell/extensions/dash-to-dock/shift-middle-click-action` | `'minimize'` | `Shift` and the middle mouse button minimize |
| `/org/gnome/shell/extensions/user-theme/name` | `'Yaru-olive-dark'` | The theme of the top bar and its menus |
| `/org/gtk/settings/file-chooser/sort-directories-first` | `true` | Folders before files, in the dialogs of older programs (GTK 3) |
| `/org/gtk/settings/file-chooser/startup-mode` | `'cwd'` | These dialogs open in the current folder |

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
