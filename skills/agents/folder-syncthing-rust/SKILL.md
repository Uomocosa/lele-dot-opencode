---
name: folder-syncthing-rust
description: Use when the user says "[R] Rust", "rust folder", or "syncthing rust". Points all reads, edits, and commands at /home/uomocosa/Syncthing/[R] Rust instead of the session's starting directory.
---

# Syncthing Rust folder

The session may start elsewhere (e.g. from the phone). Work here instead:

`/home/uomocosa/Syncthing/[R] Rust`

## Rules

1. Always use absolute, double-quoted paths: they contain spaces and `[ ]`.
2. Each crate is its own git repo. Before working, read its `README.md` and `justfile`.
   Read its `AGENTS.md` too when it has one. Ignore `__OLD__` unless asked.
3. Run shell commands as `cd "<crate>" && <cmd>` in the same Bash call, with the PATH
   prefix from the global CLAUDE.md (`just`/`lele-lint` live in `~/.cargo/bin`).
4. Verify with the crate's `just` recipes, not raw cargo: `just build`, `just clippy`,
   `just fmt`, `just test`, `just lint` (or `just check` for the full prek gate).
   Never commit with `--no-verify`; the prek hooks run these same recipes.
5. Load `lele-rs` for any Rust work. The Rust skills are linked in this folder and in each crate, not in `~/.claude/skills`: if a
   skill isn't listed, read `~/.config/opencode/skills/rust/<name>/SKILL.md`.
