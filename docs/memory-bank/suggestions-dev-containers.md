# Suggestions for the Dev Container Project

Out of scope here: these ideas and findings are for the separate project that builds the Docker images. Its goal, as far as this project is concerned, is the same experience in the VM and in a terminal session inside a container.

Marked as **tested** is what was tried in Ubuntu 26.04 containers on 2026-12-27. Everything else is a suggestion.

## Keeping VM and Containers in Sync

- **One source for the settings.** Take `config/` (Neovim, tmux, …) from this repository instead of copying it, for example as a Git submodule or a checkout during the build. The aliases and Zsh settings are still written by `setup-00-packages.sh` and `setup-01-devtools.sh`; moving them into a file under `config/` would make them shareable.
- **One source for the installation.** The functions in `common.sh` could be used by the images too, if they are split from the parts that only make sense on a desktop.
- **Versions:** the VM always takes the latest release, images are usually pinned. Decide which side leads, and compare the two with a small script that prints the versions of both.
- **Bake tools into the image, mount what changes:** projects, shell history and agent logins as volumes or mounts. Never put logins or keys into an image.
- **Do not share `~/.local/share/nvim` between VM and container.** It holds compiled parsers and tools that depend on the system they were built for. Install them during the image build with `config/nvim/mason-sync.lua`.
- **User:** give the container user the same user and group ID as on the VM, so that files in the project folder keep their owner.
- **Terminal:** check true colour, the `alacritty` and `tmux` terminal descriptions, the locale and copying to the clipboard of the VM (OSC 52). Fonts are only needed on the VM.
- **SSH and Git:** forward the SSH agent instead of copying keys.

## Using the Containers

- A `devcontainer.json` per project describes its container for VS Code. The Dev Containers command line tool (`npm install -g @devcontainers/cli`) starts the same container from a terminal.
- Claude Code and Codex can stay on the VM and run builds and tests with `devcontainer exec` or `docker exec`; put the command into the `CLAUDE.md` or `AGENTS.md` of the project. Running them inside the container isolates them better but needs their logins there.

## What a Language Server on the VM Can See

It only knows libraries that are on the disk of the VM:

| Language | On the VM |
|---|---|
| TypeScript | Works when `node_modules` is in the project folder (**tested**) |
| Python | Works when `.venv` is in the project folder and Pyright is told to use it. Libraries that exist only in the image are reported as "could not be resolved" (both **tested**) |
| C# | Works with the latest SDK, also for projects that target an older .NET; these build on the VM but only run where their runtime is installed (**tested**). The restore in a container writes the container's package path into `obj/project.assets.json` (**tested**), so both sides may have to restore |
| Rust, Solana | Needs the whole toolchain: use Neovim inside the container |
| SQL, JSON, YAML, Dockerfile, Markdown | Works without project libraries |

Debugging and running tests from Neovim start programs where Neovim runs, so for container projects they belong inside the container.

## Rust

Everything here was **tested**. The toolchain takes about 2 GB, the tools about 200 MB.

```bash
curl --proto '=https' --tlsv1.2 -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path
rustup component add clippy llvm-tools rust-analyzer rust-src rustfmt
rustup target add wasm32-unknown-unknown

# cargo-binstall fetches ready-made binaries: seconds instead of a long compile
curl --proto '=https' --tlsv1.2 -fsSL \
  https://raw.githubusercontent.com/cargo-bins/cargo-binstall/main/install-from-binstall-release.sh | bash
cargo binstall --no-confirm bacon cargo-audit cargo-deny cargo-edit cargo-expand \
  cargo-generate cargo-llvm-cov cargo-machete cargo-nextest cargo-update
```

- Packages needed for building: `build-essential pkg-config libssl-dev`.
- `cargo install-update --all` updates the tools. `cargo-watch` is no longer maintained; `bacon` replaces it.
- The Neovim configuration of this repository turns its Rust support on by itself when `rust-analyzer` is on the `PATH`.

**`rust-analyzer` does not start in new Anchor projects.** They pin an older Rust version in `rust-toolchain.toml`, and that toolchain comes without `rust-analyzer`. This wrapper in a directory in front of `~/.cargo/bin` solves it (**tested** with Neovim):

```bash
#!/bin/bash
# Nothing may be printed here: the editor reads the output.
if ! rustup component list --installed 2> /dev/null | grep -qx rust-src; then
    rustup component add rust-src > /dev/null 2>&1
fi
exec "$(rustup which --toolchain stable rust-analyzer)" "$@"
```

## Solana

About 3 GB. The installation and the way from `anchor init` over build, test and a local Surfpool network to a deployed program were **tested**. The newest official Anchor image found had version 1.0.2, while 1.2.2 was current.

```bash
# Solana CLI; programs in ~/.local/share/solana/install/active_release/bin
curl --proto '=https' --tlsv1.2 -fsSL https://release.anza.xyz/stable/install |
  sh -s -- stable --no-modify-path

# Anchor through its version manager; compiles for one to two minutes
cargo install --locked --git https://github.com/otter-sec/anchor --tag v1.2.2 avm
avm install 1.2.2 && avm use 1.2.2
anchor --version   # also fetches the Solana compiler (1.7 GB), without a word

# Surfpool, a local test network
curl -fsSL https://github.com/solana-foundation/surfpool/releases/latest/download/surfpool-linux-x64.tar.gz |
  tar -xz -C ~/.local/bin surfpool
```

- **`cargo install avm` installs an unrelated program** from crates.io, and Anchor's own install script switches to nightly builds. Use the release tag on GitHub.
- Anchor switches the Solana CLI to the version a project was made for. From there, `agave-install update` fails; `agave-install init stable --no-modify-path` works.
- The Solana CLI talks to mainnet by default. `solana config set --url devnet` changes that.
- `anchor deploy` is deprecated; the command is now `anchor program deploy`.

## Ethereum

**Tested** with a new project: build, test, deployment to a local chain, and a planted security bug that Slither found.

```bash
curl --proto '=https' --tlsv1.2 -fsSL https://foundry.paradigm.xyz | sh -s -- -y
~/.foundry/bin/foundryup            # forge, cast, anvil, chisel; about 330 MB
uv tool install slither-analyzer
```

- There is a current official image, `ghcr.io/foundry-rs/foundry`.
- Slither uses the Solidity compiler that Foundry downloads for the project.

## Wallets

Use test wallets only. The Solana CLI stores the key unencrypted, and Docker volumes and project folders are part of every backup of the VM. Never create a wallet during an image build: the key would be in the image.
