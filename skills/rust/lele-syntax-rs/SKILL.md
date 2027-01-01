---
name: lele-syntax-rs
description: Use for Rust code in this project — naming, design review, atomic files, LELE0xx/LELEBEVY0xx lint. Read references/RATIONALE.md and references/SMELLS.md in full before naming/designing/reviewing/editing.
---

# lele syntax and architecture

> **MANDATORY FIRST ACTION — before naming, designing, or reviewing anything:**
> `read` `references/RATIONALE.md` and `references/SMELLS.md` (both, in full).
> The `skill` tool does not inline them; this file is not a substitute.

> **CRITICAL: NEVER change a repo's `lele.toml` unless the user specifically requested that change in this conversation.**
> A lint error is fixed in the code, not in the config. If a rule looks wrong, or two rules seem to contradict each other, stop and show the user both diagnostics.
> Do not add an exemption, a `level = "off"` or a `reason` on your own initiative. When the user asks, make exactly that change and put their request in the commit trailer `Lele-Config-Request: <their words>`.
> Fixture configs under `lele-lint-test-crates/`, `rule_examples/`, `interactions/` and `tests/fixtures/` are test data; linter work may edit them.

`lele_lint` enforces every rule that can be checked; each diagnostic carries a code —
`LELE0xx` from `lele-lint`, `LELEBEVY0xx` from `lele-bevy-lint` (`lele-lint --rule-list`,
`lele-bevy-lint --rule-list`). The old `E0xx` scheme is retired. This file is the mental
model plus how to use the linter. Do not memorise rules: ask the linter, and read
`references/RATIONALE.md` for the rules it cannot check.

## 1. Mental model

- **Domain folders.** One folder per feature under `src/` (`src/stock/`). Types, method
  bodies and systems co-locate there; there is no `structs/`/`mtds/` split.
- **Atomic files.** One primary item per file, named after it (`config.rs` holds
  `pub struct Config`). A free `pub fn` in `src/` is an error (`no_free_functions`): make it
  a method of its first argument's type or of its return type (a newtype if neither is a
  crate type); `__bevy_systems__/` and `[[lele.project.entry_points]]` are exempt — where the
  body goes is decided by the `mtds` rule when it is enabled.
- **Struct + delegate shells.** `<type>.rs` holds the struct, its `impl Default`, and the
  empty-bodied shells; bodies live in the crate-root `mtds/<type_snake>/<method>.rs`
  (`mtds`, LELECORE009 — mounted in `lib.rs` as `#[path = "../mtds/mod.rs"] mod mtds;`,
  private and never re-exported — bodies are reached through their type's methods, never
  `mtds::…`; a one-liner, or a single simple `match`/`if`/loop, is inlined instead). One
  `#[atomic_delegates]` block per `impl_item_order` group (LELE027) — constructor shells, `pub`
  shells, `pub(crate)` shells; no block mixes groups and `new` is never delegated (`mtds`, LELECORE009)
  — so hand-written impls sit between the blocks in the fixed order constructors →
  trait impls → `pub` fns:

```rust
// src/clicker/click_counter.rs
#[atomic_delegates]
impl ClickCounter {
    pub fn increment(&mut self) {}
}

// mtds/click_counter/increment.rs
pub fn increment(counter: &mut ClickCounter) {
    let next = *counter + 1;
    *counter = next;
}
```

```rust
// src/stock/unix_time.rs — shells split by group; trait impls slot between them
#[atomic_delegates]
impl UnixTime {
    pub fn from_parts(seconds: u64, nanos: u32) -> Self {}
}

#[rustfmt::skip]
impl std::fmt::Display for UnixTime {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result { write!(formatter, "{}s", self.seconds) }
}

#[atomic_delegates]
impl UnixTime {
    pub fn seconds_since(&self, earlier: &UnixTime) -> u64 {}
}
```

- **Dunder folders** are linter-enforced layout folders (`LELECORE018`: mounted with
  `#[path = ".../mod.rs"]` and named without the dunders everywhere in code — `basic`,
  never `__basic__`). One public path per item: `basic` items are re-exported flat from
  the domain (`RATIONALE` §4); traits and systems keep the folder in their path and are
  never re-exported (`LELECORE018`/`LELEBEVY001`). Two kinds; the code dunders are fully
  linted and hold one item per file:
  - **`__basic__/` (container)** — behaviour-free types by role (plain
    structs/enums/newtypes/aliases/markers), mounted `#[path = "__basic__/mod.rs"]
    mod basic;` (private) with each item re-exported flat from the domain `mod.rs`
    (`pub use basic::enums::HelloKind;` → `domain::HelloKind`; the path survives the type
    graduating to its own `hello_kind.rs`). No code, no tests; a type that gets any
    `impl` graduates to its own file.
  - **`__traits__/` (code)** — one trait per file `<trait_snake>.rs` (`LELE041`), mounted
    `#[path = "__traits__/mod.rs"] pub mod traits;` (or `pub(crate)`) and never
    re-exported — callers write `domain::traits::Greetable` and import it with
    `use crate::domain::traits::Greetable;` to call its methods (`pub use traits::…;` is a
    `LELECORE018` error); never a `Trait` suffix — the folder says it.
  - **`__bevy_systems__/` (code)** — Bevy systems (`LELEBEVY002`), mounted
    `#[path = "__bevy_systems__/mod.rs"] pub mod bevy_systems;` (or `pub(crate)`) and
    never re-exported (`LELEBEVY001`); Rust paths stay
    `{{module}}::bevy_systems::poll_events`.
- **Trait impls co-locate with the type** (`LELE042`): `impl Trait for LocalType` lives in
  the file that defines the type (`cfg(feature)` impls included); blanket impls and impls
  for foreign types live in the trait's `__traits__/` file. A `__basic__` type is a
  container item and keeps no impls — graduate it to its own `<type>.rs` first.
- **Trait impl methods are placed like inherent ones** (`mtds`, LELECORE009): one-liner, simple block,
  or `mtds/<type>/<trait>_<method>.rs` (prefix dropped when the method already starts
  with the trait name: `from_celsius.rs`, `visit_item_mod.rs`). A per-method shell names its
  trait: `#[atomic_delegate(Foo, Rule)]`. Exempt: `impl Default`, and methods listed in
  `[[lele.project.inline_trait_methods]]`, which must stay inline (`mtds`, LELECORE009).
- **Imports.** Import the domain and qualify: `use crate::stock;` then `stock::Item`.
  The one exception is a trait: import it with `use crate::stock::traits::Greetable;`
  so its methods are callable. `super::` is allowed only inside `#[cfg(test)]`;
  `crate::` appears only in `use` items.
- **Struct shape.** Exactly one field means a tuple newtype with `#[derive(Deref)]`, read
  through deref; two or more means named fields. Positional `.0` is banned. A newtype
  wraps one **scalar** value; it never wraps a collection (`no_collection_newtype`) — a collection is held
  directly as a field. A type alias only earns its place when the underlying type is long
  or noisy (`type ModuleInfoMap = HashMap<PathBuf, ModuleInfo>;`); aliasing a short type
  (`type Entries = Vec<Entry>;`) is just repetition. Alias → name a long type only;
  newtype → distinct scalar with an invariant; struct → two or more fields. Need
  `X::from(...)`? Derive it with `derive_more::From` (`#[from(forward)]` to accept `Into`
  types); never on a type with an invariant — see RATIONALE §9.
- **Errors.** `thiserror` enums; never `unwrap`/`expect`/`panic`. Keep a caught error as a
  `#[source]`/`#[from]` field, never its text (`errors`, LELECORE019), and never print the
  source in the variant's message (the same `errors` rule); a binary prints the chain.
- **Tests.** Each non-trivial file carries an inline `test_usage` (or `// no test_usage necessary`; see §19 for how to write tests here).
  Test tags are name suffixes: `_slow` (over 30 s in the fast suite), `_png_preview`, `_scene_preview`, `_mp4_preview` (a plain `_preview` ending is NOT a tag).
  `just test` skips tagged tests; `just slow` / `just previews` / `just test-all` run them (rust-env-rs).
- **No comments** in `src/`/`mtds/` except the final `// no test_usage necessary` opt-out.
  What a comment would explain goes in a name or a log line (`definition-logging`).
- **Helpers are methods.** No private `fn` anywhere (`helpers_are_methods`): a helper is a
  `pub(crate)` method or associated fn of the type it serves — an `#[atomic_delegates]` shell
  (body in `mtds/` — where the body goes is decided by the `mtds` rule when it is enabled)
  or an inline one-liner. In every impl block the `pub` methods come first,
  then the `pub(crate)` ones (`pub_before_crate`). A `mtds/<type>/<method>.rs` file holds only
  `use`s, private `const`s, `pub fn <method>` and its tests (`mtds`, LELECORE009); internal
  types (visitors, hit records) live in `src/` as `pub(crate)`.
- **Recursion.** A tree walk lives in an inner `fn recursion(...)` inside its public function;
  the public function owns the accumulator and returns it (RATIONALE §11). It is the only inner
  `fn` allowed (`no_inner_fns`).
- **Newtype purpose.** Wrap a scalar to carry an *invariant* or a *role*, never a synonym; a
  path (`PathBuf`) is already typed, so don't wrap it just to restate that (RATIONALE §12).
- **Conversions take named types.** `Deck::from(deck::Capacity(52))`, never `Deck::from(52)`:
  wrap a bare primitive argument in a role newtype first (primitive obsession). `async fn`,
  `const fn` and generic-argument builders cannot be `From`/`TryFrom` and stay associated fns.
  A ban on `From<primitive>` was dropped: it is advice, not a lint (RATIONALE §14).
- **Collection wrappers.** No newtype around a collection unless it guards an invariant every
  holder must respect (`Deck(Vec<Card>)`, at most 52 cards): then ask the user for a
  `[[lele.rules.lint.no_collection_newtype.exempt]]` entry, keep the field private, derive `Deref` but not
  `DerefMut` (RATIONALE §14).
- **Body placement.** A one-liner goes inline under `#[rustfmt::skip]`; a single simple
  `match`/`if`/loop or a 2–3 statement body goes inline in a plain `impl` block; anything else
  goes to `mtds/`. Never pad a body or change a signature to keep a file. Only the
  user may add `[[lele.rules.lint.mtds.exempt]]` (RATIONALE §15).
- **Abstraction level.** A `struct`/`enum` name is a noun (the object), a `fn` name is a verb
  (the action), a `bool` is a question; only a *domain concept* name is short (1–2 words);
  internal machinery — even `pub`, which atomic files make almost everything — is named as
  long as needed to say what one value holds / one call does (3–7 words is normal, no cap)
  (RATIONALE §13).

## 2. Working with the linter

```bash
just lint                 # or: lele-lint --config lele.toml <crate>
```

- Install the linter from `github.com/Uomocosa/lele-rust-linter`; in a workspace run it once per
  crate (`lele-lint --config lele.toml crates/<name>`).
- Every finding is an error with a code. Explain one with `lele-lint --explain <name-or-code>`
  (prints the rule with a bad/good example).
- The rule index, one line per rule with the fix to apply, is the generated
  `lele-lint-rules-rs` skill. Load it whenever you clear lint errors.
- `RULES.md` is per-repo (`crates/lele-lint/RULES.md`); never copy rule text here.
- One root `lele.toml` + `clippy.toml` per workspace; boundary `folders` are workspace-relative
  (the config file's directory is the base).
- `--sync-methods` (or `just sync-methods`) regenerates the `mtds/mod.rs` indexes after you add delegates.
- A `[[lele.project.boundary]]` has two checks: imports (`cannot_use`; `boundary_imports`) and honesty
  (`require = "honest"`; `lele_function_taxonomy`). Ubiquitous language is guidance
  only — the linter does not check names.
- Config is Cargo-like: a workspace `lele.toml` (`[workspace]` members/exclude,
  `[workspace.rules.<namespace>.<rule>]` shared settings, `[workspace.honesty]`, other tools'
  tables such as `[verdigris.lint]`) plus one `lele.toml` per member crate (`[package]
  depends_on`; `[rules.<namespace>.<rule>]` with
  `workspace = true` to inherit, keys to override; crate facts `[[boundary]]`, `[[flat_dir]]`,
  `[[prelude]]` (folder or file), `[[glob_import]]`, `[[entry_points]]`; exemptions). Every path
  in a crate file is relative to that crate. Every rule (LELECORE included) is opt-in: a crate
  runs only the rules it lists, no table = off. Some rules `requires` others (`--explain` shows
  it). Folder-scoped rules such as `companion_colocation`, `docs`, `no_tests` take
  `folders = [...]`. `lele-lint --check` (in `just lint`, read-only) fails on unknown rules,
  bad fields, missing `requires`, and stale header or `# CODE · summary` lines, printing the
  exact text to paste. A listed rule is
  turned off only with a `reason`, or exempted per path with a reason; an exemption may say
  `replaced_by = "<rule>"`, and one that suppresses nothing is an error. Every run prints a
  "lele.toml relaxes rules" banner; `lele-lint --config-report` prints the full table.

## 3. `#[allow(clippy::…)]` gate

Never add `#[allow]`/`#[expect]` for `clippy::pedantic`/`clippy::nursery` — including
`Cargo.toml` global allows or file-level `#![allow]` — without explicit user approval.
When clippy objects, rewrite the code; if you cannot, stop and ask. Existing `#[allow]`
are user-gated: do not broaden them or copy them to new sites.

## 4. What the linter cannot check — READ BOTH FILES

`lele_lint` covers mechanical shape (`LELE0xx`; `LELEBEVY0xx` for Bevy — see each repo's
generated `RULES.md`: `crates/lele-lint/RULES.md`, `crates/lele-bevy-lint/RULES.md`).
Everything it cannot check lives in two reference files, and reading both is mandatory
before you design or review code:

- `references/RATIONALE.md` — **principles**: positive design rules (do this).
- `references/SMELLS.md` — **smells**: anti-patterns with bad/good examples (avoid this).

Together they are the written form of how this workspace is built — representation,
decomposition, naming. Most of "the way I program" lives in these two files.

Boundary rule: **if a smell can be detected mechanically, it does not belong in either
file — it becomes a `lele_lint` rule (`LELE0xx`; `LELEBEVY0xx` for Bevy).** Every entry
names the `LELE0xx`/`LELEBEVY0xx` that enforces part of it, or says "judgement only". Read
both before designing.
