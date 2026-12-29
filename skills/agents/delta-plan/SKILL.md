---
name: delta-plan
description: Use when the user invokes /delta-plan <goal> in a repo set up for Delta, or when a skill names it, to define a plan together with the user before anything is built. The orchestrator is the planner; building starts only when the user says so, with `delta-orchestrator`. Trial since 2026-12-19.
---

# Delta plan

You plan this yourself, with the user, in this conversation. Nothing is edited or built until they say to start.

1. **Goal.** Write down the goal, what "done" means and the user's limits. A handover or proposal for this goal exists → start from it.
2. **Look.** Read the code and sources that decide the design. Wide reading or counting: a read-only scan (`delta-orchestrator` §4) that returns a short answer.
   If the repo has a skill for this kind of proposal, follow it.
3. **Discuss.** Settle the design with the user: options, your recommendation, short before/after code.
4. **Plan.** Write `<work dir>/plan.md`, short enough to decide from: goal, milestones (sizes: `definition-work-terms` "How big?"), risks, your decisions, and per
   milestone its jobs as one table, the **graph**:

   | Job | Files | Waits for | Minutes |
   |---|---|---|---|
   | its tasks | what it edits | only jobs whose code it needs, or that edit the same file | an estimate, from similar jobs of earlier milestones |

   - **The first job is the shared ground**: new words, types, empty modules and list lines that the others need. It lands before they start.
   - **The same file isn't always a wait**: split its edits by job, or give both to one job.
   - Under the table, the longest chain: it decides how long the milestone takes, so first try to shorten it: split a job much longer
     than the others, and give related tasks in the same files to one worker.
5. **Questions, once.** List every name, card text or wording, and reading of a rule that needs the user, each with a recommendation, and ask them all with the plan.
   Later ones: `orchestrator-core` §4.

Show the user the plan with one short code example per new idea, and wait for their yes. Building it is `delta-orchestrator`.
