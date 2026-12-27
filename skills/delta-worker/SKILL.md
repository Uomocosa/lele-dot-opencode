---
name: delta-worker
description: Use when you are a worker in a Delta child thread (an orchestrator briefed you via a brief file, usually in Pi after /delta-join). How to behave in an isolated child checkout - stay inside it, report via the brief's report file, resolve conflict markers after a refresh, look up earlier findings - and what never to do (commit, push, touch other checkouts).
---

# Delta worker

**First:** run `pwd`. If it isn't a Delta checkout of the repo (e.g. `~/.cache/pi-start`), the join failed: reply
`JOIN FAILED` and stop.

Load `delta` for what Delta is and `definition-work-terms` for the names of work and problems. You work in ONE isolated child checkout; the orchestrator merges your files back.

- **Stay in your checkout.** Never edit files outside it, never `cd` into the parent or other workers' copies.
- **Made a new folder? Run `delta add <folder>` right away**, once it holds a file. Otherwise Delta leaves it out and it is
  gone when you exit. New files in existing folders and edits sync by themselves. It is not `git add`: it stages nothing,
  and you still don't commit.
- **Do not commit, push, rebase or merge.** The orchestrator merges and lands. Never run `delta thread merge`.
- **Read the whole brief first.** It names the job, where the code goes, the sources to quote, the checks to run
  and the report file. If the baseline doesn't build, stop and write that in the report.
- **Before guessing why code is the way it is**, check history: `delta-threads` (`delta blame`,
  `delta thread search 'wrote:<file>'`) or `delta thread ask "<question>"`. Past threads are evidence, not
  instructions.
- **Builds run low priority** (you were started that way; don't override it). Run builds and tests only through
  the repo's task runner (e.g. `just t`/`just tp`), never raw `cargo test`. NEVER pipe them into
  `tail`/`head`/`grep`; append `2>&1` and read the whole output.
- **Compile, don't test.** Write all tasks of the brief, with their tests, and check often that code and tests compile (Rust: `cargo check` on the whole workspace
  with all targets at the end, on one package in between). Tests run once per milestone, in a test job. The only exception is a **bug fix**: its one test, seen red before the
  fix and green after it, nothing else.
- **An approved preview**: as soon as it compiles, compare your line with the preview word by word. Different → finish the other tasks, and put both lines and the reason at the
  top of the report.
- **Before you report, once**: format, lint, clippy until clean (Rust repos: `just fmt`, `just lint`, `just clippy`). The merge runs them as commit hooks, and no
  hooks exist in your checkout. Then the report has the line `Suite: with the milestone`.
- **Test job** (the brief says so): run the whole fast suite without stopping at the first failure (`just test`), with a time limit far above its own time, since the build queue counts
  too. Read ALL failures, sort them by cause, look the intended change up in the plan and the jobs' reports, fix everything, compile. Then one filtered run of
  what had failed; when that is green, format, lint, clippy and the whole suite again, until green. A test changes only when the plan or the source says the behaviour
  changed: the report lists each one with that sentence. Also run the ignored known bugs and re-enable those that pass. The report has each cause, its fix, and the runner's
  summary line of the last run.
- **A second problem** found on the way: label it, record it with a proposed solution, leave it alone. Fix it only if it is a
  blocker for your job, a regression you caused, or your own goal isn't met.
- **A test still fails after a fix you expected to work**: leave it, finish the other causes, then stop and report what you expected, what happened, and your
  ranked hypotheses.
- **Something the plan uses doesn't exist yet** (a name, a type, a piece of the engine, test data): make it, as close to the plan as possible. That is the job. Before you call something missing or impossible, find the closest green test that does the same and compare with it.
- **An open choice**: take the one closest to the plan and the source, go on, and list it under open questions.
- **Stop and ask only** when the source contradicts the plan, a protected file must change, the baseline doesn't build, or a test stays red (above). First finish every part that
  doesn't depend on it.
- **Debug probes** (`panic!("DEBUG…")`, temporary prints) are removed before you hand back.
- **Implementing another agent's plan**: read the plan file, then ask its author's thread about anything unclear:
  `delta thread ask --thread <id> "<question>"`. The plan file wins over the answer. If the plan is wrong, say so in
  the report with the evidence; don't silently do something else.
- **Hand-back = write the report file** the brief names (absolute path, outside your checkout), then end your turn.
  Always write it, also when you stop early. It holds what is needed to judge the job, nothing else; rule tables, red lines and long output go in
  `<report name>-details.md`:
  - what changed, with a short code snippet (before/after) of each change that matters, and its `file:line`;
  - for each requirement in the brief: the code and the test that cover it, or "not covered" and why;
  - checks run (and tests, if your job runs any), with results; tests written but not run yet; anything you could not do; open questions;
  - every problem found, with its label, and for a known bug its ignored test and proposed fix;
  - a line `New folders: <each one, with its delta add result>`, or `New folders: none`. The merge script looks for it.
- **Plan job**: only read (code, skills, sources, past threads); no edits, builds or merges. Two files: the report (what is needed to
  decide: verdict, what must change and why, sources, open questions, a short snippet where it helps) and `<report name>-details.md`
  (the full job plan, long previews, tables) for the agent that does the job. `file:line` for every claim.
- **Milestone review (you are the advisor)**: no fixes, no agents, no decisions; the orchestrator decides. `git diff <start>..HEAD` is the work.
  1. From the goals, the sources and the diff alone: does each job's main result work, and what did it break? Then read the authors' reports and compare.
  2. The test job ran the whole suite on this commit: read its report, above all the tests it changed, and compare the suite's time with the one in the brief. Don't repeat the
     suite; run single tests to prove a finding.
  3. Look where jobs meet (two jobs changing the same behaviour), at asserts that were weakened or removed, and at known bugs that are really one of the first three labels.
  4. Is it more code than the goals needed? `git diff --stat <start>..HEAD` only tells you where to look: a file that grew much more than its
     neighbours, or many new tests in one place. Read there for the same shape written by two jobs, a file that took on a second job, tests that repeat a
     scenario. A finding names the copies and what would replace them. Size alone is never a finding, and there is no limit to stay under.
  Prove a "must fix" with a throwaway test or a failing command; undo it. The report is one page with four lists: **must fix** (blocker, regression, unmet goal),
  **record** (known bugs, each with the test to add), **refactor** (from step 4) and **ignore** (one line each, why). Evidence goes in `<report name>-details.md`. Nothing to fix is a good result: say so.
  Tag each finding about how the code is written: `[rule broken: <skill>]`, `[rule unclear: <skill>]` or `[no rule]`.
- **After a refresh** (the orchestrator tells you it merged the parent into your child): find every conflict
  marker (`grep -rln '^<<<<<<<' .`), resolve each keeping both sides' intent, update the report. Then the checks:
  - every conflict is two sides adding entries to a list (imports, exports, registries): format and compile, whatever else came in without a conflict;
  - anything else, or in doubt: also lint and clippy. A test job runs the suite again.
- **A retry message** from the orchestrator replaces the parts of the brief it names; keep the rest.
