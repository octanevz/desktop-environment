---
name: implement-ideas
description: Builds all open ideas in docs/review/ideas.md, as written by /review-setup, and deletes each one from the document once it is built and tested. Does not commit.
argument-hint: "[IDs, e.g. I1 I4; empty means all]"
disable-model-invocation: true
---

# Implement the ideas

Your task is `docs/review/ideas.md`: build the entries under "Open". The user has been through the list, so whether an idea is worth it is no longer the question.

Only these IDs (empty means all): $ARGUMENTS

If the file does not exist or nothing is open, say so and stop; `/review-setup` writes it.

Follow `.claude/skills/review-setup/implementing.md` from start to end, with its section for ideas. Go on until none of these entries is left, except those that have to stay open. After a compaction of the conversation, read that guide and `docs/review/ideas.md` again before you go on.
