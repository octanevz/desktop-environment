---
name: fix-findings
description: Fixes all open findings in docs/review/findings.md, as written by /review-setup, and deletes each one from the document once it is fixed and tested. Does not commit.
argument-hint: "[IDs, e.g. F1 F4; empty means all]"
disable-model-invocation: true
---

# Fix the findings

Your task is `docs/review/findings.md`: fix every entry under "Open", until none is left.

Only these IDs (empty means all): $ARGUMENTS

If the file does not exist or nothing is open, say so and stop; `/review-setup` writes it.

Follow `.claude/skills/review-setup/implementing.md` from start to end. For findings, this comes on top:

- **Reproduce the problem before you fix it,** where a container can show it. The same test then shows that it is gone.
- **Fix the cause, everywhere.** Search the other scripts for the same mistake, and fix it there too if it is the same change.
- **Leave `docs/review/ideas.md` alone;** `/implement-ideas` works on that.
