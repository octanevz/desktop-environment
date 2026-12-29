# Progress

What works, what's left, current status, and how decisions have evolved. Informed by [active-context.md](active-context.md).

## What Works

- **Ubuntu 26.04:** all setup and update scripts, tested section by section in containers. The complete run in a new VM is still to be done.
- **Neovim:** language servers, linters and formatters for all languages in use; debugging and tests for Python and C#.
- **Health check:** `check-setup` says what does not work and which script solves it.
- **Documentation:** overview, VM guide with screenshots, one guide per system, updating, cheatsheet.
- **Debian 13:** the original scripts, unchanged since the work on Ubuntu began.

## What's Left

1. A complete run of the Ubuntu setup in a new VM, with real logins.
2. Merging the work branch into `main`.
3. Debian: bring it up to date. Suggested is one shared set of scripts with a few checks for the system. The Debian scripts are not formatted yet and have open `shellcheck` findings.

## Current Status

The Ubuntu setup is feature-complete and waits for its first complete run in a VM.

## Known Issues

- Neovim itself is not part of `update-all`: `setup-01-devtools.sh --force` updates it.
- A Python language server on the VM does not see libraries that exist only in an image; see [suggestions-dev-containers.md](suggestions-dev-containers.md).

## History

Newest first; newer entries are in [active-context.md](active-context.md#recent-changes).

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

## Evolution of Decisions

- **Debian** was to be dropped after the move to Ubuntu. Since 2026-12-27 both stay; the work on Debian is postponed until the Ubuntu setup is complete.
- **Rust, Solana and Ethereum tools** were added to the VM and taken out again on the same day (2026-12-27), before they were committed: they need several gigabytes, and development happens in containers. The findings went into the suggestions.
- **.NET:** the latest LTS and the latest SDK were installed side by side. Since 2026-12-27 only the latest is, for the language server.
- **Documentation:** one long README became a short overview with separate guides.
