# Active Context

Current work focus, recent changes, and next steps. This file changes most often — update it after each work session. Informed by [product-context.md](product-context.md), [system-patterns.md](system-patterns.md) and [tech-context.md](tech-context.md).

## Current Focus (as of 2026-12-29)

Branch `octanevz/ubuntu`. A review of all Ubuntu scripts is worked through: its findings are fixed and its ideas built. Next is the first complete run in a new VM.

## Recent Changes

Older entries are in [progress.md](progress.md#history).

- **`check-setup`** (2026-12-29): starts every tool, checks shell, Docker, Neovim, Git, agents, sandboxes and settings, and names the script that solves each problem. Changes nothing.
- **Sandbox of Claude Code** (2026-12-29): `setup-agents.sh` turns it on and checks that `bubblewrap` works. Docker stays outside of it and asks each time.
- **`nbstripout` and `grype`** (2026-12-29): the first is installed and turned on per repository. The second runs from its image, see the cheatsheet, because its database takes 4 GB.
- **Log files** (2026-12-29): the long scripts record each run in `~/.local/state/dev-workstation/logs/`.
- **Docker commands of the scripts always act on this machine** (2026-12-29): `use_local_docker` in `common.sh`, whatever context is active.
- **`fzf-tab`** (2026-12-29): Tab completion opens in `fzf`; `update-all` pulls it with the other Zsh plugins.
- **New small tools** (2026-12-29): `pgcli`, `xh`; man pages open in `bat`.
- **Chrome is the default browser** (2026-12-29), set by `setup-06-configs.sh`.

## Next Steps

1. Complete run in a new VM. After cloning, switch to the branch: `git switch octanevz/ubuntu`. At the end, `check-setup` says what does not work.
2. Fix what it shows, then open a pull request to `main`.
3. Debian.

## Open Decisions

- How Debian and Ubuntu share their scripts.
- Which side leads on versions, the VM or the images. This belongs to the image project but may change `common.sh` and `config/` here.
