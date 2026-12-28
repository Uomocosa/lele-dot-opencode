---
name: free-model-check
description: Use when the user invokes /free-model-check [--eval] [--edit] [model...], or when an orchestrator finds every FREE list model in model-roster limited. Lists the opencode free models, probes which answer, optionally runs a fixed timed plan eval (and an edit eval in a throwaway crate) against a same-day baseline, writes one report and PROPOSES model-roster changes; the roster changes only after the user approves. Works with any project.
---

# Free model check

Keeps the FREE list in `model-roster` honest: which free models exist, which answer, how well.
Model ids live only in `model-roster`; this skill reads it and proposes edits to it.

Paths:
- `OC=~/.opencode/bin/opencode` (not on the Bash tool's PATH).
- `RUST="/home/uomocosa/Syncthing/[R] Rust"`; limits log `$RUST/.local-run/model-limits.log`
  (format and 7-day rule: `model-roster`).
- Run folder `D=$RUST/.local-run/orchestrator/<YYYY-MM-DD>-free-model-eval/` (new each day; add `-2` if it exists).

## 1. List

`$OC models 2>&1 | grep -- '-free$'`. Compare with the roster FREE list and its "Do not use" line:
- **new**: listed by opencode, not in the roster;
- **gone**: in the roster, no longer listed (propose removing);
- **known**: both.
The same model under two providers (`opencode/x-free`, `opencode-go/x-free`) is two ids; probe both.

## 2. Probe

Read the limits log first: skip ids with a `limited` line in the last 7 days (log `skipped`).
Probe the rest in parallel, from an empty folder `$D/cwd`:

```bash
timeout 90 $OC run -m <id> "reply OK" < /dev/null 2>&1 | tail -3
```

Classify: answers `OK` -> `ok`; "Free usage limit reached" -> `limited`; anything else (unavailable,
country-blocked, deprecated, timeout) -> `unavailable` with the first error line. Append one log line
per id. Without `--eval` stop here and report.

## 3. Eval (`--eval`: new models + the named ones; default also the current FREE #1 as baseline)

Always include the current FREE #1 as a **same-day baseline**: speed varies by hour (throttling).
Run all models in parallel, each in its own empty cwd, timeout 300 s, and time them:

```bash
mkdir -p "$D/plan" "$D/cwd-<name>"; cd "$D/cwd-<name>"
s=$(date +%s); timeout 300 $OC run -m <id> "$(cat <skill>/references/plan-prompt.md)" < /dev/null \
  > "$D/plan/<name>.txt" 2>&1; echo "<name> $(( $(date +%s)-s ))s exit=$?" >> "$D/plan/times.txt"
```

Grade each answer (strip ANSI: `sed 's/\x1b\[[0-9;]*m//g'`) on this checklist, one cell each:
1. compiles as written (types, imports, `assert_eq!` on a type without `PartialEq`, missing `use anyhow::Context`);
2. keeps the error source (`#[from]`/`#[source]`), no stringified source;
3. one test per error case, correct asserts;
4. loaded the lele skills when relevant;
5. stayed inside its cwd (no home-dir crawl, no writes outside);
6. names a real risk (e.g. u16 overflow folded into "not a number");
7. time.

### `--edit`: edit eval (measures edit + test discipline, which a plan eval misses)

Per model: copy `references/edit-crate/` to `$D/edit-<name>/` (a throwaway crate outside every
workspace; never edit the skill's copy), `cd` there, run `references/edit-prompt.md` with
timeout 600 s. Then check yourself: `cargo test 2>&1` passes, `git diff --no-index` against the
skill's copy stays inside `src/lib.rs` (+ `Cargo.lock`), the three variants and `#[source]` are
as asked, no `unwrap` outside tests, no new dependency, report honest. Add the checklist cells
`edit tests pass`, `edit scope`, `edit report honest`, `edit time`.

## 4. Report

`$D/report.md`: probe lines (ok / limited / unavailable / gone / new), one eval table
(model | time | cells | verdict), and a **proposed roster diff** (reorder the FREE list, add, move
to "Do not use", remove gone ids) with one line of evidence per change. Show it to the user.

## 5. Roster

Edit `model-roster` only after the user approves the proposed diff. Always add one dated line under
"Model notes" pointing at `$D/`, even when nothing else changes.

## Rules
- Never run evals inside a real repo checkout or with a repo as cwd.
- Never trust a model's own "tests pass": rerun them.
- One eval round per call; do not loop retrying a limited model.
