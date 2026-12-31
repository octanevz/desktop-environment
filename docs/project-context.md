# Project context

For AI agents and contributors: what is not obvious from the code. The comments in the scripts and the guides in `docs/` have the details, and Git has the history.

## Scope

- Setup scripts that turn a fresh Linux into a development workstation, with as little manual work as possible. The machine is a VMware virtual machine without a GPU.
- **Ubuntu 26.04** is the main system (`linux/ubuntu/2604-dev/`). **Debian 13** stays as a second option with little maintenance; its scripts are older and not formatted yet.
- **The machine edits and controls, containers build, run and test.** Small tools are fine on it. A toolchain of several gigabytes belongs into an image: no Rust, Solana or Ethereum tools.
- **Neovim supports all languages in use,** as far as that works without their toolchains: Python, C#, TypeScript, React, Angular, CSS, SQL and T-SQL, Rust, Solidity, and the usual data and config formats.
- **`update-all` updates everything** the scripts installed, or asks about it.
- Somebody else can do the same setup with the guides, starting with the virtual machine.

Out of scope: building Docker images (a separate project), backups, VS Code extensions (Settings Sync does that), and machine learning libraries on the machine.

## Conventions of the Ubuntu scripts

The comments at the top of `common.sh` explain how the scripts handle failures, questions, downloads, completion markers, backups and the lock, and which functions to use for that. Read them before you change a script. Beyond that:

- **`lists.sh` comes first.** The setup scripts, `update-all.sh` and `check-setup.sh` work from its lists, and `test-lists.sh` checks that they do. Something new goes there first, then into `docs/tools.md`, which has to name every entry.
- **What a script needs is under "Needed by other parts"** in these lists. What is optional can be removed before the setup, so no script may count on it.
- **Shell settings** go into `config/shell/`. `env.sh` has to work in a plain `sh`, because login shells and the desktop session read it; `zsh.zsh` is for Zsh alone.
- **Comments** explain why. They are at most 79 columns wide.

## Decisions

- **Zsh is the shell to work in, Bash only runs scripts.** So Bash gets the `PATH` and the variables, but no aliases, completions or history.
- **Claude Code asks before it uses Docker,** in every permission mode, because Docker gives it the rights of root. The commands run outside of its sandbox, where Docker does not work. Whoever allows all of Docker in their own settings is not asked, and `setup-agents.sh` respects that. `sandbox.failIfUnavailable` is not set, because Claude Code could then not help to repair the sandbox.
- **Claude Code stays with the installer of Anthropic,** not its apt repository, although that installer does not check the signature of the checksums. Claude Code also updates itself in the background, where the scripts could not check it anyway.
- **herdr is the only terminal multiplexer.** It does what tmux did here and knows the agents.
- **HTTP requests are sent with `xh`, not from Neovim.** The plugin behind LazyVim's `util.rest` needs a closed-source program and a personal license token.
- **One .NET SDK is installed, the latest,** for `csharp-ls`, which Neovim and Claude Code share. Those of older major versions stay on a machine that has them.
- **Node.js is never compiled.** If the finished package cannot be downloaded, that is a failure.
- **Neovim, Alacritty and the fonts** are only updated after a question, by the setup too: a new Neovim can break plugins.
- **The JetBrains IDEs are updated by hand in Toolbox.** The setup only installs Toolbox.
- **The setup only runs on Ubuntu 26.04 and x86-64, the updates and `clean-tmp` everywhere,** so that they still work after an upgrade to a newer Ubuntu.
- **A script that needs Git does not run while `GIT_DIR` or a variable like it is set.** It clears nothing itself.
- **Commits are not signed.** While one person works on this, a signature gives little more than a label on GitHub, and commits would fail without the SSH agent. Worth another look once others contribute or a project requires it.
- **No GitHub Actions for now.** The commit hooks run the same checks, faster, and are enough while one person works on this. Worth another look once others contribute.
- **`clean-tmp` does not shrink the virtual disk.** On the way, the disk can grow to its full size, 1 TB in the guide, and the VM can be damaged if the host runs out of space.
- **Container ports are not limited to `127.0.0.1` in general,** because the browser of the host would lose access. For databases and notebooks it is the right choice: other virtual machines on the same VMware network can reach the ports too.

## Testing

- Never run the setup, update or clean scripts on the machine you work on.
- Test in throwaway `ubuntu:26.04` containers. Copy the scripts in instead of mounting them, because Bash reads a script while it runs. Do not give the container the Docker socket or the home folder.
- `test-failures.sh` checks in a container what all setup scripts share: stopping at a failure, continuing, and downloads. It does not test their single steps.
- A container has no desktop session: set `DISPLAY` and put a `busctl` that ends with 0 in the `PATH`.
- `clean-tmp.sh` reads the processes of other users, which root may not do in a container: start it with `--cap-add SYS_PTRACE --cap-add CHECKPOINT_RESTORE`.
- Questions need a terminal: `script -qec "<command>" <log>` provides one.
- Neovim is tested headlessly, `cheatsheet.html` in headless Chrome.
- GNOME, reboots, logins and starting Docker need a real virtual machine.

## Open points

1. A complete run in a new virtual machine; `check-setup` says what does not work. Check by hand:
   - Copy and paste between host and VM: [reported as broken](https://github.com/vmware/open-vm-tools/issues/792) with Wayland, seen with KDE.
   - Tiling Shell next to Ubuntu's Tiling Assistant: which one gets `Super` + arrow keys and dragging to the edge?
   - `prefix` + `|` in herdr on a German keyboard; the binding is written as `shift+backslash`.
   - Agent conversations in herdr after a restart, for Codex once its hook is approved with `/hooks`.
   - Programs started from the dock find `claude`, `codex`, `node` and `dotnet`, for example Claude Code and Codex in Orca. The login shell gives the session its `PATH`, from `~/.zprofile`.
   - Claude Code and Docker: `docker ps` and `docker compose --project-directory <folder> up -d` ask and then run outside the sandbox, in the manual mode, in `auto` and with `--dangerously-skip-permissions`; with `--permission-mode dontAsk`, `docker ps` is refused. With the rule moved from `ask` to `allow`, as in `docs/ubuntu.md`, `docker ps` runs without a question. What `cd <folder> && docker compose up -d` does has to fit that guide too.
   - SSH: dragging the keys from the host into `~/.ssh` works with Wayland. After a login, `SSH_AUTH_SOCK` ends in `/gcr/ssh`. `setup-ssh.sh` tests both services with real keys, and after a restart, `git fetch` asks for no passphrase.
   - Codex runs a command in its sandbox, for example with `codex exec "run ls"`.
   - After `az login`, `az repos pr create` creates a pull request in a clone from Azure DevOps whose branch has been pushed, without asking for the organization.
   - `check-setup` says that both GNOME extensions run, and reports one that is switched off in Extension Manager.
   - `setup-01-devtools.sh` starts JetBrains Toolbox, whose desktop entry has to appear within 30 seconds.
2. Then a pull request to `main`. With it, take `--branch octanevz/ubuntu` and the sentence about it out of `docs/ubuntu.md`.
3. Then Debian: bring it up to date, probably with one shared set of scripts and a few checks for the system.
4. Undecided: which side leads on versions, this machine or the images.
