# Project Brief

Source of truth for project scope. Everything else in the memory bank builds on this file.

## Project

Setup scripts that turn a fresh Linux installation into a complete development workstation, with as little manual work as possible. The machine is a VMware Workstation virtual machine without a GPU.

## Core Requirements

1. **Ubuntu 26.04 LTS** is the main system; the scripts are in `linux/ubuntu/2604-dev/`.
2. **Debian 13** stays available as a second option, with as little maintenance as possible.
3. **The VM edits and controls, containers build, run and test.** All development happens in Docker containers. Small tools are fine on the VM; a toolchain of several gigabytes belongs in an image.
4. **Neovim supports all languages in use on the VM**, as far as that works without their toolchains: Python, C#, TypeScript, React, Angular, SQL and T-SQL, Rust, Solidity, and the usual data and config formats.
5. **One command updates everything** the scripts installed (`update-all`).
6. The documentation lets somebody else do the same setup, starting with creating the VM.

## Goals

- Every script can be run again safely, and carries on when a part fails: it lists what is missing, and the next run repeats only that script.
- Large downloads and logins are optional and asked for.

## Out of Scope

- **Building Docker images** and keeping tools and settings the same in the VM and in containers. That is a separate project; [suggestions-dev-containers.md](suggestions-dev-containers.md) collects what is useful for it.
- Backup tools: the owner archives whole VMs.
- Installing VS Code extensions: Settings Sync does that.
- Machine learning libraries on the VM.
