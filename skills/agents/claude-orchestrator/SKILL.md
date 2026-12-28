---
name: claude-orchestrator
description: The workers are Claude too; for when there is Claude usage to spare. Orchestrate Claude Code subagents as workers on the EFFICIENT_MODEL tier (model ids in model-roster; the other tiers map to it). Follows orchestrator-core; this skill only says how to launch, resume and read Agent workers. User-invoked only (/claude-orchestrator <task> [--model haiku|sonnet|opus] [--effort low|medium|high]).
disable-model-invocation: true
---

# Claude orchestrator

**First load the `orchestrator-core` skill and follow it** (role, model tiers
choice, prepare, brief, verify, decide, report). This file only adds the Claude Code
specifics.

Request: $ARGUMENTS

## Workers

Workers are ONLY Claude Code subagents started with the `Agent` tool. Never use opencode here
(that is `/opencode-orchestrator`).

- Model: the Claude Code row of model-roster (after overrides); FREE_MODEL and BACKUP_MODEL have no
  Claude equivalent and run as EFFICIENT_MODEL.
- Editing runs: `subagent_type: "general-purpose"`. Read-only plans: `"Plan"`, broad searches:
  `"Explore"`.
- Commit messages carry no Co-Authored-By or "Generated with" lines (prek's commit-msg hook rejects them).

Shell calls in workers need the user's PATH prefix (see the global CLAUDE.md), **including
`git commit` / `git push`**: the prek hooks call `just`.

## In a repo set up for Delta

Load `delta-orchestrator` and follow it instead of the sections below, with these differences:
- `MODEL` in `merge.env` is the full id of the roster's Haiku row: its commands then start Claude Code in the job's copy instead of Pi.
  That is this skill's EFFICIENT_MODEL, for edits, conflicts and landing. There is no BACKUP_MODEL: limit reached → stop and tell the user.
- Scans and plans: free opencode models first, Haiku when all are limited.
- Delta doesn't link these workers' lines to their conversation, and `thread ask` can't answer from it. Ask with another round (`worker <job> "<question>"`);
  what must last goes in the report and the commit message.

## Launch and resume

- Launch: `Agent({description, subagent_type, model, effort, run_in_background: false, prompt})`.
  Run editing workers in the foreground so the next step starts only after the hand-back.
  (`isolation: "worktree"` allows parallel editing workers, but each worktree rebuilds from
  cold — only worth it when builds are cheap.)
- The worker's final report arrives as a **hand-back message** (its `SubagentHandback`); the
  `Agent` result only carries `<usage>` (subagent_tokens, tool_uses, duration_ms) (no need to record them).
- **Resume within a step, start fresh between steps.** To answer the worker or finish its current
  step, `SendMessage({to: "<agentId>", message})` keeps its context (a resumed worker runs in the
  background; wait for its hand-back). For the NEXT step, start a fresh `Agent` with a short brief
  + the shared files: a resumed worker pays for its whole history on every call.
- **Interim hand-backs are normal.** Workers often hand back "still running" while a long build or
  test runs in the background; they auto-resume when it ends (the task notification says
  "waiting on its own background work"). Wait for the next notification — do not re-brief.
  Ignore duplicate copies of the same report. If the code is done and only a mechanical gate is
  left and the worker keeps stalling, you may finish that gate yourself.
- Before the next editing worker, check that the previous one left nothing running
  (`pgrep -af "cargo|nextest|prek"`).

## Quota

`get_session` with no `session_id` → `rate_limit_info.status` for the quota. No per-worker
cost tracking.
