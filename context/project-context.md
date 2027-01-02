# Project context

For AI agents and contributors: what is not obvious from the code. The comments in the scripts and the guides in `docs/` have the details, and Git has the history.

## Scope

- Setup scripts that turn a fresh Linux into a development workstation, with as little manual work as possible. The machine is a VMware virtual machine without a GPU.
- **Ubuntu 26.04 and Debian 13** get the same setup, with the same tools, settings and shortcuts. The scripts are in `linux/_shared/`; what differs is in a folder for each release, such as `linux/debian/13-trixie-dev/`.
- **The machine edits and controls, containers build, run and test.** Small tools are fine on it. A toolchain of several gigabytes belongs into an image: no Rust, Solana or Ethereum tools. Agents can also do the whole work in a container, up to the pull request.
- **Neovim supports all languages in use,** as far as that works without their toolchains: Python, C#, TypeScript, React, Angular, HTML, CSS, SQL and T-SQL, Rust, and the usual data and config formats.
- **`update-all` updates everything** the scripts installed, or asks about it.
- Somebody else can do the same setup with the guides, starting with the virtual machine.

Out of scope: building Docker images (a separate project), backups, VS Code extensions (Settings Sync does that), and machine learning libraries on the machine.

## Conventions of the scripts

The comments at the top of `common.sh` explain how the scripts handle failures, questions, downloads, completion markers, backups and the lock, and which functions to use for that. Read them before you change a script. Beyond that:

- **`lists.sh` comes first.** The setup scripts, `update-all.sh` and `check-setup.sh` work from its lists, and `test-lists.sh` checks that they do. Something new goes there first, then into `docs/tools.md`, which has to name every entry.
- **Nothing in `linux/_shared/` asks which system it runs on,** except for `select_release` in `common.sh`. A difference is a value or a function in `distro.sh`, a package, font or file in the lists of `packages.sh`, or a GNOME setting in `config/dconf/gnome-release.ini`. Where a check of the system itself is enough, such as whether `snap` exists, nothing is needed.
- **What a script needs is under "Needed by other parts"** in these lists. What is optional can be removed before the setup, so no script may count on it.
- **Shell settings** go into `config/shell/`. `env.sh` has to work in a plain `sh`, because login shells and the desktop session read it; `zsh.zsh` is for Zsh alone.
- **US English** everywhere, in guides, comments and names: color, behavior.
- **Comments** explain why. They are at most 79 columns wide.

## Adding a release

For a new release, such as Debian 14 (forky):

1. Copy the folder of the latest release of that system, to `linux/debian/14-forky-dev/`, and adapt `distro.sh`, `packages.sh` and `config/dconf/gnome-release.ini`.
2. Add a line to `select_release` in `common.sh`, use the folder there for unknown releases of that system as well, and add the name to `SUPPORTED_RELEASES`.
3. Check in a container that all packages exist, that Docker and Microsoft have a suite for the release, and that the extensions in `EXTENSION_UUIDS` have a version for its GNOME.
4. In `test-failures.sh`, let the release that stands for an unknown one be a newer one, and correct the names in the message it expects.
5. Run the checks in `CLAUDE.md`. `test-lists.sh` and `test-failures.sh` find the new folder by themselves.
6. Add the release to the guides, `README.md` and `docs/testing.md`, once it is tested.

## Decisions

- **Zsh is the shell to work in, Bash only runs scripts.** So Bash gets the `PATH` and the variables, but no aliases, completions or history.
- **Git uses SSH keys, and never gets the login to GitHub.** That login is for `gh` alone, so the setup does not ask about it, and `check-setup` does not mention it. Otherwise, Visual Studio Code would offer it in dev containers too. Who wants no keys finds the two commands in the guide.
- **Claude Code asks before it uses Docker,** in every permission mode, because Docker gives it the rights of root, see [the guide](../docs/setup.md#the-agents-and-docker). Codex only asks before simple commands, because its rule does not see a `docker` next to a redirection or a variable. A hook that refuses those was decided against: Codex could then no longer use `"$PWD:/work"`.
- **The sandboxes of Claude Code and Codex are off,** because logins do not work in them: exceptions only held for commands that stood alone, and programs with a login in the keyring failed. The virtual machine is the protection layer instead, with regular backups; inside it, only the questions of the agents are left. So Ubuntu also keeps its own AppArmor profile for `bwrap`, which the sandbox of Claude Code does not work with. `codex-debate` starts Codex in a read-only sandbox, for which that profile is enough.
- **The agents have no automatic memory.** What they should know is in `CLAUDE.md` or `AGENTS.md`, where it can be seen.
- **Claude Code stays with the installer of Anthropic,** not its apt repository, although that installer does not check the signature of the checksums. Claude Code also updates itself in the background, where the scripts could not check it anyway.
- **herdr is the only terminal multiplexer.**
- **HTTP requests are sent with `xh`, not from Neovim.** The plugin behind LazyVim's `util.rest` needs a closed-source program and a personal license token.
- **One .NET SDK is installed, the latest,** and **Node.js is never compiled,** see [the tools guide](../docs/tools.md#languages).
- **Neovim, Alacritty and the fonts** are only updated after a question, by the setup too: a new Neovim can break plugins.
- **Neovim installs some tools a second time,** such as `ruff` and `shellcheck`, with Mason. LazyVim is made like this, and an exception would need care with every new tool.
- **The JetBrains IDEs are updated by hand in Toolbox.** The setup only installs Toolbox.
- **The shortcuts for windows and workspaces are those of Windows,** so that nobody who works with both has to memorize two for the same task.
- **The CLIs of AWS, OVHcloud and Runpod are only installed for now,** without completions, configuration or login. That comes in a later version.
- **The setup only runs on the releases it knows and on x86-64, the updates and `clean-tmp` everywhere on Ubuntu and Debian,** so that they still work after an upgrade to a newer release. The point release does not matter, because the setup updates the system first.
- **Debian gets the desktop of Ubuntu,** with its dock, icons, theme and shortcuts, and not the other way round. Different on purpose are the wallpaper and [a few other things](../docs/tools.md#what-debian-gets-to-match-ubuntu), such as no automatic security updates, because `update-all` does them.
- **A script that needs Git does not run while `GIT_DIR` or a variable like it is set.** It clears nothing itself.
- **Commits are not signed.** While one person works on this, a signature gives little more than a label on GitHub, and commits would fail without the SSH agent. Worth another look once others contribute or a project requires it.
- **No GitHub Actions for now.** The commit hooks run the same checks, faster, and are enough while one person works on this. Worth another look once others contribute.
- **`clean-tmp` does not shrink the virtual disk.** On the way, the disk can grow to its full size, 1 TB in the guide, and the VM can be damaged if the host runs out of space.
- **Container ports are not limited to `127.0.0.1` in general,** because the browser of the host would lose access. For databases and notebooks it is the right choice: other virtual machines on the same VMware network can reach the ports too.

## Testing

- Never run the setup, update or clean scripts on the machine you work on.
- The supported releases are the folders in `linux/` with a `distro.sh`, whose `BUILD_IMAGE` is the image to test in. Test in throwaway containers, a shared change on every release. Copy the folder `linux` in instead of mounting them, because Bash reads a script while it runs. Do not give the container the Docker socket or the home folder.
- `test-failures.sh` checks in containers what all setup scripts share: stopping at a failure, continuing, and downloads. It does not test their single steps.
- A container has no desktop session: set `DISPLAY` and put a `busctl` that ends with 0 in the `PATH`.
- `clean-tmp.sh` reads the processes of other users, which root may not do in a container: start it with `--cap-add SYS_PTRACE --cap-add CHECKPOINT_RESTORE`.
- `setup-agents.sh` tests the sandbox for `codex-debate`, so it needs a container that allows sandboxes. Start it without root rights: `--user`, `--cap-drop ALL`, and `--security-opt` with `no-new-privileges`, `seccomp=unconfined`, `apparmor=unconfined` and `systempaths=unconfined`.
- Questions need a terminal: `script -qec "<command>" <log>` provides one.
- Without the package `gsettings-desktop-schemas`, `setup-00-packages.sh` fails at the locale, as on a system without GNOME: install it first.
- Neovim is tested headlessly, its languages with `test-languages.sh`. `cheatsheet.html` is tested in headless Chrome.
- GNOME, reboots, logins and starting Docker need a real virtual machine.

## Open points

1. A complete run of Debian in a new virtual machine, and [the checks by hand](../docs/testing.md) that have no tick yet, on both systems. Checks that a container cannot do belong there.
2. Then a pull request to `main`. With it, take the warning and the restrictions about the tests out of `README.md`, and take `--branch octanevz/ubuntu` and the sentence about it out of `docs/setup.md`.
3. Undecided: which side leads on versions, this machine or the images.
