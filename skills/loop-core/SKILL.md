---
name: loop-core
description: Shared rules for every repo loop skill (e.g. verdigris rule-engine-loop) — the orchestrator's actions, run length, commits and pushes, stop conditions, the stuck-advisor, parking user questions, and the journal that lets a run resume. Loaded by loop skills; not invoked on its own.
---

# Loop core

**First load `opencode-orchestrator`** (it loads `orchestrator-core`) **and `model-roster`**.
Briefing, verifying, escalating and reporting follow orchestrator-core; tiers and limits follow
model-roster. This file says how a loop runs. A loop skill supplies only:

| Slot | Meaning |
|---|---|
| GOAL | one sentence: what one item achieves |
| PICKER | how the next item is found and ranked |
| ORACLE | the mechanical check that says an item is done |
| STOPS | extra stop conditions (added to the ones below) |
| PHASES | optional: tier per phase, if it differs from the defaults below |

## Actions (the only things the orchestrator does)

| Action | Who | Default tier |
|---|---|---|
| pick | orchestrator, from the PICKER (may use research) | - |
| research | read-only workers, in parallel | FREE_MODEL fan-out |
| plan | one read-only worker | FREE_MODEL (EFFICIENT_MODEL when FREE is limited) |
| implement | one editing worker, one job (orchestrator-core §1b) | FREE_MODEL or EFFICIENT_MODEL |
| verify fast / full | the editing worker / the orchestrator (orchestrator-core §1b, §3) | - |
| commit, push | on the current branch only | - |
| journal | orchestrator, after every item | - |
| advise | one read-only worker, ONLY before a STUCK stop (below) | SMART_MODEL |
| stop | orchestrator, on a stop condition | - |

The orchestrator is the most expensive model in the loop: it maps, briefs, checks and decides.
Bulk reading goes to several FREE workers (one slice each), merged by the orchestrator.

## Preflight (before the first item)

1. Baseline (orchestrator-core §1), models probed, work dir.
2. **Resume**: read the newest `journal.md` of this loop under `.local-run/orchestrator/`
   (say "none" in plan.md if there is none) and apply the Resume rule below.
3. `plan.md` with the run length and the resolved tiers; `worker-env.md` (not needed in `propose`).

## One iteration (one item)

1. pick → [research] → plan → implement → verify fast (ORACLE for this item) → commit → journal.
2. Before stopping (all required, in order): one fresh research round if this run has not
   researched yet (a reused ranking does not count); the cleanup job (below); push anything not
   pushed yet.
3. Re-pick between items: an implemented item may make a deferred one possible.

**An item may take several jobs.** Too big for one commit → split it into a chain (the
infrastructure first; each job one commit with its own red test, or a refactor guard), up to
~4 jobs. DEFER only if it needs more than that, or a decision that must be parked.

**Gaps you find during the run** go into the PICKER right away, not only into the report.

**Before stopping**, run a cleanup job for anything your own commits left misleading (names,
stale docs, `# Notes`). Lint/tool config changes stay with the user.

**Job size**: orchestrator-core's ~8 files counts real changes. Plumbing does not count:
re-export lines, `mod.rs` / registration lists, test-fixture wiring. Say in the journal note
how many of the files were plumbing.

**Design decisions inside an item are yours** (data shape, which system, how a rule is
represented): a loop exists to add behaviour, so these come up all the time. Write them in the
brief as "Design (orchestrator)" and list each one in the final report for the user to review.
Park only choices that reach beyond the item: lint/tool config, repo rules (AGENTS.md, style
skills), public API other items rely on, reverting work, or a conflict with something the user
said.

Escalation inside an item follows orchestrator-core "Escalation on failure", with one change:
the retry runs on EFFICIENT_MODEL with a sharper brief, not on SMART_MODEL.

## Run length

A run goes on while there is useful work; there is no item count. `--mode propose` = research +
pick + rank only, no edits and no worker-env; `journal.md` holds the ranked table.

## Commits and pushes

You and the workers commit and push whenever you see fit, on the current branch only. The repo's
pre-push hook runs the full suite, so a push is the full gate; do not also run it by hand.

## Stop conditions (always active)

- Time ceiling: 3 h, or `--hours H`. It is an upper bound, never a target: stopping early is
  normal, and nobody should keep coding just to fill the hours.
- Nothing to implement: the PICKER is empty after one fresh research round.
- **Not a reason to stop**: an item needs several jobs, or a reused ranking marks it DEFERRED for
  size or missing infrastructure. Re-judge it as a chain of up to ~4 jobs and implement it.
- A missing model, or a rate limit / quota: do what that model's row in model-roster says.
- **STUCK**: two items failed in a row after their escalation, or the full gate is red and
  reverting the culprit commit did not fix it. Before stopping:
  1. Write `stuck.md` in the work dir (≤ 60 lines): the goal, each attempt, the exact errors,
     your ranked hypotheses, what you already ruled out.
  2. Ask ONE SMART_MODEL worker, read-only, to read `stuck.md` (and the cited files) and answer
     with one concrete experiment or "no idea".
  3. A concrete experiment → one more try with it. Otherwise, or if it fails → stop and wait
     for the user.
- **Park, don't stop**: a question that is the user's to decide (orchestrator-core §4) parks
  that item (journal: `PARKED` + the question + options + your recommendation) and the loop
  goes on with the next one. Stop only when every remaining item is parked. Park also an item
  whose worker hit the test-run cap after escalation.

## Journal

`<repo>/.local-run/orchestrator/<YYYY-MM-DD-HHMM>-<loop>/journal.md`, next to `plan.md` and
`worker-env.md`. One row per item, written as soon as it ends:

```markdown
| # | item | outcome | hash | tier→model | note |
|---|------|---------|------|------------|------|
```

Outcomes: `DONE`, `DROPPED` (reason), `DEFERRED`, `PARKED` (question), `FAILED`, `REVERTED`.

- **Resume**: at start, read the newest journal of this loop. Open PARKED items whose question
  the user has answered since come first; unfinished items are re-checked before re-picking.
- **Model notes**: when a run shows something new about a model (quality, speed, a limit),
  add a dated line to model-roster "Model notes" and say so in the report.

## Final report

orchestrator-core §6, plus: every claim marked "checked by running" or "checked by reading / worker's word"; the journal table, the run length and why the loop stopped, every PARKED
question with options and your recommendation, model switches (FREE → EFFICIENT), whether the
advisor was used, and "committed and pushed on the current branch `<name>`".
