# Updating

The setup scripts register commands that keep the system up to date. Open a new terminal and run one of them; back to the [overview](../README.md).

## Ubuntu

| Command | What it updates |
|---------|-----------------|
| `update-sys` | Ubuntu packages and snaps, which includes Chrome, Visual Studio Code, Docker and the GitHub and Azure CLI |
| `update-all` | The same, plus the dev tools, languages and agents, the shell and Neovim plugins and the tools Neovim uses. Asks at the start whether to update the Docker images too |

When something cannot be updated, `update-all` carries on with the rest and lists it at the end. Run it again later, or use the command it names.

After moving or renaming the clone, start `./update-all.sh` once from its new folder. It corrects the aliases; open a new terminal afterwards.

At the end it also says whether Ubuntu needs a reboot and whether a newer Neovim or Alacritty is out.

Three things are left out on purpose:

- **Neovim:** run `setup-01-devtools.sh --force`.
- **Alacritty:** run `ALACRITTY_VERSION=v<version> ./setup-03-alacritty.sh --force`, or raise the version in the script.
- **Nerd Fonts:** they stay as installed.

If a Neovim plugin breaks after an update, copy `~/.local/state/dev-workstation/lazyvim/lazy-lock.json.previous` over `~/.config/nvim/lazy-lock.json` and run `:Lazy restore` in Neovim.

### Freeing disk space

`clean-tmp` removes what is only temporary:

- files in `/tmp` and `/var/tmp` that nobody has used for three days, except those a running program has open or still needs, such as Chrome and Orca
- the download caches of apt, nvm, npm and uv, and old Orca installers
- the Rust toolchain and build files Alacritty was built with
- the Docker build cache, if you say yes at the start; the next image builds take longer afterwards

At the end it lists old Node.js versions and the backups the setup scripts made, with their sizes. It does not delete these.

Docker images, containers, your other volumes, the trash and your project files are not touched. Your own files in `/tmp` and `/var/tmp` are not downloaded again, so keep nothing there that you still need.

## Debian

| Command | What it updates |
|---------|-----------------|
| `upd` | Debian packages, which includes Chrome, Visual Studio Code and Docker |
| `updall` | The same, plus the global npm packages and Claude Code |

## Before a big update

Shut the virtual machine down and [back it up](virtual-machine.md#4-back-up-the-fresh-installation) first. Going back is then a matter of minutes.
