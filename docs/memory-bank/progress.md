# Progress

What works, what's left, current status, and how decisions have evolved. Informed by [active-context.md](active-context.md).

## What Works

- **Ubuntu 26.04:** all setup and update scripts, tested section by section in containers. The complete run in a new VM is still to be done.
- **Neovim:** language servers, linters and formatters for all languages in use; debugging and tests for Python and C#.
- **Documentation:** overview, VM guide with screenshots, one guide per system, updating, cheatsheet.
- **Debian 13:** the original scripts, unchanged since the work on Ubuntu began.

## What's Left

1. A complete run of the Ubuntu setup in a new VM, with real logins.
2. Merging the work branch into `main`.
3. Debian: bring it up to date. Suggested is one shared set of scripts with a few checks for the system. The Debian scripts are not formatted yet and have open `shellcheck` findings.

## Current Status

The Ubuntu setup is feature-complete and waits for its first complete run in a VM.

## Known Issues

- Neovim itself is not part of `update-all`: `setup-01-devtools.sh --force` updates it.
- A Python language server on the VM does not see libraries that exist only in an image; see [suggestions-dev-containers.md](suggestions-dev-containers.md).

## Evolution of Decisions

- **Debian** was to be dropped after the move to Ubuntu. Since 2026-12-27 both stay; the work on Debian is postponed until the Ubuntu setup is complete.
- **Rust, Solana and Ethereum tools** were added to the VM and taken out again on the same day (2026-12-27), before they were committed: they need several gigabytes, and development happens in containers. The findings went into the suggestions.
- **.NET:** the latest LTS and the latest SDK were installed side by side. Since 2026-12-27 only the latest is, for the language server.
- **Documentation:** one long README became a short overview with separate guides.
