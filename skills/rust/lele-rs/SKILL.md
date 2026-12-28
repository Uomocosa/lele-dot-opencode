---
name: lele-rs
description: Use for ANY Rust work in this workspace. Load lele-syntax-rs first, then read its references/RATIONALE.md + references/SMELLS.md in full before naming/designing/reviewing/editing Rust. Binds lele-syntax-rs, rust-env-rs, bevy-rs, libp2p, freenet and related skills. Enforces atomic files, atomic delegates, single_field_newtype/Deref, domain imports, thiserror, test_usage, and reproducible Rust environments.
---

# lele-rs — Rust Stack Indexer (ALWAYS LOADED)

> **MANDATORY — before naming, designing, reviewing, or editing ANY Rust:**
> load `lele-syntax-rs`, then `read` BOTH
> `~/.config/opencode/skills/rust/lele-syntax-rs/references/RATIONALE.md` and
> `~/.config/opencode/skills/rust/lele-syntax-rs/references/SMELLS.md` in full.
> Loading *this* file is not the gate; the two reads are.

> **CRITICAL: NEVER change a repo's `lele.toml` unless the user specifically requested that change in this conversation.**
> A lint error is fixed in the code, not in the config. If a rule looks wrong, or two rules seem to contradict each other, stop and show the user both diagnostics.
> Do not add an exemption, a `level = "off"` or a `reason` on your own initiative. When the user asks, make exactly that change and put their request in the commit trailer `Lele-Config-Request: <their words>`.
> Fixture configs under `lele-lint-test-crates/`, `rule_examples/`, `interactions/` and `tests/fixtures/` are test data; linter work may edit them.

This is the entrypoint for all Rust work. Read this file first, then load the leaf skill that matches your task. v2 has no `instructions[]` binding: `AGENTS.md` is the always-loaded content, and skills are advertised by `description` and loaded on demand via the `skill` tool.

## Leaf Skills

| Task | Load |
|------|------|
| Rust syntax, file layout, delegates, imports, struct shape, judgement rules | `lele-syntax-rs` (+ `references/RATIONALE.md`, `references/SMELLS.md`) |
| Workspace `vocabulary` crate — what is a term, what moves there, domain layout, prelude | `vocabulary-pattern-rs` |
| `__basic__/` container — role files, flat re-export, graduation, opting a crate out | `basics-pattern-rs` |
| Rust dev env — toolchain, tasks, hooks, cargo config (preferred) | `rust-env-rs` |
| Nix/devenv dev env (LEGACY; opt-in only) | `devenv-rs-legacy` |
| Bevy ECS Plugin/Component/System patterns (bevy 0.19, Rust) | `bevy-rs` |
| P2P networking SwarmBuilder, transports, stream protocols | `libp2p` |
| Freenet contracts, delegates, WebSocket clients, node roles/ring, CRDT state design | `freenet` (+ its `glossary/`, `references/`) |
| Avian physics determinism caveat, rollback (Rust) | `avian-rs` |
| Git history, commits, branches, rebase, stash | `opencode-git-workflow` |
| Crate tag CI (test/build/release tag scheme) | `crate-tag-ci` (project skill `.opencode/skills/crate-tag-ci`) |
| Extra iterator adaptors, `Itertools` trait, `iproduct!`/`izip!` | `itertools-rs` |
| Statistics-driven microbenchmarks, groups, `black_box`, `cargo bench` | `criterion-rs` |
| Data parallelism, `par_iter`, `join`/`scope`, thread pools | `rayon-rs` |
| Serialization, `Serialize`/`Deserialize`, `rename_all`/`flatten`, data formats | `serde-rs` |
| CLI parsing, `Parser`/`Args`/`Subcommand`/`ValueEnum`, `#[command]`/`#[arg]` | `clap-rs` |
| Date-time, `Zoned`/`Timestamp`/`Span`, time zones, Temporal format | `jiff-rs` |
| Function taxonomy — pure/impure vs honest/dishonest definitions, pseudocode | `definition-function-taxonomy` |
| State machines — one `update` entrypoint, `State`/`Input`/`Output`, transitions `-> Output` | `definition-state-machine` + `lele-syntax-rs` (RATIONALE *State machines*) |
| Abstraction — object vs action vs question, deep vs shallow, name/scope gradient, wrong abstraction | `definition-abstraction` + `lele-syntax-rs` (RATIONALE §13, SMELLS S5–S7) |
| Workflow skills (`refactor-*-rs`, `plan-remove-dead-code-rs`) — blocking setup: skills, reads, baseline lint, proof block | `references/WORKFLOW_SETUP.md` |

**`lele:taxonomy_check`** runs `lele_function_taxonomy` (a rustc-MIR driver). It checks only
`[[lele.project.boundary]]` folders with `require = "honest"`: every function physically inside must reach hidden
I/O (clock, fs, net, env, process, randomness, non-`Freeze` globals, `thread_local!`) only through its
signature. It exits instantly when no honest boundary is configured (so most crates pay nothing). Logging
(`tracing`/`log` callsites) is treated as honest. A finding is `TAX001`; bad config is `TAX002`.

## Load Order

1. `lele-rs` (this file) — always.
2. `lele-syntax-rs` — for any task that **names, designs, or reviews** code, whether or not
   you edit a file. The linter (`lele_lint`) enforces the mechanical rules (`LELE0xx`;
   `LELEBEVY0xx` from `lele-bevy-lint`); the full list is generated into
   `crates/lele-lint/RULES.md`, and `lele-lint --explain LELE0xx` prints one rule with a
   bad/good example (`--rule-list` lists rules). The judgement rules are **two files
   you must `read` immediately** after loading the skill — the `skill` tool does not inline
   them: `lele-syntax-rs/references/RATIONALE.md` and
   `lele-syntax-rs/references/SMELLS.md`. Do not design, name, or review anything before
   reading both.
3. `rust-env-rs` — when touching `rust-toolchain.toml`, `justfile`, `prek.toml`, `.cargo/config.toml`, or the workspace/`lele.toml` layout. Legacy: `devenv-rs-legacy` for crates that still ship `devenv.nix`.
4. Domain skill (`bevy-rs`, `libp2p`, `freenet`, `avian-rs`, ...) — when the crate depends on that engine/protocol.

## Naming workflow (MUST)

1. **Define before naming.** For each new type, write one sentence saying what one value
   of it represents. If two proposed types sound alike, state how they differ, or merge
   them.
2. **Check the linter's shape rules before proposing a shape** (`lele-lint --explain`).
   Never show the user a shape the linter will reject.
3. **Offer options.** Give several candidates in a table showing how each reads at the
   call site, plus one recommendation.
4. **Preview before writing.** Show the signatures and one call site before any
   implementation.
5. **Every new public name needs approval**, including names that come up mid-
   implementation. Stop and ask; never introduce one silently and report it afterwards.
6. **Re-read recent history before planning** (`git log -5 --stat`). A plan can be stale.

## Global Config Placement

- Global skills live in `~/.config/opencode/skills/<group>/<name>/SKILL.md`; Rust ones in the group `rust`.
- Project filtering lives in `projects/opencode.json: permission.skill`. Pattern `*-rs` already allows `lele-rs`, `rust-env-rs`, `itertools-rs`, `criterion-rs`, `rayon-rs`, `serde-rs`, `clap-rs`, `jiff-rs`, `bevy-rs`, and `avian-rs`; no explicit allow needed. Bare-name tools (`libp2p`, `freenet`) and the `-legacy` skills (`devenv-rs-legacy`) require an exact `allow` rule (they are not matched by any glob).
- **Always-on vs on-demand (v2).** There is no `instructions[]` binding — v2 accepts the field but does not load its entries. Put always-on content in `AGENTS.md` (global or project); skills are advertised by `description` and loaded on demand via the `skill` tool, so the `description` is the only thing the model sees before loading. See `~/.config/opencode/AGENTS.md: Skill Loading (MUST)`.
- **Tool-skill visibility rule:** a skill whose crate dependency is present should be *permitted* (`permission.skill: allow` — `*-rs` matches by glob; bare tools like `libp2p`/`freenet` and `*-legacy` skills need an exact `allow`) so it is advertised when relevant. Do not try to force-load it via `instructions[]` (no effect in v2); to put content in every prompt, add it to `AGENTS.md`.

## Build Verification

Preferred (no Nix): `rust-toolchain.toml` provisions the toolchain; `just <recipe>` runs the tasks
(see `rust-env-rs`). Read the repo's `justfile` first and use `just build|clippy|fmt|test|lint`.

- Local equivalent: `cargo build --all-targets --all-features && cargo clippy --all-targets --all-features -- -D warnings && cargo fmt -- --check && cargo nextest run --all-targets --all-features && lele-lint --config lele.toml .`
- At the end of every non-trivial change run `cargo clippy --all-targets --all-features -- -D warnings` (`just clippy`) before the linter (`just lint` / `lele-lint --config lele.toml .`); fix `clippy -D warnings` first, then lint violations. **Agents NEVER run `bacon` — `bacon clippy` is USER-ONLY (TUI).**
- Legacy (crates that still ship `devenv.nix`): `devenv tasks run lele:clippy 2>&1`, `devenv tasks run lele:lint 2>&1` — each leaf does one job; raw `cargo … 2>&1` is the fallback only when neither `justfile` nor `devenv.nix` is present.

Path with spaces (e.g. `[AAI] Agentic AI`): set `[build] target-dir = "/tmp/frt-build"` (with `jobs = 6`) in `.cargo/config.toml`. `CARGO_TARGET_DIR` in the `[env]` table does NOT redirect cargo's target dir.

> **CRITICAL — NO PIPE:** never pipe a task runner (`devenv tasks run`, `just`) to `| tail`/`| head`/`| grep`. Pipes swallow output and hide diagnostics; always append `2>&1` on the caller.

## `#[allow(clippy::…)]` Gate — IMPORTANT — REALLY IMPORTANT

**No agent may add `#[allow(clippy::…)]` / `#![allow(clippy::…)]` for `clippy::pedantic` + `clippy::nursery` on its own.**

If `cargo clippy --all-targets --all-features -- -D warnings` surfaces a `clippy::pedantic` or `clippy::nursery` lint:

1. Report the exact lint + `file:line` (`Cargo.toml` / `clippy.toml` context).
2. Propose the minimal fix: rewrite the code (`checked_add`, `try_from`, `Ipv4Addr::LOCALHOST`, `if let` vs `match`, etc.) as first choice; `#[allow]` only as last resort.
3. **Stop and ask the user** — do not insert `#[allow]` unless the user explicitly says “allow X at Y”. The user gates all existing `#[allow]` for usefulness and will remove any deemed useless.
4. Existing `#[allow]` in the codebase are not to be broadened or copied to new sites without the same explicit approval — flag them for review instead.

Rationale: `clippy_config` (LELECORE012) forces `pedantic=deny` + `nursery=deny`; per-site `allow` defeats the deny. Only the user decides which pedantic/nursery lints are noise for this workspace. This gate also applies to file-level `#![allow]` and `Cargo.toml` global `allow` overrides — both need explicit user approval.

## Lele Config Enforcement

`lele_enforce_config` and `lele_hook_resync` are retired (2026-10-10) — there is no floor-task
checker and no combined hook config. Config is a workspace `lele.toml` plus one `lele.toml` per crate, consumed
via `lele-lint --config lele.toml <crate>`; the `justfile` (tasks) + `prek.toml` (gates) are the source of truth for
tasks and gates. The canonical template is at
`~/.config/opencode/skills/rust/lele-rs/references/lele-rust-config/`; the freenet overlay is in the
`freenet` skill.

## Per-Repo Task Runner — Read First

Before any `cargo build` / `cargo clippy` / `cargo nextest run` / `lele-lint` on a repo, read its
`justfile` (legacy: `<crate>/devenv.nix`). If a `justfile` exists, run `just <recipe>`; only fall
back to raw `cargo nextest run --all-targets --all-features 2>&1` / `cargo clippy --all-targets --all-features -- -D warnings 2>&1` when neither exists. A workspace keeps `[profile.*]` and
`[workspace.dependencies]` at the root `Cargo.toml`, with crates under `crates/`. **Agents NEVER run `bacon` — it is USER-ONLY.**

Legacy: `devenv-rs-legacy` owns the per-crate `devenv.nix` engine (opt-in only — it is denied by
default; a project must add an exact `devenv-rs-legacy` allow). After editing `devenv.nix`, re-enter
`devenv shell` to regenerate hooks. Do not add `devenv.nix` to new repos — use `rust-env-rs`.
