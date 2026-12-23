# Audit lenses

Load the full section for any rule a proposal touches (`lele-lint --explain <CODE>`). For the
`name` lens always read LELECORE001, LELE012, LELECORE010, LELE026, LELECORE009.

## `repeat` (SMELLS S14)

- **Same steps** — functions that differ in names, values or one inner step → one function, the difference as data or a passed
  function (RATIONALE §1).
- **Same literal** — a struct or expression spelled out in several files → the missing piece underneath, in the source's words (RATIONALE §22).
- **Nearly the same** — list what differs between the copies before merging: a difference can be a bug in one of them, or a reason to keep them apart.
- **Files that took everything** — a file that grew far beyond its neighbours usually holds several jobs → split by job.
- **Tests** — the same scenario more than once, or the same long setup → SMELLS S9, S12.

## `lint`

- Every finding cites its rule code; `judgement` when no rule covers it; prefix `baseline` for
  pre-existing ones.
- Passing only through an exemption (e.g. an unused `Serialize` derive silencing `LELE026`) is a
  finding, not a pass.

## `name` — vocabulary (RATIONALE §2, §12, §13)

Inventory per crate: modules/folders, `pub struct|enum|type`, Cargo features, `tracing` targets,
log keys parsed by tests, `#[macro_export]` macros, `bool` fields — with where each is
constructed and read.

- **Synonym drift** — one concept, several words across code, logs, features, docs. Pick ONE.
- **Stutter** — `parse::ParseConfig` → `parse::Config` (LELE012). Renaming a module can make its
  types stutter; check both ways. If the user's name violates a lint, offer the compliant form.
- **Questions** — every `bool` reads as the question it answers.
- **Dead** — constructed/written but never read. Grep for reads, not the name.
- **Role vs synonym** — a newtype restating its inner type is `delete`/`merge`; one carrying an
  invariant or role stays.
- **Merge sanity** — merge only if both share a source of truth; never replace one type with two
  fields that must agree (SMELLS S3).
- **Wire/persisted** — renames on serde/bincode types: re-keying is free, but require a
  cross-crate round-trip test and regenerate every artifact.
- **Log coupling** — renaming a log key/target updates test parsers and env filters in the same batch.

## `shape` — abstraction (`definition-abstraction`, SMELLS S5–S7)

- **Scope gradient** — domain concept: 1–2 words; internal machinery (even `pub`) and narrow
  scope: as long as needed (3–7 words is normal). A truncated machinery name → lengthen it.
  A wide name that leaks the mechanism → rename or `deepen`.
- **Shallow / pass-through** — interface as complex as the body → `deepen` (absorb the caller's
  work) or inline. Exempt: `#[atomic_delegates]` shells, `From`/`Deref`/trait impls, thin I/O
  adapters.
- **Wrong abstraction** — grows parameters, flags, "just this once" branches → inline into callers,
  drop what each doesn't need, re-extract the surviving duplication.
- **Mixed levels** — a body mixing a high-level step with low-level detail → extract the detail.
- **False abstraction** — hides a decision callers actually depend on → expose it in the signature.
- **Premature** — an abstraction with one user and no hidden decision → inline.
- **Primitive fields** — `item_count: usize` when the items exist upstream → `items: Vec<Item>`.
- **Functional reshapes** — `definition-functional-patterns` FP1–FP9 (higher-order fn, iterator
  pipeline, core/shell, transform-not-mutate, illegal states, combinators, table, composition,
  closures over state); cite the id, only when smaller AND clearer.

Verdicts: `keep` · `rename` · `merge` · `delete` · `split` · `deepen` · `inline` · `out of scope`.
