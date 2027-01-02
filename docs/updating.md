# Updating

The setup scripts register commands that keep the system up to date. Open a new terminal and run one of them; back to the [overview](../README.md).

## The commands

| Command | What it updates |
|---------|-----------------|
| `update-sys` | The packages of apt, and on Ubuntu the snaps, which includes Chrome, Visual Studio Code, Docker, the GitHub and Azure CLI, and Orca |
| `update-all` | The same, plus the dev tools, languages and agents, the shell with its settings and plugins, the plugins of Neovim and the tools it uses. Asks at the start about the Docker images, and about Neovim, Alacritty and the Nerd Fonts when there is a newer version |

When something cannot be updated, both carry on with the rest. At the end they list every step: green is done, red has failed, and what was left out has no colour. Run the command again later, or use the one named behind the dash.

An update of Docker ends all running containers, and most of them do not start again by themselves: a training run, a database, a dev container with an agent in it. So both commands ask before it when there is a newer Docker and containers are running, or when Docker does not answer. `update-all` does that after its first step has read the new package lists, so a little later than its other questions. After a no, or without a terminal, everything else is updated and Docker is listed as left out. Run the command again once the containers may end. `setup-00-packages.sh --force` and `setup-01-devtools.sh --force` update Docker too, **without asking**: stop your containers first.

Start `update-all` in a terminal outside of herdr: inside, it leaves out herdr, which cannot be updated from there.

Among the red ones are package sources that are missing or switched off, for example after an upgrade to a newer release. Without its source, a program stays at its version, and apt says nothing about it.

Only one update, setup or `clean-tmp` runs at a time; a second one says so and ends. `update-all` also ends at once when a variable such as `GIT_DIR` is set in the terminal, because Git would then change another repository. It names the variable and the command to go on.

JetBrains Toolbox and the GNOME extensions update themselves. The JetBrains IDEs are updated by hand in Toolbox. At the end, `update-all` also says whether the system needs a reboot and whether there is a new LTS version of Node.js. For that one, raise `NODE_MAJOR` in `lists.sh` and run it again.

After moving or renaming the clone, start `./update-all.sh` once from its new folder. It corrects the aliases; open a new terminal afterwards.

The updates also work after an upgrade to a newer release of Ubuntu or Debian, which the setup does not know yet.

To answer the questions beforehand, set `PULL_DOCKER_IMAGES`, `UPDATE_NEOVIM`, `UPDATE_ALACRITTY`, `UPDATE_FONTS` or `UPDATE_DOCKER` to `1` or `0`. The last one also works for `update-sys`:

```bash
PULL_DOCKER_IMAGES=0 UPDATE_NEOVIM=1 update-all
```

### When a Neovim plugin breaks

`./test-languages.sh`, in the folder of the scripts, opens an example file for each language and says which language server, parser or formatter is missing. Where you have left out the extra of a language or a formatter, its examples show something as missing, and that is no fault. The plugins themselves can be put back to earlier versions.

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

That is for the plugins. When a language server or another tool stops working in Neovim, the log of the update has the version that worked before, in a line such as `pyright 1.1.413 -> 1.1.414`. This searches all logs:

```bash
grep -ah -e ' -> ' ~/.local/state/dev-workstation/logs/update-all-*.log
```

Install it again in Neovim with `:MasonInstall pyright@1.1.413`. The next `update-all` moves it to the newest version again.

### After `git pull` in this repository

`update-all` brings the shell settings and most tools up to date, but it installs no new packages from apt, npm or `uv`, and a completed setup script does nothing when you run it again. So:

1. Run `update-all`.
2. Run `check-setup`. It compares the machine with the new lists and names the script for everything that is missing. An extra of LazyVim is only shown as a note, because you may have turned it off: to add it, press `x` on it under `:LazyExtras` in Neovim.
3. Run what `check-setup` names, in the folder of the scripts, and with `--force` only where it says so. For an unfinished Neovim, for example, it does not: the script then goes on where it stopped, while `--force` would start over. For `setup-01-devtools.sh --force`:

   ```bash
   cd ~/github/octanevz/dev-workstation/linux/_shared
   ./setup-01-devtools.sh --force
   ```

4. Run `./setup-agents.sh` too when one of the notes of `check-setup` names it, for example about the sandbox, the automatic memory or the question before Docker. It adds what is missing, leaves what you have set yourself, and takes out the sandbox that earlier versions turned on for Claude Code.

On Ubuntu, earlier versions also replaced the AppArmor profile for `bwrap`. `check-setup` has a note as long as that is so. Then run `./setup-agents.sh` **first** and `./setup-00-packages.sh --force` after it, because with Ubuntu's profile every command of Claude Code fails while its sandbox is on. Sessions that are open need a restart.

`run-setup.sh --force` hands the option on to all of 02 to 06, so it replaces everything in the table below that belongs to them.

Before a newer Neovim, Alacritty or font replaces one that works, the scripts ask. Most of them only add what is missing. These also replace settings:

| Script | What `--force` replaces | Backup, and the way back |
|--------|-------------------------|--------------------------|
| `setup-00-packages.sh` | The language and the formats, and the line with the plugins in `~/.zshrc` if some are missing | Only for the formats of GNOME, [see below](#putting-the-gnome-settings-back). Set the language in the GNOME settings, and edit the line by hand |
| `setup-04-lazyvim.sh` | The whole Neovim configuration with its plugins | The old folders stay as `<name>.bak-<timestamp>`. Rename them back |
| `setup-05-gnome-extensions.sh` | The settings of Caffeine and Tiling Shell; both are turned on | [See below](#putting-the-gnome-settings-back) |
| `setup-06-configs.sh` | The configuration of Alacritty, herdr and lazygit, the GNOME settings and the whole dock, the default terminal (Alacritty) and browser (Chrome), the file picker of herdr, and on Debian "Open in Terminal" of the file manager | The files as `<name>.bak-<timestamp>` next to the new ones, also `~/.config/xdg-terminals.list` for the terminal, `~/.config/mimeapps.list` for the browser if there was one, `~/.local/bin/file-picker`, and `~/.local/share/nautilus-python/extensions/open-terminal.py`. For the GNOME settings and the dock, [see below](#putting-the-gnome-settings-back) |
| `setup-07-git.sh` | The Git settings that are in `lists.sh`, and those of `delta` | None. Copy `~/.gitconfig` first if you have changed some |

Two more replace settings every time they run. `setup-agents.sh` installs the skills of Orca again; Orca keeps the old ones in `~/.agents/.orca-skill-backups`. `update-all` replaces the files in `~/.config/dev-workstation`, without a backup: put settings of your own into `~/.zshrc`.

#### Putting the GNOME settings back

Each run of a script that changes GNOME settings writes a file with the commands that undo it, and names it at the end. They are in `~/.local/state/dev-workstation/gnome-undo/`, with date and script in the name. A setting that was not set before is reset. To undo one run:

```bash
sh ~/.local/state/dev-workstation/gnome-undo/20261229-120000-setup-06-configs
```

To undo all of them, back to the settings from before the setup, go from the newest to the oldest:

```bash
for file in $(ls -r ~/.local/state/dev-workstation/gnome-undo/*); do sh "$file"; done
```

Log out and in again for the extensions.

#### Files with your own changes

When `check-setup` only notes that a configuration file differs, compare it with the one in `config/` and take over by hand what you like.

**`languages.lua` of Neovim** has the settings for the languages, and keeps Copilot out of `.env` files. As long as you have not changed your copy, `update-all` replaces it with the current version and installs the language servers and the parsers for the colours that are new in it. A copy you have changed stays as it is, and `update-all` says so at the end. Then:

1. Compare the two, in the folder of the scripts:

   ```bash
   diff ~/.config/nvim/lua/plugins/languages.lua config/nvim/languages.lua
   ```

2. Take over the new lines by hand, or the whole file with the command `check-setup` prints, which drops your changes.
3. Run `update-all` again.

To keep your own settings apart from it, put them into another file in `~/.config/nvim/lua/plugins/`. LazyVim reads them all.

**The status line of Claude Code** works the same way: `update-all` replaces `~/.claude/statusline-command.sh` as long as you have not changed it. To compare the two, in the folder of the scripts:

```bash
diff ~/.claude/statusline-command.sh config/claude/statusline-command.sh
```

`check-setup` prints the command that takes over the one of the repository. For a status line of your own, name another script under `"statusLine"` in `~/.claude/settings.json`; the scripts leave that alone.

### Freeing disk space

`clean-tmp` removes what is only temporary:

- files in `/tmp` and `/var/tmp` that nobody has used for three days, except those a running program has open or still needs, such as Chrome and Orca, and the folder a program is working in. An open file is not spared when its name contains control characters, such as a line break
- the download caches of apt, nvm, npm, `uv`, pip and NuGet, and old Orca installers
- the source code of the parsers that Neovim has compiled, and the files that the server of GitHub Copilot has unpacked, unless Neovim is running
- programs that `npx` has installed for itself, unless they are running. It cannot see one that starts in that moment, or one that was started with an environment of its own; `npx` then downloads it again
- the environments of `pre-commit` that no project on this machine uses any more
- the Rust toolchain and build files Alacritty was built with
- the Docker build cache, if you say yes at the start; the next image builds take longer afterwards

It does not start while a setup or update is running. When something cannot be removed, it carries on and shows it in red at the end; a cache that is in use is left out. It also lists old Node.js versions, the backups the setup scripts made and the skills Orca has replaced, with their sizes. It does not delete these.

Docker images, containers, your other volumes, the trash and your project files are not touched. Your own files in `/tmp` and `/var/tmp` are not downloaded again, so keep nothing there that you still need.

To look first, run `clean-tmp --dry-run`. It lists the files it would delete from `/tmp` and `/var/tmp`, and the old Orca installers, and deletes nothing. **This is not all that a real run deletes:** the caches, the programs of `npx` and the other points above are not in the list, because they can be downloaded or built again.

## Before a big update

Shut the virtual machine down and [back it up](virtual-machine.md#back-up-the-finished-setup) first, under a new name. Going back is then a matter of minutes.
