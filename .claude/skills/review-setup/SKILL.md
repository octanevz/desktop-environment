---
name: review-setup
description: Claude and Codex review the setup scripts and their documentation independently, attack each other's findings until both agree, and write the result to docs/review/findings.md and docs/review/ideas.md. Changes nothing else.
argument-hint: "[checks or topic, e.g. C6 C7 or \"docs only\"]"
disable-model-invocation: true
---

# Review the setup

You and Codex both review the script package in `linux/` and its documentation: for what is wrong and what would make the daily work better, on every supported release. The aim is a better package, not a long list: what counts is under "What becomes an entry" in [`documents.md`](documents.md). Both lists of findings are fixed blind. Then each side attacks the other's until both agree. The result goes into two documents, and the user decides what gets built:

- `docs/review/findings.md`: what is wrong. `/fix-findings` works it off.
- `docs/review/ideas.md`: what would be better. `/implement-ideas` works it off.

Their structure is in [`documents.md`](documents.md), also in this skill's folder.

Limit for this run (empty means every check): $ARGUMENTS

If the limit is a topic, say first which checks you take it to mean. It holds for both sides and for everything below: the inventory, the findings, the entries that are already in the documents, and the report.

After a compaction of the conversation, read this file, the two guides, and your files in the scratchpad directory again before you go on: the inventory, the lists, the drafts and the state of the debate.

The checks are in [`checklist.md`](checklist.md), in this skill's folder: `${CLAUDE_SKILL_DIR}/checklist.md`. Codex gets the same file, so that both sides work from the user's words.

## Limits

- These two documents are the only files in the repository you may change. Fix nothing and build nothing, however small, and do not update `context/project-context.md`.
- Do not stage or commit anything, least of all the two documents.
- Never run the setup, update or clean scripts on this machine; it may not even be a system they know. To see how a step behaves, copy the folder `linux` into a throwaway container of the release in question, as "Testing" in `context/project-context.md` describes. Do not give the container the Docker socket or the home folder.
- The repository is public: no secrets, email addresses or names of private projects in the documents.

## 1. Prepare

1. Check that `codex` is installed and logged in (`codex login status`) and that the skill `codex-debate:codex-debate` is available. If not, stop and say what is missing; `setup-agents.sh` installs the plugin. Do not carry on with a review by one model. Check `docker info` too: without Docker, say so and go on by reading. What reading cannot settle goes to "Not checked", even if the rest of the check is done.
2. Note `git rev-parse HEAD` and `git status --short`, and copy the repository without `.git` into the scratchpad directory. The review covers the working tree as it is now, and step 4 compares with this copy. `git check-ignore docs/review/findings.md docs/review/ideas.md` has to print both paths; its exit code is 0 for one already. If one is missing, stop and say that `/docs/review/` is missing in `.gitignore`.
3. Read the checklist, `documents.md`, `context/project-context.md`, and "Considered but dropped" and "Not checked" in the two documents, if they exist. What the user dropped there is only raised again if a fact behind the decision has changed; name that fact. Leave the open entries unread until your own list is fixed, so that they do not steer it.

## 2. Your own findings, blind

Work through the checklist before Codex is called. Read the scripts in full; an excerpt does not show what is missing. Save the inventory in the scratchpad directory.

Hold every point against "What becomes an entry" before it goes on the list. Keep findings and ideas apart, and give each the fields `documents.md` lists for it. Mark what you have tested and what you have only read. Look up versions, package names and options in the official documentation, not from memory.

Save the complete list to a file in the scratchpad directory, outside the repository. From then on it is fixed: later changes go through the debate.

Only now read the open entries of the two documents, and the section "New" of the findings. Check whether they still apply, and add them to the debate as a third list, with what the user wrote into them.

## 3. The debate

Load the skill `codex-debate:codex-debate` and follow it, in mode `auto` with a cap of 8 rounds. For this review:

- **Subject:** in the first two rounds the lists, then two drafts in the scratchpad directory, written exactly in the structure of `documents.md`. The debate is not over before Codex has judged the complete drafts, whatever it says earlier.
- **Round 1:** use `advisory-read.md` with the repository as root, starting with the checklist, `documents.md` and `CLAUDE.md`. The charge asks for Codex's own complete review along the checklist, names "What becomes an entry" as the rule for every point, and says that a short list is a good result: one line with the result for every check, also where all is fine, and findings and ideas kept apart. For each of these, severity or kind, place, problem or benefit with the situation in normal use, evidence, and fix or cost in brief are enough; the other fields follow in the drafts. Pass on the limit above, if there is one, and inline the entries under "Considered but dropped", and those the user has struck through (`grep '~~'`), with the rule for them. Codex does not open `docs/review` in this round. It cannot run containers or tests that write files, `test-lists.sh` among them: it asks for those, and you run them. Say nothing about your own findings, not even that there are any.
- **Round 2:** now both lists are fixed. Give Codex yours in full, the third list if there is one, and your rulings on its points. Ask it to attack each of yours, first whether it meets "What becomes an entry" and then whether it is true, and to defend or concede its own. Do the same with its points.
- **Later rounds:** what is still open, and the drafts. Ask once, by round 3, whether both sides have missed something that meets "What becomes an entry".
- **Check before you concede.** Open every `file:line` Codex cites. If a point depends on how a tool behaves, test it in a container or find it in the documentation. The same goes for your own points when Codex doubts them.
- **Ideas are attacked too:** how often the situation comes up, what is installed already, and whether the cost is stated honestly.

## 4. Write the two documents

The drafts become `docs/review/findings.md` and `docs/review/ideas.md`. The points below already hold for the drafts; after the agreement, only correct what does not change the meaning of an entry.

- If a document already exists, bring it up to date instead of starting over: keep open entries that still apply, with their IDs and what the user wrote into them, remove those that are done, and add the new ones. "Done" means that "Done when" is met, not only that the problem is gone. If an entry changes so much that an answer of the user no longer fits it, mark the answer as outdated and ask again. What is under "New" stays there until the user moves it, unless both sides have rejected it. Correct the line numbers and the first paragraph. "Considered but dropped" stays.
- In a run with a limit, entries and "Not checked" lines of other checks stay as they are, apart from a "Depends on" whose entry is done.
- What was dropped in the debate goes to "Considered but dropped", marked "review", if the next review could raise it again, a case that is too rare above all. One line is enough. Plain mistakes are left out.
- A check that could not be completed is listed under "Not checked"; it is not "fine". Its line goes once the check has been completed.
- At the cap, write the documents if Codex has judged the complete drafts, with what is still disputed as `documents.md` says. If the debate breaks off before, do not write them, and say where the lists and drafts are.

First compare the repository with the copy from step 1 (`diff -r`): if the user has changed one of the documents meanwhile, take that over; if a script or guide has changed, repeat the checks it concerns. What changes the meaning of an entry by that goes back into the debate.

Then read both drafts once more as the implementer would: is it clear for every entry what to change, where, and when it is done? Is every ID used once, and can the entries be done in the order of their dependencies? Run `markdownlint-cli2` over them. When all of this is right, copy both to their place with one command.

## 5. Report

Give the report that `codex-debate` asks for, but keep it short: the outcome, the result of every check (fine, the IDs, or why it could not be checked, with the release where that differs), the most important findings and ideas, and what was dropped in the debate and why.

End with what comes next: go through both documents, move what is not wanted to "Considered but dropped" and answer the open questions, then run `/fix-findings` and after that `/implement-ideas`.
