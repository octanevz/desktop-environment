# Memory Bank

## Memory Bank Structure

The Memory Bank lives in `docs/memory-bank/` and consists of core files and
optional context files, all in Markdown format (kebab-case file names). Files
build upon each other in a clear hierarchy:

### Core Files (Required)

1. `project-brief.md`
   - Foundation document that shapes all other files
   - Core requirements, goals, and scope (including out-of-scope)

2. `product-context.md`
   - Why this project exists
   - Problems it solves
   - How it should work, from the user's perspective
   - User experience goals

3. `active-context.md`
   - Current work focus
   - Recent changes: a rolling window of the last few entries; older
     entries graduate into `progress.md`
   - Next steps: the near-term agreed sequencing; the full inventory
     lives in `progress.md`
   - Open decisions and considerations

4. `system-patterns.md`
   - System architecture
   - Key design decisions (settled)
   - Conventions of the scripts

5. `tech-context.md`
   - Stack and technologies
   - Development setup, checks and testing
   - Technical constraints

6. `progress.md`
   - What works
   - What's left to build
   - Current status (project-scale)
   - Known issues
   - Evolution of project decisions

### Additional Context

- `suggestions-dev-containers.md`: ideas and findings that are out of scope
  here and meant for the separate project that builds the Docker images

Create additional files within `docs/memory-bank/` when they help organize.

## Documentation Updates

Memory Bank updates occur when:

1. Discovering new project patterns
2. After implementing significant changes (new scripts or tools, changed
   decisions)
3. When the user requests **update memory bank** (review all files)
4. When context needs clarification

The Memory Bank summarizes. The comments at the top of each script and the
guides in `docs/` remain the authoritative source of detail.

The repository is public, and so is the Memory Bank: no secrets, no email
addresses, no names or details of private projects.

REMEMBER: Every session starts fresh. The Memory Bank is intended to be a
reliable link to previous work. Read all memory bank files at the start of
every session, and maintain them with precision and clarity.
