# Ubuntu 26.04 LTS

The scripts are in [`linux/ubuntu/2604-dev/`](../linux/ubuntu/2604-dev/). Back to the [overview](../README.md).

## Before you start

- You need a fresh Ubuntu 26.04 LTS **Desktop** installation on x86-64, a user with `sudo` rights and an internet connection. [Create a virtual machine](virtual-machine.md) shows how to get there.
- Make a backup of the fresh installation, so that you can return to it.
- Leave room on the disk, see [what you need](../README.md#what-you-need-and-what-changes). Docker images alone can take tens of gigabytes.
- The interface is set to English, with German formats and a German keyboard. To change that, edit `UI_LOCALE` and `FORMATS_LOCALE` in `lists.sh` and `input-sources` in `config/dconf/gnome-settings.ini`.
- `lists.sh` holds everything that gets installed. Remove what you don't want before you start; [the tools guide](tools.md) says what each is for.
- Some choices can be made up front with environment variables:

| Variable | Script | Effect |
|----------|--------|--------|
| `REMOVE_FIREFOX_SNAP=1` | `setup-00-packages.sh` | Removes the Firefox snap (kept by default) |
| `PULL_DOCKER_IMAGES=1` or `0` | `setup-02-docker-images.sh`, `update-all.sh` | Pulls the Docker images or not, without asking |
| `GIT_USER_NAME`, `GIT_USER_EMAIL` | `setup-07-git.sh` | Sets the Git identity without asking |

## Installation

Run everything from a terminal on the desktop, not over SSH, because the GNOME settings need a running session. The scripts that need it check this at the start.

When a step fails, the script stops there and says which one it was, because the next steps may need it. Solve the cause and run the same block again; it is safe to repeat and passes quickly over what is already done. Go on to the next block only when a script has completed.

### 1. Clone the repository

This installs Git first. HTTPS works without an SSH key. `--branch` is needed until the Ubuntu scripts are on `main`.

```bash
sudo apt update --error-on=any && sudo apt install -y git &&
  git clone --branch octanevz/ubuntu https://github.com/octanevz/dev-workstation.git ~/github/octanevz/dev-workstation
```

If Git says that the folder already exists, an earlier attempt got that far. If its clone had succeeded, just go on. If it had failed or was interrupted, delete `~/github/octanevz/dev-workstation` and run the block again.

Then put a link to the cheatsheet on the desktop:

```bash
ln -sf ~/github/octanevz/dev-workstation/cheatsheet.html "$(xdg-user-dir DESKTOP)/"
```

### 2. Install the packages and the VMware guest tools

This updates the system, installs the packages and sets up the shell. In a VMware virtual machine, it also installs the guest tools for the desktop (`open-vm-tools-desktop`), which adapt the resolution to the window and share the clipboard with the host. **Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/dev-workstation/linux/ubuntu/2604-dev &&
  ./setup-00-packages.sh
```

### 3. Install the applications and dev tools

**Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/dev-workstation/linux/ubuntu/2604-dev &&
  ./setup-01-devtools.sh
```

### 4. Set up the terminal, the editor and the desktop

`run-setup.sh` runs the scripts 02 to 06. It asks for your password at the start, then whether to pull the Docker images. At the end it **logs you out** when you confirm it.

```bash
cd ~/github/octanevz/dev-workstation/linux/ubuntu/2604-dev &&
  ./run-setup.sh
```

> [!NOTE]
> From now on, `Ctrl+Alt+T` opens **Alacritty**, the new default terminal. It has no title bar: move it with `Super` and the mouse. Use it for the remaining steps.

### 5. Configure Git, log in to GitHub and Azure

The first script asks for your name and email and whether you want to log in to GitHub, the second whether you want to log in to Azure. Both logins are optional and open the browser.

```bash
cd ~/github/octanevz/dev-workstation/linux/ubuntu/2604-dev &&
  ./setup-07-git.sh && ./setup-08-azure.sh
```

To log in later, run `./setup-07-git.sh --force` for GitHub or `az login` for Azure.

### 6. Set up the AI agents

This installs the plugins and skills of the agents, then logs in to Claude Code and Codex. The logins open the browser and can wait: each agent asks for its own when you first start it.

```bash
cd ~/github/octanevz/dev-workstation/linux/ubuntu/2604-dev &&
  ./setup-agents.sh && claude auth login && codex login
```

## What remains to be done by hand

Skip what you don't use. The order matters only for the first and the last step.

### 1. SSH keys

Copy your keys from your backup into `~/.ssh`. SSH refuses private keys that others can read, so set the permissions:

```bash
chmod 700 ~/.ssh && chmod 600 ~/.ssh/* && chmod 644 ~/.ssh/*.pub
```

If you have no key yet, create one with `ssh-keygen -t ed25519` and [add the public key to GitHub](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/adding-a-new-ssh-key-to-your-github-account).

Add the key to the SSH agent, so that you enter its passphrase only once, and test the connection. GitHub answers with your user name. If `ssh-add` finds no agent, log out and in once.

```bash
ssh-add ~/.ssh/id_ed25519
ssh -T git@github.com
```

Then switch this clone to SSH:

```bash
git -C ~/github/octanevz/dev-workstation remote set-url origin git@github.com:octanevz/dev-workstation.git
```

### 2. Google Chrome

Start it and sign in, then turn on sync. It brings your bookmarks, passwords and extensions. Do this first among the applications, because the other logins open in Chrome.

### 3. Visual Studio Code

Click the gear at the bottom left, choose **Backup and Sync Settings** and sign in with GitHub or Microsoft. This brings your settings and extensions. Without a backup, install at least the extensions **Dev Containers** and **Docker**.

### 4. JetBrains Toolbox and the IDEs

1. Open **JetBrains Toolbox** and log in with your JetBrains account.
2. Install the IDEs you need from its list, for example Rider or PyCharm. Toolbox keeps them up to date.
3. Turn on settings sync in the first IDE you start.

If the icon of Toolbox is missing in the dock, open it from the application list, right-click its icon and pin it. Don't run `setup-06-configs.sh --force` for that: it replaces the whole dock.

### 5. Orca

1. Start **Orca** and add a repository from your disk.
2. Choose the agent it starts by default. It finds Claude Code, Codex and OpenCode, and uses their logins.

### 6. Logins in the terminal

| What | Command |
|------|---------|
| Claude Code and Codex, if you skipped them | `claude auth login`, `codex login` |
| OpenCode | `opencode auth login` |
| GitHub Copilot in Neovim | `nvim`, then `:Copilot auth` |
| Azure, if you skipped it | `az login` |
| Docker Hub or another registry, for private images | `docker login`, for example `docker login ghcr.io` |

### 7. Check the result

Open a new terminal and run:

```bash
check-setup
```

It lists what does not work yet. After that, make [a second backup](virtual-machine.md#back-up-the-finished-setup), and see [Updating](updating.md) for keeping it all current.

## Developing in containers

This machine is meant for editing code and controlling Docker; projects are built, run and tested in containers. That is why large toolchains such as Rust are not installed.

The language servers of Neovim run on the machine and only see libraries on its disk:

- **JavaScript and TypeScript:** keep `node_modules` in the project folder.
- **Python:** keep the environment in the project folder as `.venv` and add a `pyrightconfig.json` with `{ "venvPath": ".", "venv": ".venv" }`.
- **C#:** projects for older .NET versions can be edited and built here, but only run in a container that has their version.
- **Rust:** you get highlighting and crate versions. For everything else, run Neovim in a container that has `rust-analyzer`; the configuration turns the rest on by itself.

VS Code avoids the question with its Dev Containers extension, which works entirely inside the container. From a terminal, and for the agents, `devcontainer up` and `devcontainer exec` use the same `devcontainer.json`.

## The sandbox of the agents

Claude Code and Codex run their shell commands in a sandbox: these can write only to the project and a few caches, and Claude Code asks before they reach a new address in the network. That catches mistakes, but it is no protection from a malicious repository.

Two limits you should know:

- **If the sandbox cannot start, Claude Code runs the commands without it.** `/status` and `check-setup` tell you. If you would rather have Claude Code refuse to start then, set `"failIfUnavailable": true` under `"sandbox"` in `~/.claude/settings.json`.
- **Some permission modes do not ask before using the network.** With `bypassPermissions`, a command connects to any address. In `auto` mode, a classifier decides instead of you.

Docker does not work in the sandbox of Claude Code, so it asks each time. That is intended: whoever may use Docker is as good as root. To have Compose always run outside the sandbox in one project, where only the usual permissions apply, add this to its `.claude/settings.local.json`:

```json
{ "sandbox": { "excludedCommands": ["docker compose *"] } }
```

`/sandbox` in Claude Code turns it off for one project. With `"enabled": false` in `~/.claude/settings.json` it stays off everywhere, also after `setup-agents.sh` runs again.

## If something goes wrong

Run `check-setup`. It starts every tool, compares the settings and lists the problems, each with the script that solves it. It changes nothing.

- **"This failed: …":** a setup script has stopped at this step; the error is further up. Fix what it says, or just try again if it was the network, with the command it names. Until everything is there, the script does not count as completed.
- **"(… is missing)":** a program from an earlier script is not there. Run that script again first, with `--force`, because it does nothing otherwise once it has completed.
- **"There is no usable checksum" or "does not match its checksum":** the file was not installed. Usually the network or GitHub had a problem; try again later.
- **"has a key that is not known here":** a vendor signs its packages with a new key. Check on its website that the key is real, then add its fingerprint to `APT_KEYS` in `lists.sh`.
- **What happened?** The scripts 00 to 04, `run-setup.sh`, `update-sys` and `update-all` record each run in `~/.local/state/dev-workstation/logs/`; show one with `less -R`. What `run-setup.sh` starts is in its own log. The last ten of each are kept.
- **"already completed":** a finished script does nothing when run again. Use `--force` to repeat it.
- **A setting was replaced:** the old file is next to the new one as `<name>.bak-<timestamp>`. Backups of GNOME settings are in `~/.local/state/dev-workstation/`, where completed scripts are recorded as well.
- **Nothing helps:** go back to the [backup of the fresh installation](virtual-machine.md#4-back-up-the-fresh-installation).

## The scripts

The comments at the top of each script describe in detail what it does and why. `lists.sh` holds what they install, `common.sh` the functions they share.

| Script | What it does |
|--------|--------------|
| `setup-00-packages.sh` | System update, packages, locale, Zsh and Bash with their tools and aliases, fonts; the VMware guest tools for the desktop in a virtual machine, or the drivers on a PC |
| `setup-01-devtools.sh` | Docker, editors, Chrome, languages, agents, GitHub and Azure CLI, Git, database and container tools |
| `setup-02-docker-images.sh` | Asks once whether to pull the Docker images (about 3 GB) |
| `setup-03-alacritty.sh` | Builds Alacritty in a container and installs it |
| `setup-04-lazyvim.sh` | LazyVim with its plugins, language servers, linters, formatters and debuggers |
| `setup-05-gnome-extensions.sh` | The Caffeine and Tiling Shell extensions with their settings |
| `setup-06-configs.sh` | Deploys `config/`: Alacritty, herdr, lazygit, GNOME settings and the dock; makes Chrome the default browser |
| `run-setup.sh` | Runs 02 to 06 one after the other and stops when one fails |
| `setup-07-git.sh` | Git identity, defaults, `delta`, notebook diffs and LFS; asks whether to log in to GitHub |
| `setup-08-azure.sh` | Asks whether to log in to Azure |
| `setup-agents.sh` | Plugins, skills and herdr integrations for Claude Code, Codex and OpenCode, and the sandbox of Claude Code; can be repeated at any time |
| `check-setup.sh` | Checks whether everything works; changes nothing |
| `update-sys.sh`, `update-all.sh`, `clean-tmp.sh` | See [Updating](updating.md) |
