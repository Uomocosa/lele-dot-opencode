---
name: delta-plan
description: Use when the user invokes /delta-plan <goal> in a repo set up for Delta, or when a skill names it, to turn a goal into a plan without filling the orchestrator's context. Workers read and propose; the orchestrator decides from short pages. Building the plan is `delta-orchestrator`. Trial since 2026-12-19.
---

# Delta plan

Load `delta-orchestrator`; its §3 (the head, not the hands), §4 (starting a worker) and §5 (the brief) apply.
You don't read code, sources or long lists: workers do.

1. **Goal.** Write down the goal, what "done" means and the user's limits. Ask only what no worker can find out. A
   handover or proposal for this goal exists → start from it.
2. **Survey.** One plan worker finds what exists, what is missing and how it splits into parts. If the repo has a skill
   for this kind of proposal, the brief names it.
3. **Deepen.** One plan worker per large or risky part that can start now, within the plan limit of `delta-orchestrator` §3. Later parts stay one line each
   until their turn.
4. **Decide.** Read only the decision pages. Contradiction or gap → ask its author.
5. **Plan.** Write `<work dir>/plan.md`, short enough to decide from: goal, milestones (sizes: `definition-work-terms` "How big?"), risks, your decisions, and per
   milestone its jobs as one table, the **graph**:

   | Job | Files | Waits for | Check |
   |---|---|---|---|
   | its tasks, plan file and thread id | what it edits | only jobs whose code it needs, or that edit the same file | compiles only (moves, wording), or also its own test (behaviour) |

   - **The first job is the shared ground**: new words, types, empty modules and list lines that the others need. It lands before they start.
   - **The same file isn't always a wait**: split its edits by job, or give both to one job.
   - Under the table, the longest chain: it decides how long the milestone takes, so first try to shorten it.
6. **Questions, once.** List every name, card text or wording, and reading of a rule that needs the user, each with a recommendation, and ask them all with the plan.
   Later ones: `orchestrator-core` §4.

Show the user the plan with one short code example per new idea, and wait for their yes. If they said to decide
yourself, go straight on with `delta-orchestrator`; when the planned jobs run out before the goal is reached, plan the
next ones while the last are being built, within the same limit.
