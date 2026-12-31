# Checklist

What a review of `linux/` and its documentation has to answer. Every check ends with a result: fine, entries with evidence, or not checked and why. What deserves an entry is under "What becomes an entry" in `documents.md`, and that holds for every check, also for one that says "everything" or "every".

What the user has decided, in the review documents or under "Decisions" in the project context, stands: it is only raised again if a fact behind it has changed. Where the scripts or guides differ from a requirement here on purpose, but without such a decision, report it with an open question and the reason given there.

Every check covers every supported release; which these are is under "Testing" in the project context. Read the shared scripts once, and follow for each release what its folder makes of them. The result names a release only where they differ.

## Start with an inventory

Several checks compare the same things. First list everything the setup scripts install or configure: packages, tools, applications, plugins, skills, editor tools, extensions, settings. Then note for each, or say why it does not apply:

- which script installs it, whether a failure stops the script (C6), whether the download is retried (C7), and whether the download is verified (C9)
- what updates it (C5, C12)
- whether `check-setup.sh` covers it (C11)
- whether it works in Zsh, and Bash scripts find it (C4)
- where the documentation names it, with its settings and their reasons (C16)

For each release, note too what only it installs, sets or removes, and what the others have instead, also from the system itself. A gap in this list is where to look closer, not yet a finding.

## Agent files

**C1, `CLAUDE.md`:** Is it as compact as possible, including the files it imports? These load in every session, so each line has to earn its place. Can it be extended later without a rewrite?

**C2, `AGENTS.md`:** Does it exist, and does it refer to `CLAUDE.md` instead of repeating it? It has to work for agents that do not follow `@` imports.

**C3, project context:** Does `context/project-context.md` make sense, or can it be shortened or removed? Look at what in it is found nowhere else, what repeats the Git history, the script comments or the guides, what is out of date, and what the upkeep costs. End with one recommendation: keep, shrink or remove, and where the parts worth keeping would go. That `CLAUDE.md` imports it is no argument for it. If it goes, `AGENTS.md`, `README.md` and the skills in `.claude/skills` need its parts elsewhere: the scope, the conventions, "Adding a release", "Testing", "Decisions" and "Open points".

## Scripts

**C4, Zsh, and the `PATH` of Bash scripts:** Zsh is the shell to work in, and Bash only runs scripts. Does everything that is installed work in Zsh: `PATH`, environment variables, aliases, key bindings, completions, prompt hooks and the history? Look at login and non-login shells, interactive ones in a real terminal (`script -qec`). Do Bash scripts, a Bash login (`bash -lc`) and the programs of the desktop session, which starts through the login shell, find the tools too?

**C5, `update-all.sh` updates everything:** Does each installed tool really end up on a newer version when there is one? Look for pinned versions, updaters that only report, steps that are skipped without a word, and tools nobody updates. For what is left out on purpose, check that the reason still holds.

**C6, setup scripts stop at a failure:** Every step has to succeed. If one fails, does the script stop there, name the step and what to do, and end with an exit code other than 0, and with no completion marker that claims more than is there? This applies to all `setup-*.sh` and `run-setup.sh`, which must not start the next script either, and to the commands in the guide that chain them. A setup script that `update-all.sh` starts with `KEEP_GOING=1` counts as an update, see C8. Look for everything that carries on instead: steps that are only listed at the end, warnings that should be errors, `|| true`, and failures that nobody notices in pipes, subshells and conditions. Running the script again after the cause is gone has to complete it. A question that was answered with no is not a failure. What can be known at the start, such as a missing program, desktop session or password, should be checked there and not halfway through.

**C7, downloads are retried:** Does every download of the scripts themselves go through `curl` with its 3 retries, in containers too? Nothing else tries again, on purpose, except for the plugins of Neovim: running the script again does that. Look for second attempts inside the steps, also those that are to find out which part failed. What apt or npm repeat by themselves does not count. Can each step safely be repeated after it broke off halfway?

**C8, update and clean scripts carry on after a failure:** Only `update-sys.sh`, `update-all.sh` with the setup script it starts with `KEEP_GOING=1`, and `clean-tmp.sh` may do that, to get as much done as possible. If a step cannot be performed, are the following ones still performed? A step that needs the failed one is skipped and named too. Is every failed or skipped step listed at the end in red, with the command to retry it and exit code 1, is every successful one listed in green, and is what was left out on purpose or is in use told apart from that? Also look for failures that nobody notices, such as in pipes, subshells, conditions and `|| true`. Setup and update share functions in `common.sh`: does each side get its own behaviour?

**C9, checksums:** Is the checksum or signature of every download checked whenever the publisher provides one, in setup and in updates? That includes installers piped into a shell, archives, fonts, extensions and downloads inside containers. What happens if the check fails or the checksum cannot be fetched? For installers and tools that update themselves, find out what they check. Name the downloads for which nothing is published, and where you looked.

**C10, `clean-tmp.sh`:** Does it remove everything temporary that is worth the space, without harming running applications? Look for large caches and leftovers of the installed tools that it misses, and for anything it removes that a running program, container, build or update still needs, or that `docs/updating.md` promises to leave alone.

**C11, `check-setup.sh`:** Is it fully consistent with the setup scripts? Everything they install or configure is checked, nothing is checked that they do not install, and the script named as the solution is the right one. Would each check really fail if the thing were missing or broken, are intended differences told apart from problems, and does the script change nothing?

**C12, `update-sys.sh` and `update-all.sh`:** Are they fully consistent with the setup scripts? Look for tools that are missing, tools that are no longer installed, and versions, paths or options that differ between setup and update.

**C13, the same on every release:** Does the setup lead to the same workstation on every supported release: tools, settings, shortcuts and looks? Compare the results, not the lists, because one system brings along what another has to install. Is every difference deliberate, in the folder of its release, and with its reason in `docs/tools.md`? Do assumptions in `linux/_shared/` hold everywhere, such as names of packages, paths, versions and what a system has preinstalled? Does `select_release` give every supported release its own folder, and an unknown one the latest of its system, where updates and `clean-tmp` still work and the setup refuses to run? Would "Adding a release" in the project context really lead to a complete one? Do the guides say where the systems differ, and is what they call tested still true?

**C14, quality of the shell code:** Is the code easy to read and to change? Look above all for logic that is there more than once, also in other words: in two scripts, in setup and update, or in the folders of two releases. A tool only finds copied text, so this takes reading. One place is `common.sh` for functions, `lists.sh` for lists, and `distro.sh` for what differs between releases. Look also for functions that do several things, the same task solved in different ways, detours where a simpler command does, code that nothing uses, and names that mislead. Copies that would have to change together are a finding. Lines that only look alike are none, nor is a repetition whose shared version would be harder to understand, with switches for each caller. One entry is one change that keeps the behaviour, and "Done when" names the test that shows it.

**C15, errors and inconsistencies:** Everything the other checks do not cover: bugs, steps that cannot safely be repeated, security, and comments that say something else than the scripts do. Check every statement in `README.md`, `docs/` without `docs/review/`, `context/`, and `cheatsheet.html` against the scripts. Run all checks from `CLAUDE.md`, also over the scripts in `config/` that do not end in `.sh`, as far as the tools know their shell. Do `test-lists.sh`, `.editorconfig` and the commit hooks cover what they should? Does Neovim support the languages named in `context/project-context.md`, as far as it says?

## Documentation

**C16, tools, settings and reasons:** Does the documentation present all installed tools with their settings, and explain why each was set exactly this way? `README.md` is a short overview, `docs/tools.md` has the details. Compare the latter with `lists.sh`, `config/` and the folders of the releases. The guide invites the user to remove entries from `lists.sh`: does everything still fit then?

**C17, structure of `README.md`:** Is it well structured, with the chapters in the best order for somebody who does not know the project? Does it tell the user everything relevant, itself or through a clear link?

**C18, guides and manual steps:** Can somebody who does not know the project follow `docs/virtual-machine.md`, `docs/setup.md` and `docs/updating.md` from the empty virtual machine to the first update, without a gap or a wrong command? Go through them once for each system. Is everything that has to be done by hand documented, in a sensible order and in enough detail to follow? After the installation at least:

- SSH keys
- Orca setup
- Visual Studio Code
- Google Chrome
- JetBrains Toolbox: the login, and installing the JetBrains applications through it

Look for further steps in the scripts: logins, confirmations, settings that only a graphical interface offers.

## Ideas

**C19, missing tools and settings:** Which useful tools or settings are missing for the work described in `context/project-context.md`? Its scope and its out-of-scope list apply. Which installed tools have been overtaken by better ones, or are not needed? These are ideas, not findings, and all ideas belong to this check.
