---
name: basics-pattern-rs
description: "Use when a Rust crate has (or is about to get, or is about to drop) `__basic__/` folders — the container pattern for behaviour-free types (role files like `enums.rs`, `structs.rs`, `constants.rs`), its private mount and flat re-exports, graduation of a type to its own file, and how to opt a crate out of the pattern (flat domains). Optional per crate: a crate uses it only if its lele.toml enables `container_placement`."
---

# basics-pattern-rs

The `__basic__/` container is **optional, per crate**. A crate uses it when its `lele.toml`
enables `container_placement` (LELE020). A crate without it puts every type in its own
`<type>.rs` (flat domains, see §4).

## 1. What the container holds

Behaviour-free types of one domain — plain structs, enums, newtypes, aliases, ECS markers,
Bevy messages/resources/components without hand-written methods — grouped by role:

```
<domain>/__basic__/
├── mod.rs           `pub mod enums; pub mod structs; ...`
├── constants.rs     (LELE019 also accepts `__basic__/constants.rs`)
├── enums.rs  structs.rs  newtypes.rs  aliases.rs  components.rs  resources.rs  messages.rs
```

Why: behaviour-free types do not each need a file and a test. No `#[cfg(test)]` inside
`__basic__/` (LELETEST004, `no_tests_in_plain_data`); a type in `__basic__/` keeps no impls (LELE042): when it gains one,
it graduates.

## 2. Mount and exports

`__basic__/` is mounted **private** under its plain name and each item is re-exported **flat**
from the domain `mod.rs` (LELECORE018):

```rust
#[path = "__basic__/mod.rs"]
mod basic;

pub use basic::enums::HelloKind;   // callers write domain::HelloKind
```

## 3. Graduation (why the flat re-export)

A basic type that gains behaviour **graduates** to its own `<domain>/<type>.rs`. Because callers
only ever saw the flat path `domain::HelloKind`, the move breaks nobody: only the domain
`mod.rs` line changes (`pub use basic::enums::HelloKind;` → `mod hello_kind; pub use
hello_kind::HelloKind;`). A `pub mod basic;` mount would leak a second path,
`domain::basic::enums::HelloKind`, that breaks the day the type graduates. This is the
`__basic__`-specific reason for "one public path per item" (lele-syntax-rs RATIONALE §4).

## 4. Opting out: flat domains

A crate may drop the pattern (vocabulary crates always do, see `vocabulary-pattern-rs`):

1. `lele.toml`: remove `[rules.lint.container_placement]`; list the domain folders in
   `[rules.lint.companion_colocation] folders = [...]` (LELE048).
2. Every basic type gets its own `<domain>/<type>.rs`. A type whose only user is one same-crate
   type lives inline in that user's file (companion, LELE048).
3. Constants go to `<domain>/constants.rs` (LELE019).
4. The domain `mod.rs` swaps `pub use basic::<role>::X;` for `mod x; pub use x::X;` — public
   paths do not change, so no caller changes.
5. Plain-data files need no test (LELETEST004).

`src/testing/` keeps its `__basic__/` folders either way: LELETEST006 requires them.

### Rules that switch on when a type leaves `__basic__/`

Several rules skip `__basic__/`, so flattening shows findings the container hid. Grep the domain
for them **before** moving files and decide the answers up front (renames are public API changes:
callers outside the domain need edits, so the user decides the new names).

- **LELE012 `no_stutter`**: a name that repeats its folder (`p2p::P2PSet`,
  `spectator::SpectatorCount`). Do not take the lint's bare suggestion (`p2p::Set`) by default:
  name what the type is for (`p2p::MailboxIo`, `spectator::Audience`), so it still reads well
  once imported without the folder prefix.
- **LELECORE001 `atomic_file`**: a file `<existing_type>_<rest>.rs` is read as a method file of
  that type unless its own item is named after the stem. Structs, enums and (since lele-lint
  e58c386) `pub type` aliases count, so `held_topics.rs` holding `pub type HeldTopics` is fine
  next to `held.rs`.
- **LELE048 `companion_colocation`**: a type used by one same-crate type only must move INTO that
  type's file, ordered by field mention, then by method signature. Every function in
  `mtds/<host>/` (constructors and helpers too) counts as the host using the type, so error types
  such as `SealError` usually become companions of their host.
- **LELECORE006 `test_usage` / LELETEST004 `no_tests_in_plain_data`**: plain-data files need no test, and a test there is an
  error. An alias-only file (only `use` + `type` items) is plain data. A file with an alias plus a
  `fn` is not.

Flatten one or two domains per commit, so the user can settle each batch of findings separately.
