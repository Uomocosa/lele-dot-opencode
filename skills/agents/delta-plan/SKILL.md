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
   - **Waits cross milestones**: a job waits for jobs, never for a whole milestone.
   - Under the tables, draw the whole plan as one text graph, with the longest chain and the total of all jobs in minutes. The longest chain decides how
     long the plan takes, so shorten it first: split a job much longer than the others, and move what several jobs share into the first job.
   - **A straight line is not a graph yet.** Look for jobs that can run side by side. If a part must stay a line, say which file or code forces it.
   - **Where the work happens**: name the folder and branch of every job. One that isn't set up for Delta → propose setting it up (`delta`'s `references/setup.md`)
     as part of the plan, or say why not.
5. **Questions, once.** List every name, card text or wording, and reading of a rule that needs the user, each with a recommendation, and ask them all with the plan.
   Later ones: `orchestrator-core` §4.

Show the user the graph, its longest chain against the total, what runs side by side, and one short code example per new idea. Wait for their yes.
After a change to the jobs, show the graph again. Building it is `delta-orchestrator`.
