---
name: definition-work-terms
description: Use when planning, briefing, building, reviewing or reporting work, or when you find a problem and must decide whether to fix it now or record it. Defines epic, milestone, job, task and round, and blocker, regression, unmet goal, known bug and follow-up, with what to do for each. Works with any project, any language.
---

# Work terms

Use these names in plans, briefs, reports and reviews.

## Work

| Name | What it is | What to do |
|---|---|---|
| **Epic** | The whole goal, usually one plan | Split it into milestones; a small one is a single milestone. Done when all are pushed and its known bugs are listed for the user |
| **Milestone** | The part of an epic that is tested, fixed, reviewed and pushed as one | First all its jobs, then the whole test suite once, all failures fixed together, one review, one push. A job that lags behind moves to the next milestone |
| **Job** | The related tasks one worker does in one go | One brief, one worker, one commit that lists its tasks, landed by that worker. Done when everything compiles, lint is clean and, if it changes behaviour, its own test passes; all other tests run with the milestone |
| **Task** | One result: a feature, a fix, a changed word or type | One line in the job's brief and one in its report. Never a worker of its own when it fits a job |
| **Round** | One more pass on finished work | Only for a blocker, a regression or an unmet goal, and only for that |

**How big?**
- **Job**: group tasks that need the same files and the same reading, because every new worker reads all of it again. Split where two workers can go on side by side in
  different files, where one part must be merged before another can start, or where a worker would lose track.
- **Milestone**: depends on the plan. As large as possible while a failing test can still be traced to its cause. End it earlier when many jobs build on
  something no test has run yet.

## Problems

Take the first row that fits:

| Name | What it is | What to do |
|---|---|---|
| **Blocker** | Stops another job, or makes the program crash, hang or lose data | Fix now |
| **Regression** | Worked before this milestone, broken by it (also: clearly slower) | Fix before the push |
| **Unmet goal** | The job's main result doesn't work in ordinary use | Fix before the push |
| **Known bug** | Wrong behaviour in a rarer case, stops nothing | Record it, propose a solution, go on |
| **Follow-up** | Something missing or improvable, not wrong | One line in the handover or report |

- **Record, don't chase.** A rarer case that is still wrong is recorded, never silent, and the work goes on: a late fix for a small
  problem often brings a bigger one. A known bug gets no round and no job of its own: only the user turns it into a job.
  "A later job may need this" is not a blocker yet: record it, and name it in that job's brief. That job fixes the
  smallest part if its own goal fails without it.
- **Out of reach is a known bug.** Nothing that exists (code, data, a green test) reaches a would-be blocker or regression: label it known bug.
  If this milestone caused it, a job of the next milestone fixes it; the user needn't ask.
- **The label decides, not the tone of a review.** In doubt between two labels, take the lower one. Don't add small things to a round
  because it runs anyway.
- **Who decides**: whoever finds the problem labels it and proposes a solution; the orchestrator confirms the label. A
  problem outside the job is recorded, not fixed, unless it is a blocker.

## Recording a known bug

A red test of the real scenario, ignored with its reason. Rust:

```rust
#[ignore = "known bug: <what is wrong>; expected: <source>; fix: <proposal>"]
```

Other languages: the test framework's "expected failure" or skip, with the same text.

- See it fail for the right reason before ignoring it.
- Every editing job does this, a refactor too. A line in a report alone is not recorded.
- The list of known bugs is a search for `known bug:`; keep no second list.
- Agents that may not edit (plan, review) describe the test in their report; the job's editor adds it.
- An ignored test doesn't say when it starts passing: before each milestone's push, run only the ignored known bugs and
  re-enable those that pass.
- No test can reach the case: record it in the code's notes and in the report, and say why.
