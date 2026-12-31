# Dev Workstation

Scope, conventions, decisions, testing and open points:

@docs/project-context.md

## Checks

Run these after changing the files they cover:

- Shell scripts, from the directory that holds them: `shfmt -d .` and
  `shellcheck -x --source-path=SCRIPTDIR *.sh`; in the Ubuntu folder, also
  with `config/bin/* config/docker/* config/shell/*.sh`
- `lists.sh`, or what a script installs: `test-lists.sh` in the same directory.
  It only reads, so it is safe on any machine
- `common.sh` or `run-setup.sh`: `test-failures.sh` in the same directory. It
  runs in a throwaway container, needs Docker and takes half a minute
- `languages.lua` or the extras of LazyVim: `test-languages.sh` in the same
  directory, where Neovim is set up. It opens example files, installs nothing
  and takes less than a minute
- Markdown: `markdownlint-cli2 <file>`; the config is `.markdownlint-cli2.yaml`

## Rules

- Commit and push only when asked.
- The repository is public: no secrets, no email addresses, no names or
  details of private projects.
- When a change alters what a script does, update the guides, `README.md` and
  `cheatsheet.html` that describe it in the same change.
- When a decision, convention or open point changes, update
  `docs/project-context.md`. Keep it short: no history, no repetition of the
  guides or comments.
