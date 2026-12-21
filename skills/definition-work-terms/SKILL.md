---
name: definition-work-terms
description: Use when planning, briefing, building, reviewing or reporting work, or when you find a problem and must decide whether to fix it now or record it. Defines epic, milestone, job and round, and blocker, regression, unmet goal, known bug and follow-up, with what to do for each. Works with any project, any language.
---

# Work terms

Use these names in plans, briefs, reports and reviews.

## Work

| Name | What it is | What to do |
|---|---|---|
| **Epic** | The whole goal | Split it into milestones. Done when all are pushed and its known bugs are listed for the user |
| **Milestone** | Related jobs, grouped in the plan because they make sense together | One push, once its jobs are committed. A job that lags behind moves to the next milestone |
| **Job** | One result that can be reviewed and merged on its own | One commit, one or more agent threads. If its goal needs an "and", it is two jobs |
| **Round** | One more pass on finished work after a review | Only for a blocker, a regression or an unmet goal, and only for that |

## Problems

Take the first row that fits:

| Name | What it is | What to do |
|---|---|---|
| **Blocker** | Stops another job, or makes the program crash, hang or lose data | Fix now |
| **Regression** | Worked before this job, broken by it (also: clearly slower) | Fix before the push |
| **Unmet goal** | The job's main result doesn't work in ordinary use | Fix before the push |
| **Known bug** | Wrong behaviour in a rarer case, stops nothing | Record it, propose a solution, go on |
| **Follow-up** | Something missing or improvable, not wrong | One line in the handover or report |

- **Record, don't chase.** Build the main result correctly. A rarer case that is still wrong then is recorded, and the work goes on: a late
  fix for a small problem often brings a bigger one. Never silent, always allowed when recorded.
  A known bug gets no round and no job of its own: only the user turns it into a job.
  "A later job may need this" is not a blocker yet: record it, and name it in that job's brief. That job fixes the
  smallest part if its own goal fails without it.
- **The label decides, not the tone of a review.** "Fix first" on a known bug or a follow-up still means: record it. In doubt between
  two labels, take the lower one. Don't add small things to a round because it runs anyway.
- **Who decides**: whoever finds the problem labels it and proposes a solution; the orchestrator confirms the label. A
  problem outside the job is recorded, not fixed, unless it is a blocker.

## Recording a known bug

A red test of the real scenario, ignored with its reason. Rust:

```rust
#[ignore = "known bug: <what is wrong>; expected: <source>; fix: <proposal>"]
```

Other languages: the test framework's "expected failure" or skip, with the same text.

- See it fail for the right reason before ignoring it.
- Every editing job does this, a refactor too: a brief never rules it out. A line in a report alone is not recorded.
- The list of known bugs is a search for `known bug:`; keep no second list.
- Agents that may not edit (plan, review) describe the test in their report; the job's editor adds it.
- An ignored test doesn't say when it starts passing: before each milestone's push, run only the ignored known bugs and
  re-enable those that pass.
- No test can reach the case: record it in the code's notes and in the report, and say why.
