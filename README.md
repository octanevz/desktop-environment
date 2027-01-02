<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <img src="assets/logo-light.svg" alt="Dev Workstation" width="480">
  </picture>
</h1>

An opinionated setup that turns a fresh Ubuntu or Debian installation into a complete development workstation, with as little manual work as possible.

**Tested with Ubuntu 26.04.1 LTS and Debian 13.8 in containers, and an earlier state with Ubuntu in a virtual machine.** [What was tested, and how](docs/testing.md).

## Is this for you?

Different folks, different needs. These scripts install the tools one developer likes, configured the way that developer likes them. Check thoroughly whether that suits you before you run anything. There are two good ways to use this repository:

- **Fork it** and change it to fit your needs. This is the recommended way. [The guide](docs/setup.md#1-clone-the-repository) says what to change in its commands then.
- **Build your own** and use this one as inspiration.

> [!WARNING]
> The scripts have been tested in containers. On Ubuntu, their state of 2027-01-01 also had a run in a virtual machine, with everything except the SSH keys. Later changes, such as the agents without sandboxes and the question before an update of Docker, were not part of it: [what is still open](docs/testing.md#checks-in-a-real-virtual-machine). For Debian, the whole run is. They have never run on a PC or laptop that runs Linux directly. A virtual machine is the recommended way to use them: if something goes wrong, you go back to a backup and nothing else is affected.

**Which tools do you use?** I'd be happy to hear what works for you and what is worth adding here, whether tools, settings or anything else. [Open an issue](https://github.com/octanevz/dev-workstation/issues) and tell me.

## What you get

The same on Ubuntu 26.04 LTS and Debian 13 (Trixie):

| | |
|---|---|
| **Shell** | Zsh with Oh My Zsh, `atuin`, `fzf`, `zoxide`, `direnv` and many terminal tools |
| **Terminal** | Alacritty, herdr |
| **Editors** | Neovim with LazyVim, Visual Studio Code, JetBrains Toolbox |
| **Containers** | Docker with Compose, `lazydocker`, `dive`, `hadolint` |
| **Docker images** (optional) | Jupyter, PyTorch, PostgreSQL |
| **Languages** | Python (`uv`, Ruff), Node.js LTS, latest .NET; Neovim is set up for these and for Rust and SQL |
| **AI agents** | Claude Code, Codex, OpenCode and Orca ADE, with plugins and skills |
| **Git and cloud** | `lazygit`, `delta`, the CLIs of GitHub, Azure, AWS, OVHcloud and Runpod, readable notebook diffs |
| **Desktop** | GNOME settings, tiling, dock, Google Chrome, GIMP |

[Tools, settings and reasons](docs/tools.md) lists everything the setup installs, how it is configured and why.

## What you need, and what changes

- **A 64-bit PC with an Intel or AMD processor** (x86-64). ARM is currently not supported.
- **A fresh installation with the GNOME desktop** and a user with `sudo` rights.
- **Disk space:** plan for at least 60 GB, and more for your own Docker images.
- **An internet connection:** several gigabytes are downloaded.

The setup also changes defaults you may be used to:

- The interface is English, with **German formats and a German keyboard**. [Before you start](docs/setup.md#before-you-start) shows where to change that.
- **Zsh** becomes the default shell, **Alacritty** the terminal, **Chrome** the browser and **Neovim** the editor in the terminal.
- The dock, the look and several shortcuts of GNOME are replaced. Debian gets the desktop of Ubuntu, with the same shortcuts. The old settings are saved.
- **The screen no longer locks by itself,** because the host does that for a virtual machine.
- **Your user joins the group `docker`,** so that Docker works without `sudo`. Every program you start then has a way to the rights of root.
- **Claude Code and Codex run without a sandbox, on purpose,** so that your logins work for them. The virtual machine is the protection layer, so [back it up regularly](docs/virtual-machine.md#back-up-regularly). [The guide](docs/setup.md#what-the-agents-may-do) says what it does not protect.

## Getting started

1. [Create a virtual machine](docs/virtual-machine.md), install Ubuntu or Debian in it and back it up. Skip this if you already have one.
2. [Run the setup scripts](docs/setup.md). They are the same for both systems.
3. Do what remains to be done by hand, such as SSH keys, logins and the first start of some applications. [The guide](docs/setup.md#what-remains-to-be-done-by-hand) lists it.

## Daily use

- `update-all` [keeps everything up to date](docs/updating.md), `clean-tmp` frees disk space.
- [`cheatsheet.html`](cheatsheet.html) lists the shortcuts and commands. Open it in a browser; it works offline.
- Projects are [developed in containers](docs/setup.md#developing-in-containers). Agents can [do their whole work there](docs/setup.md#agents-in-a-container) too, up to the pull request.

## If something goes wrong

Run `check-setup`, or `~/github/octanevz/dev-workstation/linux/_shared/check-setup.sh` as long as that command does not exist yet. It lists what does not work and which script solves it. [More help](docs/setup.md#if-something-goes-wrong) is in the guide.

## Development

The commit hooks run shfmt, shellcheck, markdownlint, Prettier, Ruff and gitleaks, all of which the setup installs, and check that the scripts agree with their lists. Turn them on once per clone:

```bash
pre-commit install
```

The shell formatting style is in `.editorconfig`, so `shfmt -w <file>` needs no flags. When a tool or setting changes, change it in `docs/tools.md` too, and a shortcut in `cheatsheet.html`.

The scripts are in [`linux/_shared/`](linux/_shared/), what differs between the releases of Ubuntu and Debian in a folder for each, and [the project context](context/project-context.md#adding-a-release) says how to add one.

[`CLAUDE.md`](CLAUDE.md) and [`context/project-context.md`](context/project-context.md) give AI agents the context of the project: scope, decisions and conventions.

In Claude Code, `/review-setup` reviews the setup together with Codex and writes `findings.md` and `ideas.md` into `docs/review/`, which Git ignores. Move what you do not want to "Considered but dropped", then `/fix-findings` and `/implement-ideas` work off the rest.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
