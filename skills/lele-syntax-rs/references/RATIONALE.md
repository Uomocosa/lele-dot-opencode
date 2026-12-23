# RATIONALE — the rules `lele_lint` cannot check

`lele_lint` covers mechanical shape (each rule has a code and a section in the repo's `RULES.md`). The rules
below are judgement: read them before designing, not before linting. Each names the
lele rule that enforces part of it, or says "judgement only".

## 1. One function, one job

When a fragment of code does one nameable thing, extract it into a function with that
name and a colocated test. The name, arguments and return type are the documentation
(hence no comments). When two functions differ in one inner step, pass that step as a
parameter (`impl Fn`).

Limits: pass behaviour, not a flag/enum that switches branches; at most one behaviour
parameter (more means separate functions, or a trait if the behaviours belong together);
the passed function is a named `fn` with its own test; do not merge when the shared part
is two statements or fewer; undo the merge as soon as callers bend to fit it.

```rust
// judgement: two callers differing in one inner step -> parameterize it
fn apply(items: &mut [Item], strategy: impl Fn(&mut Item)) {
    for item in items {
        strategy(item);
    }
}
```

**Depth limit — the one this rule was missing.** An extraction is only meaningful when the
implementation is *more deeply detailed than the interface* (Martin, APoSD–Clean Code;
Ousterhout's deep/shallow ratio). If the body is a single call to another item with a
similar signature, the caller still has to read it: that is a layer, not an abstraction
(§13, SMELLS S5).

This limit judges *designed* seams only. A `#[atomic_delegates]` shell is a one-line
forwarder **on purpose** (`mtds`, LELECORE009, requires the split); shape-only items
(`From`, `Deref`, trait impls) and thin I/O adapters (§3) are likewise exempt from this
depth limit. (Placement is a separate matter: trait impl methods ARE placed by
`mtds` (LELECORE009) like inherent ones — only `impl Default` and methods listed in
`[[lele.project.inline_trait_methods]]` stay inline.) Deleting an
atomic delegate is deleting the architecture, not an abstraction (§13, *Limits*).

Enforced in part by **`helpers_are_methods`** (no private `fn`: a helper is a `pub(crate)` method
of the type it serves — where the body goes is decided by the `mtds` rule when it is enabled),
**`mtds`** (LELECORE009; a method file holds only its body) and **`no_inner_fns`**. Everything
else is judgement.

Refs: Fowler, [Extract Function](https://refactoring.com/catalog/extractFunction.html) and
[Parameterize Function](https://refactoring.com/catalog/parameterizeFunction.html);
Fowler, [FunctionLength](https://martinfowler.com/bliki/FunctionLength.html);
the Rust Book, [closures and iterators](https://doc.rust-lang.org/book/ch13-00-functional-features.html);
Sandi Metz, [The Wrong Abstraction](https://sandimetz.com/blog/2016/1/20/the-wrong-abstraction)
(only for the "undo the merge" limit). Do **not** present "rule of three" or AHA as the rule.

## 2. Ubiquitous language

Pick exactly one word per concept and use it everywhere — files, folders, types,
functions, fields. When a synonym creeps in, rename to the canonical word. State the
canonical term and a one-line domain definition in the crate's own docs, and list the
synonyms you have seen drifting in.

This one is **guidance, not a lint**: `lele_lint` cannot check it. An earlier `vocabulary`
rule tried, matching banned words as contiguous sub-words of every declared
identifier and path component — so `banned = ["index"]` flagged `snapshot_index` and
`peer_index`, which have nothing to do with the concept. It was retired (2026-10-04);
`[[lele.vocabulary]]` is no longer part of `lele.toml`.

A `bool` answers a yes/no question, so **every `bool` — struct field, method/function
return, parameter, local, or newtype — is named as the question it answers.** Never a bare
noun or a state adjective (`is_highlighted`, not `highlighted`; `is_valid`, not `valid`).

- **State questions** take an `is_*` / `has_*` / `can_*` / `should_*` prefix (`is_ready`,
  `has_member`).
- **Fact questions** take a question-form verb: `does_the_cache_contain`,
  `do_all_jobs_have_an_owner`. Established verb predicates (`contains`, `starts_with`,
  `matches`) are fine.
- A leading `all_`/`any_`/`every_` is not a question and needs the verb (`do_all_…`,
  `does_any_…`): `all_jobs_have_an_owner` is a statement whose `false` is ambiguous —
  "none", "not all", or "not yet"?

A `bool` **field** is allowed but rare; SMELLS §S2 decides whether it should be a method or
an enum instead.

Ref: Fowler, [UbiquitousLanguage](https://martinfowler.com/bliki/UbiquitousLanguage.html).

## 3. Functional core, imperative shell (Sans-IO, ports and adapters)

Put the decisions in a pure core that receives inputs and returns outputs/commands, and
keep I/O, clocks, sockets and frameworks in a thin shell that drives the core and executes
its commands. Core folders are named after the domain; adapter folders are named after
the technology they talk to. A `[[lele.project.boundary]]` has **two** checks: lele_lint **`boundary_imports`**
forbids the imports in `cannot_use`, and `lele_function_taxonomy` proves the folder's
functions are honest (`require = "honest"` — no hidden I/O reached through local calls).

Enforced by **`boundary_imports`** (imports) and the taxonomy (honesty).

Refs: Gary Bernhardt, [Boundaries](https://www.destroyallsoftware.com/talks/boundaries);
Firezone, [sans-IO](https://www.firezone.dev/blog/sans-io);
[Sans I/O](https://sans-io.readthedocs.io/);
Cockburn, [Hexagonal architecture](https://alistair.cockburn.us/hexagonal-architecture/).

## 4. Group by feature (screaming architecture)

The top-level source tree should name the features of the system, not the framework that
delivers it. `src/stock/`, `src/roster/`; never `src/handlers/`, `src/models/`. The three
deliberate exceptions in this workspace are the layout folders (`LELECORE018`): the
delegate-body folder `mtds/` (hide delegate bodies until they are needed; a plain name because
every crate has one) and the dunder folders, kept for special folders with their own linter
rules: the container `__basic__/` (optional per crate, see `basics-pattern-rs`) and
`__bevy_systems__/` (all systems of a domain are found in one place, mounted
`#[path = "__bevy_systems__/mod.rs"] pub mod bevy_systems;`).

Exports follow the same feature-oriented rule: **one public path per item**. Two paths to one
item make grep miss half its uses and let callers drift between spellings. **Preludes are the
only exception**: a `prelude` module re-exports items for glob import, and a crate's prelude may
re-export another crate's prelude (`pub use vocabulary::prelude::*;`). Traits and systems keep
their dunder mounts — `__traits__/` and `__bevy_systems__/` are `pub` (or `pub(crate)`) mounts,
never re-exported (`LELECORE018`, LELEBEVY001) — so `domain::traits::Greetable` and
`domain::bevy_systems::poll_events` are their one path. A crate that uses the `__basic__/`
container mounts it private and re-exports its items flat, so a type can graduate to its own file
without changing its path (`basics-pattern-rs`). A vocabulary term is always spelled
`vocabulary::X`, never re-exported by another crate (`vocabulary-pattern-rs`).

Judgement only; the folder shape rules (**`atomic_file`**, **`mtds`** (LELECORE009), **`container_placement`**) enforce the mechanics.

Ref: Robert C. Martin, [Screaming Architecture](https://blog.cleancoder.com/uncle-bob/2011/09/30/Screaming-Architecture.html).

## 5. Parse, don't validate

When a value has an invariant, make the invalid state unrepresentable: a private field
plus `FromStr`/`TryFrom`, a newtype over a checked value. A function that validates and
returns `()` throws the knowledge away; a function that parses returns a type carrying the
proof, so callers never re-check.

```rust
// judgement: a checked newtype replaces a validate() call
pub struct Port(u16);

impl TryFrom<u16> for Port {
    type Error = Error;
    fn try_from(raw: u16) -> Result<Self, Self::Error> {
        if raw == 0 { Err(Error::ZeroPort) } else { Ok(Self(raw)) }
    }
}
```

Judgement only; not enforced. The Rust shape of the newtype is **`single_field_newtype`**.

Ref: Alexis King, [Parse, don't validate](https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/).

## 6. End-to-end tests: Screenplay pattern and turmoil

E2E tests read as a script: actors with goals, attempts as reusable tasks, questions for
assertions. In Rust, give the app a plain `async` handle whose methods are the tasks, and
let the test own the timeouts via `run.step(name, future)`. For a sans-IO core, test it
in-process with `turmoil`: simulated hosts, network and time make a distributed system
deterministic on one thread.

Judgement only.

Refs: Serenity/JS, [Screenplay Pattern](https://serenity-js.org/handbook/design/screenplay-pattern/);
[turmoil docs](https://docs.rs/turmoil); Tokio, [Announcing turmoil](https://tokio.rs/blog/2023-01-03-announcing-turmoil).

## 7. Test vocabulary

- **unit test** — Rust's name for the inline `#[cfg(test)]` tests; lives with the code.
- **usage test** (`test_usage`) — this workspace's required per-file test that exercises
  the item once, proving it is usable.
- **doctest** — a snippet in `///` docs; compiled and run by `cargo test`.
- **integration test** — a test in `tests/` using the crate as a dependency.
- **smoke test** — the narrowest run that proves the app starts and responds.
- **characterization test** — records current behaviour before a refactor.
- **snapshot / golden test** — asserts exact output against a checked-in file.
- **property-based test** — asserts an invariant over generated inputs.

Enforced in part by **`test_inline`** (inline tests only), **`no_tests_in_plain_data`** (LELETEST004; no tests in `__basic__/` or plain-data files), and
**`test_usage`** (every file).

## 8. Dummy `Default` for process handles

A struct that owns a spawned handle (`std::process::Child`, a socket, a task) cannot
`spawn().unwrap()` in `Default` — this workspace denies `unwrap`/`expect`/`panic` (the `clippy_config` lint set, LELECORE012).
Prefer `Option<Child>` with `Default => None` and handle `Some` at the call site. Only add
`#[allow(clippy::unwrap_used)]` with explicit user approval (see SKILL.md §3).

Judgement only; the lint gate is enforced by **`clippy_config`** (LELECORE012).

## 9. Constructors come from `derive_more::From`

When a type needs a `::from()` / `.into()` constructor, derive it with `derive_more`
(enable its `from` feature) instead of writing `impl From` by hand or spelling the
wrapping out at every call site. This holds for any wrapped type, not only `String`:

- **Newtype, same type in:** `#[derive(From)]` gives `From<T>`.
- **Newtype, convertible types in:** add `#[from(forward)]` to get
  `impl<U: Into<T>> From<U>` — `&str` into a `String` newtype, `u32` into a `u64`
  newtype, `&str` into a `PathBuf` newtype.
- **Sum type:** `#[derive(From)]` on an enum gives one `From` per single-field variant, so
  `.into()` picks the variant from the value's type. Unit variants are skipped; two
  variants holding the same type conflict (E0119) — mark all but one `#[from(skip)]`.

```rust
// judgement: derive the constructor; call sites name the value, not the wrapping
#[derive(Debug, Clone, PartialEq, Eq, Deref, From)]
#[from(forward)]
pub struct Username(pub String);

#[derive(Debug, Clone, Copy, PartialEq, Eq, Deref, From)]
#[from(forward)]
pub struct Millis(pub u64);

#[derive(Debug, Clone, PartialEq, Eq, Deref, From)]
#[from(forward)]
pub struct ConfigPath(pub PathBuf);

let user = Username::from("ada");            // was Username("ada".to_string())
let timeout = Millis::from(250u32);          // was Millis(u64::from(250u32))
let path = ConfigPath::from("config.toml");  // was ConfigPath(PathBuf::from("config.toml"))

#[derive(Debug, Clone, PartialEq, From)]
pub enum Shape {
    Circle(Circle),
    Square(Square),
    Empty,
}

let shape: Shape = circle.into();            // was Shape::Circle(circle)
```

Limit: **only for types without an invariant.** `From` is infallible and public, so
deriving it on a checked newtype hands every caller a way around the check. A type with an
invariant gets `TryFrom`/`FromStr` instead (§5) and never derives `From`. Do not derive
`From` speculatively either: add it when a caller needs the conversion.

Judgement only; not enforced. The newtype shape itself is **`single_field_newtype`**.

Ref: [derive_more `From`](https://docs.rs/derive_more/2.1.1/derive_more/derive.From.html).

## 10. State machines — the Rust shape

The concrete Rust realization of §3 (functional core) and the taxonomy. A domain that models a
protocol or session as a machine keeps it in one folder, `{{domain}}::state_machine`:

- **`State`** — `state.rs`, `pub struct State`. Fields are data only: no `outputs` field, no I/O
  handles, no clock. Time and dependencies arrive as parameters.
- **`Input` / `Output`** — `__basic__/enums.rs`, `pub enum Input { ... }` (every event in) and
  `pub enum Output { ... }` (every effect out; e.g. `Notify(Event)` + `NetCommand(NetCommand)`).
- **`update`** — `update.rs`, the single entrypoint:
  `pub fn update(state: &mut State, input: Input, now: EpochSecs) -> Vec<Output>`.
- **Every transition returns its outputs.** `handle_command`, `handle_net_event`, `handle_lobby`,
  `tick`, `dial_candidates`, `send_hello`, ... are all `... -> Vec<Output>` (or `-> Output` for an
  always-single effect). A `outputs: &mut Vec<Output>` parameter is **not** used.
- **Pure readers return values**, not outputs: `fn snapshot(&State) -> Snapshot`,
  `fn hello(&State) -> Hello`, `fn publish_target(&State) -> Option<PublishTarget>`.
- **Other types are allowed** inside `state_machine/` (per-domain enums/structs such as `Hello`,
  `PublishTarget`) — only `State`/`Input`/`Output`/`update` are fixed.
- The folder stays an honest boundary: a `[[lele.project.boundary]]` with `require = "honest"` and
  `cannot_use = ["tokio", "libp2p", "bevy", "std::net", "std::fs", "std::time"]`.

Worked example: `freenet_libp2p_bevy_plugin/src/discovery/state_machine/`. Language-agnostic
rules: `definition-state-machine`.

Judgement only. A `lele_lint` rule could later enforce "a `state_machine/` folder has `state.rs`
+ `update.rs` and no `&mut Vec<Output>` transition parameter" — add it if the pattern recurs.

## 11. Recursion lives in an inner `fn`

A function that must walk a tree should not recurse as the public function, and should not thread
an accumulator **and** a behaviour parameter through its public signature. Put the walk in an
inner `fn recursion(...)` declared inside the public function; the public function owns the
accumulator, calls `recursion` once, and returns it.

```rust
pub fn matching_names(root: &Node, keep: impl Fn(&str) -> bool) -> Vec<String> {
    fn recursion(node: &Node, keep: &impl Fn(&str) -> bool, out: &mut Vec<String>) {
        if keep(&node.name) {
            out.push(node.name.clone());
        }
        for child in &node.children {
            recursion(child, keep, out);
        }
    }

    let mut out = Vec::new();
    recursion(root, &keep, &mut out);
    out
}
```

**Why:** the public signature stays "behaviour in, output out" (`impl Fn(&str) -> bool` →
`Vec<String>`) instead of leaking the recursion's `&mut` accumulator or its `&keep` borrow. An
inner `fn` cannot capture its environment, so it must take everything it needs — including
`&keep` — as parameters; that is the point: what the recursion needs is visible in its own
signature, the caller-facing API is not. When one inner step differs between callers, pass that
step as the behaviour parameter (§1).

**Limits:** use this for genuinely tree-shaped walks. A flat scan is clearer as a `for`/iterator;
a graph that can revisit nodes needs an explicit stack/queue plus a visited set — follow the data
structure. **`no_inner_fns`** bans every other inner `fn`; `recursion` is the one exempt name.

The walk's shape is judgement; the name is enforced by `no_inner_fns`.

## 12. When a newtype earns its place — and why `PathBuf` usually doesn't

A newtype wraps one scalar to make an implicit meaning explicit: `Milliseconds(u64)`,
`Username(String)`. It earns its place when the underlying type is **untyped enough that the
domain meaning is lost** — a bare `u64` could be bytes, seconds or a count; a bare `String`
could be a name, a token or free text. The newtype says which.

`PathBuf`/`Path` is different: the underlying type is **already the domain abstraction**. It
means "a file or directory on this machine" and nothing else, so wrapping it purely to restate
that ("`ScanFolder(PathBuf)` so you know it's a folder") adds a name without removing an
ambiguity. This is SMELLS S1 read the other way: for paths, `PathBuf`/`&Path` is already the
narrowest honest type.

A newtype over a path still earns its place for the two things a bare path cannot express —
an **invariant** or a **role**, never a restatement:

```rust
// BAD — restates "this is a path"; the reader already knows from `PathBuf`
pub struct ConfigPath(pub PathBuf);

// GOOD — an invariant the path itself does not carry (built only after the check)
pub struct ExistingDir(pub PathBuf);

// GOOD — a role, so two paths cannot be swapped at a call site
pub fn copy(from: Source, to: Destination) { /* … */ }
```

The same test applies to every wrapped type, `String` and integers included: wrap to carry an
**invariant** or a **role**, never just a synonym. `Milliseconds(u64)` and `Username(String)`
pass because the bare type was ambiguous; `ScanFolder(PathBuf)` fails because `PathBuf` was not.

Judgement only; not enforced. The newtype shape itself is **`single_field_newtype`**; primitive obsession is
**SMELLS S1**; the invariant-constructor is **§5**; the infallible `From` is **§9**.

The same test rules out multi-field tuples as data carriers: a `(PathBuf, String, String)` is a
positional type one call site must decode by position — see **SMELLS S4**.

## 13. Abstraction — object, action, question

An abstraction is a simplified way of thinking about something that omits unimportant
details (Ousterhout): the **interface** is what matters to the caller, the **implementation**
is what does not. The name of an abstraction therefore sits **one level above its body** —
it states the caller's concept, the body states the mechanism.

Dijkstra's test: *the purpose of abstracting is not to be vague, but to create a new
semantic level in which one can be absolutely precise.* A name that is a synonym for its
inner type, or a restatement of its body, creates no new level and is not an abstraction.

**Three kinds, one per syntactic role** (§12 is the same test for a wrapped scalar):

- **`struct`/`enum` = object abstraction** — a noun: the thing, its state, its invariants
  (`ClickCounter`, `Format`, `Upload`), named for what it *is*, never for how it is stored.
- **`fn`/method = action abstraction** — a verb: the transformation it performs
  (`increment`, `render_states`, `dial_candidates`), named for what it *does*.
- **`bool` = question** — the exception to both: neither noun nor verb, always the yes/no
  question it answers (`is_ready`, `do_all_jobs_have_an_owner`). See §2; a `bool` field is
  rare (SMELLS S2).

**The name/scope gradient.** Names shorten as scope widens (Martin, APoSD–Clean Code):

- **wide scope** (a *domain concept*: a thing the user of the software already knows) — one or
  two words: the concept the caller already has in their head. **`pub` is not wide scope**:
  the atomic-file layout makes nearly every item `pub`, so visibility says nothing here.
- **narrow scope** (body locals, private helpers, `#[rustfmt::skip]` single statements) —
  two, three, four words, or as many as the mechanism honestly needs. **There is no word
  cap**: long is correct when the detail is that specific, and wrong only when it climbs a
  level that is not its own.

`clear_totals` and `make_statement` are public; `is_least_relevant_multiple_of_larger_prime`
is a private helper six calls deep. This matters more here than in either author's book
because **this workspace bans comments** (§1, SKILL.md §1): the name is the only carrier of
intent, so a public name written at the mechanism's level has no comment to rescue it. If a
domain-concept name is climbing past two words it may want splitting into concepts — never
truncating. Internal machinery is the common case and is NOT subject to the 1–2 word
target; its names are routinely 3–7 words (`PeerScoreByLatencyAndUptime`,
`pending_uploads_by_content_hash`, `rebuild_index_after_snapshot_merge`).

**Two kinds of wide-scope name.**
- **Domain concepts**: things the user of the software already knows (`Order`, `Invoice`,
  `Player`). One or two words.
- **Internal machinery**: types, fns, enums and aliases that exist only so a mechanism works
  (caching, syncing, hashing, wire formats, schedulers, bookkeeping), even when `pub`. Use as
  many words as it takes to say *what one value holds* / *what one call does*. When unsure
  which kind an item is, it is machinery: default to the longer, descriptive name.

Test: could someone who never read the implementation say what one value of this type is,
from its name alone? If not, the name is too short.

**Enums.** The name says the value is *one of several kinds* (`…Message`, `…Kind`,
`…Event`, `…Command`); a singular-thing name (`Upload`, `Broadcast`) hides that it is a
choice. Variants are grammatically parallel: all nouns, all past-tense events, or all
instructions. Never mix them.

```rust
// BAD:  past-tense verb next to a plain noun
enum QueueMessage { JobFinished, Status }
// GOOD: all instructions to the receiver
enum QueueMessage { RunThisJob, ReportYourStatus }
```

**The depth test.** An abstraction is only one if its **interface is much simpler than its
implementation**; otherwise it is a *shallow module* — a pass-through that hides nothing and
makes the caller read through it (SMELLS S5). Hidden detail must be a decision the caller
never needs (Parnas: a module hides one design decision — the one that may change); hiding
one they do need is a *false abstraction* (SMELLS S6, §3).

```rust
// BAD — name and body are the same level; the caller learns nothing and reads through
pub fn read_config(path: &Path) -> Result<Config, Error> {
    parse_file(path)
}

// GOOD — the name is the caller's concept; the body is the detail below it
pub fn read_config(path: &Path) -> Result<Config, Error> {
    let mut config = Config::default();
    for line in fs::read_to_string(path)?.lines().filter(|line| !line.starts_with('#')) {
        let (key, value) = line.split_once('=').ok_or(Error::MissingEquals)?;
        config.set(key.trim(), value.trim())?;
    }
    Ok(config)
}
```

**Limits — what the depth test does NOT judge.**

- **Atomic-delegate shells** (`#[atomic_delegates]` `impl` blocks whose bodies live in
  the crate-root `mtds/<type>/<method>.rs`) are one-line forwarders **by definition**;
  the split is mandated by **`mtds`** (LELECORE009), not chosen as a design.
  Judging a delegate shell as a pass-through would delete the architecture — it is shape, not
  an abstraction. Same standing as the `mtds/`, `__basic__/` and `__bevy_systems__/`
  exceptions in §4.
- **Shape-only items** — `impl From`, `Deref`, a trait impl — restate a type, not a concept.
- **Thin adapters at an I/O boundary** (§3) are allowed to be thin; the test is on the
  *concept*, not the line count.

Do not abstract ahead of the code: name the concrete thing first and compress upward only
when the same semantic thing appears a second time (`definition-abstraction` §6; Muratori,
*Semantic Compression*). A wrong abstraction — one that keeps gaining parameters and
conditionals — is inlined and re-compressed, not patched (SMELLS S5; Metz).

Judgement only; the linter cannot count words, and a word-count or name-length rule would
repeat the retired `vocabulary` mistake (§2). **No lint rule is planned for this** —
pass-through stays judgement (SMELLS S5).

Refs: Ousterhout, *A Philosophy of Software Design* (deep/shallow modules, pass-through
methods, different layer/different abstraction, "abstractions not features"); the
Ousterhout–Martin discussion (*Method Length*); Martin, *Clean Code* ch. 3 and ch. 6;
Liskov & Guttag, *Abstraction and Specification in Program Development* (the abstraction
function); Dijkstra, *The Humble Programmer* (EWD340); Parnas, *On the Criteria To Be Used in
Decomposing Systems into Modules*; `definition-abstraction`.

## 14. Conversions take named types; a collection wrapper guards an invariant

**A conversion's argument is a named type, never a bare primitive.** `impl From<usize> for
Deck` compiles, but `Deck::from(52)` does not say what 52 is. Name the argument with a
newtype in the domain's `__basic__/` and convert from that — this is the cure for *primitive
obsession* (SMELLS S1) at the one place it hurts most, the call site:

```rust
// BAD — what is 52? cards, capacity, a seed?
let deck = Deck::from(52);

// GOOD — the argument says what it is; the conversion keeps its standard name
let deck = Deck::from(deck::Capacity(52));
let deck = Deck::try_from(deck::Saved(path))?;
```

The newtype follows §12: it carries a *role* (`Capacity`, `Saved`), never a synonym.
`constructors` (LELE036) reports the one-argument builder and, when the argument is a
bare primitive, tells you to name it first.

`&Path` arguments are fine as they are: the type already says what the value is.

A rule "no `From<primitive>` for a crate type" was considered and dropped. Naming the argument
is advice only, deliberately not enforced: do not add a lint or a `#[deny]` for it.

**Three builders cannot be a `From`/`TryFrom` and stay associated fns.** The linter exempts
them; do not try to force them into a trait impl:

- `async fn` — a trait conversion cannot `.await`.
- `const fn` — `From::from` is not `const`, so the value could no longer be built in a constant.
- a generic argument (`impl Into<String>`, or a type parameter of the fn) — a blanket
  `impl<T: …> From<T>` collides with std's `impl<T> From<T> for T`.

**A collection wrapper exists only to guard an invariant.** `Rooms(Vec<Room>)` adds a name
and nothing else: delete it and pass `Vec<Room>` (`no_collection_newtype`, LELE026). A
wrapper earns its place when the collection has a rule *every* holder must respect — a size
cap, an ordering, uniqueness. `Deck(Vec<Card>)` with at most 52 cards is such a type, and
refusing it would throw away a good abstraction. The test: can you state the rule in one
sentence, and would breaking it be a bug? If yes:

1. Ask the user for a `[[lele.rules.lint.no_collection_newtype.exempt]]` entry in `lele.toml` (`type`,
   `file`, `reason` — the reason is that one sentence; `file` is relative to `lele.toml`). The
   entry is the user's decision, never the agent's. Bevy `Resource` types are exempt: Bevy
   needs a named type for them.
2. Shape the type so the rule can actually hold: a **private** field, `#[derive(Deref)]`
   for read access but **no `DerefMut`**, and the check in `TryFrom` or the type's own
   methods (inside them, reach the collection with `let Self(cards) = self;`).

```rust
#[derive(Deref)]
pub struct Deck(Vec<Card>);

impl TryFrom<Vec<Card>> for Deck {
    type Error = TooManyCards;
    fn try_from(cards: Vec<Card>) -> Result<Self, Self::Error> { /* rejects more than 52 */ }
}
```

A wrapper over unsigned integers (`Bytes(Vec<u8>)`) needs no entry: neither `u8` nor
`Vec<u8>` says what the bytes are, so the name is the whole point.

Enforced: `constructors` (LELE036), `no_collection_newtype` (LELE026). The choice of
*which* collections deserve a wrapper stays judgement, gated by the user's `lele.toml` entry.

## 15. A one-line body stays inline — never pad to keep a delegate

The linter asks rustfmt, not the author's line breaks, which home a method body gets:

- **A one-liner** (one statement rustfmt prints on one line) sits inline under
  `#[rustfmt::skip]`.
- **A single simple `match`/`if`/loop** (each arm one expression, no nested `match`/`if`/loop;
  control words inside macro args don't count), or a body of **2 or 3 statements**, sits in a
  plain `impl` block so rustfmt formats it.
- **Anything else** lives in `mtds/<type>/<method>.rs`; the `test_usage` rule (LELECORE006), not
  `mtds`, owns its test.

When the linter reports a delegate that is a one-liner or a single simple block
(`mtds`, LELECORE009), inline it in the type file and delete the file. **Never** split
one statement into `let x = <expr>; <use of x>`, add a guard that does nothing, or change a
method's signature (for example make it return a value) to reach more statements: that
satisfies the check and defeats the rule.

`[[lele.rules.lint.mtds.exempt]]` (crate plus reason) is the one exception: a crate that cannot
depend on `atomic-delegate-macros` (for example `lele-snake-case`) may keep the
anything-else methods in a plain `impl` block. The entry is the user's decision, never the
agent's.

Enforced: `mtds` (LELECORE009).

## 16. Each crate adds only what it owns

When several crates contribute to one thing (a plugin set, a test driver, a CLI, a report),
each crate adds **only the part about its own types**, and the place that composes them
(an app's `main`, a test binary) is the only one that sees them all. The shared crate offers
an extension point (a trait, a builder `.with(..)`), never a list of its users.

- The core crate never names a downstream type or feature ("lobby", "starboard").
- A downstream crate never reaches into another's internals to report on them; it asks
  for that crate's contribution.
- An example stays an example: test-only contributions live with the tests that use them
  (`tests/<area>/`), not in the example.

```rust
// judgement: core offers the seam; each crate fills in its own part; the composer wires them
pub trait E2EMethods { fn register(&self, remote: RemotePlugin) -> RemotePlugin; }

E2EDriverPlugin::new(port)
    .with(lobby_room::testing::LobbyE2EMethods)   // owned by the lobby-room crate
    .with(StarboardE2EMethods);                   // owned by tests/e2e/starboard
```

Signal: a crate's file imports another crate's types only so it can describe them, or a
shared crate gains a `match` on who is using it. Move that code to the crate that owns the
types.

Judgement only; not enforced. Related: §4 (group by feature), §13 (abstraction).

## 17. Test helpers live in `testing/` — reuse before you add

A test module holds only tests, `use` and `const` (LELETEST005); everything a test needs
besides that — an app builder, a world query, a fixture, a fake — lives in the crate's
`src/testing/`, in `__app__/`, `__queries__/`, `__fixtures__/` or `__fakes__/` (LELETEST006).
Besides the four roles, `src/testing/__basic__/` holds behaviour-free items (types,
constants) shared by two or more roles. An item used by one role stays in that role (in
that role's own `__basic__/` when behaviour-free). LELE019 does not check `src/testing/`:
placement there follows the roles and this section.
There is no usage-count rule: a helper used by a single test still goes there. What keeps
`testing/` small is reuse, checked by judgement:

1. **Search first.** Before adding an item, look in this crate's `testing/`, in the
   `testing` modules of its dependencies (`freenet_libp2p_bevy_core::testing`,
   `lele_bevy_state_machine::testing`, ...) and in tool crates' public API
   (`lele_bevy_preview::scene::*` for previews).
2. **Generalise, don't fork.** If an item almost fits, give it a parameter or a generic
   (`find_one::<C>`, `hover::<C>`, a `LobbyRow` fixture taking `occupants, friends`) rather than
   adding a near-duplicate. Name it for what it builds, not for the test that first used it.
3. **One-off is fine when** nothing reusable exists yet (it is the first of its kind; the
   next test reuses it), or another crate needs it (a `testing` module consumed downstream
   has no in-repo users at all — that is why there is no count rule).
4. **Tool-level helpers go to the tool.** Something every preview or every Bevy test could use
   (a preview clock, faked hover) belongs in the tool crate's public API, not in one
   app crate's `testing/`.

```rust
// BAD: a private copy of an existing fixture, named after its first user
mod tests {
    fn alpha_row_for_pulse_test() -> LobbyRow { /* same as testing::lobby_row */ }
}
// GOOD: reuse (or extend) the shared fixture
use crate::testing::lobby_row;
let row = lobby_row(2, 0);
```

Judgement only; the location is enforced by **LELETEST005/LELETEST006**. Related: SMELLS S9, S13,
§16 (each crate adds only what it owns).

## 18. Corner cases of an honest method are `#[rstest]` cases

An **honest** method (deterministic, no hidden state, no I/O: see `definition-function-taxonomy`)
maps inputs to outputs, so its corner cases are rows of one table. Write them as one
`#[rstest]` with `#[case(..)]` rows next to `test_usage`, not as a pile of near-identical
`#[test]` fns. A **dishonest** method (time, network, a Bevy `World`, channels, async) is tested by
scenarios with setup; a plain `#[test]` / `#[tokio::test]` per scenario is right there, and a
one-case `#[rstest]` wrapper is ceremony.

```rust
// honest: mtds/peer_id/short.rs
#[rstest]
#[case("12D3KooWabcdef", "12D3…cdef")]
#[case("short", "short")]
#[case("", "")]
fn short_truncates_long_ids(#[case] id: &str, #[case] expected: &str) {
    assert_eq!(PeerId::from(id).short(), expected);
}

// dishonest: mtds/swarm/dial.rs: one scenario, plain test
#[tokio::test]
async fn dial_reaches_a_listening_peer() { /* two swarms, dial, await the event */ }
```

Signal: two or more `#[test]` fns in one file whose bodies differ only by literals: fold them
into `#[case]` rows.

Judgement only, not enforced: telling honest from dishonest needs the MIR taxonomy
(`lele-rust-function-taxonomy`), so no lint rule (test-structure plan D9/D10). Related: §17.

## 19. How to write tests here

- One `test_usage` per file (LELECORE007), no length cap. It shows real use:
  | file | `test_usage` shows |
  |---|---|
  | `<type>.rs` | constructs the type / calls one of its methods |
  | `mtds/<type>/<method>.rs` | that one method |
  | `*_plugin.rs` | the plugin added explicitly (`TestApp::new().with_plugin(X)` / `add_plugins(X)`) |
  | inline one-liner in `<type>.rs` | covered by the struct's `test_usage` |
  | `__basic__/`, plain data, `__bevy_systems__/` | no tests |
- Never `let _ = method;` or `assert!(true)` — the call and an assertion on what it
  produced (or its receiver, when it returns `()`) are the test (LELECORE007).
- Other tests in the file are free-named corner cases; they are not `test_usage`.
- Constants are tuned in `constants.rs`, never asserted (D8): assert the behaviour.
- Honest method corners: one `#[rstest]` with `#[case]` rows (§18).
- Dishonest code (time, network, `World`, io): split core/shell (§3); fake at the
  boundary via `testing/__fakes__` (`FakeWireFraming`, `LocalCheckpointBoard`); if neither
  is possible, it is an e2e test under a listed `e2e_test_dirs` (`tests/`), not a unit test.
- A file whose primary item cannot run in a unit test (network, live rustc `TyCtxt`,
  print-only shell with no produced value) ends with `// no test_usage necessary`;
  it is covered by e2e tests.
- Tests never touch the real user environment: a test that runs a child process or writes
  config sets `HOME`/`XDG_CONFIG_HOME`/`GIT_CONFIG_GLOBAL` to a temp dir.
- Helpers go to `testing/` role dunders (`__app__`, `__queries__`, `__fixtures__`,
  `__fakes__`) and are reused (LELETEST006; §17, SMELLS S9); behaviour-free items shared
  by two or more roles go to `testing/__basic__/` (SMELLS S13); a test module
  holds only tests, `use`, `const` (LELETEST005).
- One test module per file; previews may keep a module in `__bevy_systems__/` (D12).
- State comes from `testing/` (§20); each scenario is tested once, at its level (§21).

Enforced in part by **`test_inline`** (inline tests only), **`no_tests_in_plain_data`** (LELETEST004; no tests in
`__basic__/`), **`test_usage`** (every file), **LELETEST005/LELETEST006/LELECORE007**. Related: §17, §18, §20, §21, SMELLS S9.

## 20. Set up tests through `testing/`

Any test that needs a world, an app, or game state builds it through the crate's `testing/`
(app builders, fixtures, queries, fakes). `testing/` exists to make tests readable; a test
that hand-builds a `World`, a `SystemState`, or a domain object that a fixture already
provides throws that away. If `testing/` lacks the helper, add it there (§17), do not inline it.

Exceptions (narrow):

1. Honest functions (plain inputs to outputs, no `World`): call them directly, corners as
   `#[rstest]` (§18). Nothing to set up.
2. Files inside `testing/` itself, testing their own helper.
3. Code `testing/` itself depends on (what the app builder is built from). It still uses
   `testing/` fixtures where it can.

```rust
// BAD: hand-built world and creature, plus a manual system-state query
let mut world = World::new();
world.spawn(cards::creature("Grizzly Bears", 2, 2));
let mut states: SystemState<Query<&Power>> = SystemState::new(&mut world);
let power = states.get(&world).single();
// GOOD: the fixture and the crate's app builder say what the test is about
let mut app = testing::game_with(testing::GRIZZLY_BEARS);
let power = testing::power_of(&mut app, testing::GRIZZLY_BEARS);
```

Judgement only; not enforced. Related: §17, §18, §21, SMELLS S11.

## 21. Test each scenario once, at the level that owns it

A behaviour is asserted at the lowest level that can express it, and only there. Levels,
lowest first:

1. method `test_usage`: shows how to call the method, one minimal case (+ honest corners, §18);
2. feature / rule tests: one simple test per behaviour, smallest setup that shows it;
3. scenario tests in `tests/` (e2e dirs): several features interacting, an expected outcome,
   detailed asserts.

A higher level does not repeat a lower level's case, and a lower level does not re-run a
higher level's scenario. When a method is only reachable through one feature and that
feature's test covers it fully, the method's `test_usage` stays the smallest real call.

Do not cross-reference duplicates with comments (`// tested also in: ...`): comments are
banned in src/ and they rot. Remove the duplicate instead.

Finding duplicates (optional audits, not gates): per-test coverage with `cargo llvm-cov`
(a test whose covered lines are a subset of another's is a candidate), or `cargo mutants`
(a test that kills no mutant another test does not also kill is redundant).

Repo skills may name their concrete levels (e.g. verdigris-style for `MockGame`).

Judgement only; not enforced. Related: §19, §20, SMELLS S12.

## 22. Code that describes reads like its source; code that executes stays behind it

Some code says *what is true* (definitions, rules, tables, configuration); the rest *makes it happen*.
A person checks the first kind line by line against its source, and judges the second by its results.

- **Descriptions use the source's own words** and are built from small pieces that combine. A name for one
  special combination stays local, next to its use; when several files repeat it, propose sharing it.
- **Bookkeeping, conversions and links that the engine can work out never show in a description.** If one
  can't be written cleanly, a piece is missing underneath: propose that piece.
- **A nicer description can cost something behind it.** Before changing the engine for it, say what is lost
  there (a check, speed, a clear structure) and offer the nearest version that loses nothing.

```rust
// BAD: one constant per combination, and plumbing in the description
rule(ORDER_CANCELLED_AFTER_PAYMENT, |order| refund(order.reload().handle().into()))
// GOOD: small pieces in the source's words; the engine reloads the order itself
rule(cancelled() & after(PAYMENT), |order| refund(order))
```

Judgement only. Related: §2, §3, §13.
