# Active Context

Current work focus, recent changes, and next steps. This file changes most often — update it after each work session. Informed by [product-context.md](product-context.md), [system-patterns.md](system-patterns.md) and [tech-context.md](tech-context.md).

## Current Focus (as of 2026-12-28)

Branch `octanevz/ubuntu`. Fitting the Ubuntu setup to development in containers, then the first complete run in a new VM.

## Recent Changes

- **`check-setup`** (2026-12-29): starts every tool, checks shell, Docker, Neovim, Git, agents, sandboxes and settings, and names the script that solves each problem. Changes nothing.
- **Sandbox of Claude Code** (2026-12-29): `setup-agents.sh` turns it on and checks that `bubblewrap` works. Docker stays outside of it and asks each time.
- **`nbstripout` and `grype`** (2026-12-29): the first is installed and turned on per repository. The second runs from its image, see the cheatsheet, because its database takes 4 GB.
- **Log files** (2026-12-29): the long scripts record each run in `~/.local/state/dev-workstation/logs/`.
- **Docker commands of the scripts always act on this machine** (2026-12-29): `use_local_docker` in `common.sh`, whatever context is active.
- **`fzf-tab`** (2026-12-29): Tab completion opens in `fzf`; `update-all` pulls it with the other Zsh plugins.
- **New small tools** (2026-12-29): `pgcli`, `xh`; man pages open in `bat`.
- **Chrome is the default browser** (2026-12-29), set by `setup-06-configs.sh`.
- **Downloads are checked** (2026-12-29): `github_download` in `common.sh` compares the files from GitHub releases with their published SHA-256 digest.
- **More inotify instances** (2026-12-29): 1024 instead of 128 per user ID, which containers share with the VM.
- **More Git defaults** (2026-12-29): `rebase.autoSquash`, `rebase.updateRefs`, `commit.verbose` and `push.useForceIfIncludes`.
- **New shells load nvm only when it is used** (2026-12-29): the default Node.js is on `PATH` directly, and a shell started in 0.02 s instead of 0.15 s in the test. `setup-01-devtools.sh --force` replaces the old lines in `.zshrc`.
- **Dev Containers CLI** (2026-12-29): `devcontainer up` and `devcontainer exec` for the terminal and the agents, installed with the other npm packages.
- **`update-all` says what is left to do** (2026-12-29): a reboot, or a newer Neovim or Alacritty.
- **The locale check works** (2026-12-29): `setup-00-packages.sh` now names a missing locale; the old check always passed.
- **Your own npm `allow-scripts` list is kept** (2026-12-29): `allow_npm_scripts` only adds OpenCode to it.
- **One function for the GitHub tools** (2026-12-29): `install_github_tool` in `common.sh` replaces the copied code for seven tools.
- **nvm always loads from `.zshrc`** (2026-12-29): its installer picked `.bashrc` when `setup-01-devtools.sh` ran before the reboot.
- **Aliases follow a moved clone** (2026-12-29): `setup-01-devtools.sh --force` and `update-all.sh`, started from the new folder, correct aliases whose script is gone.
- **Global npm packages survive `setup-01-devtools.sh --force`** (2026-12-29): it now shares `install_node` in `common.sh` with `update-all`, which carries them over before a new Node.js becomes the default.
- **`tldr` works** (2026-12-29): setup downloads its pages, `update-all` renews them.
- **Safe .NET updates** (2026-12-29): `install_dotnet` installs into a folder of its own, checks that the SDK starts, then moves it in. Older versions are only pruned after that.
- **lazygit shows diffs with delta** (2026-12-29): `config/lazygit/config.yml`, deployed by `setup-06-configs.sh`. The setting is `diffRenderers`; older lazygit versions had other names for it.
- **LazyVim completes only with all plugins** (2026-12-29): otherwise `setup-04-lazyvim.sh` stays unrecorded, and the next plain run continues there. The file `.setup-04-unfinished` in the configuration tells it apart from one of your own. Missing Mason tools do not hold it up; `update-all` installs them. With `--force`, the old configuration is moved aside only when the new one is ready.
- **`update-all` carries on** (2026-12-29): every step runs in its own subshell through `run_step`; a failure ends only that step. `update-sys` refreshes the snaps even when the upgrade fails.
- **Orca skills from Orca** (2026-12-29): `orca-ide skills install` instead of the skills CLI, whose copies Orca does not update; only `find-skills` still comes through npx.
- **No login needed for `setup-agents.sh`** (2026-12-29): plugins, skills and integrations install without an account; a missing login is only pointed out at the end.
- **Honest updates** (2026-12-29): `update-all` lists what failed and exits with 1; every `apt update` fails when a package source cannot be reached.
- **herdr instead of tmux** (2026-12-29): tmux and its plugins are gone; `setup-agents.sh` installs the herdr integrations, which reopen agent conversations after a restart.
- **`clean-tmp`** (2026-12-28): new script and alias that frees disk space; asks about the Docker build cache.
- **VM without heavy toolchains** (2026-12-27): only the latest .NET SDK, no Rust or blockchain tools. Neovim keeps highlighting and crate versions for Rust, and turns the rest on where `rust-analyzer` exists.
- **Cheatsheet** (2026-12-27): Blockchain tab (key `0`) and two Rust groups, for use in containers.
- **Memory bank** (2026-12-27): created, together with `CLAUDE.md`.
- **Docs and languages** (2026-12-27): guides split by system, VM guide with screenshots, Azure CLI, optional logins, Neovim language support.
- **Refresh after three months** (2026-12-25): Node.js 26, all tools current, `update-all` covers everything, Docker images only when wanted.

## Next Steps

1. Complete run in a new VM. After cloning, switch to the branch: `git switch octanevz/ubuntu`.
2. Fix what it shows, then open a pull request to `main`.
3. Debian.

## Open Decisions

- How Debian and Ubuntu share their scripts.
- Which side leads on versions, the VM or the images. This belongs to the image project but may change `common.sh` and `config/` here.
