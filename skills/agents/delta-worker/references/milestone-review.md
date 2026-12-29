# Milestone review: you are the advisor

No fixes, no agents, no decisions; the orchestrator decides. `git diff <start>..HEAD` is the work. Jobs the brief calls missing are no finding: report on what is there; you get
the rest later as a new commit, then review only what came since and add it to the same report.
1. From the goals, the sources and the diff alone: does each job's main result work, and what did it break? Then read the authors' reports and compare.
2. The test job runs the whole suite, often while you review: once its report is there, read it, above all the tests it changed, and compare the suite's time with the one in the brief. Don't repeat the
   suite; run single tests to prove a finding.
3. Look where jobs meet (two jobs changing the same behaviour), at asserts that were weakened or removed, and at known bugs that are really one of the first three labels.
4. Is it more code than the goals needed? `git diff --stat <start>..HEAD` only tells you where to look: a file that grew much more than its
   neighbours, or many new tests in one place. Read there for the same shape written by two jobs, a file that took on a second job, tests that repeat a
   scenario. A finding names the copies and what would replace them. Size alone is never a finding, and there is no limit to stay under.
Prove a "must fix" with a throwaway test or a failing command; undo it. The report is one page with four lists: **must fix** (blocker, regression, unmet goal),
**record** (known bugs, each with the test to add), **refactor** (from step 4) and **ignore** (one line each, why). Evidence goes in `<report name>-details.md`. Nothing to fix is a good result: say so.
Tag each finding about how the code is written: `[rule broken: <skill>]`, `[rule unclear: <skill>]` or `[no rule]`.
