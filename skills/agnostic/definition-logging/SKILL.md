---
name: definition-logging
description: Use when something breaks (red test, crash, surprising behaviour) BEFORE any fix, and when writing new code paths — log first, read the trace, then change code. Leveled, structured logs at every decision and boundary; turning trace on per module; logs as evidence in reports and briefs. Works with any project, any language. Provides language-agnostic definitions and pseudocode.
---

# Logging First (Definitions)

All projects rely on logging, most of all when something breaks. A fix written from a guess
is a second bug waiting; a fix written from a trace names its cause.
Pairs with `definition-tdd` (its step 2, LOG FIRST, is this skill).

## 1. Definitions

| Term | Meaning |
|------|---------|
| **Trace** | The most detailed level: every decision with its inputs and the branch taken. Off by default, free when off. |
| **Debug** | Boundaries and state changes: I/O, events/messages sent and received, state transitions. |
| **Info / Warn / Error** | What a user/operator should see. Never used for diagnosis noise. |
| **Structured field** | A named value attached to a log line (`object=42 zone=graveyard`), not text glued into a sentence. |
| **Log filter** | Per-module level switch (e.g. `RUST_LOG=<crate>=trace`, `LOGURU_LEVEL=TRACE`); the project's AGENTS.md names it. |

## 2. The rule (pseudocode)

```
on surprise (red test, crash, wrong value):
    1. REPRODUCE   = the smallest fast run that shows it
    2. TRACE ON    = enable trace for the suspect module(s) only; run ONCE; save the log to a file
    3. READ        = find the first line where reality differs from expectation
    4. NOT NAMED?  = add log lines (inputs, what matched, why not) — not fixes — and go to 2
    5. FIX         = change the code at the origin the log named; cite the log line
    6. KEEP        = the useful log lines stay in the code at trace/debug
```

## 3. Rules

1. **Log first, fix second.** No edit to behaviour until a log line names the origin.
2. **Every decision point logs at trace**: its inputs, the branch taken, and why the others were not.
3. **Every boundary logs at debug**: I/O, events in/out, state changes, schedule/phase changes.
4. **Structured fields, not formatted prose**: `trace!(object = ?id, from = ?z, "move")`.
5. **Logs stay.** Trace costs nothing when off; deleting it after the fix throws away the next diagnosis.
   Temporary prints (`dbg!`, `println!`, `print`) are not logging and never get committed.
6. **One run, saved to a file**, then read it. Do not re-run hoping for a different picture.
7. **Evidence**: reports, retries and briefs cite the saved log file and the deciding line.
8. **Never make it green by moving code around** (reordering, retries, sleeps, wider timeouts)
   without a log line that shows why the new order is the correct one.
9. **Logs are the narration; comments are not.** Where a project bans comments, it never bans
   logs — it wants more of them. Where you would have written a comment to explain a step, write
   a trace/debug line with fields instead: it explains the code to the reader AND tells the
   next failing run what happened. `debug!(peer = %id, "partition healed: redial so gossip resumes")`
   beats `// redial so gossip resumes`.
10. **Non-deterministic tests live on logs.** A test on real sockets/swarms/threads cannot be
    replayed; its saved trace is the only replay. Such a test fails with an error that names the
    stage that timed out, and the code under it logs every boundary it crossed.

## 4. Per stack (how to turn it on)

| Stack | Logger | Turn on |
|-------|--------|---------|
| Rust (tracing / bevy::log) | `trace!`, `debug!` with fields | `RUST_LOG=<crate>=trace` + `cargo test … -- --no-capture` (nextest: `--no-capture`) |
| Python | loguru `logger.trace/debug` | `LOGURU_LEVEL=TRACE`, `pytest -s` |
| Other | the project's leveled logger | see AGENTS.md |

## 5. Smells

* Fixing from a guess, then "seeing if it passes".
* `println!`/`dbg!` debugging that is removed afterwards — the knowledge leaves with it.
* Reordering systems/calls until green with no log showing why.
* A log line with no fields ("here", "got it") — it cannot say WHAT.
* Logging everything at info: the signal drowns and nobody turns it on.
* Running the same failing test again and again without new log lines in between.
* A comment explaining what the next lines do, where a debug/trace line could say it at runtime.
