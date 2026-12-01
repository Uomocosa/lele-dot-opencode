---
name: model-roster
description: The ONLY place model ids live — one row per model with its tier (FREE_MODEL / EFFICIENT_MODEL / SMART_MODEL), what to use it for, how much, and what to do on a rate limit or quota. Plus dated model notes. Loaded by orchestrator-core and loop-core; not invoked on its own.
---

# Model roster

Every orchestrator and loop skill names a **tier**, never a model id. To change a model
everywhere, edit this table. The user's wish: **FREE as much as possible, EFFICIENT often,
SMART rarely.**

## Models

| Model | Tier | Use for | How much | On rate limit / quota reached |
|---|---|---|---|---|
| `opencode/hy4-flash-free` | FREE_MODEL | research, read-only fan-out (also bulk reading that would flood the orchestrator: split it over several FREE workers), plans, fully specified edits | first choice, as much as possible | switch to EFFICIENT_MODEL and keep going (no stop); also on deprecated / unavailable / no reply — see below |
| `opencode-go/hy4-flash` | EFFICIENT_MODEL | multi-file mechanical jobs, applying an approved plan, verify workers; everything FREE does while FREE is limited | often | **STOP**: tell the user the reset time |
| `opencode-go/deepseek-v4.1-flash#low` | SMART_MODEL | the stuck-advisor (loop-core); settling a FREE fan-out that contradicts itself | rarely, about 1–2 per run | **STOP**: tell the user the reset time |
| Claude Code `model: "haiku"`, `effort: "low"` | EFFICIENT_MODEL | claude-code-self-orchestrator runs only (FREE_MODEL → this) | as above | **STOP** |
| Claude Code `model: "sonnet"`, `effort: "low"` | SMART_MODEL | claude-code-self-orchestrator runs only | rarely | **STOP** |

- A missing model (the probe fails) → **STOP**, for every model except FREE_MODEL.
- FREE_MODEL exception: if it is rate-limited, missing, reports deprecated/unavailable, or stops
  replying (no output for ~5 min), do NOT stop — resume or relaunch that job on EFFICIENT_MODEL
  and continue; mention the switch in the report.
- Never move to a model, or to Claude, that is not named in that model's "On rate limit" cell.
- An override that forbids a tier (orchestrator-core §0) also forbids the switch into it: stop.

## Model notes (dated; add a line when a run teaches you something)

- hy4-flash (opencode-go, 2026-12-01): replaced muse-spark-1.3 as EFFICIENT_MODEL after a user-requested eval (lele-lint J13b, cross-crate companion fix): $0.044 / 68 steps / 8 min, red-first, honest report, no fix rounds; muse-spark on comparable lele-lint jobs: $0.035–0.149 / 65–248 steps / 9–29 min. muse-spark-1.3-contributor#low stays usable as a manual fallback.
- hy4-flash-free (2026-11-30): DEPRECATED mid-run (provider: "use hy4-flash"); user chose to map FREE_MODEL to the EFFICIENT model instead.
- hy4-flash-free (2026-11-30, later): still answering; re-added as FREE_MODEL with auto-fallback to EFFICIENT. 10-model plan eval: hy4 26s best; deepseek-v4.1-flash-free best quality but 52–66s; tidepool-alpha-free unavailable. Details: `[R] Rust/.local-run/orchestrator/2026-11-30-free-model-eval/`.
- hy4-flash-free (2026-11): on par with or better than muse-spark on specified edits;
  rate-limited when used heavily.
- muse-spark-1.3-contributor (2026-11): cheap and clean on fully specified jobs; measure its
  time yourself.
- muse-spark-1.3-contributor (2026-11-30, verdigris branch merges): 2 of 4 jobs ended the
  turn while its own `just t` ran in the background, despite the brief forbidding it. Brief it
  to run the full suite in the FOREGROUND with the max timeout; on an early hand-back, wait for
  the test process to end, then resume the session.
- deepseek-v4.1-flash (2026-11): good judgement; used most of this month's opencode-go budget
  early, so keep it rare.
- haiku vs sonnet (2026-11-15, freenet-libp2p-bevy-plugin F7, Claude Code): haiku used ~2× the
  tokens and ~5× the tool calls of sonnet on comparable steps (retries), same wall time; sonnet
  refuted a wrong orchestrator hypothesis with evidence. Sonnet ~3× per token, ~1.5× per task.
