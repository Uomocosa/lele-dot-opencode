---
name: refactor-workflow-rs
description: Use when planning or applying a refactor of one or more Rust crates with user approval — finds repeated shapes, unclear names, wrong abstractions and lint findings, proposes behaviour-preserving batches with before/after code, and applies them one at a time, or hands an approved plan to an orchestrator. To clear lint errors autonomously (no approval) use lele-lint-fix-rs.
---

# Refactor Workflow (Rust)

Goal: code the user finds easier to read, with the same behaviour. This skill says how to find, show and apply a refactor;
what good code is stays in `lele-syntax-rs` (RATIONALE, SMELLS) and the repo's own style skills.

> **CRITICAL: NEVER change a repo's `lele.toml` unless the user specifically requested that change in this conversation.**
> A lint error is fixed in the code, not in the config. If a rule looks wrong, or two rules seem to contradict each other, stop and show the user both diagnostics.
> Do not add an exemption, a `level = "off"` or a `reason` on your own initiative. When the user asks, make exactly that change and put their request in the commit trailer `Lele-Config-Request: <their words>`.
> Fixture configs under `lele-lint-test-crates/`, `rule_examples/`, `interactions/` and `tests/fixtures/` are test data; linter work may edit them.

## Invocation

`/refactor-workflow-rs {crates} [--lens repeat|lint|name|shape]` — default: the whole workspace, all four lenses. A list of
files or remarks from the user is a scope too: start from those.

## 1. Setup

Run `~/.config/opencode/skills/rust/lele-rs/references/WORKFLOW_SETUP.md`, and load `definition-abstraction` and
`definition-functional-patterns`. Open the first reply with its **Setup:** proof block. While other agents work in the
repo, only read: skip its baseline run, say so in the block, and do it before the first edit.

## 2. Audit

Read each item's **definition and its users**; meaning comes from the code, not the name. Never invent a crate. Tag every finding
`crate | file:line | lens | change | why`. Checklists: `references/LENSES.md`.

- `repeat` — the same shape in several places (SMELLS S14). Look here first; rank by number of copies.
- `lint` — `LELE0xx` / `LELEBEVY0xx` / clippy findings, cited by code.
- `name` — one word per concept, stutter, bools as questions, dead items, wire types, log keys.
- `shape` — shallow pass-through, wrong or false abstraction, mixed levels in one body.

## 3. Propose (no edits)

Use the **Proposal** template in `references/TEMPLATES.md`: a short table of batches, one before/after per **kind** of
change, and what the change costs behind it (RATIONALE §22). The user judges readability from the before/after; fewer lines is a
side effect, not an argument. Then ask which batches to go on with.

- One change family per batch, so a failure is attributable. Order: lint, renames, dead code, abstraction and repeated shapes,
  type shape, wire or saved data (+ round-trip test, regenerated files), wording (features, log keys + their parsers, docs).
- A bug found on the way is its own item: a red test first, its own commit, never inside a refactor batch. A behaviour change that isn't a
  bug fix is out of scope.

## 4. Apply

What the user approved decides how far to go:

- **One batch** (default): apply it, verify, show the next batch with the **Next batch** template, stop.
- **The whole plan**: go on batch by batch, or hand the plan to the orchestrator skill the user names; it groups the batches into jobs and tests once per milestone.
  Anything that turns out different from the approved before/after goes back to the user.

For each batch:

- `git mv` for file renames; after a bulk replace, grep for the old name (code, docs, tests, examples).
- A refactor adds no test. Verify every reviewed crate: `just build|clippy|fmt|test|lint` (+ repo recipes; raw `cargo` without a `justfile`), PATH
  prefix, `2>&1`, never piped. Green = no finding beyond the baseline.
- Red: stop and fix only this batch. If the fix keeps growing, revert the batch and propose the smaller step it needs first (Mikado).

When the plan is done, audit again before proposing more; never carry an old table forward.

## Hard rules

- No edit before the user approved it.
- Report meanings from code you read; mark guesses as guesses.
- No `#[allow(...)]` without the user's sign-off.
- Commit only when the user or the orchestrator skill in use allows it, one commit per batch. Agents never run `bacon`.
