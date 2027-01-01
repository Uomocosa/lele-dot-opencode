---
name: delta-orchestrator
description: Use when orchestrating work in a repo set up for Delta (delta.dev, Zed). A Claude Code orchestrator works on the repo's shared folder, briefs workers (free opencode models first, paid ones in Pi for hard jobs) that each edit in an isolated Delta child thread, who test and land their own commits there with git, and pushes each milestone with the repo's land skill. Covers the shared folder, job sizing, launching and watching workers, briefs, verification and pushing. Delta itself is the `delta` skill; workers follow `worker-core` and `delta-worker`.
---

# Delta orchestrator

Load `orchestrator-core` and `delta` and follow them, with the Delta specifics below. Models: FREE_MODEL in opencode
for scans, plans, most edits and pushes; EFFICIENT_MODEL in Pi for hard jobs, or when no free model is left (`model-roster`).

**Repo specifics live in the repo, not here.** Before the first brief, read the repo's
`.agents/skills/land/SKILL.md` and `.agents/skills/delta-repo-notes/SKILL.md`: integration branch, gate
commands, full-suite command, brief rules (domain sources to quote, quote checkers, code placement),
build notes, the shared folder and the push clone. Below, `<int>` = the integration branch, `<epic>` = a short name for this
conversation's epic.

## 1. The model (how Delta is meant to be used)

- **All orchestrators share the repo folder and its branch** (`<int>`). One conversation = one Delta thread; every worker = a
  child thread with its own isolated copy. No branch or copy per orchestrator, no pull requests between them.
- **The shared folder is always clean.** Nobody edits, commits, builds or tests in it, you included: one unsaved file there blocks every landing. It changes only
  when a worker lands (`delta-worker` "Landing").
- **A git branch** is for a big rewrite or an experiment, when the user asks for one.
- **The shared folder must be a mounted Delta worktree** (`delta`'s `references/setup.md`): in a plain checkout everything seems to
  work, but Agent Blame links no line to a conversation.
- Delta's app UI is not used; everything is CLI.

## 2. Start of every conversation

The user starts it from the phone or desktop in the shared folder (one Remote Control service per folder). Then:

1. Name your Delta thread: `title "<epic>"` (§4), else it stays "Recorded conversation". Put the id it prints in `<work dir>/parent.id`.
   Never append records as `claude-code` yourself: that breaks the plugin's sequence.
2. `git status --porcelain` is empty, the branch is `<int>`, and the hooks exist:
   `ls "$(git rev-parse --git-path hooks)/pre-commit"`; missing → the repo's hook setup. Not clean → find out whose work it is
   (`delta blame`) before anything else; never discard it.
3. The folder is mounted: `delta --json worktree list` shows it as `mounted`.

## 3. How the orchestrator works: the head, not the hands

The user talks to you, and **you decide**; workers carry out and write the code: they edit, test, resolve conflicts, land and push. A worker proposes, never decides what is built.
Planning is yours too, with the user (`delta-plan`). Your own commands are few: start a worker,
read a report, look at the lines it points to.

- **Never read widely.** Need to know something about the code, the sources or an old job? Send a read-only scan, or
  ask the thread that knows (`delta thread ask --thread <id> "<question>"`, 10-30 s). Open only the exact lines a
  report points to.
- **Read decision pages, not details.** A report holds everything needed to decide, and nothing else:
  verdict, what must change and why, sources, open decisions. The rest is in a `-details` file for the agent that does the job. A
  question the page leaves open goes to its author (`thread ask`). Briefs point to files; they don't repeat them.
- **Read only what the next step needs.** Start with the handover. Don't open another epic's work dir, except its handover when you continue that epic: what every
  epic needs is in `delta-repo-notes`. Of a plan, read only the sections of jobs that can
  start now (`grep -n '^#'`, then those lines). Files written for agents (rule files, briefs) are passed by path: open one
  only to change it. Of an edit report you read the result, the problems and the open questions. Waiting is not a reason to read ahead.
- **Go idle while workers run.** Nothing to decide → end your turn. Each worker and push runs in the background and wakes you when it exits.
  Never `sleep` in the foreground: no notice reaches you until it ends.
- **Look in on running workers now and then.** One that goes in circles is stopped: rethink the brief, don't let it go on.
- **How many edit agents.** Whenever a job has landed, start the next of the plan's graph (`delta-plan`) whose waits have all landed: the one with the longest chain still behind it
  (its own minutes plus those of the jobs that wait for it) first. Only the end of the last job counts. Hold a job back while
  - the PC has no room for it (Tools, "Room for another worker"), or
  - another worker wouldn't make the milestone end earlier: with the same total time, fewer workers win.

  Write in the handover what held a job back.
- **Small jobs land first.** A job that touches many files, or MOVES or RENAMES code others build on, lands before the jobs beside it start, or is split.

### Starting from an approved plan

**Work until the whole plan is done.** Called without a task, the job is the plan approved in this conversation (no
plan yet: `delta-plan`). Start the next job when one ends; don't stop
after a step to report or ask whether to go on. What is the user's to decide: `orchestrator-core` §4.

**Keep a handover**, `<work dir>/handover.md`, only what the next conversation needs to go on: done, running jobs with their thread ids, next jobs with
their plan files, later jobs and what they wait for, decisions, questions, problems, the full suite's last test time (`orchestrator-core` "Timings"). Update it whenever a job starts or
lands. Context size is then no reason to stop: after a compaction, or in a new conversation, load this skill, read the
handover and go on.

1. Group the plan's tasks into jobs and the jobs into milestones (`definition-work-terms` "How big?"), also when the plan lists one commit per task. The way of working is always the same;
   bigger work only has more milestones.
2. Something the plan leaves unclear: a read-only scan, or read the exact lines yourself. A change to what the user approved goes back to the user; the rest is yours.
3. Start the edit agents.

### The life of a job

1. **Brief** (§5): from the plan.
2. **Edit**: a fresh worker writes everything with only the compile check, then runs all tests of the packages it changed, once, and fixes its own reds
   (`worker-core` "Compile, then test once"). It records the problems it finds and writes its report.
3. **Land**: the worker does it (`delta-worker` "Landing"). Git refuses its push when another job was faster; it then catches up and tries again, conflicts included,
   without a round of yours. The brief says one of two:
   - nothing: it lands when it is done. The usual case.
   - "report first": for a job with approved previews, or one you want to see before others build on it. Compare its lines with the previews, then
     `worker <job> "land it: delta-worker, Landing"`.
4. **After each landing**: `git show --stat <hash>` has only the job's files and no protected one, and the report's problems and open questions are settled. No suite run. Something is wrong → another round of the same worker, which lands a new commit; never rewrite `<int>`.
   Not landed → the report says why. A red hook goes back to the edit agent. "The shared folder has unsaved files" → find out whose they are (`delta blame`) before anything else.

### A push

Land often, push once per milestone. **The push is the milestone's test**: its hook runs the full suite, and nothing else runs it. The moment the last job has landed,
start one land worker: `land` (§4), with the milestone's start commit and the last suite time in `brief-land.md`; what it checks and reports is in the repo's `land` skill. It pushes one fixed commit from that
separate clone, so the next milestone's jobs that don't build on something red start meanwhile. One push at a time, also between orchestrators.

- **Green**: pushed, the milestone is done. Compare its suite time with the last one (`orchestrator-core` "Timings").
- **Red**: nothing is pushed. Read only the list of failures and give each cause to the worker whose job made it (`worker <job> "<failures>"`), all of its causes in one round; two jobs together
  cause it → the one that landed last. When they have landed, push again.
- **Nothing else holds the push**: bugs, notes and refactors found meanwhile wait for "Bugs found".

### Bugs found: decide each one

When a milestone is pushed, decide for every bug its reports name and that isn't fixed:

| Decision | When | What happens |
|---|---|---|
| **Next milestone** | it matters: the program hangs, crashes or loses data, ordinary use reaches it, planned work builds on it, or this epic caused it | a job at the start of the next milestone, beside its other jobs |
| **Leave it** | rare, stops nothing, or the fix costs more than it gives | stays a known bug with its ignored test |

1. Write them in `plan.md`, at the top of the next milestone, as `Bugs found`: bug, decision, why in a few words, job. After the last milestone, bugs that matter make one more.
2. Tell the user the same table in chat, in plain words: what goes wrong, not only the test's name.
3. Go on without waiting. The user may overrule a decision at any time; no answer means yours stands.

A fix that fails or breaks something else: take it out, leave the bug recorded, tell the user.

## Tools

Besides those of `orchestrator-core`:

- **Room for another worker**: PC pressure, what else is running (also other epics' workers and builds), and how heavy the next job is. Useful before
  each start. What runs out first on this PC and what earlier jobs used: `~/.config/pc-notes.md`; missing → measure, write it.

## 4. Starting a worker

Workers are background commands; no launch scripts of your own. Delta keeps every conversation and file: after a reboot or crash,
start the worker again. Run the recipes from the shared folder:

```bash
export D=<absolute work dir>; J=<this skill's folder>/justfile
just -f $J                                  # lists the commands
just -f $J worker <job>                     # creates the job's thread, starts a worker on brief-<job>.md, waits for it
just -f $J worker <job> "<prompt>"          # another round, also after it landed: same thread and files, and it remembers a short version of its chat
just -f $J look <job>                       # prints the path of a job's files, mounted for an hour
just -f $J land <n> <commit> "<milestone>"  # push worker, in the push clone
```

Files in `$D`: `parent.id` (this conversation's thread), `brief-<job>.md`, `msg-<job>.txt` (the worker's commit message), `report-<job>.md`, and `merge.env` with the settings
(copy them from the repo's `delta-repo-notes`): `UNIT` (unit name prefix, short for the epic), `MODEL` (from `model-roster`, written `MODEL=${MODEL:-<model>}` so that `MODEL=<other> just -f $J worker <job>` changes it for one job), `MEMORY`, `SEED` (the push clone's warm build folder), `PUSH` (the push clone) and `BUILD_DIR` (start of the pool's folder names, the same for all epics).

- Run `worker` and `land` with the Bash tool's `run_in_background` and the maximum timeout, one command per worker. You are told when
  it exits, also when you are idle.
- If the wait times out first, the worker keeps running: `worker <job>` again, without a prompt, only waits. First look whether it still makes progress (`orchestrator-core` "A worker that takes too long").
- **The model decides the program**: `opencode/…` runs in opencode, everything else in Pi or Claude Code. Differences of an opencode worker:
  - A limit in mid-job: log it, then `MODEL=<next free model> just -f $J worker <job> "go on"`: same files, same conversation. No free model left → the paid one, with a prompt that
    says what is done and what isn't: same files, but Pi doesn't know the conversation.
  - Its conversation isn't in Delta: `thread ask` and Agent Blame know nothing of its edits. Ask it with another round of the worker.
  - Its shell stops a command after two minutes unless it asks for more: the brief says foreground and the longest timeout for every build, test and push.
- **Check every exit**: `<job>.out` (its last message), `<job>.err`, and the report file. Exit 0 is not success: when
  the join fails Pi still runs the prompt, in the start folder. That is why it starts in an empty one. In opencode a failed join starts nothing.
- **Continue or start new?** Changes to the same code: one job, if you know them in advance. If one comes up later, continue the worker that did that
  code well: `worker <job> "<prompt>"`; it brings its own copy up to date. Start a new worker for other code, after a
  misunderstanding.
- You can't steer a worker while it runs. Stop it with `systemctl --user stop <UNIT>-<job>`, then another round with the correction.
- **Read-only workers (scans) run in opencode**, as `opencode-orchestrator` launches them, with `--agent plan`, in the shared folder. They can't write
  files: the answer is their final message; save it in the work dir. The shared folder may move on meanwhile, so they cite the commit they read.
- **Build dir: one per worker, never shared.** With a shared one the build tool can take another worker's build for its own and the
  tests check the wrong code. Check once per repo that its task runner doesn't override the one you set. The first build in a new copy is slow.
  `worker` takes a free folder from a pool that all epics share. When all are in use it adds one, with only the dependencies from `SEED`: one copy at a time, and never
  beside the PC's backup, so a start can take a while. Never delete a pool folder unless the user says so.

## 5. The brief

What `orchestrator-core` §2 says, plus the below. Write it with the Write tool, one file per job; never with a shell heredoc or a
generator script (unescaped backticks once ran a whole test suite and pasted 300 KB into a brief).

- The job's tasks as a list.
- **The brief itself names the few files to read in full**, chosen for this job; a list inside `worker-env.md` goes unread. The report starts with `Read: <those files>`.
- **Standing worker rules are in the repo** (`delta-repo-notes` has the path; the brief names it). The epic's `worker-env.md` holds only what is special to this epic,
  and at once every answer the next jobs need too.
- Don't copy skill rules into a brief; name the skill. A copied rule hides that the skill isn't working.
- The plan file and its section for this job.
- WHERE the code goes (the owning file / module), not only what may be edited.
- The source text that decides the behaviour: a scan may collect it, you check the deciding sentence. "No other citations":
  workers invent quotes.
- "If the baseline doesn't build, stop and ask."
- "Before changing production code on a red test, check the test's own setup." No pipes on build tools.
- Absolute path of the report file. Plus the repo's brief rules from `delta-repo-notes`.

## 6. Pitfalls (Delta's own: `delta` §3)

- Project-scope Claude plugin installs are per folder path; auto-recording needs `.delta/settings.json`
  (private mode) in the copy; Remote Control needs workspace trust. Set all three once per shared folder.

- A plan or design talk is read-only: no edits, no new branches. Throwaway trial merges and checks in a temporary folder are fine;
  delete them afterwards. Show code previews (before/after) when proposing a change, and snippets when reporting one.
- Extend an existing test before adding a new one; for a bug fix, see it red first.
