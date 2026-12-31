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
  git clone https://github.com/octanevz/dev-workstation.git ~/github/octanevz/dev-workstation
```

### 2. Install the packages and the VMware guest tools

This updates the system, installs the packages, including the VMware guest tools for the desktop (`open-vm-tools-desktop`), and sets up Zsh. **Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/dev-workstation/linux/debian/13-trixie-dev &&
  ./setup_0_packages.sh
```

### 3. Install the applications and dev tools

**Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/dev-workstation/linux/debian/13-trixie-dev &&
  ./setup_1_devtools.sh
```

### 4. Run the optional scripts

Pick the ones you want. Start `claude` once and log in before you install its plugins.

| Script | What it does |
|--------|--------------|
| `setup_2_claude_code_plugins.sh` | Installs the Claude Code plugins |
| `setup_3_jetbrains_toolbox.sh` | Installs JetBrains Toolbox |
| `setup_4_docker_images.sh` | Pulls the PostgreSQL and Jupyter images (about 3 GB) |

## SSH keys

Copy your keys from your backup into `~/.ssh`. SSH refuses private keys that others can read, so set the permissions. The second command only changes files that start like a private key:

```bash
chmod 700 ~/.ssh
find ~/.ssh -maxdepth 1 -type f -exec sh -c 'head -n 1 "$1" | grep -qxE -e "-----BEGIN ([A-Z]+ )?PRIVATE KEY-----"' sh {} \; -exec chmod 600 {} +
```

If you have no key yet, create one with `ssh-keygen -t ed25519` and [add the public key to GitHub](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/adding-a-new-ssh-key-to-your-github-account).

Add the key to the SSH agent, so that you enter its passphrase only once, and test the connection. Use the name of your own key if it is another one. If `ssh-add` finds no agent, log out and in once.

```bash
ssh-add ~/.ssh/id_ed25519
ssh -T git@github.com
```

- The first time, SSH asks whether the key of the server is right. Compare it with [the fingerprints GitHub publishes](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints), and answer `yes` only if it is one of them.
- `Hi <your name>! You've successfully authenticated, but GitHub does not provide shell access.` is the right answer. The command still ends with exit code 1, which your prompt may show as an error.

Then switch this clone to SSH. With a fork, put your GitHub name after the colon here too, or the clone would no longer lead to your fork:

```bash
git -C ~/github/octanevz/dev-workstation remote set-url origin git@github.com:octanevz/dev-workstation.git
```

## After that

See [Updating](updating.md) for keeping it all current.
