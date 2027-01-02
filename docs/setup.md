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

| Variable | Default | Script | Effect |
|----------|---------|--------|--------|
| `REMOVE_FIREFOX` | `0` | `setup-00-packages.sh` | `1` removes Firefox. On Ubuntu, where it is a snap, **its data goes too:** bookmarks, passwords and history are deleted |
| `PULL_DOCKER_IMAGES` | It asks | `setup-02-docker-images.sh`, `update-all.sh` | Pulls the Docker images with `1`, or not with `0` |
| `UPDATE_FONTS`, `UPDATE_NEOVIM`, `UPDATE_ALACRITTY` | It asks when there is a newer version | The scripts 00, 01 and 03, `update-all.sh` | `1` replaces an older version that is installed, `0` keeps it. The setup always installs what is missing; `update-all` only updates what is there |
| `UPDATE_DOCKER` | It asks when there is a newer version and containers are running | `update-sys.sh`, `update-all.sh` | `1` updates Docker all the same, `0` does not, see [Updating](updating.md#the-commands) |
| `GIT_USER_NAME`, `GIT_USER_EMAIL` | It asks, and suggests what Git has already | `setup-07-git.sh` | Sets the Git identity |

Where it asks, Enter means no, and so does a run without a terminal. For the Git identity, both take what Git has already; without a terminal and without an identity, the script stops.

### Choose what gets installed

[`lists.sh`](../linux/_shared/lists.sh) has the lists of what is installed, and [the tools guide](tools.md) says what each entry is for. Remove what you don't want **before** you start. Removing an entry later uninstalls nothing.

- **Lists with two groups:** remove only what is under "Optional". What is under "Needed by other parts" is used by the scripts, the settings or the commit hooks. Without `opencode-ai`, nothing is set up for OpenCode.
- **Docker images:** the list is `DOCKER_IMAGES` in `setup-02-docker-images.sh`.
- **Languages and extras of Neovim:** the list is `LAZYVIM_EXTRAS`.
- **Always installed:** Google Chrome, Visual Studio Code, Orca, JetBrains Toolbox, the GitHub CLI (`gh`), the Azure CLI (`az`), the AWS CLI (`aws`), Claude Code and Codex. They are not in `lists.sh`.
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

Now, before the first script, is the time to change the [language, formats and keyboard](#before-you-start) and to [choose what gets installed](#choose-what-gets-installed).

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

The login to GitHub is for `gh`, for example for pull requests and issues. Git does not get it: Git and `gh repo clone` reach your private repositories with the [SSH keys](#1-ssh-keys), so only after `setup-ssh.sh`. If you want no keys, let Git use the login with HTTPS addresses instead:

```bash
gh auth setup-git --hostname github.com &&
  gh config set git_protocol https --host github.com
```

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
| Docker Hub or another registry, for private images | `docker login`, for example `docker login ghcr.io`. GitHub wants your user name there, and as the password [a classic token](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry) with `read:packages` to pull, or `write:packages` to push |

`setup-agents.sh` adds a hook to Codex with which herdr reopens its conversations after a restart. Codex only runs it once you have approved it under `/hooks`. After an update has changed the hook, it can ask again.

### 7. A browser for Claude Code

Optional, for web projects. With the MCP server of Playwright, Claude Code can look at the pages it builds: it opens them in Chrome, clicks through them, reads the errors of the console and takes screenshots. Add it for all your projects:

```bash
claude mcp add --scope user playwright -- npx -y @playwright/mcp@latest --headless --isolated
```

Then start a new session and ask for it, for example: "Open localhost:5173 and check the console."

- **Each session gets a browser of its own,** without a window and without the logins of your Chrome. So several sessions can use it in the same folder, which the official plugin `playwright` cannot do.
- **`npx` always fetches its latest version.** Claude Code asks before it uses it, depending on the permission mode.
- **Screenshots and logs** without a name of their own go into the folder `.playwright-mcp` of the project, which Git ignores by itself. You can delete it at any time. A file with a name goes into the project, where the next commit can pick it up. So ask for names such as `.playwright-mcp/dashboard.png`.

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
- **C#:** a project that only targets an older .NET version can be edited and built here, but only runs in a container that has that version. With a `global.json`, it builds here if an installed SDK fits its `version` and `rollForward`; `latestFeature` stays within the major version. If none fits, build it in its container too.
- **Rust:** you get highlighting and crate versions. For everything else, run Neovim [in a container](#neovim-in-a-development-container) that has `rust-analyzer`; the configuration turns the rest on by itself.

VS Code avoids the question with its Dev Containers extension, which works entirely inside the container. From a terminal, and for the agents, `devcontainer up` and `devcontainer exec` use the same `devcontainer.json`. The command `devcontainer` comes from the npm package `@devcontainers/cli`, which is optional in `lists.sh`; the example below needs it.

> [!WARNING]
> VS Code [forwards your SSH agent](https://code.visualstudio.com/remote/advancedcontainers/sharing-git-credentials) into the containers it opens. Programs there cannot read the keys, but as long as VS Code is connected, they can use them, for example to push to every repository the keys reach. So open only projects you trust that way.
>
> `devcontainer up` and `devcontainer exec` do not forward it, but they are for projects you trust as well: a `devcontainer.json` can run commands on this machine, before there is a container. They also do not isolate an agent, which can change the project folder with its `.git` and so run commands on this machine. Where that matters, use [a container for agents](#agents-in-a-container), and for code you do not trust, [one without logins and folders](#a-repository-you-do-not-trust).

Optionally, limit what VS Code shares of the logins for HTTPS, with `"dev.containers.gitCredentialHelperConfigLocation": "none"` and `"github.gitAuthentication": false` in its settings. The second one also ends its automatic login to GitHub for Git on this machine. Neither stops the SSH agent.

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

### Agents in a container

An agent can also do the whole work in a container: write the code, run it, push it and create the pull request. That suits projects that only run there, such as machine learning. A container started with the command below has none of the logins of this machine, so it gets its own. Do not open it with VS Code or attach VS Code to it, because that [can bring your SSH agent in](#developing-in-containers). You need an image with `git`, `gh`, the agents, and a user with the same number as yours, which `id -u` prints. That user has to own a folder `~/.codex` in the image, or the volume below belongs to root.

**Once:**

1. Create a [fine-grained token](https://github.com/settings/personal-access-tokens) on GitHub, for **only the repositories in question** and with an end date. Give it read and write access to **Contents** and **Pull requests**, and to **Workflows** if the agents may change GitHub Actions. Do not use the login of `gh` on this machine, which reaches all your repositories.
2. Run `claude setup-token`. It prints a token for Claude Code that is valid for a year, and needs a paid plan of Claude.
3. Write both into a file outside of every project, which only you can read. With `--clean -n`, Neovim starts without Copilot, which could send the tokens along, and keeps neither an undo history nor a swap file with them:

   ```bash
   install -m 600 /dev/null ~/.config/agents.env
   nvim --clean -n ~/.config/agents.env
   ```

   Docker takes the values as they are, so write them **without quotes**, also the name with its space:

   ```text
   GH_TOKEN=github_pat_…
   CLAUDE_CODE_OAUTH_TOKEN=sk-ant-…
   GIT_AUTHOR_NAME=Your Name
   GIT_AUTHOR_EMAIL=you@example.com
   GIT_COMMITTER_NAME=Your Name
   GIT_COMMITTER_EMAIL=you@example.com
   ```

4. On GitHub, add a [ruleset](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets) to each repository that lets changes into `main` only through a pull request, because the token could push there. For private repositories, this needs a paid plan. The pull requests come from your account, so you cannot approve them yourself there.

   **This stops a push, but not a merge:** the same token can merge the pull request the agent has just created, without anybody having looked at it. If only reviewed changes may get into `main`, it takes three things:

   - The ruleset requires an approval by somebody else.
   - It dismisses approvals when new commits are pushed.
   - The agents get the token of an account that cannot bypass the ruleset. With an account of their own, you can approve their pull requests. It has to be a member of the organization that owns the repository, because [fine-grained tokens do not work for mere collaborators](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens#fine-grained-personal-access-tokens-limitations).
5. For Codex, turn on the login with a device code in the security settings of ChatGPT.

**For each agent,** make a clone of its own, with a full HTTPS address as below, because the token does not work with SSH. `gh` lends Git its login for this one command. A worktree is not enough: its `.git` only names a folder of the main clone, which the container does not see.

```bash
gh repo clone --no-upstream https://github.com/OWNER/PROJECT.git ~/agents/PROJECT-1 &&
  docker -H unix:///var/run/docker.sock run -it --rm --env-file ~/.config/agents.env \
    -v ~/agents/PROJECT-1:/work/PROJECT-1 -w /work/PROJECT-1 \
    -v codex-login:/home/USER/.codex \
    YOUR-IMAGE bash
```

- `--no-upstream` only matters for a fork: the pull requests then go to the fork, and not to the original project.
- `-H unix:///var/run/docker.sock` is the Docker of this machine. Without it, the tokens would go to another one that you have selected with `docker context use`.

> [!WARNING]
> **The clone is for the container alone.** On this machine, do not `cd` into it, and do not use Git or an editor there. A program in the container can change the `.git` of the clone so that Git runs a command of its choice, and the prompt of Zsh already calls Git after a `cd`. That command would run as you, with your files, logins and keys. Get the result through the pull request.

`USER` is the user of the image. Give each clone a folder of its own in the container too, as here `/work/PROJECT-1`: all containers share the conversations of Codex in the volume, and `codex resume --last` picks the last one of the current folder.

Then, in the container:

```bash
gh auth setup-git
[ -e ~/.claude.json ] || echo '{"hasCompletedOnboarding":true}' > ~/.claude.json
codex login --device-auth
```

The first two are needed in every new container. The first has Git use the token. The second skips the login menu of Claude Code, which would otherwise come in spite of the token; do not log in there, or the container gets your full login. Anthropic does not document this setting, so it can change. The third command shows a code to enter in the browser, and is only needed once, because the volume `codex-login` keeps the login. Start `claude` or `codex` after that, and have each agent work on a branch of its own.

- **Every program in the container can read the tokens,** and the login of Codex in the volume, and send them elsewhere. That is why they should reach as little as possible.
- **If a token gets out,** a new one alone is not enough, because the old one stays valid. Delete the one of GitHub in [its settings](https://github.com/settings/personal-access-tokens), and revoke the one of Claude Code at <https://claude.ai/settings/claude-code>. Then write the new ones into the file with `nvim --clean -n ~/.config/agents.env`, and start the containers again.
- **If a container may have been taken over,** for example by a malicious package, replace all three logins. The volume, the clones of all containers that share it, and the repositories on GitHub can have been changed too:
  1. Stop all containers with that volume. This lists them:

     ```bash
     docker -H unix:///var/run/docker.sock ps --filter volume=codex-login
     ```

  2. Delete the token of GitHub and revoke the one of Claude Code, as above.
  3. Log Codex out, in a new container from an image you trust. It gets nothing but the login, because the settings in the volume could be damaged or malicious:

     ```bash
     docker -H unix:///var/run/docker.sock run --rm -v codex-login:/old:ro YOUR-IMAGE \
       sh -c '[ -f /old/auth.json ] && cp /old/auth.json ~/.codex/ && codex logout'
     ```

     This asks OpenAI to revoke the login, but also says "Successfully logged out" when that has failed. You cannot check it: the [active sessions](https://help.openai.com/en/articles/20001257-managing-active-sessions-in-chatgpt) of ChatGPT do not show this login, and a new login does not prove that the old one has ended. So report it to OpenAI in any case, also when the command fails or prints nothing, because it found no login: [the form for unauthorized activity](https://openai.com/form/appeal/).
  4. Delete all clones that were used with this volume, and the volume itself, with the conversations of Codex:

     ```bash
     docker -H unix:///var/run/docker.sock volume rm codex-login
     ```

  5. Look through every repository the token could reach, for commits, branches, pull requests and workflows that are not yours, as [GitHub advises](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/preventing-unauthorized-access). Remove the cause as well, such as the malicious package, or a new clone brings it back.
  6. Only then write new tokens into the file, make fresh clones, and log in to Codex again, as the first time.
- **The settings of this setup do not apply there.** The agents have their defaults, without the status line, the plugins and the question before Docker. The sandbox of Codex usually cannot start in a container. There, the container itself is the limit: `codex --sandbox danger-full-access` starts it without one.
- **No Docker socket in the container,** because that would give the agent the rights of root on this machine.

## What the agents may do

Claude Code and Codex run their commands as you do in your terminal: with your files, your logins and your keys. So `git push`, `gh`, `az` and everything else with a login works for them too. **Nothing keeps a command inside the project.** What is left are the questions an agent asks before it runs something, and how many these are depends on its permission mode.

- **Claude Code** asks as its mode says: `/permissions` shows the rules, `Shift+Tab` changes the mode. With `bypassPermissions`, it asks before hardly anything except Docker. To be asked before `git push` too, also with `bypassPermissions`, add `"Bash(git push *)"` to `"ask"` under `"permissions"` in `~/.claude/settings.json`. The rule only knows commands that begin with `git push`, not `git -C <folder> push`. What stops a push to a branch for certain is a rule on GitHub or Azure DevOps that only lets changes in through a pull request, and that your account cannot bypass.
- **Codex** mostly asks when a command wants to leave its sandbox. Without one, it only asks before commands it takes for dangerous, such as `rm -rf`, and before simple `docker` commands, [but not before all of them](#the-agents-and-docker).

> [!IMPORTANT]
> The sandboxes of the agents are **off on purpose: the virtual machine is the protection layer.** What an agent breaks, it breaks in there, and a backup brings it back. So [back the machine up regularly](virtual-machine.md#back-up-regularly), and push your work often. Do not use this setup for agents on a computer that runs Linux directly, unless you [turn the sandboxes on](#why-the-sandboxes-are-off) and know their limits.

The virtual machine protects the host, but not everything:

- **What your logins reach** is outside of it: repositories on GitHub and Azure DevOps, resources in Azure. A backup does not undo a forced push or a deleted resource. Protect important branches with rules there, and only log in to what you need.
- **Shared folders of VMware** are files of the host. Turn them off when you do not need them, or make them read-only.
- **What has left the machine stays out:** an agent that is misled can send files or keys elsewhere.

### A repository you do not trust

Use a container without any login and without a folder of this machine, and clone the repository inside it. `YOUR-IMAGE` is the one for [the agents](#agents-in-a-container), but leave out their login commands:

```bash
docker run -it --rm YOUR-IMAGE bash
```

A folder that the container can write to would not be safe: a program in there could change its `.git`, and with that [run commands on this machine](#agents-in-a-container). If the clone needs a login, make it on this machine, mount it read-only with `-v ~/agents/PROJECT-1:/mnt/PROJECT-1:ro`, and copy it inside the container with `cp -r /mnt/PROJECT-1 ~/`.

An agent that needs a login there belongs into a virtual machine of its own. That protects this machine, but the code can still read the logins you make in that virtual machine.

### Why the sandboxes are off

Both agents have a sandbox that lets commands write only to the project and to folders for temporary files. Logins do not work in it, so `git push`, `gh` and `az` fail there, and so does Docker. That of Claude Code hides `~/.ssh` and `~/.azure`, and blocks the SSH agent and the keyring. That of Codex hides no files, but has no network. That of Claude Code is off by default. `setup-agents.sh` turns off that of Codex, unless you have set `sandbox_mode` or `default_permissions` yourself.

**To turn them on,** which `setup-agents.sh` leaves that way:

- **Claude Code:** `/sandbox`, for one project. It needs the package `socat`. On Ubuntu, it also needs [another AppArmor profile](https://code.claude.com/docs/en/sandbox-troubleshooting), which lifts a protection of the whole system: every program can then get a user namespace with full rights. With `/sandbox` alone, commands can still run outside of it:
  - When a command fails in the sandbox, Claude Code can run it again without one, in `auto` mode and with `bypassPermissions` without a question. `"allowUnsandboxedCommands": false` prevents that.
  - When the sandbox cannot start, all commands run without one. With `"failIfUnavailable": true`, Claude Code does not start then.

  Both belong under `"sandbox"` in `~/.claude/settings.json`. Even so, the sandbox is no full protection against [a repository you do not trust](#a-repository-you-do-not-trust).
- **Codex:** `sandbox_mode = "workspace-write"` in `~/.codex/config.toml`, in place of the line that is there. Commands can then write only to the project and to the folders for temporary files, and have no network by default. They can still **read every file you can read,** your SSH keys and saved logins included. To limit that too, use [the permissions of Codex](https://learn.chatgpt.com/docs/permissions).

`check-setup` has a note when one of them is on in the settings for all projects. It does not see a sandbox that you have turned on with `/sandbox`, because that only counts for one project: there, `/sandbox` shows the state. The plugin [`codex-debate`](https://github.com/octanevz/codex-debate) always starts Codex in a read-only sandbox, whatever these settings say. That is what `bubblewrap` is installed for.

### The agents and Docker

`setup-agents.sh` has both agents ask you before they use Docker:

- **Claude Code asks each time** before it runs a `docker` command, also in `auto` mode and with `--dangerously-skip-permissions`. In the mode `dontAsk`, it does not run the command.
- **Codex only asks before simple commands,** such as `docker ps` or `cd app && docker compose up -d`. With `codex exec`, or with its questions turned off, it does not run these. **Many everyday commands can run without a question:** as soon as there is a redirection, a variable, `$(…)` or a wildcard such as `*` anywhere in the command line, Codex does not see the `docker` in it. It can still ask for another reason, such as an `rm -rf` in the same line or a project you have marked as not trusted. Examples are `docker run -v "$PWD:/work" …` and `docker ps > list.txt`.

> [!WARNING]
> Whoever may use Docker is as good as root on this machine, because a container can mount the whole disk. So look at the command before you say yes, and at what it starts, such as a Compose file that the agent has just changed.

The question is no complete protection in Claude Code either: the rules only know commands that are written as `docker …`, and for Codex also as `/usr/bin/docker …`. A script that calls Docker, or `sh -c 'docker …'`, gets past them and has the rights of root. Whether Claude Code asks before such a command depends on the permission mode; Codex only asks if it has another reason to.

**Without the question:**

- **Claude Code:** in `~/.claude/settings.json`, take `"Bash(docker *)"` out of `"ask"` under `"permissions"` and put it into `"allow"` there. A rule under `"allow"` alone changes nothing, not even for a single command such as `docker ps`, because `"ask"` goes first.
- **Codex:** in `~/.codex/rules/dev-workstation.rules`, write `"allow"` in place of `"prompt"`. Here too, a rule for a single command, which Codex can add when you say yes, changes nothing, because the strictest one wins. OpenAI calls these rules experimental.

`setup-agents.sh` then leaves it that way. The agent has the rights of root after that, also when a malicious repository misleads it.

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
| `setup-00-packages.sh` | System update, packages, locale, Zsh with its tools and aliases, fonts, the folder `~/.ssh`; the VMware guest tools for the desktop in a virtual machine, or the drivers on a PC |
| `setup-01-devtools.sh` | Docker, editors, Chrome, languages, agents, the CLIs of GitHub, Azure, AWS, OVHcloud and Runpod, Git, database and container tools |
| `setup-02-docker-images.sh` | Asks once whether to pull the Docker images (about 3 GB), and shows the free space |
| `setup-03-alacritty.sh` | Builds Alacritty in a container and installs it |
| `setup-04-lazyvim.sh` | LazyVim with its plugins, language servers, linters, formatters and debuggers |
| `setup-05-gnome-extensions.sh` | The Caffeine and Tiling Shell extensions with their settings; on Debian, it also turns on the dock, the desktop icons, the tray icons and the theme of the top bar |
| `setup-06-configs.sh` | Deploys `config/`: Alacritty, herdr, lazygit, GNOME settings and the dock; makes Chrome the default browser |
| `run-setup.sh` | Runs 02 to 06 one after the other and stops when one fails; hands `--force` on to them |
| `setup-07-git.sh` | Git identity, defaults, `delta`, notebook diffs and LFS |
| `setup-services.sh` | Asks for GitHub and Azure whether to log in; can be repeated at any time |
| `setup-agents.sh` | Plugins, skills and herdr integrations for Claude Code, Codex and OpenCode; for the first two also the rules for Docker, no sandbox and no automatic memory, and the status line of Claude Code; can be repeated at any time |
| `setup-ssh.sh` | Permissions, passphrases, configuration and test of the SSH keys in `~/.ssh`, and SSH for this clone; can be repeated at any time |
| `check-setup.sh` | Checks whether everything works; changes no settings |
| `test-languages.sh` | Opens an example file for each language in Neovim, and says which language server, parser or formatter is missing. Started by hand, for example after an update of the plugins. What belongs to an extra you have left out counts as missing too, and that is no fault |
| `update-sys.sh`, `update-all.sh`, `clean-tmp.sh` | See [Updating](updating.md) |
