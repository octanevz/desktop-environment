# Updating

The setup scripts register two commands per system. Open a new terminal and run one of them; back to the [overview](../README.md).

## Ubuntu

| Command | What it updates |
|---------|-----------------|
| `update-sys` | Ubuntu packages and snaps, which includes Chrome, Visual Studio Code, Docker and the GitHub and Azure CLI |
| `update-all` | The same, plus the dev tools, languages and agents, the shell, tmux and Neovim plugins and the tools Neovim uses. Asks at the start whether to update the Docker images too |

Three things are left out on purpose:

- **Neovim:** run `setup-01-devtools.sh --force`.
- **Alacritty:** raise `ALACRITTY_VERSION` in `setup-03-alacritty.sh` and run it with `--force`.
- **Nerd Fonts:** they stay as installed.

If a Neovim plugin breaks after an update, copy `~/.local/state/desktop-environment/lazyvim/lazy-lock.json.previous` over `~/.config/nvim/lazy-lock.json` and run `:Lazy restore` in Neovim.

## Debian

| Command | What it updates |
|---------|-----------------|
| `upd` | Debian packages, which includes Chrome, Visual Studio Code and Docker |
| `updall` | The same, plus the global npm packages and Claude Code |

## Before a big update

Shut the virtual machine down and [back it up](virtual-machine.md#4-back-up-the-fresh-installation) first. Going back is then a matter of minutes.
