---
name: delta-orchestrator
description: Use when orchestrating work in a repo set up for Delta (delta.dev, Zed). A Claude Code orchestrator works on the repo's shared folder, briefs Pi workers that each edit in an isolated Delta child thread (free opencode models do the read-only scans and plans), merges and commits their work there under a lock, has an advisor review each milestone once, and pushes with the repo's land skill. Covers the shared folder, job sizing, launching and watching workers, briefs, verification and pushing. Delta itself is the `delta` skill; workers follow `delta-worker`.
---

# Delta orchestrator

Load `orchestrator-core` and `delta` and follow them (role, brief, verify, decide, report), with the Delta specifics below
instead of its worker-launch, code-mapping, one-editor-per-directory, commit/push and branch rules. Models:
`model-roster`: scans and plans in opencode (FREE_MODEL first); edits, conflicts and landing in Pi (EFFICIENT_MODEL); the advisor is a Claude agent.

**Repo specifics live in the repo, not here.** Before the first brief, read the repo's
`.agents/skills/land/SKILL.md` and `.agents/skills/delta-repo-notes/SKILL.md`: integration branch, gate
commands, full-suite command, brief rules (domain sources to quote, quote checkers, code placement),
build notes, the shared folder and the push clone. Below, `<int>` = the integration branch, `<epic>` = a short name for this
conversation's epic.

## 1. The model (how Delta is meant to be used)

- **All orchestrators share the repo folder and its branch** (`<int>`). One conversation = one Delta thread; every worker = a
  child thread with its own isolated copy. No branch or copy per orchestrator, no pull requests between them.
- **The shared folder is always clean.** Nobody edits, builds or tests in it (only the commit hooks do). It changes only in "Merge and commit" (§3),
  under the lock.
- **A git branch** is for a big rewrite or an experiment, when the user asks for one.
- **The shared folder must be a mounted Delta worktree** (`delta` §2, "shared folder"): in a plain checkout everything seems to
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

The orchestrator keeps the goal, splits the work, starts workers and decides. Workers read, plan, edit, test,
resolve conflicts and land; the advisor reviews. Its own commands are few: create a child, start a worker, merge, read a
report, look at the lines a report points to.

- **Never read widely.** Need to know something about the code, the sources or an old job? Send a plan worker, or
  ask the thread that knows (`delta thread ask --thread <id> "<question>"`, 10-30 s). Open only the exact lines a
  report points to.
- **Read decision pages, not details.** A plan or review report holds everything needed to decide, and nothing else:
  verdict, what must change and why, sources, open decisions. The rest is in a separate `-details` file for the agent that does the job. A
  question the page leaves open goes to its author (`thread ask`), not to the details file. Briefs point to files; they
  don't repeat them.
- **Read only what the next step needs.** Start with the handover. Of a plan, read only the sections of jobs that can
  start now (`grep -n '^#'`, then those lines). Files written for agents (rule files, briefs) are passed by path: open one
  only to change it. Of an edit report you read the result, the problems and the open questions; the advisor reads the rest. Waiting is not a reason to read ahead.
- **Go idle while workers run.** Nothing to decide → end your turn. Each worker, merge and push runs in the background and wakes you when it exits.
  Never `sleep` in the foreground: no notice reaches you until it ends.
- **Look in on running workers now and then.** One that goes in circles is stopped: rethink the brief, don't let it go on.
- **Plans: up to 3 at a time in progress or waiting for their edit job.** Start another only when one of them starts being
  built: a plan that waits goes out of date. Plan agents only read (code, skills, sources, past threads) and report or propose, with
  code previews. No edits, no builds, no trial merges; Delta doesn't enforce that, so the brief says it. A check that
  needs a build or a trial merge is an edit agent's job.
- **Edit agents: up to 3 at once** (machine limit; reviewers that run tests and land workers count too).
- **Parallel by default**; run a job alone only when it MOVES or RENAMES code other running jobs build on.
  Jobs that each add a line to the same list file (such as a `mod.rs`): the first job adds all the lines and is merged before the others start.

### Starting from an approved plan

**Work until the whole plan is done.** Called without a task, the job is the plan approved in this conversation (no
plan yet: `delta-plan`). You decide how many plan and edit agents it needs and start the next job when one ends; don't stop
after a step to report or ask whether to go on. Ask the user only what is theirs to decide (`orchestrator-core` §4), with your recommendation, and go on
with every job that doesn't depend on the answer.

**Keep a handover**, `<work dir>/handover.md`, only what the next conversation needs to go on: done, running jobs with their thread ids, next jobs with
their plan files, later jobs and what they wait for, decisions, questions, problems, the full suite's last test time (`orchestrator-core` "Timings"). Update it whenever a job starts or is
merged. Context size is then no reason to stop: after a compaction, or in a new conversation, load this skill, read the
handover and go on.

1. Group the plan's tasks into jobs and the jobs into milestones (`definition-work-terms` "How big?"), also when the plan lists one commit per task. Split the plan into parts. Start one plan agent per part that is large, risky or never compiled: "check this part
   against the code and the sources; correct it; list what is wrong or missing". Small, clear parts skip this. Only
   parts whose job can start now: check a later part when its turn comes, against the code as it is then.
2. Read their decision pages (not the details, not the code). A change to what the user approved goes back to the user; the rest is yours.
3. Start the edit agents.

### The life of a job

1. **Plan** (optional): a plan agent writes the plan file and a draft of the edit brief (§5). You read the decision page and
   the draft, settle the open choices and correct the draft; you don't need the long plan for that.
2. **Edit**: a fresh edit agent implements the plan file, asking its author with
   `delta thread ask --thread <plan thread>`. It compiles, formats and lints but runs no tests (`delta-worker` "Compile, don't test"),
   records the problems it finds, and writes its report. You compare its lines with the approved previews before the merge.
3. **Merge and commit, always one job at a time**: finish a job's merge, conflicts included, before you start the next one. `merge <job>` (§4), after writing the commit message in `msg-<job>.txt`. It takes the lock,
   brings the child up to date, compiles it, merges and commits. Read its last line:
   - `MERGED`: go on with the next job. No review, no suite run. To chain: `merge a && worker b`.
   - `CONFLICT`: another round; its prompt names the conflict file and `delta-worker` "After a refresh", nothing else: that rule decides which
     checks run. Then merge again. Conflicts are never solved in the shared folder.
   - `LOST`: Delta's refresh changed files without reporting a conflict. Another round: the prompt names the files and `want-<job>/`, which holds what git's own merge
     gives; the worker restores them and runs all checks. Then merge again.
   - `SLOWER` (test job only): the suite's time jumped: `orchestrator-core` "Timings".
   - anything else: nothing was committed, or the line says where it stopped. A red hook goes back to the edit agent.
     Files left in the shared folder: **first save them as a patch** (`git add -A && git diff --cached --binary > $D/<job>.patch`), then clean the folder: that can
     also revert the job's own copy. The next round then starts with `git apply`.

### The test job: once per milestone

When the milestone's jobs are merged, start ONE test job, an edit agent like the others: its brief says "test job", and names the plan, the milestone's start commit, the reports of
its jobs and the last suite time. It works as `delta-worker` "Test job" says and is merged like any job. Failures left → `orchestrator-core` "Escalation on failure".
Meanwhile start and merge the next milestone's jobs that don't build on what fails: only the push waits.

### The advisor: one review per milestone

When the test job is green and merged, start ONE advisor: the Agent tool with `subagent_type: "advisor"` and no `model`. It works in the push clone, so never while a push
runs. **Only the push waits for the review and its fix**: go on merging and starting the next milestone's jobs. Its brief: the push clone, the shared folder, the commit the milestone started from and the one it ends at, its
goals (one line per job), the jobs' reports, the sources that decide. It works as `delta-worker` "Milestone review" says: compares where the milestone
started, what it wanted and where it ended, and reports to you. It edits nothing, starts nobody and decides nothing.

Then you decide, from its page:
- **Must fix** (blocker, regression, unmet goal): confirm the label, then ONE round for all of them: continue the worker that wrote the code, or a new job if they are in several workers' code. The same advisor checks that fix only, not everything again (SendMessage with the new commit).
- **Record** and **ignore**: one job or the fix job adds the ignored tests; no round. Then push the last commit the advisor passed. Jobs of the next milestone merged before the fix
  → no push now: both milestones go out together, after the next one's test job and review.
- **Refactor**: the fix job (or the next one) adds them to the repo's list of refactor candidates; no list: the handover, then the final report (`orchestrator-core` §6).

A job that others will build on (a shared mechanism): ask the advisor for an early look at it while the next job starts. The merge doesn't wait for it.

### A push

Merge often, push once per milestone (`orchestrator-core` §1b says when): the push runs the full suite and is the slowest
step. Start one land worker: `land` (§4), with the
repo's land brief in `brief-land.md`. It follows the repo's `land` skill: it pushes one fixed commit from that
separate clone, so you go on merging meanwhile. One push at a time, also between orchestrators. Red → nothing is pushed; it names the job
responsible and you start a fix job.

## 4. Starting a worker

Workers are background commands: no tmux, no launch scripts of your own. Delta keeps every conversation and file, so a reboot or
a crash only means starting the worker again. The commands are `just` recipes; run them from the shared folder:

```bash
export D=<absolute work dir>; J=<this skill's folder>/justfile
just -f $J                                  # lists the commands
just -f $J worker <job>                     # creates the job's thread, starts a worker on brief-<job>.md, waits for it
just -f $J worker <job> "<prompt>"          # another round, also after its merge: same thread and files, and it remembers a short version of its chat
just -f $J merge <job> && just -f $J worker <next job>
just -f $J look <job>                       # prints the path of a job's files, mounted for an hour
just -f $J land <n> <commit> "<milestone>"  # push worker, in the push clone
```

Files in `$D`: `parent.id` (this conversation's thread), `brief-<job>.md`, `msg-<job>.txt`, `report-<job>.md`, and `merge.env` with the settings
(the repo's `delta-repo-notes` has its values): `UNIT` (unit name prefix, short for the epic), `MODEL` (from `model-roster`), `MEMORY` (6G), `SEED` (the push clone's warm build folder), `PUSH` (the push clone), `BUILD_DIR`, and what `scripts/merge-job.sh` names.

- Run `worker`, `merge` and `land` with the Bash tool's `run_in_background` and the maximum timeout, one command per worker. You are told when
  it exits, also when you are idle.
- If the wait times out first, the worker keeps running: `worker <job>` again, without a prompt, only waits.
- **Check every exit**: `<job>.out` (its last message), `<job>.err`, and the report file. Exit 0 is not success: when
  the join fails Pi still runs the prompt, in the start folder. That is why it starts in an empty one.
- **Continue or start new?** Changes to the same code: one job, if you know them in advance. If one comes up later, continue the worker that did that
  code well: refresh its copy (`delta` §2), write a new `msg-<job>.txt`, then `worker <job> "<prompt>"`. Start a new worker for other code, after a
  misunderstanding, and for every review.
- You can't steer a worker while it runs. Stop it with `systemctl --user stop <UNIT>-<job>`, then another round with the correction.
- **Read-only workers (scans, plans) run in opencode**, as `opencode-orchestrator` launches them, with `--agent plan`, in the shared folder. They can't write
  files: the answer is their final message; save it in the work dir. The shared folder may move on meanwhile, so they cite the commit they read.
- **Build dir: one per worker, never shared.** With a shared one the build tool can take another worker's build for its own and the
  tests check the wrong code. Check once per repo that its task runner doesn't override the one you set. The first build in a new copy is slow.
  `worker` takes over the folder of a merged job and copies `SEED` only when there is none: leave merged jobs' folders in place while jobs are left to start.
- A child merges only into its own parent, but that conversation needn't be running: children of an ended session
  merge with `--into <their old parent>` (tested after a reboot, 2026-12-19). Its files are in the shared folder.

## 5. The brief

Write it with the Write tool, one file per job; never with a shell heredoc or a generator script (unescaped backticks
once ran a whole test suite and pasted 300 KB into a brief).

- Goal in one sentence, the job's tasks as a list, and what "done" looks like.
- **The brief itself names the few files to read in full**, chosen for this job; a list inside `worker-env.md` goes unread. The report starts with `Read: <those files>`.
- An answer that the next jobs need too goes into `worker-env.md` at once, and a rule there that caused the question is corrected.
- Don't copy skill rules into a brief; name the skill. A copied rule hides that the skill isn't working.
- The plan file and the thread to ask about it. The plan file wins over what `thread ask` answers.
- WHERE the code goes (the owning file / module), not only what may be edited.
- The source text that decides the behaviour (spec, rules document), quoted: a plan agent collects it, you check the
  deciding sentence. "No other citations": workers invent quotes.
- "If the baseline doesn't build, stop and ask."
- "Before changing production code on a red test, check the test's own setup." What to test (`orchestrator-core` §1b), no pipes on build tools, the failing-test stop (`orchestrator-core` §2).
- Absolute path of the report file (and, for plan and review jobs, of its `-details` file). Plus the repo's brief rules from `delta-repo-notes`.

## 6. Pitfalls (Delta's own: `delta` §3)

- **Preferences live in skills, not in memory**: memory belongs to one folder on one PC. A lasting preference the user
  states goes into the skill it belongs to (propose the edit).
- Project-scope Claude plugin installs are per folder path; auto-recording needs `.delta/settings.json`
  (private mode) in the copy; Remote Control needs workspace trust. Set all three once per shared folder.

### Standing preferences

- A plan or design talk is read-only: no edits, no new branches. Throwaway trial merges and checks in a temporary
  folder are fine; delete them afterwards.
- Show code previews (before/after) when proposing a change, and code snippets when reporting one.
- Domain-rule questions are never the user's: settle them from the source. Mirror the source's structure; a stopgap
  is told to the user first.
- New or changed flags, commands, recipes and scripts, also in the work dir: global instructions, "ask first". No AI attribution in commits.
- Extend an existing test before adding a new one; for a bug fix, see it red first.
