# Product Context

Why this project exists, the problems it addresses, and what a good outcome looks like. Builds on [project-brief.md](project-brief.md).

## Why This Project Exists

A development machine takes days to set up by hand, and nobody remembers every step the next time. With the scripts, a new VM is ready after a handful of commands and looks the same every time.

## Problems It Solves

- **Forgotten steps:** packages, settings, fonts, shortcuts and logins are written down as code.
- **Tools from many sources:** apt, snap, npm, uv, .NET tools, GitHub releases and vendor installers each update differently. `update-all` covers them together.
- **Undocumented reasons:** each script explains in comments why it does something the way it does.

## How It Should Work

1. Create a VM, install the system and back it up ([guide](../virtual-machine.md)).
2. Run the numbered scripts in order ([Ubuntu](../ubuntu.md), [Debian](../debian.md)).
3. Run `update-all` now and then ([updating](../updating.md)), and `clean-tmp` when disk space runs low.
4. Look up shortcuts and commands in [`cheatsheet.html`](../../cheatsheet.html), which works offline.

## User Experience Goals

- The documentation is short, in plain language, and separate for each system.
- Questions are asked at the start of a script, not in the middle.
- Others are invited to fork the repository or take ideas from it. It is opinionated and says so.
