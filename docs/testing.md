# Testing

## What was tested, and how

With Ubuntu 26.04.1 LTS and Debian 13.8, in throwaway Docker containers and with the same steps on both. A complete run in a real virtual machine is still open, see the next section.

| What | How |
| --- | --- |
| `setup-00` to `setup-08` | One after the other, as a normal user |
| `check-setup`, `update-all`, `clean-tmp` | After the setup, `check-setup` also after the updates |
| `setup-agents`, twice, then `check-setup` | In a container of its own that allows sandboxes, without root rights |
| Stopping at a failure, continuing, downloads, unknown releases | `test-failures.sh` |
| Lists, scripts and guides agree | `test-lists.sh` |
| Only Debian: the theme, the fonts, the wallpaper and the extensions from Debian's packages; "Open in Terminal" | With screenshots, in a GNOME Shell and a file manager without a real screen |

What a container has no access to was left out or replaced:

- Docker: no images were pulled, `clean-tmp` could not empty the build cache, and `setup-03` got an Alacritty that its own build steps had built in `debian:13` before.
- The kernel settings of `setup-01`: the command that applies them did nothing.
- The logins to GitHub, Azure and the agents, and SSH keys.

## Checks in a real virtual machine

What a container cannot show, see "Testing" in [the project context](../context/project-context.md). Take a line out once it is confirmed; if something is different, correct the scripts or the guide first.

After a complete run in a new virtual machine, `check-setup` says what does not work. Check by hand:

- Copy and paste between host and VM: [reported as broken](https://github.com/vmware/open-vm-tools/issues/792) with Wayland, seen with KDE.
- Only Ubuntu: Tiling Shell next to its Tiling Assistant: which one gets `Super` + arrow keys and dragging to the edge?
- `prefix` + `|` in herdr on a German keyboard; the binding is written as `shift+backslash`.
- Agent conversations in herdr after a restart, for Codex once its hook is approved with `/hooks`.
- Programs started from the dock find `claude`, `codex`, `node` and `dotnet`, for example Claude Code and Codex in Orca. The login shell gives the session its `PATH`, from `~/.zprofile`.
- Claude Code and Docker: `docker ps` and `docker compose --project-directory <folder> up -d` ask and then run outside the sandbox, in the manual mode, in `auto` and with `--dangerously-skip-permissions`; with `--permission-mode dontAsk`, `docker ps` is refused. With the rule moved from `ask` to `allow`, as in `docs/setup.md`, `docker ps` runs without a question. What `cd <folder> && docker compose up -d` does has to fit that guide too.
- After the login to GitHub in `setup-07-git.sh`, and before there are SSH keys: `gh config get git_protocol --host github.com` prints `https`, and `gh repo clone` works with a private repository.
- SSH: dragging the keys from the host into `~/.ssh` works with Wayland. After a login, `SSH_AUTH_SOCK` ends in `/gcr/ssh`, or on Debian in `/keyring/ssh`. `setup-ssh.sh` tests both services with real keys, and after a restart, `git fetch` asks for no passphrase.
- Claude Code shows its status line: the model, the version and the context, after the first answer the weekly limit, and in a repository a second line with the branch.
- Codex runs a command in its sandbox, for example with `codex exec "run ls"`.
- After `az login`, `az repos pr create` creates a pull request in a clone from Azure DevOps whose branch has been pushed, without asking for the organization.
- `check-setup` says that all GNOME extensions run, two on Ubuntu and six on Debian, and reports one that is switched off in Extension Manager.
- `setup-01-devtools.sh` starts JetBrains Toolbox, whose desktop entry has to appear within 30 seconds.
- A shared folder of VMware for the SSH keys: the steps in `docs/setup.md` are enough to copy them. Expected: `/mnt/hgfs` does not exist or is empty before the `mount` command, because the system does not mount shared folders by itself. If it does, that command is not needed.
- After the setup, `sh` with the files in `~/.local/state/dev-workstation/gnome-undo/`, from the newest to the oldest, brings back the look, the dock and the extensions from before.
- Only Debian: the desktop looks and works like the one of Ubuntu, see [the list](tools.md#what-debian-gets-to-match-ubuntu). `Ctrl+Alt+T` opens Alacritty, the wallpaper shows, the dock is at the bottom, "Open in Terminal" in the file manager opens Alacritty, the top bar and its menus are readable with the theme Yaru, and the icon of JetBrains Toolbox is in the top bar.
- Only Debian: after an update of the kernel, `update-all` says that the system needs a reboot, and no longer after it.
