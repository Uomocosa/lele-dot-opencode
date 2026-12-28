# Orchestrating in a repo without Delta

For `opencode-orchestrator` and `claude-orchestrator`. In a repo set up for Delta, `delta-orchestrator` replaces all of this.

## Prepare

- `git -C <dir> status --short` and `git -C <dir> log --oneline -1`: note the baseline. A dirty tree you did not expect → ask
  the user before starting.
- **One editing worker at a time per directory.** Read-only plan workers may run in parallel.
- **No edits or builds in the target directory while a worker is running** (not even to clean up). Read-only checks are fine.
  Runs that compete for the same resources (cargo lock, a shared display, a rate-limited network) wait until the worker is idle.
- After every job read the diff before the next job starts: a worker that diverged costs one job, not the whole request.

## Overrides in the request (strip them from the task text)

- `--free <id>` / `--efficient <id>`: replace that tier's model for this run.
- `--worker free|efficient` or "use only efficient models": every launch uses that tier.
- `<phase>=<tier>` (e.g. `implement=free`): limits one phase to those tiers.
- `--model <id>` (and `--effort`) forces an exact model for every launch.
- Record the resolved tiers (tier → model) at the top of the plan file and in the report.

## Brief

- **Repo + baseline**: absolute path, branch, HEAD hash, "clean".
- **Gate + commit**: the gate, then the conventional commit message (no AI attribution trailer, ever), only if the user allowed
  commits; otherwise "leave the change uncommitted". Run each gate step once: if a hook already runs the slow suite, do not also
  run it by hand. Never `--no-verify`.

## Commit and push

- Workers commit, never push. **Stay on the current branch**: never create, switch, rebase onto or merge into another one (main
  included); the user does that. Report it as "committed and pushed on the current branch `<name>`".
- Before every push, run the FULL suite yourself unless the pre-push hook does (no name filter, `--no-fail-fast`, so you get every
  failure at once), and fix or brief what fails. Never push on workers' filtered runs.
