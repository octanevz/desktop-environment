---
name: review-setup
description: Claude and Codex review the Ubuntu setup scripts and their documentation independently, attack each other's findings until both agree, and write the result to docs/review/findings.md and docs/review/ideas.md. Changes nothing else.
argument-hint: "[checks or topic, e.g. C6 C7 or \"docs only\"]"
disable-model-invocation: true
---

# Review the setup

You and Codex both review the script package in `linux/ubuntu/2604-dev` and its documentation: for errors and inconsistencies, but also for missing useful tools and settings. Both lists of findings are fixed blind. Then each side attacks the other's until both agree. The result goes into two documents, and the user decides what gets built:

- `docs/review/findings.md`: what is wrong. `/fix-findings` works it off.
- `docs/review/ideas.md`: what would be nice to have. `/implement-ideas` works it off.

Their structure is in [`documents.md`](documents.md), also in this skill's folder.

Limit for this run (empty means every check): $ARGUMENTS

The checks are in [`checklist.md`](checklist.md), in this skill's folder: `${CLAUDE_SKILL_DIR}/checklist.md`. Codex gets the same file, so that both sides work from the user's words.

## Limits

- These two documents are the only files in the repository you may change. Fix nothing and build nothing, however small, and do not update `docs/project-context.md`.
- Do not stage or commit anything, least of all the two documents.
- Never run the setup, update or clean scripts on this machine; it may not even be an Ubuntu 26.04. To see how a step behaves, copy the scripts into a throwaway `ubuntu:26.04` container, as "Testing" in `docs/project-context.md` describes. Do not give the container the Docker socket or the home folder.
- The repository is public: no secrets, email addresses or names of private projects in the documents.

## 1. Prepare

1. Check that `codex` is installed and logged in (`codex login status`) and that the skill `codex-debate:codex-debate` is available. If not, stop and say what is missing; `setup-agents.sh` installs the plugin. Do not carry on with a review by one model.
2. Note `git rev-parse HEAD` and `git status --short`. The review covers the working tree. Check with `git check-ignore docs/review/findings.md docs/review/ideas.md` that both documents are ignored; if not, stop and say that `/docs/review/` is missing in `.gitignore`.
3. Read the checklist, `documents.md`, `docs/project-context.md`, and the two documents if they exist. What the user dropped there is only raised again if a fact behind the decision has changed; name that fact.

## 2. Your own findings, blind

Work through the checklist before Codex is called. Read the scripts in full; an excerpt does not show what is missing.

Keep findings and ideas apart, and give each the fields `documents.md` lists for it. Mark what you have tested and what you have only read. If the documents already have open entries, check whether they still apply. Look up versions, package names and options in the official documentation, not from memory.

Save the complete list to a file in the scratchpad directory, outside the repository. From then on it is fixed: later changes go through the debate.

## 3. The debate

Load the skill `codex-debate:codex-debate` and follow it, in mode `auto` with a cap of 8 rounds. For this review:

- **Subject:** the list of findings and ideas. Keep it in the scratchpad directory during the debate; the two documents are written at the end.
- **Round 1:** use `advisory-read.md` with the repository as root, starting with the checklist, `documents.md`, `CLAUDE.md` and the two documents if they exist. The charge asks for Codex's own complete review along the checklist: a result for every check, findings and ideas kept apart, with the fields from `documents.md`. Pass on the limit above, if there is one, and the rule about dropped ideas. Say nothing about your own findings, not even that there are any.
- **Round 2:** now both lists are fixed. Give Codex yours in full, together with your rulings on its points. Ask it to attack each of yours, and to defend or concede its own.
- **Later rounds:** what is still open. Ask once what both sides have missed, especially in the checks where neither found anything.
- **Check before you concede.** Open every `file:line` Codex cites. If a point depends on how a tool behaves, test it in a container or find it in the documentation. The same goes for your own points when Codex doubts them.
- **Ideas are attacked too.** Nice to have is enough, but the benefit has to be real, and the cost stated honestly. One that costs more than it gives, or that something installed already does, is dropped with the reason.

## 4. Write the two documents

Write `docs/review/findings.md` and `docs/review/ideas.md` exactly in the structure of `documents.md`, and follow its rules. Both are for two readers: the user, who goes through them quickly and strikes out what they do not want, and an agent that gets the document as its prompt and has seen nothing of this review.

- If a document already exists, bring it up to date instead of starting over: keep open entries that still apply, with their IDs and what the user wrote into them, remove those that are done, and add the new ones. Correct the line numbers and the first paragraph. "Considered but dropped" stays.
- What was dropped in the debate goes to "Considered but dropped", marked "review", if somebody could reasonably raise it again. Plain mistakes are left out.
- A check that could not be completed is listed under "Not checked"; it is not "fine".

Then read both once more as the implementer would: is it clear for every entry what to change, where, and when it is done? Run `markdownlint-cli2 docs/review/findings.md docs/review/ideas.md`, and compare `git status --short` with step 1: nothing may have changed, because both documents are ignored.

## 5. Report

Give the report that `codex-debate` asks for, but keep it short: the outcome, the result of every check (fine, the IDs, or why it could not be checked), the most important findings and ideas, and what was dropped in the debate and why.

End with what comes next: go through both documents, strike out what is not wanted and answer the open questions, then run `/fix-findings` and after that `/implement-ideas`.
