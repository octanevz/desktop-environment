# Work off a review document

For whoever implements `docs/review/findings.md` or `docs/review/ideas.md`. The document is the list of what is still to be done, so it has to be right at every moment: if the work is interrupted, the next session goes on with what it says.

## Before the first change

1. Read `CLAUDE.md`, `context/project-context.md`, the rules in `.claude/skills/review-setup/documents.md`, and the document as a whole.
2. Note `git status --short`. Keep changes that were there before, and say so if an entry needs the same lines. Compare them with the entries: an interrupted run of this task may have left them.
3. Settle which entries you work on: those under "Open", or only the IDs the user has named. Name an ID that does not exist. If an entry needs one that is not among them, ask whether to take it along.
4. Collect every "Open question" without an answer, or with one marked as outdated, in these entries and ask the user all of them at once. Write the answers into the entries. An entry stays open if you get no answer; go on with the others.
5. If tests need a container, check with `docker info` that this works. If not, ask the user. What could not be tested stays open with a status, unless the user accepts it untested.
6. Decide on the order: what others depend on first, then as listed. Entries that change the same function are best done together. If an entry is dropped or cannot be finished, those that need it stay open too, unless what they need is there anyway.

## For each entry

1. **Check that it still applies.** Find the place by its content, because line numbers move. If the entry is wrong, change nothing and move it to "Considered but dropped" with the reason. If the problem is gone, somebody has begun or finished it: go on with what steps 3 to 5 still need.
2. **Implement all of it,** and nothing that is not in it. The fix or proposal is a suggestion: if you find a better way to the same result, take it and mention it in the report. If it would change what the user decided on, ask first.
3. **Take everything along that belongs to it:** `lists.sh`, `common.sh`, the folders of the releases with `distro.sh`, `packages.sh` and `gnome-release.ini`, setup, `update-sys.sh`, `update-all.sh`, `check-setup.sh`, `test-lists.sh`, `clean-tmp.sh`, `docs/tools.md`, the guides, `cheatsheet.html`, and `context/project-context.md` if a decision, convention or open point changes.
4. **Test it** as "Testing" in `context/project-context.md` describes: in a throwaway container of every release the change concerns, never by running the setup, update or clean scripts on this machine. Run the checks from `CLAUDE.md` for the files you changed. The change also has to meet what C4 to C14 in `.claude/skills/review-setup/checklist.md` ask of that part.
5. **Compare it with "Done when".** Only if that is met, move the whole entry out of the document at once, into `finished-entries.md` in the scratchpad directory, before you start the next one; after a compaction, read that file again. Also take its ID out of "Depends on" of the others, and note in the moved entry which ones these were. If only a check in a real virtual machine is left, add it to the checks by hand in `docs/testing.md`, with the expected result, and move the entry out as well. If the change itself depends on what that check shows, the entry stays open.
6. **What you cannot finish stays open.** Undo a half-done change that would leave the scripts broken by taking back your own edits for this entry. Never use `git restore`, `checkout`, `stash` or `reset` for that: finished entries are not committed either. Then add a line `- **Status:** <what is done, what is missing, why>` to the entry.

New problems you come across are not fixed on the side. If they meet "What becomes an entry", and the rule for what was dropped before, add them under "New" in `docs/review/findings.md`, in the structure of `.claude/skills/review-setup/documents.md`, and mention them in the report; the user looks at them first. If the file does not exist, create it, let the first paragraph say where the entries come from instead of naming a review, and check that `git check-ignore` prints its path.

IDs like `F3` are gone once their entry is. Do not use them in code, comments, documentation or commit messages.

## Findings: this comes on top

- **Reproduce the problem before you fix it,** where a container can show it. The same test then shows that it is gone.
- **Keep the fix small.** It handles the situation of the entry, not every case one can think of.
- **Fix the cause, everywhere.** Search the other scripts for the same mistake. The same change there belongs to this entry, unless another entry or "Considered but dropped" covers that place; then ask. Anything else goes to "New".
- **Leave `docs/review/ideas.md` alone,** except for "Depends on".

## Ideas: this comes on top

- **Findings come first.** If `docs/review/findings.md` has open entries for the same scripts, say so and ask whether to go on.
- **Look up** package names, versions and options in the official documentation, not from memory.
- **A new tool is complete** when it is in `lists.sh`, or in the `packages.sh` of the releases that differ, the setup installs it on every release, `update-all.sh` updates it, `check-setup.sh` checks it, and `docs/tools.md` gives its purpose, its settings and the reasons for them. If it has a cache worth cleaning, `clean-tmp.sh` knows it.
- **A machine that is already set up** gets it too: after `git pull`, the steps in `docs/updating.md` have to lead to it.

## At the end

1. Run all checks from `CLAUDE.md` once more over everything you changed, and `markdownlint-cli2` over the review document. Where a later change touched what an earlier entry had changed, repeat the test of that entry. If it fails, repair it, or put the entry back: without a "Depends on" that is done, and with its ID again in those that need it.
2. Do not commit or push unless asked. Never add the review documents to Git, also not with `git add -f`.
3. Do not delete the document, also not when nothing is open any more: "Considered but dropped" keeps the next review from raising the same again. If the user has dropped something for good, suggest it for "Decisions" in `context/project-context.md`.
4. Report briefly: what was done, how it was tested, what could only be read or needs a real virtual machine, what is still open and why, and what is new.
