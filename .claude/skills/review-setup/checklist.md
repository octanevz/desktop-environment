# Checklist

What a review of `linux/ubuntu/2604-dev` and its documentation has to answer. Every check ends with a result: fine, or findings with evidence.

A requirement here counts even where the scripts, the guides or the memory bank deliberately do it differently. Report the difference as a finding, together with the reason given there.

## Start with an inventory

Several checks compare the same things. First list everything the setup scripts install or configure: packages, tools, applications, plugins, skills, editor tools, extensions, settings. Then note for each:

- which script installs it, and whether the download is verified (C8)
- what updates it (C5, C11)
- whether `check-setup.sh` covers it (C10)
- whether it works in Bash and in Zsh (C4)
- where the documentation names it, with its settings and their reasons (C13)

A gap in this list is a finding.

## Agent files

**C1, `CLAUDE.md`:** Is it as compact as possible, including the files it imports? These load in every session, so each line has to earn its place. Can it be extended later without a rewrite?

**C2, `AGENTS.md`:** Does it exist, and does it refer to `CLAUDE.md` instead of repeating it? It has to work for agents that do not follow `@` imports.

**C3, memory bank:** Does `docs/memory-bank/` make sense, or can it be removed? Look at what in it is found nowhere else, what repeats the Git history, the script comments or the guides, what is out of date, and what the upkeep costs. End with one recommendation: keep, shrink or remove, and where the parts worth keeping would go. That `CLAUDE.md` asks for a memory bank is no argument for it.

## Scripts

**C4, Bash as well as Zsh:** Can everything that is installed be used from Bash just as from Zsh, in case the user switches back for a while? That includes `PATH`, environment variables, aliases, key bindings, completions, prompt hooks and the history. Look at login and non-login shells. Name what Bash cannot do at all.

**C5, `update-all.sh` updates everything:** Does each installed tool really end up on a newer version when there is one? Look for pinned versions, updaters that only report, steps that are skipped without a word, and tools nobody updates. For what is left out on purpose, check that the reason still holds.

**C6, setup scripts carry on after a failure:** If a step cannot be performed, are the following steps still performed, with an error or warning that names what was not? A step that needs the failed one is skipped and named too. Only something without which nothing can work may stop a script. Look at the summary at the end, the exit code, the completion marker, what the next numbered script does, and the commands in the guide that chain the scripts.

**C7, update scripts carry on after a failure:** The same for `update-sys.sh` and `update-all.sh`. Also look for failures that nobody notices, such as in pipes, subshells, conditions and `|| true`.

**C8, checksums:** Is the checksum or signature of every download checked whenever the publisher provides one, in setup and in updates? That includes installers piped into a shell, archives, fonts, extensions and downloads inside containers. What happens if the check fails or the checksum cannot be fetched? Name the downloads for which nothing is published.

**C9, `clean-tmp.sh`:** Does it really remove everything that is temporary, without harming running applications? Look for caches and leftovers of the installed tools that it misses, and for anything it removes that a running program, container, build or update still needs.

**C10, `check-setup.sh`:** Is it fully consistent with the setup scripts? Everything they install or configure is checked, nothing is checked that they do not install, and the script named as the solution is the right one.

**C11, `update-sys.sh` and `update-all.sh`:** Are they fully consistent with the setup scripts? Look for tools that are missing, tools that are no longer installed, and versions, paths or options that differ between setup and update.

**C12, errors and inconsistencies:** Everything the other checks do not cover: bugs, wrong assumptions about Ubuntu 26.04, steps that cannot safely be repeated, security, and comments, guides or `cheatsheet.html` that say something else than the scripts do. Run `shfmt` and `shellcheck` as `CLAUDE.md` describes.

## Documentation

**C13, tools, settings and reasons:** Does `README.md` present all installed tools with their settings, and explain why each was set exactly this way? The README is a short overview at the moment, with the details in guides. If a part is better placed in a guide the README links to, say which and why.

**C14, structure of `README.md`:** Is it well structured, with the chapters in the best order for somebody who does not know the project? Does it tell the user everything relevant, itself or through a clear link?

**C15, manual steps:** Is everything that has to be done by hand after the installation documented, in a sensible order and in enough detail to follow? At least:

- SSH keys
- Orca setup
- Visual Studio Code
- Google Chrome
- JetBrains Toolbox: the login, and installing the JetBrains applications through it

Look for further steps in the scripts: logins, confirmations, settings that only a graphical interface offers.

## Ideas

**C16, missing tools and settings:** Which useful tools or settings are missing for the work described in `docs/memory-bank/project-brief.md`? Its scope and its out-of-scope list apply. Which installed tools have been overtaken by better ones, or are not needed? These are ideas, not findings.
