# Checks in a real virtual machine

What a container cannot show, see "Testing" in [the project context](project-context.md). Take a line out once it is confirmed; if something is different, correct the scripts or the guide first.

After a complete run in a new virtual machine, `check-setup` says what does not work. Check by hand:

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
- A shared folder of VMware for the SSH keys: the steps in `docs/ubuntu.md` are enough to copy them. Expected: `/mnt/hgfs` does not exist or is empty before the `mount` command, because Ubuntu does not mount shared folders by itself. If it does, that command is not needed.
- After the setup, `sh` with the files in `~/.local/state/dev-workstation/gnome-undo/`, from the newest to the oldest, brings back the look, the dock and the extensions from before.
