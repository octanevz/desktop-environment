# Dev Workstation

Scope, conventions, decisions, testing and open points:

@context/project-context.md

## Checks

Run these after changing the files they cover:

- Shell scripts, from `linux/_shared`: `shfmt -d ..` and
  `shellcheck -x --source-path=SCRIPTDIR *.sh ../*/*/*.sh config/bin/*
  config/claude/*.sh config/docker/* config/shell/*.sh`
- `lists.sh`, the folder of a release, or what a script installs:
  `test-lists.sh` in the same directory. It only reads, so it is safe on any
  machine
- `common.sh` or `run-setup.sh`: `test-failures.sh` in the same directory. It
  runs in a throwaway container for each release, needs Docker and takes half a
  minute
- `languages.lua` or the extras of LazyVim: `test-languages.sh` in the same
  directory, where Neovim is set up. It tests the installed configuration, so
  install the change first. It opens example files, installs nothing and takes
  less than a minute
- Markdown: `markdownlint-cli2 <file>`; the config is `.markdownlint-cli2.yaml`

## Rules

- Commit and push only when asked.
- The repository is public: no secrets, no email addresses, no names or
  details of private projects.
- When a change alters what a script does, update the guides, `README.md` and
  `cheatsheet.html` that describe it in the same change.
- When a decision, convention or open point changes, update
  `context/project-context.md`. Keep it short: no history, no repetition of the
  guides or comments.
