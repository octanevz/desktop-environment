# Updating

The setup scripts register commands that keep the system up to date. Open a new terminal and run one of them; back to the [overview](../README.md).

## Ubuntu

| Command | What it updates |
|---------|-----------------|
| `update-sys` | Ubuntu packages and snaps, which includes Chrome, Visual Studio Code, Docker and the GitHub and Azure CLI |
| `update-all` | The same, plus the dev tools, languages and agents, the shell with its settings and plugins, the plugins of Neovim and the tools it uses. Asks at the start about the Docker images, and about Neovim, Alacritty and the Nerd Fonts when there is a newer version |

When something cannot be updated, both carry on with the rest. At the end they list every step: green is done, red has failed, and what was left out has no colour. Run the command again later, or use the one named next to the step.

JetBrains Toolbox and the GNOME extensions update themselves. At the end, `update-all` also says whether Ubuntu needs a reboot and whether there is a new LTS version of Node.js. For that one, raise `NODE_MAJOR` in `lists.sh` and run it again.

After moving or renaming the clone, start `./update-all.sh` once from its new folder. It corrects the aliases; open a new terminal afterwards.

To answer the questions beforehand, set `PULL_DOCKER_IMAGES`, `UPDATE_NEOVIM`, `UPDATE_ALACRITTY` or `UPDATE_FONTS` to `1` or `0`:

```bash
PULL_DOCKER_IMAGES=0 UPDATE_NEOVIM=1 update-all
```

### When a Neovim plugin breaks

Before each update that changes something, `update-all` saves the versions of all plugins. The last five of these files are kept, with date and time in the name. A file holds the versions from **before** the update at that time.

1. List them:

   ```bash
   ls ~/.local/state/dev-workstation/lazyvim/
   ```

2. Choose the file of the update that broke the plugin. If you don't know which one it was, start with the newest and go back.
3. Copy it over the current one, with its name in place of the date here:

   ```bash
   cp ~/.local/state/dev-workstation/lazyvim/lazy-lock-20261229-120000.json ~/.config/nvim/lazy-lock.json
   ```

4. Run `:Lazy restore` in Neovim and restart it.

### After `git pull` in this repository

`update-all` brings the shell settings and most tools up to date, but it installs no new packages from apt, npm or `uv`, and a completed setup script does nothing when you run it again. So:

1. Run `update-all`.
2. Run `check-setup`. It compares the machine with the new lists and names the script for everything that is missing.
3. Run that script with `--force`. Most of them only add what is missing. Two replace something, after saving the old state:

| Script | What `--force` replaces |
|--------|-------------------------|
| `setup-04-lazyvim.sh` | The whole Neovim configuration with its plugins. The old folders stay as `<name>.bak-<timestamp>` |
| `setup-06-configs.sh` | The configuration of Alacritty, herdr and lazygit, the GNOME settings and the whole dock |

When `check-setup` only notes that a configuration file differs, compare it with the one in `config/` and take over by hand what you like.

### Freeing disk space

`clean-tmp` removes what is only temporary:

- files in `/tmp` and `/var/tmp` that nobody has used for three days, except those a running program has open or still needs, such as Chrome and Orca
- the download caches of apt, nvm, npm, `uv` and NuGet, and old Orca installers
- the Rust toolchain and build files Alacritty was built with
- the Docker build cache, if you say yes at the start; the next image builds take longer afterwards

It does not start while a setup or update is running. When something cannot be removed, it carries on and shows it in red at the end; a cache that is in use is left out. It also lists old Node.js versions and the backups the setup scripts made, with their sizes. It does not delete these.

Docker images, containers, your other volumes, the trash and your project files are not touched. Your own files in `/tmp` and `/var/tmp` are not downloaded again, so keep nothing there that you still need.

## Debian

| Command | What it updates |
|---------|-----------------|
| `upd` | Debian packages, which includes Chrome, Visual Studio Code and Docker |
| `updall` | The same, plus the global npm packages and Claude Code |

## Before a big update

Shut the virtual machine down and [back it up](virtual-machine.md#4-back-up-the-fresh-installation) first. Going back is then a matter of minutes.
