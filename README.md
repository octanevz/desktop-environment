# Desktop Environment Setup Scripts

An opinionated setup that turns a fresh Ubuntu or Debian installation into a complete development workstation, with as little manual work as possible.

## Is this for you?

Different folks, different needs. These scripts install the tools one developer likes, configured the way that developer likes them. Check thoroughly whether that suits you before you run anything. There are two good ways to use this repository:

- **Fork it** and change it to fit your needs. This is the recommended way.
- **Build your own** and use this one as inspiration.

> [!WARNING]
> The scripts have only been tested in virtual machines in VMware Workstation, never on a PC or laptop that runs Linux directly. A virtual machine is therefore the recommended way to use them. If something goes wrong, you go back to a backup and nothing else is affected.

**Which tools do you use?** I'd be happy to hear what works for you and what is worth adding here, whether tools, settings or anything else. [Open an issue](https://github.com/octanevz/desktop-environment/issues) and tell me.

## Getting started

1. [Create a virtual machine](docs/virtual-machine.md), install Ubuntu or Debian in it and back it up. Skip this if you already have one.
2. Run the setup scripts: [Ubuntu 26.04 LTS](docs/ubuntu.md) or [Debian 13 (Trixie)](docs/debian.md).
3. [Keep it up to date](docs/updating.md) with a single command.

## What you get

| | Ubuntu 26.04 LTS | Debian 13 (Trixie) |
|---|---|---|
| **Shell** | Zsh with Oh My Zsh, `atuin`, `fzf`, `zoxide`, `direnv` and many terminal tools | Zsh with Oh My Zsh |
| **Terminal** | Alacritty, tmux, herdr | The one Debian ships |
| **Editors** | Neovim with LazyVim, Visual Studio Code, JetBrains Toolbox | Visual Studio Code, JetBrains Toolbox (optional) |
| **Containers** | Docker with Compose, `lazydocker`, `dive`, `hadolint` | Docker with Compose |
| **Docker images** (optional) | Jupyter, PyTorch, PostgreSQL | Jupyter, PyTorch, PostgreSQL |
| **Languages** | Python (`uv`, Ruff), Node.js LTS, latest .NET; Neovim is set up for these and for Rust, SQL and Solidity | Node.js 24, .NET 10 |
| **AI agents** | Claude Code, Codex, OpenCode and Orca ADE, with plugins and skills | Claude Code with plugins, Codex |
| **Git and cloud** | `lazygit`, `delta`, GitHub CLI, Azure CLI, readable notebook diffs | |
| **Desktop** | GNOME settings, tiling, dock, Google Chrome, GIMP | Google Chrome, GIMP |

[`cheatsheet.html`](cheatsheet.html) lists the shortcuts and commands of the Ubuntu setup. Open it in a browser; it works offline.

## Development

The commit hooks run shfmt, shellcheck, markdownlint, Prettier, Ruff and gitleaks, all of which the Ubuntu setup installs. Turn them on once per clone:

```bash
pre-commit install
```

The shell formatting style is in `.editorconfig`, so `shfmt -w <file>` needs no flags. When a shortcut changes in `config/`, change it in `cheatsheet.html` too.

[`CLAUDE.md`](CLAUDE.md) and [`docs/memory-bank/`](docs/memory-bank/project-brief.md) give AI agents the context of the project: goals, decisions and next steps.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
