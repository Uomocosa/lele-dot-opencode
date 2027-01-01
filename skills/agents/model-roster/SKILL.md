---
name: model-roster
description: The ONLY place model ids live — one row per model with its tier (FREE_MODEL / EFFICIENT_MODEL / BACKUP_MODEL), what to use it for, how much, and what to do on a rate limit or quota. Plus dated model notes. Loaded by orchestrator-core; not invoked on its own.
---

# Model roster

Every orchestrator skill names a **tier**, never a model id. To change a model
everywhere, edit this table. The user's wish (2027-01-01): **FREE first for most jobs; EFFICIENT for hard ones, or when every FREE model is used up.**
The orchestrator itself does the judging; there is no "smart" worker tier (user, 2026-12-19).

## Models

**Which tiers a worker may use depends on the program that runs it:**

| Worker runs in | Tiers, in order |
|---|---|
| opencode (scans, plans; also Delta workers, `delta-orchestrator`) | FREE_MODEL → EFFICIENT_MODEL → BACKUP_MODEL. A Delta worker without a free model left goes on in Pi |
| Pi (Delta workers) | EFFICIENT_MODEL → BACKUP_MODEL, for hard jobs, and for everything while no FREE model is left. Hard = code many others build on, hard conflicts, a job a free model already got wrong; the orchestrator decides and writes the reason in its plan |
| Claude Code (claude-orchestrator) | the `haiku` row only |

| Model | Tier | Use for | How much | On rate limit / quota reached |
|---|---|---|---|---|
| FREE list (below), first one that answers | FREE_MODEL | research, read-only fan-out (also bulk reading that would flood the orchestrator: split it over several FREE workers), plans, most edits (also several files or an approved plan), landing, pushes | first choice, as much as possible | next model in the FREE list; only when EVERY FREE list model is limited/unavailable → EFFICIENT_MODEL and keep going (no stop); also on deprecated / unavailable / no reply — see below |
| `opencode-go/muse-ember-1.1` | EFFICIENT_MODEL | hard jobs (above), verify workers; everything FREE does while every FREE model is limited | only for those | unavailable, no reply or throttled → BACKUP_MODEL. Limit or quota reached → **STOP**: tell the user the reset time |
| `opencode-go/hy4-flash` | BACKUP_MODEL | any EFFICIENT job while EFFICIENT doesn't answer; a second opinion, read-only: the same problem is back after a fix, a FREE fan-out that contradicts itself | only for those | **STOP**: tell the user the reset time |
| Claude Code `model: "haiku"`, `effort: "low"` (as a Delta worker: `claude-haiku-5-5`) | EFFICIENT_MODEL | claude-orchestrator runs only (FREE_MODEL → this) | as above | **STOP** |

### FREE list (in order)

`opencode/…` free models work only in opencode (provider rule: other programs get "Free usage limit reached. Free models work in
OpenCode"; don't probe them in Pi, don't log that as `limited`). `opencode-go/…` ones belong to the Go subscription and work in both.

| # | Model | Works in | Allowed jobs |
|---|---|---|---|
| 1 | `opencode/muse-ember-1.1-free` | opencode | all FREE jobs (user 2026-12-13: use it for all jobs while it answers); edit jobs get an extra-careful diff review until it has a few verified edit jobs |
| 2 | `opencode/hy4-flash-free` | opencode | all FREE jobs |
| 3 | `opencode/subq-savant-1.4-free` | opencode | all FREE jobs; an edit job here gets an extra-careful diff review |
| 4 | `opencode/iceman-free` | opencode | all FREE jobs; an edit job here gets an extra-careful diff review |
| 5 | `opencode-go/subq-savant-1.4-free` | Pi, opencode | read-only / plans; small, fully specified edits with an extra-careful diff review (no new features, no shared code) |

Do not use: `nemotron-3.5-lightning-free` (crawled ~ and tried writing outside the repo),
`flint-40b-free` (non-compiling previews), `tidepool-alpha-free`, `tinsel-alpha-free` (unavailable),
`opencode-go/muse-ember-1.1-free` (deprecated 2026-12-19), `opencode-go/iceman-contributor-free` (fails on tool use, 2026-12-19),
`opencode-go/beam-contributor` (fast but careless; user 2026-12-19: keep only savant).

**Read the log first:** before probing, read the limits log (below). A model with a `limited`
line in the **last 7 days** is still limited: do NOT probe or use it, and append
`<ts>\t<model>\tskipped\tlimited <ts of that line>` instead. Probe it again once 7 days have passed
since its latest `limited` line.

**Some FREE models have their own limit.** One FREE model saying "Free usage limit reached" (even
when the message mentions the workspace) does NOT prove the other FREE models are used up. Mark only
that model as `limited`; every other FREE list model without a `limited` line in the last 7 days is
still a candidate, and you probe it before giving up on FREE.

**Pick once per run:** probe every remaining list model that works in the worker's program, in parallel
(opencode: `timeout 90 opencode run -m <model> "reply OK" < /dev/null 2>&1`; Pi, from an empty folder:
`timeout 90 pi -p --approve --model <model> "reply OK" < /dev/null 2>&1`) and use the **lowest-numbered**
one that answers and is allowed for the job. "Free usage limit reached" = rate-limited. Re-pick
only when the chosen model fails mid-run. Every probe result and every mid-run limit is appended
to the limits log (below).

**Limits log:** `/home/uomocosa/Syncthing/[R] Rust/.local-run/model-limits.log`, one line per
event, append only, never edited:
`<UTC ISO timestamp>\t<model>\t<ok|limited|unavailable|skipped>\t<first line of the error, or ->`
It is shared by every orchestrator: a `limited` line in the last 7 days means skip that model
until 7 days have passed (see "Read the log first"). Every orchestrator must log its limits here.

- **Model speed** (a tool): compare the time per step, without builds and tests, with what this model usually needs (past
  values: `references/model-notes.md`; add new ones). Clearly slower over several steps, for plain reads too → it is being
  throttled: treat it exactly like "Free usage limit reached". Log it `limited` with `throttled: ~<N> min/step`, and resume/relaunch the
  job on the next model per its "On rate limit" cell. Check step times in the session export
  (`time.created` → `time.completed` per message) whenever a job runs longer than expected.
- EFFICIENT_MODEL missing, unavailable, throttled or silent (much longer than its usual step, with no build or test running): log it, continue that job on
  BACKUP_MODEL and say so in the report. Try EFFICIENT_MODEL again at the next job. BACKUP_MODEL fails too → **STOP**.
- FREE_MODEL exception: if it is rate-limited, missing, reports deprecated/unavailable, or stops
  replying (silent, as above), do NOT stop: log it, then resume (`--session`) or relaunch that
  job on the next FREE list model that is not limited in the last 7 days and answers a probe. Only
  when EVERY FREE list model is limited or unavailable, resume on EFFICIENT_MODEL and continue;
  mention each switch in the report. (User, 2026-12-12: use all FREE models before EFFICIENT.)
- Never move to a model, or to Claude, that is not named in that model's "On rate limit" cell.
- An override that forbids a tier (orchestrator-core §0) also forbids the switch into it: stop.

## Model notes

How each model did in evals and real jobs, dated: `references/model-notes.md`. Read it only to choose or change a model; add a line there
when a run teaches you something.
