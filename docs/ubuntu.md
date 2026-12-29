# Ubuntu 26.04 LTS

The scripts are in [`linux/ubuntu/2604-dev/`](../linux/ubuntu/2604-dev/). Back to the [overview](../README.md).

## Before you start

- You need a fresh Ubuntu 26.04 LTS **Desktop** installation on x86-64, a user with `sudo` rights and an internet connection. [Create a virtual machine](virtual-machine.md) shows how to get there.
- Make a backup of the fresh installation, so that you can return to it.
- Leave room for Docker: its images can take tens of gigabytes.
- The interface is set to English, with German formats and a German keyboard. To change that, edit the locale section of `setup-00-packages.sh` and `input-sources` in `config/dconf/gnome-settings.ini`.
- Some choices can be made up front with environment variables:

| Variable | Script | Effect |
|----------|--------|--------|
| `REMOVE_FIREFOX_SNAP=1` | `setup-00-packages.sh` | Removes the Firefox snap (kept by default) |
| `PULL_DOCKER_IMAGES=1` or `0` | `setup-02-docker-images.sh`, `update-all.sh` | Pulls the Docker images or not, without asking |
| `GIT_USER_NAME`, `GIT_USER_EMAIL` | `setup-07-git.sh` | Sets the Git identity without asking |

## Installation

Run everything from a terminal on the desktop, not over SSH, because the GNOME settings need a running session.

When something fails, the scripts carry on with the rest and list at the end what is missing. Run the same block again to retry only that; it is safe to repeat.

### 1. Clone the repository

This installs Git first and puts a link to the cheatsheet on the desktop. HTTPS works without an SSH key. `--branch` is needed until the Ubuntu scripts are on `main`.

```bash
sudo apt update && sudo apt install -y git &&
  git clone --branch octanevz/ubuntu https://github.com/octanevz/dev-workstation.git ~/github/octanevz/dev-workstation &&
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

`run-setup.sh` runs the scripts 02 to 06. The first one asks whether to pull the Docker images. At the end it **logs you out** when you confirm it.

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
  { ./setup-07-git.sh; ./setup-08-azure.sh; }
```

To log in later, run `./setup-07-git.sh --force` for GitHub or `az login` for Azure.

### 6. Set up the AI agents

This installs the plugins and skills of the agents, then logs in to Claude Code and Codex. The logins open the browser and can wait: each agent asks for its own when you first start it.

```bash
cd ~/github/octanevz/dev-workstation/linux/ubuntu/2604-dev &&
  { ./setup-agents.sh; claude auth login; codex login; }
```

## What remains to be done by hand

- **SSH keys:** restore them into `~/.ssh`, then switch this clone to SSH:

  ```bash
  git -C ~/github/octanevz/dev-workstation remote set-url origin git@github.com:octanevz/dev-workstation.git
  ```

- **Copilot in Neovim:** run `:Copilot auth` once.
- **Applications:** sign in to Chrome, Visual Studio Code (Settings Sync) and JetBrains Toolbox.

After that, see [Updating](updating.md) for keeping it all current.

## Developing in containers

This machine is meant for editing code and controlling Docker; projects are built, run and tested in containers. That is why large toolchains such as Rust are not installed.

The language servers of Neovim run on the machine and only see libraries on its disk:

- **JavaScript and TypeScript:** keep `node_modules` in the project folder.
- **Python:** keep the environment in the project folder as `.venv` and add a `pyrightconfig.json` with `{ "venvPath": ".", "venv": ".venv" }`.
- **C#:** projects for older .NET versions can be edited and built here, but only run in a container that has their version.
- **Rust:** you get highlighting and crate versions. For everything else, run Neovim in a container that has `rust-analyzer`; the configuration turns the rest on by itself.

VS Code avoids the question with its Dev Containers extension, which works entirely inside the container. From a terminal, and for the agents, `devcontainer up` and `devcontainer exec` use the same `devcontainer.json`.

## The sandbox of the agents

Claude Code and Codex run their shell commands in a sandbox: these can write only to the project and a few caches, and need your permission to reach the network. That catches mistakes, but it is no protection from a malicious repository.

Docker does not work in the sandbox of Claude Code, so it asks each time. That is intended: whoever may use Docker is as good as root. To have Compose always run outside the sandbox in one project, where only the usual permissions apply, add this to its `.claude/settings.local.json`:

```json
{ "sandbox": { "excludedCommands": ["docker compose *"] } }
```

`/sandbox` in Claude Code turns it off for one project. With `"enabled": false` in `~/.claude/settings.json` it stays off everywhere, also after `setup-agents.sh` runs again.

## If something goes wrong

Run `check-setup`. It starts every tool, compares the settings and lists the problems, each with the script that solves it. It changes nothing.

- **"Not everything could be set up":** the list names what is missing; the errors are further up. Fix what it says, or just try again if it was the network, and run the script again without `--force`. Until everything is there, it does not count as completed and ends with exit code 1.
- **"skipped, because … is missing":** a program from an earlier script is not there. Run that script again first.
- **What happened?** The scripts 00 to 04, `update-sys` and `update-all` record each run in `~/.local/state/dev-workstation/logs/`; show one with `less -R`. The last ten of each are kept.
- **"already completed":** a finished script does nothing when run again. Use `--force` to repeat it.
- **A setting was replaced:** the old file is next to the new one as `<name>.bak-<timestamp>`. Backups of GNOME settings are in `~/.local/state/dev-workstation/`, where completed scripts are recorded as well.
- **Nothing helps:** go back to the [backup of the fresh installation](virtual-machine.md#4-back-up-the-fresh-installation).

## The scripts

The comments at the top of each script describe in detail what it does and why.

| Script | What it does |
|--------|--------------|
| `setup-00-packages.sh` | System update, packages, locale, Zsh and its tools, fonts; the VMware guest tools for the desktop in a virtual machine, or the drivers on a PC |
| `setup-01-devtools.sh` | Docker, editors, Chrome, languages, agents, GitHub and Azure CLI, Git, database and container tools, `update-*`, `clean-tmp` and `check-setup` aliases |
| `setup-02-docker-images.sh` | Asks once whether to pull the Docker images (about 3 GB) |
| `setup-03-alacritty.sh` | Builds Alacritty in a container and installs it |
| `setup-04-lazyvim.sh` | LazyVim with its plugins, language servers, linters, formatters and debuggers |
| `setup-05-gnome-extensions.sh` | The Caffeine and Tiling Shell extensions with their settings |
| `setup-06-configs.sh` | Deploys `config/`: Alacritty, herdr, lazygit, GNOME settings and the dock; makes Chrome the default browser |
| `run-setup.sh` | Runs 02 to 06 one after the other, carries on when one fails, and lists those that did not complete |
| `setup-07-git.sh` | Git identity, defaults, `delta`, notebook diffs and LFS; asks whether to log in to GitHub |
| `setup-08-azure.sh` | Asks whether to log in to Azure |
| `setup-agents.sh` | Plugins, skills and herdr integrations for Claude Code, Codex and OpenCode, and the sandbox of Claude Code; can be repeated at any time |
| `check-setup.sh` | Checks whether everything works; changes nothing |
| `update-sys.sh`, `update-all.sh`, `clean-tmp.sh` | See [Updating](updating.md) |
