---
name: pause
description: Use when the user says /pause [now], "pause", or later /pause resume / "resume". An orchestrator (delta-orchestrator, opencode-orchestrator, any loop) stops starting new work, lets running workers finish their current task, reports the state of every job and waits in the SAME conversation until the user resumes. /pause now also interrupts the workers. Lighter than end-day (no plan, no new conversation). Works with any project.
disable-model-invocation: true
---

# pause / resume

## /pause (default): soft pause
1. Finish only the step you are in if stopping mid-way would leave a mess (a merge half-resolved, a gate or
   push running): complete it. Otherwise stop now.
2. Start nothing new: no new worker, brief, retry, merge, landing or push.
3. Running workers finish their CURRENT task and hand back; don't send them anything new. Leave their threads,
   sessions and checkouts in place (no cleanup): resume needs them.
4. Keep the wait on each running worker: when it wakes you, note that job's new state in one line and go idle again;
   don't review, merge or start anything. Stop every other background wait or monitor. Leave no build of your own running.
5. Report, then end your turn and wait:
   ```
   PAUSED at <time>
   - <job>: running | handed back, not verified | verified, not merged | merged, not landed | landed <hash>
   - Unpushed commits: <list or none>
   - Next on resume: <first action>
   ```

## /pause now: hard pause
Same, but also stop every running worker at once, the way the skill that started it says (background worker:
`systemctl --user stop <unit>`; opencode: interrupt the session). Stop only workers you started. The files it had
written stay in its checkout. Note in the report which workers were interrupted mid-task: on resume their work is re-checked
before anything else.

## /pause resume
Re-read the state (`git status`, which workers still run, report files), say what changed while paused, then
continue from "Next on resume". A stopped worker is started again on the same thread or session with
a one-line "you were interrupted: check your files, then continue your brief" (or a fresh worker if that is gone).

## Not this
- Ending the day / handing over to a new conversation → `end-day`.
- Gaming (keep work going at low resources) → `playing`.
