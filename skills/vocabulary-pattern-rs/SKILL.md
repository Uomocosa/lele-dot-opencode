---
name: vocabulary-pattern-rs
description: Use whenever a Rust workspace has a `vocabulary` crate (any `*/vocabulary/Cargo.toml`) — before adding, moving, renaming or reviewing a type or trait, and whenever deciding which crate a type lives in. Defines what vocabulary is, which methods may live there, when a type moves into it, its domain-folder layout, its prelude, and its lele.toml. Project skills (e.g. verdigris-vocabulary) extend it.
---

# vocabulary-pattern-rs

## 0. Definition

`vocabulary` is the workspace's dictionary: the **general terms** the whole workspace speaks,
and their definitions, with almost no logic. A term is anything a reader needs to know by name
to understand the workspace:

- data types (structs, enums, newtypes, aliases) — `PeerId`, `Zone`, `UnixTime`;
- **contract traits** — the interfaces two parts of the workspace agree on (`Mailbox`,
  `NetworkDriver`), and trait aliases that name a set of bounds (`GamePayload`);
- **resource slots** that hold a term in an ECS world (`LocalPeer`, `EngineMailbox`).

Every other crate depends on `vocabulary`; `vocabulary` depends on no workspace crate.

## 1. What a vocabulary term may have

ALLOWED — these restate a term, they decide nothing:

- fields, variants, derives (Bevy derives only through `#[cfg_attr(feature = "bevy", derive(..))]`);
- construction: `Default`, `From` / `TryFrom`, `FromStr`, `from_*` constructors;
- conversions between vocabulary terms (`Topic::from(&Zone)`, `Author::from(&PeerId)`);
- operators and arithmetic on its own values (`Add`, `BitAnd`, `checked_add`, `saturating_add`);
- `Display` / `Debug`, and questions about the term's own value (`zone.restricted()`);
- **leaf constructors that read the world** — `UnixTime::now()`, a random `GameId`. They are
  terms too ("now", "a fresh game id"). They are dishonest, so the rule moves to the caller:
  they are called only at the top level (Bevy systems, `main`, drivers, binaries) and their
  value is passed down; an honest core (a state machine, `require = "honest"` boundary) receives
  `now: UnixTime` as an argument and never calls `UnixTime::now()` itself.

NOT ALLOWED — this is logic; it lives in the crate that owns the behaviour:

- algorithms over terms (diffs, scheduling, routing, rendering a history, anti-entropy);
- state machines, Bevy systems, plugins, `App` wiring;
- lowering a term into another crate's representation (codecs, compilers, datalog);
- sockets, files, threads, async runtimes.

When in doubt: if the method's name is a word of the domain and its body only restates the
term, it stays; if it is a step of a process, it moves to that process's crate.

## 2. When a type moves INTO vocabulary

A type belongs in vocabulary when it is a **general term of the workspace**, not an internal
detail of one crate. Signals:

1. **Two or more workspace crates use it** — a strong signal it should move (not a rule: a
   general term used by one crate today may still belong here).
2. **Its field closure is vocabulary terms or std**: everything it contains must move with it,
   or already be here.
3. It reads as a word of the domain (`LocalPeer`, `Incoming`), not a helper for one algorithm
   (`PendingHistoryFetch` stays in its state machine).

Moving a type: delete the old definition, drop every re-export of it, and make callers write
`vocabulary::X` (or use the prelude). Renames happen in the same commit as the move when the
old name only made sense in its old crate.

## 3. Layout

```
vocabulary/
├── Cargo.toml
├── lele.toml
├── mtds/                 delegate bodies (`mtds/<type>/<method>.rs`), as in every crate
└── src/
    ├── lib.rs            private `mod <domain>;` + flat `pub use <domain>::{..};`
    ├── prelude.rs        `pub use crate::{..}` of EVERY public term
    ├── macros.rs         exported macros, if any
    ├── <domain>/         one folder per domain of the workspace, flat (no subfolders)
    │   └── <term>.rs     one term per file, companions inline
    └── contracts/        the contract traits and the types they exchange
```

- **No `terms/` folder**: everything in vocabulary is a term; the folder would restate the
  crate's name. Split by **domain** instead (`identity/`, `scope/`, `wire/`, `sync/`, `time/`,
  …), and keep contract traits in `contracts/`.
- Domain folder names describe the role and **must not stutter** with the types inside
  (LELE012 `no_stuttered_type` flags a type whose snake_case name starts with `<folder>_`):
  `identity/peer_id.rs`, not `peer/peer_id.rs`.
- Domains mount **private** and every term is re-exported flat from `lib.rs`, so the one public
  path is `vocabulary::PeerId`. A term can change domain folder without breaking any caller.
- Every public term has a `///` doc that defines it — as many lines as the definition needs.
  The doc is the glossary entry: say what the term is, what it is for, and how it relates to
  the terms next to it.
- An existing vocabulary crate laid out differently (e.g. verdigris's `terms/`) is not
  restructured unless the user asks.

## 4. Imports and the prelude

- **One public path per item**: callers write `vocabulary::X`. No other crate re-exports a
  vocabulary term (`pub use vocabulary::X` in another crate's module is a second path).
- **Preludes are the exception.** `vocabulary::prelude` re-exports every public term, and a
  crate's own prelude may `pub use vocabulary::prelude::*;`.
- `use vocabulary::prelude::*;` is allowed everywhere and needs no config: LELE016
  (`domain_import`) only checks `crate::` paths. A crate that globs its OWN prelude
  (`use crate::prelude::*;`) lists the folders in its `lele.toml`:

```toml
[[glob_import]]
module = "prelude"
folders = ["src"]
reason = "Vocabulary terms are the workspace's shared words; they are used bare."
```

## 5. Tests

- A plain term (data only, derives, no hand-written method) needs no test.
- A method follows `test_usage` as everywhere else (LELECORE006/007).

## 6. lele.toml

```toml
[[boundary]]
name = "vocabulary is words, not behaviour"
why = "Shared terms of the workspace; no runtime, no sockets, no ECS scheduling."
folders = ["src"]
cannot_use = ["tokio", "libp2p", "bevy::prelude", "bevy_app", "std::net", "std::fs"]

[[flat_dir]]                       # one entry per domain folder
path = "src/identity"
reason = "One term per file, companions inline."

[rules.lint.companion_colocation]
workspace = true
folders = ["src/identity", "src/scope", "src/contracts"]   # every domain folder
```

`container_placement`, `constants_placement`, `atomic_file` and `trait_placement` are not
enabled: the domain folders replace `__basic__/` and `__traits__/` here.

## 7. Checklist — adding or moving a term

1. Grep the workspace: who uses it, from which crates? (§2.1)
2. List its field closure; does every part pass §1, or move with it? (§2.2)
3. Name it with the domain's canonical word (lele-syntax-rs RATIONALE §2) and write its `///`.
4. Each method passes §1, or stays in / moves to its owning crate.
5. Pick the domain folder (no stutter), add `mod`/`pub use` in `lib.rs`, add it to `prelude.rs`.
6. Delete the old definition and its re-exports; callers write `vocabulary::X` or use the prelude.
