# Desktop Environment Setup Scripts

Scripts that turn a fresh Linux installation into a complete development workstation, with as little manual work as possible.

> **Important:** These scripts are tailored to one person's setup and preferences. Don't run them blindly. Read them first, then fork the repository and adapt it to your needs.

| Setup | Location |
|-------|----------|
| [Ubuntu 26.04 LTS](#ubuntu-2604-lts) | `linux/ubuntu/2604-dev/` |
| [Debian 13 (Trixie)](#debian-13-trixie) | `linux/debian/13-trixie-dev/` |

[`cheatsheet.html`](cheatsheet.html) lists the shortcuts and commands of the Ubuntu setup. Open it in a browser; it works offline.

## Ubuntu 26.04 LTS

### What you get

- **Shell:** Zsh with Oh My Zsh, `atuin` history, `fzf`, `zoxide` and `direnv`, plus terminal tools such as `ripgrep`, `bat`, `eza` and `btop`
- **Terminal:** Alacritty built from source, tmux and herdr
- **Editors:** Neovim with LazyVim (the default in the shell), Visual Studio Code, JetBrains Toolbox
- **Containers:** Docker with Compose, `lazydocker`, `dive` and `hadolint`; optional images for Jupyter, PyTorch and PostgreSQL
- **Languages:** Python (`uv`, Ruff), Node.js LTS (`nvm`), the latest .NET LTS and the latest .NET
- **AI agents:** Claude Code, Codex, OpenCode and Orca ADE, with plugins and skills
- **Git:** sensible defaults, `lazygit`, `delta`, the GitHub CLI and readable notebook diffs
- **Desktop:** GNOME settings, tiling, dock, Google Chrome and GIMP

### Before you start

- You need a fresh Ubuntu 26.04 LTS **Desktop** installation on x86-64, a user with `sudo` rights and an internet connection. A virtual machine is fine.
- Leave room for Docker: its images can take tens of gigabytes.
- The interface is set to English, with German formats and a German keyboard. To change that, edit the locale section of `setup-00-packages.sh` and `input-sources` in `config/dconf/gnome-settings.ini`.
- Some choices can be made up front with environment variables:

| Variable | Script | Effect |
|----------|--------|--------|
| `REMOVE_FIREFOX_SNAP=1` | `setup-00-packages.sh` | Removes the Firefox snap (kept by default) |
| `PULL_DOCKER_IMAGES=1` or `0` | `setup-02-docker-images.sh`, `update-all.sh` | Pulls the Docker images or not, without asking |
| `GIT_USER_NAME`, `GIT_USER_EMAIL` | `setup-07-git.sh` | Sets the Git identity without asking |

### Installation

Run everything from a terminal on the desktop, not over SSH, because the GNOME settings need a running session. Each block stops at the first script that fails.

1. Install Git and clone the repository. HTTPS works without an SSH key:

   ```bash
   sudo apt update && sudo apt install -y git &&
     git clone https://github.com/octanevz/desktop-environment.git ~/github/octanevz/desktop-environment
   ```

2. Install the packages and set up the shell:

   ```bash
   cd ~/github/octanevz/desktop-environment/linux/ubuntu/2604-dev &&
     ./setup-00-packages.sh # reboot when prompted
   ```

3. Install the applications and dev tools:

   ```bash
   cd ~/github/octanevz/desktop-environment/linux/ubuntu/2604-dev &&
     ./setup-01-devtools.sh # reboot when prompted
   ```

4. Set up Docker images, terminal, editor and desktop:

   ```bash
   cd ~/github/octanevz/desktop-environment/linux/ubuntu/2604-dev &&
     ./setup-02-docker-images.sh && # asks whether to pull the images
     ./setup-03-alacritty.sh &&
     ./setup-04-lazyvim.sh &&
     ./setup-05-gnome-extensions.sh &&
     ./setup-06-configs.sh # logs out when prompted
   ```

5. Log in to GitHub, then configure Git. Without the login, `setup-07-git.sh` reports itself as incomplete:

   ```bash
   cd ~/github/octanevz/desktop-environment/linux/ubuntu/2604-dev &&
     gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web &&
     ./setup-07-git.sh # asks for your name and email
   ```

6. Log in to the agents, then install their plugins and skills:

   ```bash
   cd ~/github/octanevz/desktop-environment/linux/ubuntu/2604-dev &&
     claude auth login &&
     codex login &&
     ./setup-agents.sh
   ```

### What remains to be done by hand

- **SSH keys:** restore them into `~/.ssh`, then switch this clone to SSH:

  ```bash
  git -C ~/github/octanevz/desktop-environment remote set-url origin git@github.com:octanevz/desktop-environment.git
  ```

- **Copilot in Neovim:** run `:Copilot auth` once.
- **Applications:** sign in to Chrome, Visual Studio Code (Settings Sync) and JetBrains Toolbox.

### Updating

| Command | What it updates |
|---------|-----------------|
| `update-sys` | Ubuntu packages and snaps |
| `update-all` | The same, plus the dev tools, languages, agents, and shell, tmux and Neovim plugins. Asks at the start whether to update the Docker images too |

Three things are left out on purpose. For Neovim, run `setup-01-devtools.sh --force`. For Alacritty, raise `ALACRITTY_VERSION` in `setup-03-alacritty.sh` and run it with `--force`. The Nerd Fonts stay as installed.

### If something goes wrong

- **A script stopped:** fix what it reports and run it again. It is safe to repeat.
- **"already completed":** a finished script does nothing when run again. Use `--force` to repeat it.
- **"has not completed yet":** the numbered scripts have to run in order. Run the one it names first.
- **It ended as incomplete:** something was skipped, such as a login. The script says what; fix that and run it again.
- **A setting was replaced:** the old file is next to the new one as `<name>.bak-<timestamp>`. Backups of GNOME settings are in `~/.local/state/desktop-environment/`, where completed scripts are recorded as well.

### The scripts

The comments at the top of each script describe in detail what it does and why.

| Script | What it does |
|--------|--------------|
| `setup-00-packages.sh` | System update, packages, locale, Zsh and its tools, fonts, drivers or VMware guest tools |
| `setup-01-devtools.sh` | Docker, editors, Chrome, languages, agents, Git and container tools, `update-*` aliases |
| `setup-02-docker-images.sh` | Asks once whether to pull the Docker images (about 3 GB) |
| `setup-03-alacritty.sh` | Builds Alacritty in a container and installs it |
| `setup-04-lazyvim.sh` | LazyVim with its plugins |
| `setup-05-gnome-extensions.sh` | The Caffeine and Tiling Shell extensions with their settings |
| `setup-06-configs.sh` | Deploys `config/`: tmux, Alacritty, herdr, GNOME settings and the dock |
| `setup-07-git.sh` | Git identity, defaults, `delta`, notebook diffs, LFS and GitHub credentials |
| `setup-agents.sh` | Plugins and skills for Claude Code, Codex and OpenCode; can be repeated at any time |
| `update-sys.sh`, `update-all.sh` | See [Updating](#updating) |

## Debian 13 (Trixie)

Run the scripts in this order, with a new terminal after each reboot:

```bash
cd ~/github/octanevz/desktop-environment/linux/debian/13-trixie-dev
chmod +x *.sh
./setup_0_packages.sh # reboot when prompted
./setup_1_devtools.sh # reboot when prompted
```

| Script | What it does |
|--------|--------------|
| `setup_0_packages.sh` | System update, packages, Zsh with Oh My Zsh |
| `setup_1_devtools.sh` | Docker, Chrome, Visual Studio Code, Node.js 24, .NET 10, Claude Code, `upd` and `updall` aliases |
| `setup_2_claude_code_plugins.sh` | Claude Code plugins (optional) |
| `setup_3_jetbrains_toolbox.sh` | JetBrains Toolbox (optional) |
| `setup_4_docker_images.sh` | PostgreSQL and Jupyter images (optional) |
| `upd.sh` | Updates the Debian packages |
| `updall.sh` | The same, plus the global npm packages and Claude Code |

## Development

The commit hooks run shfmt, shellcheck, markdownlint, Prettier, Ruff and gitleaks, all of which the Ubuntu setup installs. Turn them on once per clone:

```bash
pre-commit install
```

The shell formatting style is in `.editorconfig`, so `shfmt -w <file>` needs no flags. When a shortcut changes in `config/`, change it in `cheatsheet.html` too.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
