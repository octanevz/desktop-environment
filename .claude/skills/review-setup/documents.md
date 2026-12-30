# The two review documents

`/review-setup` writes them, the user goes through them, and `/fix-findings` and `/implement-ideas` work them off:

- `docs/review/findings.md`: bugs, errors, defects, inconsistencies, and every requirement of the checklist that is not met.
- `docs/review/ideas.md`: tools, settings and improvements that would be nice to have. Nothing is wrong without them.

An entry belongs into exactly one of them. If something is wrong today, it is a finding, however small.

Both are in `.gitignore` and never committed. They only hold work that is still to be done: an entry that is done is deleted, not ticked.

## Rules for both

- **Every entry stands on its own.** Somebody who has seen neither the review nor the other entries can judge it, and an agent can implement it without asking. Name files, functions and options in full.
- **Quick to judge.** The title says what is wrong or what would be new, not only where. One to three plain, short sentences per field. Leave optional fields out instead of writing "none".
- **One entry, one change.** Split what can be decided or built separately. Put the same mistake in several places into one entry that lists all of them.
- **Order:** findings by severity, ideas by benefit, the most important first. An entry that needs another one names it under "Depends on".
- **Severity:** *high* means that the setup or an update breaks, data is lost, security suffers, or something as serious. *Medium* means wrong or missing in some situations. *Low* is the rest.
- **IDs** are `F1`, `F2` for findings and `I1`, `I2` for ideas. The first paragraph names the next free number; raise it with every new entry and never lower it, because finished entries are deleted. If it is missing, it is one above the highest ID in the file. Do not renumber.
- **Open question** is only for something the user has to decide. Give the options and a recommendation. A point that is still disputed after the debate gets one, with the position of each side.
- **"Considered but dropped"** has one line per entry, with who dropped it, when and why. What the *user* dropped is only raised again if a fact behind the decision has changed. What the *review* dropped, or an agent while working the document off, may come back with new evidence. An entry that comes back keeps its ID, and says what has changed. One that is struck through under "Open" counts as dropped by the user.
- The repository is public, and an entry can end up in a commit message: no secrets, email addresses or names of private projects.

## `docs/review/findings.md`

```markdown
# Review findings

Last review: <date>, by Claude and Codex, at commit <short SHA><, with uncommitted changes>. <n> rounds, <agreed, or: IDs still disputed>. Limited to <checks>. Line numbers are those of the reviewed files. Next number: F<n>.

**To review:** move what is wrong or not wanted to "Considered but dropped" with a reason, move what you want from "New" to "Open", and answer the open questions in place. Everything left under "Open" gets fixed.

**To implement:** fix every entry under "Open" as described in `.claude/skills/review-setup/implementing.md`, and delete each one as soon as it is done.

## Open

### F1 (high): <what is wrong>

- **Where:** `path/file.sh:123`, `function_name`
- **Problem:** <what goes wrong, in which situation, and what follows from it>
- **Evidence:** <tested: how, and what happened | read: what the code does | documentation: link>
- **Fix:** <the change, with the files it touches>
- **Done when:** <something that can be checked>
- **Check:** C6
- **Depends on:** F2
- **Open question:** <what the user has to decide; options; recommendation>

## New

<entries like those above that an agent found while working off a document. Nobody has reviewed them, and they are not fixed from here>

## Not checked

- **C10:** <what could not be checked, and why>

## Considered but dropped

- **F3, <title>** (review, <date>): <what it was, and why it was dropped>
```

## `docs/review/ideas.md`

```markdown
# Review ideas

Last review: <date>, by Claude and Codex, at commit <short SHA><, with uncommitted changes>. Limited to <checks>. Next number: I<n>. Nothing here is wrong today; these are improvements.

**To review:** move what you do not want to "Considered but dropped" with a reason, and answer the open questions in place. Everything left under "Open" gets built.

**To implement:** build every entry under "Open" as described in `.claude/skills/review-setup/implementing.md`, and delete each one as soon as it is done.

## Open

### I1 (tool): <what would be new>

- **Benefit:** <what gets better, and in which everyday situation>
- **Cost:** <size, upkeep, one more thing to know, risks>
- **Today:** <how it works without it, and why what is installed is not enough>
- **Proposal:** <what to install or set, and in which files>
- **Done when:** <something that can be checked>
- **Depends on:** I2
- **Open question:** <what the user has to decide; options; recommendation>

## Considered but dropped

- **I3, <title>** (user, <date>): <what it was, and why it was dropped>
```

The word in brackets is the kind: *tool*, *setting*, *script* or *docs*.

A section without entries says "None."
