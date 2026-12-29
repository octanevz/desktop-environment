---
name: implement-ideas
description: Builds all open ideas in docs/review/ideas.md, as written by /review-setup, and deletes each one from the document once it is built and tested. Does not commit.
argument-hint: "[IDs, e.g. I1 I4; empty means all]"
disable-model-invocation: true
---

# Implement the ideas

Your task is `docs/review/ideas.md`: build every entry under "Open", until none is left. The user has been through the list, so whether an idea is worth it is no longer the question.

Only these IDs (empty means all): $ARGUMENTS

If the file does not exist or nothing is open, say so and stop; `/review-setup` writes it.

Follow `.claude/skills/review-setup/implementing.md` from start to end. For ideas, this comes on top:

- **Findings come first.** If `docs/review/findings.md` has open entries for the same scripts, say so and ask whether to go on.
- **Look up** package names, versions and options in the official documentation, not from memory.
- **A new tool is complete** when it is in `lists.sh`, the setup installs it, `update-all.sh` updates it, `check-setup.sh` checks it, and `docs/tools.md` gives its purpose, its settings and the reasons for them. If it has a cache, `clean-tmp.sh` knows it. It works in Zsh and in Bash.
