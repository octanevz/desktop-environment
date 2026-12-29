---
name: review-setup
description: Claude and Codex review the Ubuntu setup scripts and their documentation independently, attack each other's findings until both agree, and write the result to new-ideas.md. Changes nothing else.
argument-hint: "[checks or topic, e.g. C6 C7 or \"docs only\"]"
disable-model-invocation: true
---

# Review the setup

You and Codex both review the script package in `linux/ubuntu/2604-dev` and its documentation: for errors and inconsistencies, but also for missing useful tools and settings. Both lists of findings are fixed blind. Then each side attacks the other's until both agree. The result goes into `new-ideas.md`, and the user decides what gets built.

Limit for this run (empty means every check): $ARGUMENTS

The checks are in [`checklist.md`](checklist.md), in this skill's folder: `${CLAUDE_SKILL_DIR}/checklist.md`. Codex gets the same file, so that both sides work from the user's words.

## Limits

- `new-ideas.md` in the repository root is the only file in the repository you may change. Fix nothing and build nothing, however small, and do not update `docs/project-context.md`.
- Do not stage or commit anything, `new-ideas.md` included.
- Never run the setup, update or clean scripts on this machine; it may not even be an Ubuntu 26.04. To see how a step behaves, copy the scripts into a throwaway `ubuntu:26.04` container, as "Testing" in `docs/project-context.md` describes. Do not give the container the Docker socket or the home folder.
- The repository is public: no secrets, email addresses or names of private projects in `new-ideas.md`.

## 1. Prepare

1. Check that `codex` is installed and logged in (`codex login status`) and that the skill `codex-debate:codex-debate` is available. If not, stop and say what is missing; `setup-agents.sh` installs the plugin. Do not carry on with a review by one model.
2. Note `git rev-parse HEAD` and `git status --short`. The review covers the working tree.
3. Read the checklist, `new-ideas.md` if it exists, and `docs/project-context.md`. What `new-ideas.md` lists as considered and dropped was decided by the user: raise it again only if a fact behind the decision has changed, and name that fact.

## 2. Your own findings, blind

Work through the checklist before Codex is called. Read the scripts in full; an excerpt does not show what is missing.

Each finding has the check it belongs to, `file:line`, what goes wrong in which situation, and the change you propose. For an idea, it is what it gives the user, what it costs (size, maintenance, one more tool to know) and why what is installed does not already do it. Mark what you have tested and what you have only read. Look up versions, package names and options in the official documentation, not from memory.

Save the complete list to a file in the scratchpad directory, outside the repository. From then on it is fixed: later changes go through the debate.

## 3. The debate

Load the skill `codex-debate:codex-debate` and follow it, in mode `auto` with a cap of 8 rounds. For this review:

- **Subject:** the list of findings and ideas. Keep it in the scratchpad directory during the debate; `new-ideas.md` is written at the end.
- **Round 1:** use `advisory-read.md` with the repository as root, starting with the checklist, `CLAUDE.md` and `new-ideas.md`. The charge asks for Codex's own complete review along the checklist: a result for every check, findings and ideas kept apart, with the same details as in step 2. Pass on the limit above, if there is one, and the rule about dropped ideas. Say nothing about your own findings, not even that there are any.
- **Round 2:** now both lists are fixed. Give Codex yours in full, together with your rulings on its points. Ask it to attack each of yours, and to defend or concede its own.
- **Later rounds:** what is still open. Ask once what both sides have missed, especially in the checks where neither found anything.
- **Check before you concede.** Open every `file:line` Codex cites. If a point depends on how a tool behaves, test it in a container or find it in the documentation. The same goes for your own points when Codex doubts them.
- **Ideas are attacked too.** One that is merely nice to have does not survive: it has to be worth its upkeep on this machine.

## 4. Write `new-ideas.md`

Add one section for this review above the older ones and leave the rest of the file as it is. If an open entry from an earlier review covers the same point, update that entry instead of repeating it. IDs are never reused: continue after the highest `F` and `N` number in the file.

```markdown
## Review of <date>

By Claude and Codex, at commit <short SHA><, with uncommitted changes>. <n> rounds, <agreed, or what is still disputed>.

### Results of the checks

| Check | Result |
|---|---|
| C1, short name | fine, or the IDs |

### Findings

- [ ] **F1, short title** (C6, high): what goes wrong and when, with `file:line`. Proposed: the change.

### Ideas

- [ ] **N10, short title** (C16): what it gives and what it costs. Proposed: where it goes.
```

- Findings are sorted by severity (high, medium, low), ideas by benefit.
- Every check gets a row. One that could not be completed says why; it is not "fine".
- A point that is still disputed at the cap is included, marked "disputed", with both positions in one sentence each.
- Write in plain, short sentences, as in the guides. An entry has to make sense to somebody who has not seen the debate.

Then run `markdownlint-cli2 new-ideas.md`, and compare `git status --short` with step 1: nothing but `new-ideas.md` may have changed.

## 5. Report

Give the report that `codex-debate` asks for, but keep it short: the outcome, the most important findings and ideas with their IDs, what was dropped in the debate and why, and what could not be checked. End by asking which IDs to build.
