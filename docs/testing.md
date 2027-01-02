# Testing

## What was tested, and how

With Ubuntu 26.04.1 LTS and Debian 13.8, in throwaway Docker containers and with the same steps on both. Ubuntu also had a run in a real virtual machine, complete except for the SSH keys. It covered the state of 2027-01-01, before the question about an update of Docker, the agents without sandboxes, their question before Docker, the CLIs of AWS, OVHcloud and Runpod, and the desktop icons at the top left. What is open since then, and everything open for Debian, is in [the last section](#checks-in-a-real-virtual-machine).

| What | How |
| --- | --- |
| `setup-00` to `setup-07`, `setup-services` | One after the other, as a normal user |
| `check-setup`, `update-all`, `clean-tmp` | After the setup, `check-setup` also after the updates |
| `setup-agents`, twice, then `check-setup` | In a container of its own that allows sandboxes, without root rights |
| The read-only sandbox of Codex with the AppArmor profile of Ubuntu for `bwrap` | In an Ubuntu 26.04 Server in QEMU, with Codex and a stand-in for its model |
| The question of Codex before simple `docker` commands, and which ones get past it | With stand-ins for its model and for `docker` |
| The CLIs of AWS, OVHcloud and Runpod: installation and a second run, for that of AWS also an update, a broken version and a changed download | Only their functions, not the whole `setup-01` |
| Stopping at a failure, continuing, downloads, unknown releases | `test-failures.sh` |
| Lists, scripts and guides agree | `test-lists.sh` |
| Only Debian: the theme, the fonts, the wallpaper and the extensions from Debian's packages; "Open in Terminal" | With screenshots, in a GNOME Shell and a file manager without a real screen |

What a container has no access to was left out or replaced:

- Docker: no images were pulled, `clean-tmp` could not empty the build cache, and `setup-03` got an Alacritty that its own build steps had built in `debian:13` before.
- The kernel settings of `setup-01`: the command that applies them did nothing.
- The logins to GitHub, Azure and the agents, and SSH keys.

## Checks in a real virtual machine

What a container cannot show, see "Testing" in [the project context](../context/project-context.md). Each system has its own list: tick what is confirmed there, and take the tick away when a later change affects it. If something is different, correct the scripts or the guide first.

After a complete run in a new virtual machine, `check-setup` says what does not work. The rest is checked by hand.

### Ubuntu

- [x] Copy and paste between host and VM: [reported as broken](https://github.com/vmware/open-vm-tools/issues/792) with Wayland, seen with KDE.
- [x] Dragging a window to the edge: does Tiling Shell get it, as it does `Super` + arrow keys, or the Tiling Assistant of Ubuntu?
- [x] Agent conversations in herdr after a restart, for Codex once its hook is approved with `/hooks`.
- [x] Programs started from the dock find `claude`, `codex`, `node` and `dotnet`, for example Claude Code and Codex in Orca. The login shell gives the session its `PATH`, from `~/.zprofile`.
- [ ] After `setup-agents.sh`, `az account show` works in a new session of Claude Code and of Codex, and so does `gh auth status`. `check-setup` says that both sandboxes are off.
- [ ] With SSH keys, `git fetch` and `git push` work in Claude Code and in Codex.
- [ ] Claude Code and Codex ask before `docker ps`, which then works. Before `docker ps > /dev/null`, Claude Code asks too, and Codex runs it without a question.
- [ ] In `auto` and with `--dangerously-skip-permissions`, `docker ps` and `cd <folder> && docker compose up -d` ask too in Claude Code; with `--permission-mode dontAsk`, `docker ps` is refused. With the rule moved from `ask` to `allow`, as in `docs/setup.md`, it runs without a question.
- [ ] After the login to GitHub in `setup-services.sh`, which asks nothing about Git or SSH keys: `gh config get git_protocol --host github.com` prints `ssh`, and `git config --get-all credential.https://github.com.helper` names no `gh`. After `setup-ssh.sh`, `gh repo clone` works with a private repository.
- [ ] SSH: dragging the keys from the host into `~/.ssh` works with Wayland. `setup-ssh.sh` tests both services with real keys, and after a restart, `git fetch` asks for no passphrase. After a login, `SSH_AUTH_SOCK` ends in `/gcr/ssh`.
- [x] A shared folder of VMware for the SSH keys: the steps in `docs/setup.md` are enough to copy them. Expected: `/mnt/hgfs` does not exist or is empty before the `mount` command, because the system does not mount shared folders by itself. If it does, that command is not needed.
- [x] Claude Code shows its status line: the model, the version and the context, after the first answer the weekly limit, and in a repository a second line with the branch.
- [ ] The steps under "Agents in a container" in `docs/setup.md` are enough: in a container started that way, Claude Code and Codex each push a branch to a test repository and create a pull request. A push to `main` is refused, but the agent can merge its own pull request, because the ruleset of step 4 requires no approval. A second container with the same volume needs no new login to Codex.
- [ ] In VS Code, `ssh-add -l` in the terminal of a container opened with Dev Containers lists the keys of the machine. Run it in a running container that VS Code is attached to as well, and note what it shows. The image needs `ssh-add`.
- [ ] A debate with Codex works: in a new session of Claude Code, "ask Codex whether 7 is prime". `check-setup` says that its sandbox works, also after a restart.
- [x] After `az login`, `az repos pr create` creates a pull request in a clone from Azure DevOps whose branch has been pushed, without asking for the organization.
- [x] `check-setup` says that both GNOME extensions run, and reports one that is switched off in Extension Manager.
- [x] `setup-01-devtools.sh` starts JetBrains Toolbox, whose desktop entry has to appear within 30 seconds.
- [x] After the setup, `sh` with the files in `~/.local/state/dev-workstation/gnome-undo/`, from the newest to the oldest, brings back the look, the dock and the extensions from before.
- [ ] When there is a newer Docker, and a container is running, `update-sys` asks before the update. After `n`, `docker ps` still shows the container, and the packages are updated except for `docker-ce`. After `y`, Docker is updated.
- [ ] After an update of the kernel, `update-all` says that the system needs a reboot, and no longer after it.
- [ ] `setup-01-devtools.sh` installs `aws`, `ovhcloud` and `runpodctl`, `check-setup` names their versions, and `update-all` lists them in green.
- [ ] The icons on the desktop start at the top left.

### Debian

- [ ] Copy and paste between host and VM: [reported as broken](https://github.com/vmware/open-vm-tools/issues/792) with Wayland, seen with KDE.
- [ ] Agent conversations in herdr after a restart, for Codex once its hook is approved with `/hooks`.
- [ ] Programs started from the dock find `claude`, `codex`, `node` and `dotnet`, for example Claude Code and Codex in Orca. The login shell gives the session its `PATH`, from `~/.zprofile`.
- [ ] After `setup-agents.sh`, `az account show` works in a new session of Claude Code and of Codex, and so does `gh auth status`. `check-setup` says that both sandboxes are off.
- [ ] With SSH keys, `git fetch` and `git push` work in Claude Code and in Codex.
- [ ] Claude Code and Codex ask before `docker ps`, which then works. Before `docker ps > /dev/null`, Claude Code asks too, and Codex runs it without a question.
- [ ] In `auto` and with `--dangerously-skip-permissions`, `docker ps` and `cd <folder> && docker compose up -d` ask too in Claude Code; with `--permission-mode dontAsk`, `docker ps` is refused. With the rule moved from `ask` to `allow`, as in `docs/setup.md`, it runs without a question.
- [ ] After the login to GitHub in `setup-services.sh`, which asks nothing about Git or SSH keys: `gh config get git_protocol --host github.com` prints `ssh`, and `git config --get-all credential.https://github.com.helper` names no `gh`. After `setup-ssh.sh`, `gh repo clone` works with a private repository.
- [ ] SSH: dragging the keys from the host into `~/.ssh` works with Wayland. `setup-ssh.sh` tests both services with real keys, and after a restart, `git fetch` asks for no passphrase. After a login, `SSH_AUTH_SOCK` ends in `/keyring/ssh`.
- [ ] A shared folder of VMware for the SSH keys: the steps in `docs/setup.md` are enough to copy them. Expected: `/mnt/hgfs` does not exist or is empty before the `mount` command, because the system does not mount shared folders by itself. If it does, that command is not needed.
- [ ] Claude Code shows its status line: the model, the version and the context, after the first answer the weekly limit, and in a repository a second line with the branch.
- [ ] The steps under "Agents in a container" in `docs/setup.md` are enough: in a container started that way, Claude Code and Codex each push a branch to a test repository and create a pull request. A push to `main` is refused, but the agent can merge its own pull request, because the ruleset of step 4 requires no approval. A second container with the same volume needs no new login to Codex.
- [ ] In VS Code, `ssh-add -l` in the terminal of a container opened with Dev Containers lists the keys of the machine. Run it in a running container that VS Code is attached to as well, and note what it shows. The image needs `ssh-add`.
- [ ] A debate with Codex works: in a new session of Claude Code, "ask Codex whether 7 is prime". `check-setup` says that its sandbox works, also after a restart.
- [ ] After `az login`, `az repos pr create` creates a pull request in a clone from Azure DevOps whose branch has been pushed, without asking for the organization.
- [ ] `check-setup` says that all six GNOME extensions run, and reports one that is switched off in Extension Manager.
- [ ] `setup-01-devtools.sh` starts JetBrains Toolbox, whose desktop entry has to appear within 30 seconds.
- [ ] After the setup, `sh` with the files in `~/.local/state/dev-workstation/gnome-undo/`, from the newest to the oldest, brings back the look, the dock and the extensions from before.
- [ ] The desktop looks and works like the one of Ubuntu, see [the list](tools.md#what-debian-gets-to-match-ubuntu). `Ctrl+Alt+T` opens Alacritty, the wallpaper shows, the dock is at the bottom, "Open in Terminal" in the file manager opens Alacritty, the top bar and its menus are readable with the theme Yaru, and the icon of JetBrains Toolbox is in the top bar.
- [ ] When there is a newer Docker, and a container is running, `update-sys` asks before the update. After `n`, `docker ps` still shows the container, and the packages are updated except for `docker-ce`. After `y`, Docker is updated.
- [ ] After an update of the kernel, `update-all` says that the system needs a reboot, and no longer after it.
- [ ] `setup-01-devtools.sh` installs `aws`, `ovhcloud` and `runpodctl`, `check-setup` names their versions, and `update-all` lists them in green.
- [ ] The icons on the desktop start at the top left.
