# Setup

For Ubuntu 26.04 LTS and Debian 13 (Trixie), tested with Ubuntu 26.04.1 and Debian 13.8. The scripts in [`linux/_shared/`](../linux/_shared/) are the same for both and find out by themselves where they run. Where the two differ, this guide says so. Back to the [overview](../README.md).

## Before you start

- You need a fresh installation of Ubuntu 26.04 LTS **Desktop**, or of Debian 13 **with GNOME**, on x86-64, a user with `sudo` rights and an internet connection. [Create a virtual machine](virtual-machine.md) shows how to get there.
- Make a backup of the fresh installation, so that you can return to it.
- Leave room on the disk, see [what you need](../README.md#what-you-need-and-what-changes). Docker images alone can take tens of gigabytes.
- The interface is set to English, with German formats and a German keyboard. To change that, edit `UI_LOCALE` and `FORMATS_LOCALE` in `lists.sh` and `input-sources` in `config/dconf/gnome-settings.ini`.
- You can leave out some of the tools, see [Choose what gets installed](#choose-what-gets-installed).
- Start the scripts as your normal user, without `sudo`; they ask for the password themselves. They refuse to run on another system, and when a variable such as `GIT_DIR` is set in the terminal, because Git would then change another repository. They say which one and how to go on.
- Some choices can be made up front with environment variables:

| Variable | Script | Effect |
|----------|--------|--------|
| `REMOVE_FIREFOX=1` | `setup-00-packages.sh` | Removes Firefox (kept by default). On Ubuntu, where it is a snap, **its data goes too:** bookmarks, passwords and history are deleted |
| `PULL_DOCKER_IMAGES=1` or `0` | `setup-02-docker-images.sh`, `update-all.sh` | Pulls the Docker images or not, without asking |
| `UPDATE_FONTS`, `UPDATE_NEOVIM`, `UPDATE_ALACRITTY`, each `1` or `0` | The scripts 00, 01 and 03, `update-all.sh` | Replaces an older version that is installed or not, without asking. The setup always installs what is missing; `update-all` only updates what is there |
| `UPDATE_DOCKER=1` or `0` | `update-sys.sh`, `update-all.sh` | Updates Docker or not while containers are running, without asking, see [Updating](updating.md#the-commands) |
| `GIT_USER_NAME`, `GIT_USER_EMAIL` | `setup-07-git.sh` | Sets the Git identity without asking |

### Choose what gets installed

[`lists.sh`](../linux/_shared/lists.sh) has the lists of what is installed, and [the tools guide](tools.md) says what each entry is for. Remove what you don't want **before** you start. Removing an entry later uninstalls nothing.

- **Lists with two groups:** remove only what is under "Optional". What is under "Needed by other parts" is used by the scripts, the settings or the commit hooks. Without `opencode-ai`, nothing is set up for OpenCode.
- **Docker images:** the list is `DOCKER_IMAGES` in `setup-02-docker-images.sh`.
- **Languages and extras of Neovim:** the list is `LAZYVIM_EXTRAS`.
- **Always installed:** Google Chrome, Visual Studio Code, Orca, JetBrains Toolbox, the GitHub CLI (`gh`), the Azure CLI (`az`), Claude Code and Codex. They are not in `lists.sh`.
- **What only one system needs** is in its own `packages.sh`, for [Ubuntu](../linux/ubuntu/2604-dev/packages.sh) and [Debian](../linux/debian/13-trixie-dev/packages.sh). None of it is optional.

## Installation

Run everything from a terminal on the desktop, not over SSH, because the GNOME settings need a running session. The scripts that need it check this at the start.

When a step fails, the script stops there and says which one it was, because the next steps may need it. Solve the cause and run the same block again; it is safe to repeat and passes quickly over what is already done. Go on to the next block only when a script has completed.

### 1. Clone the repository

This installs Git first. HTTPS works without an SSH key. `--branch` is needed until the scripts are on `main`.

**With a fork,** replace the first `octanevz` in `https://github.com/octanevz/dev-workstation.git` with your GitHub name. The folder at the end stays the same, because all commands in this guide use it. Your fork needs the branch behind `--branch`: when you create the fork, turn off **Copy the `main` branch only**.

```bash
sudo apt update --error-on=any && sudo apt install -y git &&
  git clone --branch octanevz/ubuntu https://github.com/octanevz/dev-workstation.git ~/github/octanevz/dev-workstation
```

If Git says that the folder already exists, an earlier attempt got that far. If its clone had succeeded, just go on. If it had failed or was interrupted, rename the folder, for example with `mv ~/github/octanevz/dev-workstation ~/dev-workstation-old`, and run the block again. Delete the old one only when there are no changes of your own in it.

Then put a link to the cheatsheet on the desktop:

```bash
ln -sf ~/github/octanevz/dev-workstation/cheatsheet.html "$(xdg-user-dir DESKTOP)/"
```

### 2. Install the packages and the VMware guest tools

This updates the system, installs the packages and sets up the shell. In a VMware virtual machine, it also installs the guest tools for the desktop (`open-vm-tools-desktop`), which adapt the resolution to the window and share the clipboard with the host. **Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/dev-workstation/linux/_shared &&
  ./setup-00-packages.sh
```

### 3. Install the applications and dev tools

**Reboot when the script asks for it.**

```bash
cd ~/github/octanevz/dev-workstation/linux/_shared &&
  ./setup-01-devtools.sh
```

### 4. Set up the terminal, the editor and the desktop

`run-setup.sh` runs the scripts 02 to 06. It asks for your password at the start, then whether to pull the Docker images. At the end it **logs you out** when you confirm it.

```bash
cd ~/github/octanevz/dev-workstation/linux/_shared &&
  ./run-setup.sh
```

> [!NOTE]
> From now on, `Ctrl+Alt+T` opens **Alacritty**, the new default terminal. It has no title bar: move it with `Super` and the mouse. Use it for the remaining steps.

### 5. Configure Git, log in to GitHub and Azure

The first script asks for your name and email, the second whether you want to log in to GitHub and to Azure. Both logins are optional and open the browser.

```bash
cd ~/github/octanevz/dev-workstation/linux/_shared &&
  ./setup-07-git.sh && ./setup-services.sh
```

GitHub also asks whether Git may use the login. Press Enter for yes, which is selected: `git clone`, `git fetch` and `git push` then work with HTTPS addresses. If you only use SSH for Git, you can answer `n`. To allow it later, run `gh auth setup-git --hostname github.com`.

To log in later, run `./setup-services.sh` again. It only asks about the services you are not logged in to.

### 6. Set up the AI agents

This installs the plugins and skills of the agents, then logs in to Claude Code and Codex. The logins open the browser and can wait: each agent asks for its own when you first start it.

```bash
cd ~/github/octanevz/dev-workstation/linux/_shared &&
  ./setup-agents.sh && claude auth login && codex login
```

## What remains to be done by hand

Skip what you don't use. The order matters only for the first and the last step.

### 1. SSH keys

If you have no key yet, create one with `ssh-keygen -t ed25519`; Azure DevOps only takes RSA keys, from `ssh-keygen -t rsa -b 4096`. Add the content of the `.pub` file [to GitHub](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/adding-a-new-ssh-key-to-your-github-account), or [to Azure DevOps](https://learn.microsoft.com/en-us/azure/devops/repos/git/use-ssh-keys-to-authenticate).

If you have keys, copy them into `~/.ssh`. Name them as you like, best with letters, digits, `-` and `_` only. A key and its `.pub` file belong together: `work` and `work.pub`. Not possible for a key are `config`, `known_hosts`, `authorized_keys`, names that end in `.pub`, and names with `"`, `\`, `$` or control characters.

The folder is there already. It is hidden: in the file manager, open your home folder and press `Ctrl+H` to see it. Then drag the files from the host into it. If that does not work, use a shared folder of VMware:

1. In VMware, open the settings of the virtual machine, **Options**, **Shared Folders**. Choose **Always enabled**, add the folder on the host that has the keys, give it the name `keys` and tick **Read-only**.
2. In the virtual machine, mount it and copy your keys, here `work` and `work.pub`:

   ```bash
   sudo mkdir -p /mnt/hgfs
   sudo vmhgfs-fuse .host:/ /mnt/hgfs -o ro,allow_other
   cp -i /mnt/hgfs/keys/work /mnt/hgfs/keys/work.pub ~/.ssh/
   sudo umount /mnt/hgfs
   ```

3. Remove the folder in the settings of VMware again and choose **Disabled**. Otherwise, every program in the virtual machine could read it.

Now run this in a terminal on the desktop:

```bash
~/github/octanevz/dev-workstation/linux/_shared/setup-ssh.sh
```

- It asks which key is for GitHub and which for Azure DevOps. "None" leaves a service out.
- GNOME opens a window for the passphrase of every key. **Tick "Automatically unlock this key whenever I'm logged in"** each time, and nothing asks for it again. If a key has no `.pub` file, the terminal asks once more.
- It tests the keys, creates `~/.ssh/config`, and switches this clone to SSH. For Azure DevOps, the test needs the SSH address of one of your repositories.
- If there is a `~/.ssh/config` already, it stays as it is, and the script shows what belongs into it.
- With drag and drop, VMware keeps copies of the files. The script finds those of your private keys and asks whether to delete them.

Run it again whenever you add a key; GNOME then only asks for the new one.

`gh repo clone` uses HTTPS and the login to GitHub, which needs no key. To have it clone with SSH instead: `gh config set git_protocol ssh --host github.com`.

The passphrases are in the GNOME keyring, encrypted with your login password. It opens when you log in with that password. With automatic login, GNOME asks for it instead. While you are logged in, every program you start can use the keys.

### 2. Google Chrome

Start it and sign in, then turn on sync. It brings your bookmarks, passwords and extensions. Do this first among the applications, because the other logins open in Chrome.

### 3. Visual Studio Code

Click the gear at the bottom left, choose **Backup and Sync Settings** and sign in with GitHub or Microsoft. This brings your settings and extensions. Without a backup, install at least the extensions **Dev Containers** and **Docker**.

### 4. JetBrains Toolbox and the IDEs

1. Open **JetBrains Toolbox** and log in with your JetBrains account.
2. Install the IDEs you need from its list, for example Rider or PyCharm. Later, update them there by hand as well.
3. Turn on settings sync in the first IDE you start.

If the icon of Toolbox is missing in the dock, open it from the application list, right-click its icon and pin it. Don't run `setup-06-configs.sh --force` for that: it replaces the whole dock.

### 5. Orca

1. Start **Orca** and add a repository from your disk.
2. Choose the agent it starts by default. It finds Claude Code, Codex and, if you kept it, OpenCode, and uses their logins.

### 6. Logins in the terminal

| What | Command |
|------|---------|
| Claude Code and Codex, if you skipped them | `claude auth login`, `codex login` |
| Codex, to let it run the hook of herdr | `codex`, then `/hooks` |
| OpenCode, if you kept it | `opencode auth login` |
| GitHub Copilot in Neovim | `nvim`, then `:Copilot auth` |
| GitHub and Azure, if you skipped them | `~/github/octanevz/dev-workstation/linux/_shared/setup-services.sh` |
| Docker Hub or another registry, for private images | `docker login`, for example `docker login ghcr.io` |

`setup-agents.sh` adds a hook to Codex with which herdr reopens its conversations after a restart. Codex only runs it once you have approved it under `/hooks`. After an update has changed the hook, it can ask again.

### 7. A browser for Claude Code

Optional, for web projects. With the MCP server of Playwright, Claude Code can look at the pages it builds: it opens them in Chrome, clicks through them, reads the errors of the console and takes screenshots. Add it for all your projects:

```bash
claude mcp add --scope user playwright -- npx -y @playwright/mcp@latest --headless --isolated
```

Then start a new session and ask for it, for example: "Open localhost:5173 and check the console."

- **Each session gets a browser of its own,** without a window and without the logins of your Chrome. So several sessions can use it in the same folder, which the official plugin `playwright` cannot do.
- **It runs outside the sandbox,** and `npx` always fetches its latest version. Claude Code asks before it uses it, depending on the permission mode.
- **Screenshots and logs** go into the folder `.playwright-mcp` of the project, which Git ignores by itself. You can delete it at any time.

To remove it: `claude mcp remove --scope user playwright`.

### 8. Check the result

Open a new terminal and run:

```bash
check-setup
```

It lists what does not work yet, and what solves it.

Optionally, try out the updates as well. Right after the setup there is little to update, so this mostly shows that they work on your machine:

```bash
update-all
```

It asks a few questions first; no is fine for all of them. At the end it lists every step, and none should be red. [Updating](updating.md) says more, also about keeping it all current later.

Then make [a second backup](virtual-machine.md#back-up-the-finished-setup).

## Developing in containers

This machine is meant for editing code and controlling Docker; projects are built, run and tested in containers. That is why large toolchains such as Rust are not installed.

The language servers of Neovim run on the machine and only see libraries on its disk:

- **JavaScript and TypeScript:** keep `node_modules` in the project folder.
- **Python:** keep the environment in the project folder as `.venv` and add a `pyrightconfig.json` with `{ "venvPath": ".", "venv": ".venv" }`.
- **C#:** projects for older .NET versions can be edited and built here, but only run in a container that has their version.
- **Rust:** you get highlighting and crate versions. For everything else, run Neovim [in a container](#neovim-in-a-development-container) that has `rust-analyzer`; the configuration turns the rest on by itself.

VS Code avoids the question with its Dev Containers extension, which works entirely inside the container. From a terminal, and for the agents, `devcontainer up` and `devcontainer exec` use the same `devcontainer.json`. The command `devcontainer` comes from the npm package `@devcontainers/cli`, which is optional in `lists.sh`; the example below needs it.

### Neovim in a development container

This example is for Rust. Save it as `.devcontainer/devcontainer.json` in the project, with the name of your image:

```json
{
  "image": "YOUR-IMAGE",
  "mounts": [
    "source=${localEnv:HOME}/.config/nvim,target=/mnt/nvim-config,type=bind,readonly"
  ],
  "postCreateCommand": "mkdir -p ~/.config && cp -rT /mnt/nvim-config ~/.config/nvim"
}
```

The container gets a copy of your configuration when it is created, because Neovim writes the versions of its plugins into it. The one on the machine stays as it is. A mount only counts when the container is created: after a change in this file, or to get a newer configuration, add `--remove-existing-container` to the first command.

The user of the image needs the same number as yours, which `id -u` prints, usually 1000. With another one, it can neither read your configuration nor write to the project. The image has to have these on the `PATH` of that user:

- `rust-analyzer`, `cargo` and `rustc`, and the source code of the standard library. With `rustup`: `rustup component add rust-analyzer rust-src`
- Neovim, in the version of this machine if possible, `git` and `curl`
- what the plugins compile and install their tools with: a C compiler, `tree-sitter`, `tar`, `unzip`, Node.js with `npm`, and Python with `venv`
- `rg` and `fd` for the search

Then, in the folder of the project:

```bash
devcontainer up --workspace-folder . &&
  devcontainer exec --workspace-folder . nvim
```

The first start takes a few minutes, because the plugins and tools are downloaded into the container. Those for languages the image does not have, such as `csharpier` for C#, report an error, which does no harm.

## The sandbox of the agents

Claude Code and Codex run their shell commands in a sandbox: these can write only to the project and a few caches, and Claude Code asks before they reach a new address in the network. That catches mistakes, but it is no protection from a malicious repository.

Two limits you should know:

- **If the sandbox cannot start, Claude Code runs the commands without it.** `/status` and `check-setup` tell you. If you would rather have Claude Code refuse to start then, set `"failIfUnavailable": true` under `"sandbox"` in `~/.claude/settings.json`.
- **Some permission modes do not ask before using the network.** With `bypassPermissions`, a command connects to any address. In `auto` mode, a classifier decides instead of you.

### Git and the Azure CLI

The sandbox hides `~/.ssh` and `~/.azure` and blocks the SSH agent, so Git over SSH and `az` have no login in it. That is why `setup-agents.sh` has Claude Code run `git fetch`, `git pull`, `git push` and `az` outside of it, where they work as in your terminal. They are under `"excludedCommands"` in `~/.claude/settings.json`.

- **Whether Claude Code asks before that** depends on the permission mode. To be asked before every push, also with `--dangerously-skip-permissions`, add `"Bash(git push *)"` to `"ask"` under `"permissions"` in that file.
- **Nothing limits these commands:** `az` can do all that your account can, and Git runs the hooks of the repository, such as those before a push. Claude Code can write to files that such hooks run.
- **These commands have to stand alone.** Combined with a command that is not in the list, by `&&`, `;`, `||` or a pipe, they start in the sandbox and can fail there with a message about a missing key or login. Examples are `git commit … && git push`, `git push 2>&1 | tail -3` and `cd <folder> && git push`. The same happens with `git -C <folder> push`, because it does not start with `git push`. Your keys are fine then: tell Claude Code to run `git push` by itself, in the folder of the project.
- **Another command that needs a login,** such as `git clone` or `git ls-remote` over SSH, can be added to the list, for example as `"git clone *"`.
- **If you take one of the four out,** the next run of `setup-agents.sh` adds it again.

### The AppArmor profile on Ubuntu

With Ubuntu's own AppArmor profile for `bwrap`, the program that makes the sandbox, every command of Claude Code fails in it with `apply-seccomp: … Permission denied`. So on Ubuntu, `setup-00-packages.sh` tests whether the sandbox works. If not, it puts [the profile from the documentation of Claude Code](https://code.claude.com/docs/en/sandbox-troubleshooting) into `/etc/apparmor.d/bwrap` and turns off Ubuntu's, `bwrap-userns-restrict`, with a link in `/etc/apparmor.d/disable/`. When that does not help, it puts Ubuntu's back. Debian needs none of this.

**What it costs:** Ubuntu wants to keep programs from getting a user namespace with full rights, because mistakes in the kernel can be easier to exploit from there. With the new profile, every program can get one through `bwrap`, as on Debian, which has no such restriction.

**To undo it,** which leaves Claude Code without a working sandbox:

```bash
sudo rm /etc/apparmor.d/bwrap /etc/apparmor.d/disable/bwrap-userns-restrict
sudo apparmor_parser -r /etc/apparmor.d/bwrap-userns-restrict
```

`setup-00-packages.sh --force` makes the change again. If you have a profile of your own in `/etc/apparmor.d/bwrap`, it changes nothing and says so.

### Claude Code and Docker

Docker does not work in the sandbox. So `setup-agents.sh` has Claude Code run `docker` commands outside of it, and **ask you each time**. This also holds in `auto` mode and with `--dangerously-skip-permissions`. In the mode `dontAsk`, which never asks, Claude Code refuses these commands instead.

> [!WARNING]
> Whoever may use Docker is as good as root on this machine, because a container can mount the whole disk. So look at the command before you say yes, and at what it starts, such as a Compose file that Claude has just changed.

The question is no complete protection: the rule only knows commands that are written as `docker …`, not `/usr/bin/docker` or a script that calls Docker. Those start in the sandbox and fail there. Claude Code can then try them again outside, and whether it asks before that depends on the permission mode.

The command also has to stand alone. Combined with one that is not under `"excludedCommands"`, as in `docker ps | grep <name>` or `cd <folder> && docker compose up -d`, it asks as well, but still starts in the sandbox and fails there. `docker ps --filter name=<name>` and `docker compose --project-directory <folder> up -d` run outside at once.

**Without the question:** in `~/.claude/settings.json`, take `"Bash(docker *)"` out of `"ask"` under `"permissions"` and put it into `"allow"` there. `setup-agents.sh` then leaves it that way. Claude Code has the rights of root after that, also when a malicious repository misleads it. A rule under `"allow"` alone changes nothing, not even for a single command such as `docker ps`, because `"ask"` goes first.

### Turning the sandbox off

`/sandbox` in Claude Code turns it off for one project. With `"enabled": false` in `~/.claude/settings.json` it stays off everywhere, also after `setup-agents.sh` runs again.

## If something goes wrong

Run `check-setup`. It starts the command line tools, looks whether the applications with a window are there, compares the settings and lists the problems, each with what solves it. It changes no settings; the tools it starts may write to their own logs and caches.

The command only exists in a new terminal after `setup-00-packages.sh`. Before that, and in Bash, start it with its path:

```bash
~/github/octanevz/dev-workstation/linux/_shared/check-setup.sh
```

- **"This failed: …":** a setup script has stopped at this step; the error is further up. Fix what it says, or just try again if it was the network, with the command it names. Until everything is there, the script does not count as completed.
- **"(… is missing)":** a program from an earlier script is not there. Run that script again first, with `--force`, because it does nothing otherwise once it has completed.
- **"There is no usable checksum" or "does not match its checksum":** the file was not installed. Usually the network or GitHub had a problem; try again later.
- **"has a key that is not known here":** a vendor signs its packages with a new key. Check on its website that the key is real, then add its fingerprint to `APT_KEYS` in `lists.sh`.
- **"is no longer trusted":** the fingerprint of an installed key is not in `APT_KEYS` any more. `update-sys` upgrades no packages until the key and the sources that use it are gone; the message has the command.
- **"which apt does not use":** a package source is missing or switched off, see [Updating](updating.md). Run the script named behind the dash. On a newer release, where the setup does not run, open the file of the source in `/etc/apt/sources.list.d`, remove `Enabled: no`, and write the suite that the message names behind `Suites:`.
- **What happened?** The scripts 00 to 04, `run-setup.sh`, `update-sys` and `update-all` record a run in `~/.local/state/dev-workstation/logs/` when you start it in a terminal; show one with `less -R`. What one of them starts is in its log too. A completed script that you start without `--force` ends without a log, and without the program `script` there is none. The last ten of each are kept.
- **"… is running already":** only one setup, update or `clean-tmp` runs at a time. Wait until the other one has finished.
- **"already completed":** a finished script does nothing when run again. Use `--force` to repeat it.
- **A setting was replaced:** the old file is next to the new one as `<name>.bak-<timestamp>`. For the GNOME settings, there is [a command that puts them back](updating.md#putting-the-gnome-settings-back). There is no backup of the Git settings, of the language, and of the files in `~/.config/dev-workstation`, see [what `--force` replaces](updating.md#after-git-pull-in-this-repository).
- **Nothing helps:** [go back to a backup](virtual-machine.md#restore-the-backup).

## The scripts

The comments at the top of each script describe in detail what it does and why. `lists.sh` holds what they install, `common.sh` the functions they share. What is different on a system is in a folder of its own: [`linux/ubuntu/2604-dev/`](../linux/ubuntu/2604-dev/) and [`linux/debian/13-trixie-dev/`](../linux/debian/13-trixie-dev/).

| Script | What it does |
|--------|--------------|
| `setup-00-packages.sh` | System update, packages, on Ubuntu the AppArmor profile for the sandbox of Claude Code, locale, Zsh with its tools and aliases, fonts, the folder `~/.ssh`; the VMware guest tools for the desktop in a virtual machine, or the drivers on a PC |
| `setup-01-devtools.sh` | Docker, editors, Chrome, languages, agents, GitHub and Azure CLI, Git, database and container tools |
| `setup-02-docker-images.sh` | Asks once whether to pull the Docker images (about 3 GB), and shows the free space |
| `setup-03-alacritty.sh` | Builds Alacritty in a container and installs it |
| `setup-04-lazyvim.sh` | LazyVim with its plugins, language servers, linters, formatters and debuggers |
| `setup-05-gnome-extensions.sh` | The Caffeine and Tiling Shell extensions with their settings; on Debian, it also turns on the dock, the desktop icons, the tray icons and the theme of the top bar |
| `setup-06-configs.sh` | Deploys `config/`: Alacritty, herdr, lazygit, GNOME settings and the dock; makes Chrome the default browser |
| `run-setup.sh` | Runs 02 to 06 one after the other and stops when one fails; hands `--force` on to them |
| `setup-07-git.sh` | Git identity, defaults, `delta`, notebook diffs and LFS |
| `setup-services.sh` | Asks for GitHub and Azure whether to log in; GitHub asks whether Git may use its login; can be repeated at any time |
| `setup-agents.sh` | Plugins, skills and herdr integrations for Claude Code, Codex and OpenCode, the sandbox of Claude Code with its rules for Docker, and its status line; can be repeated at any time |
| `setup-ssh.sh` | Permissions, passphrases, configuration and test of the SSH keys in `~/.ssh`, and SSH for this clone; can be repeated at any time |
| `check-setup.sh` | Checks whether everything works; changes no settings |
| `test-languages.sh` | Opens an example file for each language in Neovim, and says which language server, parser or formatter is missing. Started by hand, for example after an update of the plugins. What belongs to an extra you have left out counts as missing too, and that is no fault |
| `update-sys.sh`, `update-all.sh`, `clean-tmp.sh` | See [Updating](updating.md) |
