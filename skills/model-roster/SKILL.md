---
name: model-roster
description: The ONLY place model ids live — one row per model with its tier (FREE_MODEL / EFFICIENT_MODEL / BACKUP_MODEL), what to use it for, how much, and what to do on a rate limit or quota. Plus dated model notes. Loaded by orchestrator-core; not invoked on its own.
---

# Model roster

Every orchestrator skill names a **tier**, never a model id. To change a model
everywhere, edit this table. The user's wish: **FREE as much as possible, EFFICIENT often.**
The orchestrator itself does the judging; there is no "smart" worker tier (user, 2026-12-19).

## Models

**Which tiers a worker may use depends on the program that runs it:**

| Worker runs in | Tiers, in order |
|---|---|
| opencode | FREE_MODEL → EFFICIENT_MODEL → BACKUP_MODEL |
| Pi (Delta workers) | edits, conflicts and landing: EFFICIENT_MODEL → BACKUP_MODEL; small, fully specified edits: FREE_MODEL first. Scans and plans only read: run them in opencode, where the whole FREE list works |
| Claude Code (claude-orchestrator) | the `haiku` row only |
| Claude Code (the milestone advisor of `delta-orchestrator`) | the `advisor` row only |

| Model | Tier | Use for | How much | On rate limit / quota reached |
|---|---|---|---|---|
| FREE list (below), first one that answers | FREE_MODEL | research, read-only fan-out (also bulk reading that would flood the orchestrator: split it over several FREE workers), plans, fully specified edits | first choice, as much as possible | next model in the FREE list; only when EVERY FREE list model is limited/unavailable → EFFICIENT_MODEL and keep going (no stop); also on deprecated / unavailable / no reply — see below |
| `opencode-go/muse-ember-1.1` | EFFICIENT_MODEL | multi-file mechanical jobs, applying an approved plan, verify workers; everything FREE does while FREE is limited | often | unavailable, no reply or throttled → BACKUP_MODEL. Limit or quota reached → **STOP**: tell the user the reset time |
| `opencode-go/hy4-flash` | BACKUP_MODEL | any EFFICIENT job while EFFICIENT doesn't answer; a second opinion, read-only: the same problem is back after a fix, a FREE fan-out that contradicts itself | only for those | **STOP**: tell the user the reset time |
| Claude Code `model: "haiku"`, `effort: "low"` (as a Delta worker: `claude-haiku-5-5`) | EFFICIENT_MODEL | claude-orchestrator runs only (FREE_MODEL → this) | as above | **STOP** |
| Claude Code agent `advisor` (its file sets Opus 5.6, effort low) | none | the milestone review of `delta-orchestrator`, nothing else (user, 2026-12-23) | once per milestone, plus the check of its fixes | the same brief in Pi on EFFICIENT_MODEL, in a Delta child; tell the user |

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

- **Slow = rate-limited.** A model that still answers but takes several minutes per step (e.g. ≥ 3 min
  for a plain read or tool call, steady over 3+ steps) is being throttled: treat it exactly like
  "Free usage limit reached". Log it `limited` with `throttled: ~<N> min/step`, and resume/relaunch the
  job on the next model per its "On rate limit" cell. Check step times in the session export
  (`time.created` → `time.completed` per message) whenever a job runs longer than expected.
- EFFICIENT_MODEL missing, unavailable, throttled or silent (~5 min without output): log it, continue that job on
  BACKUP_MODEL and say so in the report. Try EFFICIENT_MODEL again at the next job. BACKUP_MODEL fails too → **STOP**.
- FREE_MODEL exception: if it is rate-limited, missing, reports deprecated/unavailable, or stops
  replying (no output for ~5 min), do NOT stop: log it, then resume (`--session`) or relaunch that
  job on the next FREE list model that is not limited in the last 7 days and answers a probe. Only
  when EVERY FREE list model is limited or unavailable, resume on EFFICIENT_MODEL and continue;
  mention each switch in the report. (User, 2026-12-12: use all FREE models before EFFICIENT.)
- Never move to a model, or to Claude, that is not named in that model's "On rate limit" cell.
- An override that forbids a tier (orchestrator-core §0) also forbids the switch into it: stop.

## Model notes (dated; add a line when a run teaches you something)

- SMART tier removed, hy4-flash added as BACKUP_MODEL (user, 2026-12-19). deepseek-v4.1-flash#low cost about twice as much as ember and planned worse (2026-12-17 note). hy4-flash in Pi: one small read-and-write test passed, 13 s; no real job there yet.
- Free Go models, plan + edit eval in Pi (2026-12-19): savant plan 41 s, edit 35 s, all code compiled and passed; beam 8 s / 16 s but dropped the error source; iceman-contributor good plan, no tool use; paid ember 7 s / 19 s, one plan test didn't compile. Details: `[R] Rust/.local-run/orchestrator/2026-12-19-free-model-eval/`.
- Free models in Pi (2026-12-19): `opencode/iceman-free` refused ("Free models work in OpenCode") while it answered in opencode at the same moment; that is the provider's rule (opencode.ai/docs/zen). Free Go models, small read-and-write task, 2 runs each in Pi and in opencode: subq-savant-1.4-free and beam-contributor 4 of 4 right in 3-7 s; iceman-contributor-free 0 of 4 (Pi: no answer in 55 s, opencode: protocol error). In an earlier pair of Pi runs beam spelled one word wrong. No real job yet: check step times, savant was throttled on its `opencode/` id.

- muse-ember-1.1 paid (opencode-go, 2026-12-17): replaced hy4-flash as EFFICIENT_MODEL (user). Trial on one real job: read-only plan 36s/$0.012 vs deepseek-v4.1-flash#low 217s/$0.029 on the same prompt (ember plan better: resolved a lint question with evidence). Edits J5 retry (repaired a 143-error tree left by iceman-free) 470s/$0.071, J6 398s/$0.056, J7 259s/$0.025, J8 253s/$0.031; all verified first try, no fix rounds. hy4-flash stays usable as a manual fallback.

- muse-ember-1.1-free (2026-12-13): new; both ids answer. Standard plan eval (2026-12-05 prompt): 28s, best answer so far (compiles, #[from] source, matches! asserts, loaded lele skills first, stayed in cwd); iceman-free took 179s same day. Only a short plan job measured: record step times on its first edit jobs. Details: `[R] Rust/.local-run/orchestrator/2026-12-13-ember-eval/`.

- Throttling (2026-12-12): subq-savant-1.4-free answered but slowed to ~8 min/step in the afternoon (one edit job: 2 h, only a red test written). No error message: only the step times showed it. That is a rate limit; switch models.

- FREE quota (2026-12-12): hy4-flash-free reported "Free usage limit reached … switch to OpenCode Go" (FreeLimitGoActiveError) mid-job, yet subq-savant-1.4-free, iceman-free and iceman-contributor-free all answered right after. That error is the model's own limit, not the workspace's.

- FREE list (2026-12-05): hy4-flash-free, deepseek-v4.1-flash-free, mimo-v2.6-flash-free, nemotron-3.5-super-vl-free all "Free usage limit reached"; tinsel-alpha-free country-blocked. Plan+previews eval (thiserror/anyhow parse_port): subq-savant-1.4 58s best; iceman 74s very good; seaglass-alpha 66s good (drops error source); iceman-contributor 75s good but preview missed an import; flint-40b 97s non-compiling tests; nemotron-lightning 105s crawled the home dir. Details: `[R] Rust/.local-run/orchestrator/2026-12-05-free-model-eval/`.

- hy4-flash (opencode-go, 2026-12-01): replaced muse-spark-1.3 as EFFICIENT_MODEL after a user-requested eval (lele-lint J13b, cross-crate companion fix): $0.044 / 68 steps / 8 min, red-first, honest report, no fix rounds; muse-spark on comparable lele-lint jobs: $0.035–0.149 / 65–248 steps / 9–29 min. muse-spark-1.3-contributor#low stays usable as a manual fallback.
- hy4-flash-free (2026-11-30): DEPRECATED mid-run (provider: "use hy4-flash"); user chose to map FREE_MODEL to the EFFICIENT model instead.
- hy4-flash-free (2026-11-30, later): still answering; re-added as FREE_MODEL with auto-fallback to EFFICIENT. 10-model plan eval: hy4 26s best; deepseek-v4.1-flash-free best quality but 52–66s; tidepool-alpha-free unavailable. Details: `[R] Rust/.local-run/orchestrator/2026-11-30-free-model-eval/`.
- hy4-flash-free (2026-11): on par with or better than muse-spark on specified edits;
  rate-limited when used heavily.
- muse-spark-1.3-contributor (2026-11): cheap and clean on fully specified jobs; measure its
  time yourself.
- muse-spark-1.3-contributor (2026-11-30, branch merges): 2 of 4 jobs ended the
  turn while its own `just t` ran in the background, despite the brief forbidding it. Brief it
  to run the full suite in the FOREGROUND with the max timeout; on an early hand-back, wait for
  the test process to end, then resume the session.
- deepseek-v4.1-flash (2026-11): good judgement; used most of this month's opencode-go budget
  early, so keep it rare.
- haiku vs sonnet (2026-11-15, freenet-libp2p-bevy-plugin F7, Claude Code): haiku used ~2× the
  tokens and ~5× the tool calls of sonnet on comparable steps (retries), same wall time; sonnet
  refuted a wrong orchestrator hypothesis with evidence. Sonnet ~3× per token, ~1.5× per task.
