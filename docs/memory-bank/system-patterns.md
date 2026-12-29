# System Patterns

Architecture, key decisions and conventions. Builds on [project-brief.md](project-brief.md).

## Structure

```text
README.md            overview, links to the guides
cheatsheet.html      shortcuts and commands, one self-contained page
docs/                guides; docs/memory-bank/ is this memory
linux/ubuntu/2604-dev/
  common.sh          shared functions, sourced by every script
  setup-00 … 08      numbered scripts, run in order
  run-setup.sh       runs 02 to 06, carries on when one fails
  setup-agents.sh    agent plugins, skills, herdr integrations, sandbox
  update-sys.sh      apt and snap
  update-all.sh      everything
  clean-tmp.sh       temporary files, download caches, Docker build cache
  check-setup.sh     read-only check of what the scripts installed
  config/            files that are deployed to the home directory
linux/debian/        the Debian scripts
.claude/skills/      review-setup: review by Claude and Codex, see its checklist
```

## Conventions of the Ubuntu Scripts

- **Completion markers** in `~/.local/state/dev-workstation/`: a numbered script does nothing when it has already completed; `--force` repeats it. The numbers are only the order: a script tests for the tools it uses, not for the markers of others. `setup_begin`, `setup_invalidate` and `setup_end` in `common.sh` handle this.
- **Setup and update share code.** What both `setup-01-devtools.sh` and `update-all.sh` do is a function in `common.sh`.
- **Header and comments:** each script starts with a list of its tasks; each section has a comment that explains why, then `step "…"`.
- **`.zshrc` lines** are added only if the exact line is missing.
- **Tools from GitHub releases** go to `/usr/local/bin`, always in their latest version, through `install_github_tool` in `common.sh`. `github_download` checks them against the published SHA-256 digest.
- **Commands run from `/`** where a tool would otherwise read the settings of the current project.
- **A failure neither stops the rest nor gets lost:** after `collect_failures`, setup and update scripts run their independent parts with `attempt` (`run_step` in `update-all.sh`), in a subshell with `set -e` on, never under `if` or `||`. A part names what it needs with `need`, and reports something that failed without ending it with `failed`. All of it is listed at the end; the script then exits with 1 and is not recorded as complete. A part that was declined is no failure.
- **What a part exports is gone afterwards,** because of the subshell. `set_user_path` in `common.sh` sets `PATH` for all scripts, whichever shell starts them.
- **`apt update` always runs with `--error-on=any`.** `setup-01-devtools.sh` refreshes only the source it has just added, so that another one that is broken does not matter.
- **Long runs are recorded** by `log_run` in `~/.local/state/dev-workstation/logs/`, through `script`, so that the terminal stays one. Scripts with logins are not.
- **Optional parts** ask first; a no completes the script as well. Without a terminal, the answer is no.
- **A new tool or setting** also gets a line in `check-setup.sh`. Problems count, deviations that may be intended are only notes.
- **Replaced files** are kept as `<name>.bak-<timestamp>`.

## Key Decisions

- **Development in containers** (2026-12-27): no language toolchain on the VM unless an editor or agent needs it. Node.js stays (Codex, OpenCode, language servers), `uv` stays (Ruff, nbdime, nbstripout), and one .NET SDK, the latest, stays for `csharp-ls`. No Rust, Solana or Ethereum tools.
- **Neovim adapts to what is there:** `config/nvim/languages.lua` turns the Rust language server, debugger and tests on only where `rust-analyzer` is installed. The same configuration can therefore be used in a container.
- **Mason tools are installed headlessly** by `config/nvim/mason-sync.lua`, because LazyVim does so only in an interactive session.
- **`csharp-ls` instead of OmniSharp**, the same server Claude Code uses.
- **herdr is the only terminal multiplexer** (2026-12-29): it does what tmux did here and knows the agents. Two tools for one job were not worth it.
- **The sandbox of Claude Code is on** (2026-12-29), and Docker is left out of its exceptions: access to it amounts to root, so each use is confirmed. Codex has its own sandbox on by default, so nothing is configured for it. `setup-agents.sh` merges `config/claude/settings.json` into the settings; existing values win.
- **Docker images are asked for once** in `setup-02-docker-images.sh` and once in `update-all.sh`.
- **Docker logs** are limited in size.
- **`clean-tmp` removes only what can be downloaded or built again**, and old files in `/tmp` and `/var/tmp`, through each tool's own command, and skips what is in use, files in `/tmp` that a program has open included. `systemd-tmpfiles` cleans `/tmp` by age, because running programs keep files there. Images and volumes are never cleaned, except the volume Alacritty is built with.
