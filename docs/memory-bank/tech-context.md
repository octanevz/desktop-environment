# Tech Context

Technology, checks, testing and constraints. Builds on [project-brief.md](project-brief.md).

## Stack

| Part | Choice |
|---|---|
| Scripts | Bash with `set -euo pipefail` |
| Desktop | GNOME, English interface, German formats and keyboard |
| Terminal and shell | Alacritty, herdr, Zsh with Oh My Zsh |
| Editors | Neovim with LazyVim (default editor), VS Code, JetBrains Toolbox |
| Agents | Claude Code, Codex, OpenCode, Orca ADE; `bubblewrap` for the sandboxes |
| Containers | Docker Engine with Compose, `lazydocker`, `dive`, `hadolint` |
| On the VM for editors and agents | Node.js 26 (nvm), `uv`, latest .NET SDK, Dev Containers CLI |
| Cloud and databases | GitHub CLI, Azure CLI, `sqlcmd`, `psql`, `pgcli` |

## Checks

- `shfmt -d *.sh` (style in `.editorconfig`) and `shellcheck -x --source-path=SCRIPTDIR *.sh`, run in the directory of the scripts.
- `markdownlint-cli2` for Markdown (`.markdownlint-cli2.yaml`).
- Script comments are at most 79 columns wide.
- `pre-commit` runs the configured checks if it is installed in the clone (`pre-commit install`).

## Testing

- Sections of the scripts are tested in throwaway `ubuntu:26.04` containers. Copy the scripts in instead of mounting the working tree: Bash reads a script while it runs, so editing a mounted one breaks the run.
- Questions need a terminal. In a container, `script -qec "<command>" <log>` provides one.
- Neovim is tested headlessly: open a sample file, wait, list the language servers and diagnostics.
- The cheatsheet is tested in headless Chrome, one instance at a time.
- What a container cannot show (GNOME, reboot, logins, starting Docker) needs a run in a real VM.

## Constraints

- No GPU in the VM.
- The GNOME settings need a running desktop session, so the scripts are not run over SSH.
- On Debian 13, Microsoft has no apt suite for the Azure CLI (as of December 2026).
- The repository is public.
