---
name: delta-orchestrator
description: Use when orchestrating work in a repo set up for Delta (delta.dev, Zed). A Claude Code orchestrator works on the repo's shared folder, briefs Pi workers (free model for plans and small edits, efficient for the rest) that each work in an isolated Delta child thread, merges and commits their work there under a lock, and pushes with the repo's land skill. Covers the shared folder, job sizing, launching and watching workers, briefs, verification and pushing. Delta itself is the `delta` skill; workers follow `delta-worker`.
---

# Delta orchestrator

Load `orchestrator-core` and `delta` and follow them (role, brief, verify, decide, report), with the Delta specifics below
instead of its worker-launch, code-mapping, one-editor-per-directory, commit/push and branch rules. Models:
`model-roster`, row "Pi": plan agents and small, fully specified edits FREE_MODEL first; other edits, reviews and landing
EFFICIENT_MODEL.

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

1. Name your Delta thread: `python3 <this skill's folder>/scripts/title.py "<epic>"`, else it stays "Recorded conversation".
   Never append records as `claude-code` yourself: that breaks the plugin's sequence.
2. `git status --porcelain` is empty, the branch is `<int>`, and the hooks exist:
   `ls "$(git rev-parse --git-path hooks)/pre-commit"`; missing → the repo's hook setup. Not clean → find out whose work it is
   (`delta blame`) before anything else; never discard it.
3. The folder is mounted: `delta --json worktree list` shows it as `mounted`.

## 3. How the orchestrator works: the head, not the hands

The orchestrator keeps the goal, splits the work, starts workers and decides. Workers read, plan, edit, test,
review, resolve conflicts and land. Its own commands are few: create a child, start a worker, merge, read a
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
  only to change it. An edit report goes to the reviewer; you read the review. Waiting is not a reason to read ahead.
- **Go idle while workers run.** Nothing to decide → end your turn. Each worker's wait (§4) wakes you when it exits. No
  foreground wait loops.
- **Plans: up to 3 at a time in progress or waiting for their edit job.** Start another only when one of them starts being
  built: a plan that waits goes out of date. Plan agents only read (code, skills, sources, past threads) and report or propose, with
  code previews. No edits, no builds, no trial merges; Delta doesn't enforce that, so the brief says it. A check that
  needs a build or a trial merge is an edit agent's job.
- **Edit agents: up to 3 at once** (machine limit; reviewers that run tests and land workers count too).
- **Parallel by default**; run a job alone only when it MOVES or RENAMES code other running jobs build on.

### Starting from an approved plan

**Work until the whole plan is done.** Called without a task, the job is the plan approved in this conversation (no
plan yet: `delta-plan`). You decide how many plan and edit agents it needs and start the next job when one ends; don't stop
after a step to report or ask whether to go on. Ask the user only what is theirs to decide (`orchestrator-core` §4), with your recommendation, and go on
with every job that doesn't depend on the answer.

**Keep a handover**, `<work dir>/handover.md`, only what the next conversation needs to go on: done, running jobs with their thread ids, next jobs with
their plan files, later jobs and what they wait for, decisions, questions, problems, the full suite's last test time (`orchestrator-core` "Timings"). Update it whenever a job starts or is
merged. Context size is then no reason to stop: after a compaction, or in a new conversation, load this skill, read the
handover and go on.

1. Group the plan's jobs into milestones: related jobs that make sense pushed together. Split the plan into parts. Start one plan agent per part that is large, risky or never compiled: "check this part
   against the code and the sources; correct it; list what is wrong or missing". Small, clear parts skip this. Only
   parts whose job can start now: check a later part when its turn comes, against the code as it is then.
2. Read their decision pages (not the details, not the code). A change to what the user approved goes back to the user; the rest is yours.
3. Size the jobs by `orchestrator-core` §1b (one result, no "and"). Start the edit agents.

### The life of a job

1. **Plan** (optional): a plan agent writes the plan file and a draft of the edit brief (§5). You read the decision page and
   the draft, settle the open choices and correct the draft; you don't need the long plan for that.
2. **Edit**: a fresh edit agent implements the plan file, asking its author with
   `delta thread ask --thread <plan thread>`. It runs the repo's checks by hand (format, clippy, lint, fast suite) and
   writes its report.
3. **Review**: a fresh review agent in a child OF THE JOB'S CHILD: it has the files, not the author's conversation. It
   checks the diff against the brief and the sources and re-runs tests and lint. Findings only, each labelled by `definition-work-terms`.
4. **Decide**: the orchestrator reads the review and the few lines that decide the rule or design, always those itself.
   Confirm the labels: only a blocker, a regression or an unmet goal gets a round; a known bug gets its ignored test and the
   job goes on to the merge. You decide the next round by `orchestrator-core` "Rounds" (progress, not a count). When a problem comes back
   after a fix, the fresh view is a plan agent's job, on BACKUP_MODEL.
5. **Refresh**: merge the parent INTO the child; the edit agent rejoins, resolves every conflict and re-runs the checks.
   Conflicts are solved here, never in the shared folder.
6. **Merge and commit**, from the merge to the commit under one lock, so another orchestrator's job can't end up in yours:
   `flock -o "$(git rev-parse --absolute-git-dir)/orchestrator.lock" bash <work dir>/merge-<job>.sh`. The script, in the
   shared folder: stop if the folder isn't clean or HEAD isn't the commit the child was refreshed with → merge the child into
   your thread → stop on an empty `worktrees` or any `text_conflicts` (`delta` §2) → wait until the files have arrived → commit
   (the hooks check it). Then check `git show --stat`: exactly the job's files, and `delta blame` on one of them names the worker's
   thread. `flock -o` matters: without it a background program the script starts (a mount, a server) keeps the lock
   and blocks every later merge. A red hook goes back to the edit agent; take the job's files out of the shared folder again before you let
   the lock go.

HEAD moved since the refresh (another job landed first) → let the lock go, refresh the child again and re-run its checks.
The shared folder then equals what the agent just tested, so the suite isn't repeated after the merge.

### A push

Merge often, push once per milestone (`orchestrator-core` §1b says when): the push runs the full suite and is the slowest
step. First run only the ignored `known bug:` tests and re-enable those that pass. Then start one land worker: the §4 command
without `/delta-join`, started in the push clone. It follows the repo's `land` skill: it pushes one fixed commit from that
separate clone, so you go on merging meanwhile. One push at a time, also between orchestrators. Red → nothing is pushed; it names the job
responsible and you start a fix job.

## 4. Starting a worker

Workers are background commands: no tmux, no launch scripts. Delta keeps every conversation and file, so a reboot or
a crash only means starting the worker again.

```bash
P=<parent thread id>   # this conversation's thread: title.py (§2) prints it
C=$(delta --json thread create --source orchestrator --external-id "<epic>-<job>-$(date +%s)" --parent "$P" \
      --name "<epic>/<job>" --isolated-worktrees | python3 -c 'import json,sys;print(json.load(sys.stdin)["thread_id"])')
[ -n "$C" ] || { echo "no thread id"; exit 1; }
D=<absolute work dir>
systemd-run --user --wait --collect --quiet --expand-environment=no --unit=<epic>-<job> --slice=agents.slice \
  -p CPUWeight=1 -p IOWeight=1 -p Nice=19 -p IOSchedulingClass=idle \
  -p StandardOutput=file:$D/<job>.out -p StandardError=file:$D/<job>.err \
  --setenv=CARGO_TARGET_DIR=$HOME/.cache/cargo-target/<repo>-<epic>-<job> \
  bash -c 'export PATH="$HOME/.local/share/fnm:$HOME/.local/bin:$PATH"; eval "$(fnm env)"; . ~/.profile >/dev/null 2>&1
    mkdir -p ~/.cache/pi-start && cd ~/.cache/pi-start && exec pi -p --approve --model "$0" "$@" </dev/null' \
  <model> "/delta-join $C" "<epic>/<job>: if pwd is ~/.cache/pi-start, reply JOIN FAILED and stop. Read and do <brief file>"
```

- Run it with the Bash tool's `run_in_background` and the maximum timeout. You are told when the worker exits, with or
  without a report, also when you are idle.
- **Several workers at once**: don't write the command out per worker. Start them all in one foreground loop over the job
  names, without `--wait`; then one short background command per worker, so each wakes you on its own:
  `while systemctl --user is-active -q <epic>-<job>; do sleep 5; done; tail -n 5 $D/<job>.out $D/<job>.err; ls -la <report>`.
- If the wait times out first, the worker keeps running: wait again on
  `systemctl --user is-active <epic>-<job>`.
- **Check every exit**: `<job>.out` (its last message), `<job>.err`, and the report file. Exit 0 is not success: when
  the join fails Pi still runs the prompt, in the start folder. That is why it starts in an empty one.
- **Another round = join again** with the same `$C` and a new one-line prompt (about 10 s): files and conversation are
  there. The old Pi session file can't be resumed, its checkout is deleted on exit.
- You can't steer a worker while it runs. Stop it with `systemctl --user stop <epic>-<job>`, then rejoin with the correction.
- To look at a child's files yourself: the mount command never exits, so never run it in `$(...)` or a pipe. Start
  `delta --json thread mount --owner look "$C" > $D/look-<job>.log` with `run_in_background`, then read the path from that
  log. Stop it when you are done looking.
- **Build dir: one per worker, never shared.** With a shared one the build tool can take another worker's build for its own and the
  tests check the wrong code. Check once per repo that its task runner doesn't override the one you set. Seed it from the push clone's warm
  one with `cp -a --reflink=auto` (`-a` keeps file times, which decide what is rebuilt); the first build in a new copy is slow. Memory cap,
  once per boot: `systemctl --user set-property --runtime agents.slice MemoryHigh=6G CPUWeight=1 IOWeight=1`
  (3G while the user is gaming, see `playing`).
- A child merges only into its own parent, but that conversation needn't be running: children of an ended session
  merge with `--into <their old parent>` (tested after a reboot, 2026-12-19). Its files are in the shared folder.

## 5. The brief

Write it with the Write tool, one file per job; never with a shell heredoc or a generator script (unescaped backticks
once ran a whole test suite and pasted 300 KB into a brief).

- Load `delta-worker`. Goal in one sentence, and what "done" looks like.
- Don't copy skill rules into a brief; name the skill. A copied rule hides that the skill isn't working.
- The plan file and the thread to ask about it. The plan file wins over what `thread ask` answers.
- WHERE the code goes (the owning file / module), not only what may be edited.
- The source text that decides the behaviour (spec, rules document), quoted: a plan agent collects it, you check the
  deciding sentence. "No other citations": workers invent quotes.
- "If the baseline doesn't build, stop and ask."
- "Before changing production code on a red test, check the test's own setup." Filtered tests while iterating, the full
  fast suite once before hand-back, no pipes on build tools, the failing-test stop (`orchestrator-core` §2).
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
- No new CLI flags, commands, binaries or recipes without asking. No AI attribution in commits.
- Extend an existing test before adding a new one; see it red first.
