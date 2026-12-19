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
3. Running workers finish their CURRENT task and hand back; don't send them anything new. Leave their sessions,
   mounts and checkouts in place (no `/quit`, no cleanup): resume needs them.
4. Stop your own background waits/monitors that would wake you to act. Leave no build of your own running.
5. Report, then end your turn and wait:
   ```
   PAUSED at <time>
   - <job>: running | handed back, not verified | verified, not merged | merged, not landed | landed <hash>
   - Unpushed commits: <list or none>
   - Next on resume: <first action>
   ```

## /pause now: hard pause
Same, but also interrupt every running worker at once (Pi: send `Escape` to its pane; opencode: interrupt the
session). Note in the report which workers were interrupted mid-task: on resume their work is re-checked
before anything else.

## /pause resume
Re-read the state (`git status`, worker panes/sessions, report files), say what changed while paused, then
continue from "Next on resume". An interrupted worker gets a one-line "continue your brief" message (or a
fresh worker if its session is gone).

## Not this
- Ending the day / handing over to a new conversation → `end-day`.
- Gaming (keep work going at low resources) → `playing`.
