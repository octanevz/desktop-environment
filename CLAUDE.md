# Desktop Environment

## Checks

Run these after changing the files they cover:

- Shell scripts, from the directory that holds them: `shfmt -d *.sh` and
  `shellcheck -x --source-path=SCRIPTDIR *.sh`
- Markdown: `markdownlint-cli2 <file>`; the config is `.markdownlint-cli2.yaml`

## Git

- Commit and push only when asked.

## Memory Bank

Memory bank instructions live in `memory-bank.md` at the repo root,
imported below so they load every session:

@memory-bank.md
