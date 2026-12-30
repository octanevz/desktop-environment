# Project context

For AI agents and contributors: what is not obvious from the code. The comments in the scripts and the guides in `docs/` have the details, and Git has the history.

## Scope

- Setup scripts that turn a fresh Linux into a development workstation, with as little manual work as possible. The machine is a VMware virtual machine without a GPU.
- **Ubuntu 26.04** is the main system (`linux/ubuntu/2604-dev/`). **Debian 13** stays as a second option with little maintenance; its scripts are older and not formatted yet.
- **The machine edits and controls, containers build, run and test.** Small tools are fine on it. A toolchain of several gigabytes belongs into an image: no Rust, Solana or Ethereum tools.
- **Neovim supports all languages in use,** as far as that works without their toolchains: Python, C#, TypeScript, React, Angular, SQL and T-SQL, Rust, Solidity, and the usual data and config formats.
- **`update-all` updates everything** the scripts installed, or asks about it.
- Somebody else can do the same setup with the guides, starting with the virtual machine.

Out of scope: building Docker images (a separate project), backups, VS Code extensions (Settings Sync does that), and machine learning libraries on the machine.

## Conventions of the Ubuntu scripts

- **`common.sh`** has the functions the scripts share, **`lists.sh`** what is installed and set. The setup scripts, `update-all.sh` and `check-setup.sh` work from these lists, and `test-lists.sh` checks that they do. Something new goes there first, then into `docs/tools.md`.
- **Shell settings** are files in `config/shell/`, copied to `~/.config/dev-workstation`. Nothing else is written to `.zshrc` or `.bashrc`. `env.sh` has to work in a plain `sh`, `interactive.sh` in Zsh and Bash.
- **Setup scripts stop at the first failure,** because later steps may need the one that failed. They name it and end with exit code 1; nothing is undone, and the next run continues from there. `run-setup.sh` starts no further script then. What a script needs from an earlier one, or from the desktop session, it checks at the start with `need_from` and `need_desktop`. Only `curl` retries, 3 times, and `setup-04-lazyvim.sh` tries plugins that are missing a second time.
- **Update scripts and `clean-tmp` carry on** and list each step at the end: green for success, red for failure, with exit code 1 if there is one. There is no warning. What was left out on purpose, or is in use, is listed without a colour.
- **`attempt`** runs a part in a subshell with `set -e` on, never under `if` or `||`. A part names what it needs with `need` or `need_root`, reports a failure it knows more about with `failed`, and what it did not do on purpose with `left_out`. What a part exports is gone afterwards. `stop_at_failure` or `collect_failures` at the start of a script decides what a failure does, also in the shared functions.
- **Completion markers** are in `~/.local/state/dev-workstation/`: a numbered script that has completed does nothing without `--force`. No script asks for the marker of another one, except `run-setup.sh`, which has to know what is still to run.
- **Nothing half done may look finished** after a power cut: repositories are cloned with `clone_into`, and configuration files written with `replace_file`.
- **Downloads** go through `fetch_text`, `download`, `github_download` or `run_installer`. What the publisher provides a checksum or signature for is checked, and not installed without it.
- **Questions** come at the start, and without a terminal the answer is no. A no counts as completed.
- **Replaced files** are kept as `<name>.bak-<timestamp>`.
- **`clean-tmp`** only removes what can be downloaded or built again, and skips what is in use.
- **Comments** explain why. They are at most 79 columns wide.

## Decisions

- **Docker stays outside the sandbox of Claude Code**, because access to it amounts to root; each use is confirmed. `sandbox.failIfUnavailable` is not set, because Claude Code could then not help to repair the sandbox.
- **herdr is the only terminal multiplexer.** It does what tmux did here and knows the agents.
- **One .NET SDK, the latest,** for `csharp-ls`, which Neovim and Claude Code share.
- **Neovim, Alacritty and the fonts** are only updated after a question: a new Neovim can break plugins.
- **No GitHub Actions for now.** The commit hooks run the same checks, faster, and are enough while one person works on this. Worth another look once others contribute.
- **`clean-tmp` does not shrink the virtual disk.** On the way, the disk can grow to its full size, 1 TB in the guide, and the VM can be damaged if the host runs out of space.
- **Container ports are not limited to `127.0.0.1` in general,** because the browser of the host would lose access. For databases and notebooks it is the right choice: other virtual machines on the same VMware network can reach the ports too.

## Testing

- Never run the setup, update or clean scripts on the machine you work on.
- Test in throwaway `ubuntu:26.04` containers. Copy the scripts in instead of mounting them, because Bash reads a script while it runs. Do not give the container the Docker socket or the home folder.
- `test-failures.sh` checks in a container what all setup scripts share: stopping at a failure, continuing, and downloads. It does not test their single steps.
- A container has no desktop session: set `DISPLAY` and put a `busctl` that ends with 0 in the `PATH`.
- Questions need a terminal: `script -qec "<command>" <log>` provides one.
- Neovim is tested headlessly, `cheatsheet.html` in headless Chrome.
- GNOME, reboots, logins and starting Docker need a real virtual machine.

## Open points

1. A complete run in a new virtual machine; `check-setup` says what does not work. Check by hand:
   - Copy and paste between host and VM: [reported as broken](https://github.com/vmware/open-vm-tools/issues/792) with Wayland, seen with KDE.
   - Tiling Shell next to Ubuntu's Tiling Assistant: which one gets `Super` + arrow keys and dragging to the edge?
   - `prefix` + `|` in herdr on a German keyboard; the binding is written as `shift+backslash`.
   - Agent conversations in herdr after a restart. Codex may want its new hook approved first.
   - Claude Code and Codex in an Orca started from the dock, which does not read `.zshrc`.
   - `setup-01-devtools.sh` starts JetBrains Toolbox, whose desktop entry has to appear within 30 seconds.
2. Then a pull request to `main`. With it, take `--branch octanevz/ubuntu` and the sentence about it out of `docs/ubuntu.md`.
3. Then Debian: bring it up to date, probably with one shared set of scripts and a few checks for the system.
4. Undecided: which side leads on versions, this machine or the images.
