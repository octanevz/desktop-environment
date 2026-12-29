# Active Context

Current work focus, recent changes, and next steps. This file changes most often — update it after each work session. Informed by [product-context.md](product-context.md), [system-patterns.md](system-patterns.md) and [tech-context.md](tech-context.md).

## Current Focus (as of 2026-12-29)

Branch `octanevz/ubuntu`. The owner decides which findings of the review in `new-ideas.md` get built; the first ones are. Next is the first complete run in a new VM.

## Recent Changes

Older entries are in [progress.md](progress.md#history).

- **Setup scripts carry on after a failure** (2026-12-29): they list what is missing, exit with 1 and repeat it on the next plain run. No script waits for a lower number any more; `run-setup.sh` runs 02 to 06. The scripts also work when started from Bash.
- **`clean-tmp` spares what is in use** (2026-12-29): open files, and the directories of Chrome and Electron programs in `/tmp`.
- **`/review-setup`** (2026-12-29): a command for Claude Code. Claude and Codex review the Ubuntu scripts and the documentation blind, then debate until they agree. It only writes `new-ideas.md`, which is not committed; the owner decides what gets built.
- **`check-setup`** (2026-12-29): starts every tool, checks shell, Docker, Neovim, Git, agents, sandboxes and settings, and names the script that solves each problem. Changes nothing.
- **Sandbox of Claude Code** (2026-12-29): `setup-agents.sh` turns it on and checks that `bubblewrap` works. Docker stays outside of it and asks each time.
- **`nbstripout` and `grype`** (2026-12-29): the first is installed and turned on per repository. The second runs from its image, see the cheatsheet, because its database takes 4 GB.
- **Log files** (2026-12-29): the long scripts record each run in `~/.local/state/dev-workstation/logs/`.
- **Docker commands of the scripts always act on this machine** (2026-12-29): `use_local_docker` in `common.sh`, whatever context is active.
- **`fzf-tab`** (2026-12-29): Tab completion opens in `fzf`; `update-all` pulls it with the other Zsh plugins.
- **New small tools** (2026-12-29): `pgcli`, `xh`; man pages open in `bat`.
- **Chrome is the default browser** (2026-12-29), set by `setup-06-configs.sh`.

## Next Steps

1. Complete run in a new VM. The clone command in the guide names the branch. At the end, `check-setup` says what does not work.
2. Fix what it shows, then open a pull request to `main`. With it, take `--branch octanevz/ubuntu` and the sentence about it out of `docs/ubuntu.md`.
3. Debian.

## Open Decisions

- How Debian and Ubuntu share their scripts.
- Which side leads on versions, the VM or the images. This belongs to the image project but may change `common.sh` and `config/` here.
