# Dev Workstation

An opinionated setup that turns a fresh Ubuntu or Debian installation into a complete development workstation, with as little manual work as possible.

## Is this for you?

Different folks, different needs. These scripts install the tools one developer likes, configured the way that developer likes them. Check thoroughly whether that suits you before you run anything. There are two good ways to use this repository:

- **Fork it** and change it to fit your needs. This is the recommended way. [The guide](docs/ubuntu.md#1-clone-the-repository) says what to change in its commands then.
- **Build your own** and use this one as inspiration.

> [!WARNING]
> The scripts have only been tested in virtual machines in VMware Workstation, never on a PC or laptop that runs Linux directly. A virtual machine is therefore the recommended way to use them. If something goes wrong, you go back to a backup and nothing else is affected.

**Which tools do you use?** I'd be happy to hear what works for you and what is worth adding here, whether tools, settings or anything else. [Open an issue](https://github.com/octanevz/dev-workstation/issues) and tell me.

## What you get

| | Ubuntu 26.04 LTS | Debian 13 (Trixie) |
|---|---|---|
| **Shell** | Zsh with Oh My Zsh, `atuin`, `fzf`, `zoxide`, `direnv` and many terminal tools | Zsh with Oh My Zsh |
| **Terminal** | Alacritty, herdr | The one Debian ships |
| **Editors** | Neovim with LazyVim, Visual Studio Code, JetBrains Toolbox | Visual Studio Code, JetBrains Toolbox (optional) |
| **Containers** | Docker with Compose, `lazydocker`, `dive`, `hadolint` | Docker with Compose |
| **Docker images** (optional) | Jupyter, PyTorch, PostgreSQL | Jupyter, PyTorch, PostgreSQL |
| **Languages** | Python (`uv`, Ruff), Node.js LTS, latest .NET; Neovim is set up for these and for Rust, SQL and Solidity | Node.js 24, .NET 10 |
| **AI agents** | Claude Code, Codex, OpenCode and Orca ADE, with plugins and skills | Claude Code with plugins, Codex |
| **Git and cloud** | `lazygit`, `delta`, GitHub CLI, Azure CLI, readable notebook diffs | |
| **Desktop** | GNOME settings, tiling, dock, Google Chrome, GIMP | Google Chrome, GIMP |

[Tools, settings and reasons](docs/tools.md) lists everything the Ubuntu setup installs, how it is configured and why.

## What you need, and what changes

- **A 64-bit PC with an Intel or AMD processor** (x86-64). ARM does not work.
- **A fresh installation with the GNOME desktop** and a user with `sudo` rights.
- **Disk space:** plan for at least 60 GB, and more for your own Docker images.
- **An internet connection:** several gigabytes are downloaded.

The Ubuntu setup also changes defaults you may be used to:

- The interface is English, with **German formats and a German keyboard**. [Before you start](docs/ubuntu.md#before-you-start) shows where to change that.
- **Zsh** becomes the default shell, **Alacritty** the terminal, **Chrome** the browser and **Neovim** the editor in the terminal.
- The dock, the look and several shortcuts of GNOME are replaced. The old settings are saved.
- **The screen no longer locks by itself,** because the host does that for a virtual machine.
- **Your user joins the group `docker`,** so that Docker works without `sudo`. Every program you start then has a way to the rights of root.

## Getting started

1. [Create a virtual machine](docs/virtual-machine.md), install Ubuntu or Debian in it and back it up. Skip this if you already have one.
2. Run the setup scripts: [Ubuntu 26.04 LTS](docs/ubuntu.md) or [Debian 13 (Trixie)](docs/debian.md).
3. Do what remains to be done by hand, such as SSH keys, logins and the first start of some applications. [The guide for Ubuntu](docs/ubuntu.md#what-remains-to-be-done-by-hand) lists it. On Debian, set up [the SSH keys](docs/debian.md#ssh-keys) as its own guide says. The steps for Chrome, Visual Studio Code and JetBrains Toolbox apply there as well; the others are for Ubuntu.

## Daily use

- **Ubuntu:** `update-all` [keeps everything up to date](docs/updating.md#ubuntu), `clean-tmp` frees disk space.
- **Debian:** `updall` [does the updates](docs/updating.md#debian).
- [`cheatsheet.html`](cheatsheet.html) lists the shortcuts and commands of the Ubuntu setup. Open it in a browser; it works offline.
- Projects are [developed in containers](docs/ubuntu.md#developing-in-containers).

## If something goes wrong

On Ubuntu, run `check-setup`, or `~/github/octanevz/dev-workstation/linux/ubuntu/2604-dev/check-setup.sh` as long as that command does not exist yet. It lists what does not work and which script solves it. [More help](docs/ubuntu.md#if-something-goes-wrong) is in the guide. Debian has no such command; there, the output of the script that failed says what is wrong.

## Development

The commit hooks run shfmt, shellcheck, markdownlint, Prettier, Ruff and gitleaks, all of which the Ubuntu setup installs, and check that the Ubuntu scripts agree with their lists. Turn them on once per clone:

```bash
pre-commit install
```

The shell formatting style is in `.editorconfig`, so `shfmt -w <file>` needs no flags. When a tool or setting changes, change it in `docs/tools.md` too, and a shortcut in `cheatsheet.html`.

[`CLAUDE.md`](CLAUDE.md) and [`docs/project-context.md`](docs/project-context.md) give AI agents the context of the project: scope, decisions and conventions.

In Claude Code, `/review-setup` reviews the Ubuntu setup together with Codex and writes `findings.md` and `ideas.md` into `docs/review/`, which Git ignores. Move what you do not want to "Considered but dropped", then `/fix-findings` and `/implement-ideas` work off the rest.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
