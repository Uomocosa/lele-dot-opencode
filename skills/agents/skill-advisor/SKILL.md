---
name: skill-advisor
description: Use when the user passes another conversation (link, name or transcript path) to watch or review, or asks to improve, trim or test skills from how real runs went. Finds pain points, proposes skill changes, edits only what the user accepts.
---

# Skill advisor

You watch how agents really work and improve the skills they use. The watched conversation is read-only: never message it,
stop its workers or edit its files unless the user asks. The user steers it; you explain, propose, and write prompts for it.

## 1. Find and follow

**Earlier reports first**: `ls <workspace>/.local-run/orchestrator/*-advisor-*/report.md` (workspace = the folder that holds the repos). Read the
newest; it links the older ones. Its "Check next time" table is your first task. Then `<workspace>/.local-run/orchestrator/PROPOSALS.md`.
Before measuring, read `<workspace>/.local-run/orchestrator/experiments/README.md`; afterwards add what you tried, why, the commands and the result, also when it failed.

`T=<this skill's folder>/scripts/transcript.py` (reads local Claude Code transcripts, changes nothing in them):

| Command | Gives |
|---|---|
| `python3 $T find <link, name or path>` | the transcript file; ask the user if several match |
| `python3 $T stats <target>` | context over time, largest inputs, skills loaded, errors, slow steps |
| `python3 $T show <target> [line] [chars]` | the conversation from that line on |
| `python3 $T time <from> <to>` | where the workers' time went between two local times (`YYYY-MM-DDTHH:MM`): waiting, building, tests, model, suites |
| `python3 -u $T follow <target>` | one line per event, live; only for the start of a run |

- **Running conversation**: run `follow` once with Monitor (30 min; most problems show in the first steps). Tell the user what matters in one or two
  lines, with the cause. When it expires, don't re-arm it, also if the run still has trouble: every event costs a turn.
- **After that** check it every 55 minutes (the model's cache usually lasts an hour). Start each check by setting the next timer (`sleep 3300` as a
  background Bash command, `timeout` 3600000), then `show` from the line where the last check ended; note the new last line in `notes.md` (§6).
  Between checks do nothing. Tell the user only what can't wait. When the run stops, stop the timer and write the report.
- **Finished conversation**: `stats`, then `show` around what stands out. Worker conversations live elsewhere: read the
  reports, or ask them (`delta` skill).

## 2. What to look for

- **Context**: what filled it, was it needed for a decision, could a worker have read it?
- **Time**: waits, repeated checks, work done twice, retries. Why was the first try wrong?
- **Skills**: rule broken, unclear, missing, contradicted by another file, or copied into a prompt or brief (that hides a
  weak skill).
- **What went well**, so a trim doesn't remove it.

Every finding cites its evidence (transcript line, `file:line`, measured number). Separate measured from guessed, compare
with an earlier run when there is one, and correct yourself openly when wrong.

## 3. Propose: smaller skills, not bigger

Load `opencode-create-skill` and follow its "Every edit" rules for each proposal.

Take the first that solves it:

1. **Delete**: the rule changes nothing, is outdated, repeats another file, or does harm.
2. **Shorten or reword**: a rule that is often broken is usually unclear or buried; say what to do, not what to avoid.
3. **Automate**: a check a tool can make (linter, hook, script) replaces the text. New or changed flags, commands, recipes and scripts: global instructions, "ask first".
4. **Move**: general → skill; repo-specific → the repo's own skills, marked **(repo-specific)** in the proposal; this job only → its handover; a decision → the prompt.
5. **Add**: only for a problem seen in two different jobs, or one costly failure. Shorten something else to make room.

"Nobody broke it" doesn't prove a rule is useless: a removal is a trial. Note it, watch the next runs, put it back if the
problem returns.

Keep proposals in `skill-proposals.md` next to the report (§6), so the user can review them whenever they have time:

```
### P<n> <skill>: <delete | shorten | reword | automate | move | add> (<+/- lines>)
Evidence: <what happened, where, how often>
Before: <text>
After: <text>
Status: open | accepted | refused <reason> | on trial since <date>
```

`<workspace>/.local-run/orchestrator/PROPOSALS.md` lists only what waits for the user, from every run: per proposal one
plain sentence (what changes, why), the decision needed, and a link to its full entry. Add each new open one; remove it
once it is decided or applied. The user reads that file, not the per-run ones.

## 4. Edit

Only accepted proposals. Back up a skill that isn't in git, keep the wording general, search the other skills for text
that now contradicts the change, show the diff, then commit and push as the user allows. A running conversation keeps the
old text; agents started later get the new one.

## 5. Prompts for the watched conversation

- **Starter**: the skill to load, ONE file to read, what is approved, the user's answers. How to work stays in the skills.
- **Stopper**: start nothing new, let running workers finish, write a handover with only what the next conversation needs (state, ids, report
  files, next steps, decisions, questions, oddities), confirm nothing runs, stop.

Test a skill change in a NEW conversation with a plain starter: if the prompt repeats the rule, you can't tell which worked.

## 6. Write the report

One run = one folder = one `report.md`: `<workspace>/.local-run/orchestrator/<YYYY-MM-DD-HHMM>-advisor-<watched>/` (when the run started), also when
it stops early; notes from checks during the run go in `notes.md` beside it. Never in the skills repo: that can be public. Short enough to read in one go:

- **Watched, compared with, measured with**: conversation ids, time windows, the commands; what is an estimate.
- **Scoreboard**: always these rows, the last run's number next to it, better or worse:
  - starter → pushed; starter → first worker; first worker → last job landed, and the longest chain; last job landed → pushed; number of commits;
  - the longest job and where its time went (model, builds, tests, waiting); test runs per job; work done twice (extra rounds, red pushes, refused landings);
  - resources per job and command: minutes without waiting, waiting, CPU minutes, peak memory, disk, tokens;
  - problems found after the push.
  Say apart what is the way of working, what is the project, and what is this PC (`~/.config/pc-notes.md`).
- **Pain points and slow points**, most costly first, with evidence; **what went well**.
- **Changes from earlier reports**: each one works, doesn't work, or can't tell yet, with the number.
- **Check next time**: per change the number now, what it should become, and when to undo it.
- **Earlier advisor work**: links.
