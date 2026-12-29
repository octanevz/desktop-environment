# Work off a review document

For whoever implements `docs/review/findings.md` or `docs/review/ideas.md`. The document is the list of what is still to be done, so it has to be right at every moment: if the work is interrupted, the next session goes on with what it says.

## Before the first change

1. Read `CLAUDE.md`, `docs/project-context.md`, and the document as a whole.
2. Note `git status --short`. Changes that were there before are not yours: keep them, and say so if an entry needs the same lines.
3. Collect every "Open question" without an answer and ask the user all of them at once. An entry stays open if you get no answer; go on with the others.
4. Decide on the order: what others depend on first, then as listed. Entries that change the same function are best done together.

## For each entry

1. **Check that it still applies.** Find the place by its content, because line numbers move. If the problem no longer exists or the entry is wrong, change nothing and move it to "Considered but dropped" with the reason.
2. **Implement all of it,** and nothing that is not in it. The fix or proposal is a suggestion: if you find a better way to the same result, take it and mention it in the report. If it would change what the user decided on, ask first.
3. **Take everything along that belongs to it:** `lists.sh`, setup, `update-all.sh`, `check-setup.sh`, `clean-tmp.sh`, `docs/tools.md`, the guides, `cheatsheet.html`, and `docs/project-context.md` if a decision, convention or open point changes.
4. **Test it** as "Testing" in `docs/project-context.md` describes: in a throwaway container, never by running the setup, update or clean scripts on this machine. Run the checks from `CLAUDE.md` for the files you changed.
5. **Compare it with "Done when".** Only if that is met, delete the whole entry from the document at once, before you start the next one. Also take its ID out of "Depends on" of the others. If "Done when" needs a real virtual machine, test what a container can show, delete the entry and name the rest in the report.
6. **What you cannot finish stays open.** Undo a half-done change that would leave the scripts broken, and add a line `- **Status:** <what is done, what is missing, why>` to the entry.

New problems you come across are not fixed on the side. Add them to `docs/review/findings.md` in the structure of `.claude/skills/review-setup/documents.md`, and mention them in the report. If you are working off the findings, leave these new ones for the user to look at first.

IDs like `F3` are gone once the document is. Do not use them in code, comments, documentation or commit messages.

## At the end

1. Run all checks from `CLAUDE.md` once more over everything you changed, and `markdownlint-cli2` over the review document.
2. Do not commit or push unless asked. Never add the review documents to Git, also not with `git add -f`.
3. Do not delete the document. If nothing is open any more, tell the user that it can be deleted. If "Considered but dropped" has entries by the user, name them first: they are lost with the file, and one that should last belongs under "Decisions" in `docs/project-context.md`.
4. Report briefly: what was done, how it was tested, what could only be read or needs a real virtual machine, what is still open and why, and what is new.
