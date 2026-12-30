---
name: fix-findings
description: Fixes all open findings in docs/review/findings.md, as written by /review-setup, and deletes each one from the document once it is fixed and tested. Does not commit.
argument-hint: "[IDs, e.g. F1 F4; empty means all]"
disable-model-invocation: true
---

# Fix the findings

Your task is `docs/review/findings.md`: fix the entries under "Open".

Only these IDs (empty means all): $ARGUMENTS

If the file does not exist or nothing is open, say so and stop; `/review-setup` writes it.

Follow `.claude/skills/review-setup/implementing.md` from start to end, with its section for findings. Go on until none of these entries is left, except those that have to stay open. After a compaction of the conversation, read that guide and `docs/review/findings.md` again before you go on.
