# Model notes (dated; newest first)

- SMART tier removed, hy4-flash added as BACKUP_MODEL (user, 2026-12-19). deepseek-v4.1-flash#low cost about twice as much as ember and planned worse (2026-12-17 note). hy4-flash in Pi: one small read-and-write test passed, 13 s; no real job there yet.
- Free Go models, plan + edit eval in Pi (2026-12-19): savant plan 41 s, edit 35 s, all code compiled and passed; beam 8 s / 16 s but dropped the error source; iceman-contributor good plan, no tool use; paid ember 7 s / 19 s, one plan test didn't compile. Details: `[R] Rust/.local-run/orchestrator/2026-12-19-free-model-eval/`.
- Free models in Pi (2026-12-19): `opencode/iceman-free` refused ("Free models work in OpenCode") while it answered in opencode at the same moment; that is the provider's rule (opencode.ai/docs/zen). Free Go models, small read-and-write task, 2 runs each in Pi and in opencode: subq-savant-1.4-free and beam-contributor 4 of 4 right in 3-7 s; iceman-contributor-free 0 of 4 (Pi: no answer in 55 s, opencode: protocol error). In an earlier pair of Pi runs beam spelled one word wrong. No real job yet: check step times, savant was throttled on its `opencode/` id.

- muse-ember-1.1 paid (opencode-go, 2026-12-17): replaced hy4-flash as EFFICIENT_MODEL (user). Trial on one real job: read-only plan 36s/$0.012 vs deepseek-v4.1-flash#low 217s/$0.029 on the same prompt (ember plan better: resolved a lint question with evidence). Edits J5 retry (repaired a 143-error tree left by iceman-free) 470s/$0.071, J6 398s/$0.056, J7 259s/$0.025, J8 253s/$0.031; all verified first try, no fix rounds. hy4-flash stays usable as a manual fallback.

- muse-ember-1.1-free (2027-01-01, first jobs through Delta): plan for moving a rule between crates: 33 min, 24 steps of about 35 s, followed the data through old and new code, cited lines,
  listed what it hadn't checked, found a trap in the registration; one wrong claim. The edit job from that plan (11 files, three packages tested): 1 h 50 min on a busy PC, diff approved as it was; it found the cause
  of a test its change had broken and reported the one line it edited outside its list. Landing: 70 min, four rebases because others landed meanwhile, tests repeated after three.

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
