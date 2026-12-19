---
name: end-day
description: Use when the user says /end-day [--plan|--edit], "end the day", "wrap up", or "stop for today". The orchestrator launches nothing new, lets running opencode workers finish and verifies them, commits (never pushes), writes tomorrow's plan into the task's plan.md, and prints a copy-paste conversation starter — a plan-only starter by default (--plan), an edit/orchestrate starter with --edit. Works with any project.
---

# end-day — stop cleanly and hand over to tomorrow

## 1. Stop launching
- Launch no new worker; resume none. A running `opencode run` is allowed to finish its current job:
  wait for its completion notification (never kill it; there is no clean abort).
- Verify each finished job exactly as usual (diff, report, the fast suite already ran before its commit).
  A job that ended without committing (e.g. handed back early): note its uncommitted diff in the plan —
  do not finish it yourself and do not discard it.

## 2. Clean up
- Stop own background watchers (resource log, monitors). Leave no build or test running.
- Commit own pending edits (docs, configs) with the normal hooks. **Do not push** (user decision
  2026-12-06); list unpushed commits instead (`git log --oneline @{u}..`).

## 3. Write tomorrow's plan
Append to the task's `plan.md` (shared work dir `<repo>/.local-run/orchestrator/<date>-<topic>/`):

```
## STATUS at end of <YYYY-MM-DD> session
- Done (pushed): <hash subject>, ...
- Done (committed, NOT pushed): <hash subject>, ...  -> first thing tomorrow: push (runs just test-all)
- In flight / uncommitted: <what, where, state, Delta thread id; assume a reboot, nothing stays running>
- Next jobs in order: <job id: one line; brief file if ready>
- Decisions waiting for the user: <question + options + recommendation>
- Lessons: <brief/tool lessons from today>
- Machine: <gaming mode on/off; anything to restore>
```
Also update the repo's TODO doc if a step was finished (commit it; no push).

## 4. Conversation starter
Mode from the arguments: `--plan` (DEFAULT, also when no flag is given) or `--edit`.
End with ONE fenced block the user can paste into a new session. Keep the user's standing instructions
from today's request (model tier, push policy) in it. Mention gaming mode only if it is still on.

### `--plan` (default): plan first, no edits
The next session reads, plans and shows code previews; it edits, commits, launches and pushes nothing
until the user approves. Plain request: no orchestrator skill, no job split, no worker setup (the user starts the
orchestrator after approving the plan). Point it at `plan.md` only, and ask for ONE next step: finished but unchecked jobs
go in the STATUS as work for the orchestrator, not in this prompt. Detailed previews only for work that can start now;
later jobs get one line each and are planned when their turn comes, against the code as it is then.

```
<repo> (<package name>): I would like to plan the next step of <topic>.
Read .local-run/orchestrator/<dir>/plan.md first ("STATUS at end of <date> session").
About: <the next step(s) from the plan, one or two lines, with decisions already taken>.
Plan, no edits yet: show and propose code previews (before/after) of the next step only; one line per later job.
<Pending one-line actions, e.g. "the push of <hash> can wait until I approve the plan".>
Explain them as I may not be familiar with <area> or with the new structure of the code.
```

### `--edit`: orchestrate and edit
Short on purpose: the orchestrator skill, ONE file to read, the user's limits. How to work is in the skills; don't repeat
it here. The file is a handover of at most 60 lines (`handover.md` next to `plan.md`): per job its state, thread ids,
report file and next step; order of the remaining jobs; decisions; questions. It points to files, it doesn't repeat them.

In a Delta slot:
```
You are the orchestrator for "<slot>: <topic>". Load the delta-orchestrator skill, then continue from
.local-run/orchestrator/<dir>/handover.md.
<What is approved, and the push limit.> Open other files only when the next step needs them.
Stop and ask me only when the skill says to, or if the approved plan has to change.
```

Elsewhere:
```
/opencode-orchestrator <repo> (<package name>): continue <topic>.
Read .local-run/orchestrator/<dir>/handover.md first.
First: <the push or the first job, with its brief file>.
Then: <next jobs in order, one job/commit each>.
Only stop if you actually need my help; you and the workers may commit and push as you see fit.
```
