# Debian 13 (Trixie)

The scripts are in [`linux/debian/13-trixie-dev/`](../linux/debian/13-trixie-dev/). Back to the [overview](../README.md). This setup is smaller than the [Ubuntu one](ubuntu.md).

## Before you start

- You need a fresh Debian 13 installation with GNOME on x86-64, a user with `sudo` rights and an internet connection. [Create a virtual machine](virtual-machine.md) shows how to get there.
- Make a backup of the fresh installation, so that you can return to it.

## Installation

### 1. Clone the repository

This installs Git first. HTTPS works without an SSH key.

```bash
sudo apt update && sudo apt install -y git &&
  git clone https://github.com/octanevz/desktop-environment.git ~/github/octanevz/desktop-environment
```

### 2. Install the packages and the VMware guest tools

This updates the system, installs the packages, including the VMware guest tools for the desktop (`open-vm-tools-desktop`), and sets up Zsh. **Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/desktop-environment/linux/debian/13-trixie-dev &&
  ./setup_0_packages.sh
```

### 3. Install the applications and dev tools

**Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/desktop-environment/linux/debian/13-trixie-dev &&
  ./setup_1_devtools.sh
```

### 4. Run the optional scripts

Pick the ones you want. Start `claude` once and log in before you install its plugins.

| Script | What it does |
|--------|--------------|
| `setup_2_claude_code_plugins.sh` | Installs the Claude Code plugins |
| `setup_3_jetbrains_toolbox.sh` | Installs JetBrains Toolbox |
| `setup_4_docker_images.sh` | Pulls the PostgreSQL and Jupyter images (about 3 GB) |

After that, see [Updating](updating.md) for keeping it all current.
