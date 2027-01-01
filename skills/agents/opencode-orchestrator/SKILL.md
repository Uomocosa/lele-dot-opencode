---
name: opencode-orchestrator
description: Orchestrate opencode workers on the FREE_MODEL / EFFICIENT_MODEL / BACKUP_MODEL tiers (model ids in model-roster). Follows orchestrator-core; this skill only says how to launch, resume and read opencode sessions. User-invoked (/opencode-orchestrator <task> [--worker free|efficient] [--free|--efficient <id>] [--model provider/model#variant]). Never start it on your own for an ordinary request.
---

# opencode orchestrator

**First load the `orchestrator-core` skill, read its `references/without-delta.md` (repo without Delta), and follow them.**
This file only adds the opencode specifics.

Request: $ARGUMENTS

## Workers

**Workers are ONLY opencode sessions started with `opencode run`.** Never use Claude's
`Agent`/`Task` tool or any Claude subagent as a worker, not even "to go faster" or for one
small step. If `opencode` is missing or fails to start, STOP and tell the user.

- Model: `-m <tier model>`, `model-roster` (after overrides).
- Effort is the `#variant` suffix of the model. An unknown variant fails at once with
  "Variant unavailable for <model>: <variant>" (checked 2026-11-15).
- Read-only plans (any tier): add `--agent plan`.

Check the model exists before anything else:
`opencode models 2>&1 | grep -Fx "<model without #variant>"`.
`opencode models` can return a short list while the background service is busy, so on no match
wait a few seconds and check once more. Some working models (e.g. Muse Spark Contributor) are
never listed, so still no match → probe it with a one-shot run in the shared work dir:
`timeout 90 opencode run -m <model#variant> "reply OK" < /dev/null 2>&1`.
It answers → use it. Probe fails → do what `model-roster` says (EFFICIENT → BACKUP_MODEL); it fails
for BACKUP_MODEL or a model the user named → **STOP**, tell the user and show the closest names from `opencode models`.

**FREE_MODEL is a list.** Before the first FREE worker, run the "Pick once per run" probe from
`model-roster` (first read the limits log and skip every model logged `limited` in the last 7 days;
then all remaining FREE list models in parallel, lowest-numbered one that answers and is allowed
for the job wins) and append each result to the limits log there. A FREE worker that hits a limit
mid-run → log it, resume/relaunch on the next answering list model; only when EVERY list model is
limited or unavailable → EFFICIENT.

**Quota and rate limits.** A run that fails with a rate limit or "OpenCode Go usage limit
reached (weekly, resets in …)" → do what that model's row in `model-roster` says (FREE switches
to EFFICIENT; EFFICIENT and BACKUP stop and you tell the user the reset time). Never switch to
Claude workers on your own.

Shell calls need `export PATH="/home/uomocosa/Syncthing/[R] Rust/bin:$HOME/.cargo/bin:$HOME/.local/bin:$HOME/.opencode/bin:$PATH" &&`.

## opencode-specific preparation

- A killed `opencode run` (e.g. the Bash 2 h background limit) does **not** stop its session: it
  keeps working inside opencode's background service. Before starting or resuming any worker in
  the same directory, check that the old session is gone from `opencode api session.active`, which lists every
  session the service is running now. Still there → wait for it, or stop it ("Stop a running worker").
  Whether to wait, resume (`--session`) or split the job: `orchestrator-core` "A worker that takes too long".
- If the task has a slash command (e.g. `/lint-fix`), the worker prompt is that command plus its
  argument. Otherwise write the brief (orchestrator-core §2).
- Plan runs (`--agent plan`) may go in parallel; editing runs stay one per directory.

## Launch

**Two ways to run a worker.** By default it runs inside the shared background service (`opencode serve --service`), and so do its
builds, at the priority the service was started with: `nice` on `opencode run` doesn't reach them (checked 2027-01-01).

| | Shared service (default) | `--standalone` in its own scope |
|---|---|---|
| Use for | scans, plans, edits with little to build | jobs with heavy builds or tests |
| Priority of its builds | the service's, usually normal | low |
| Stopped halfway | the session is kept and can be resumed | **the conversation is lost** (2027-01-01); edited files stay |

Run your own builds, test runs and pushes as
`systemd-run --user --scope --quiet -p MemoryHigh=6G -p CPUWeight=1 -p IOWeight=1 nice -n 19 <cmd>`.

From the target directory, in the background, with a session title you can find again:

```bash
# shared service
cd "<dir>" && opencode run -m <model#variant> --auto --format json --title "<short title>" "<prompt>" \
  < /dev/null > <scratch>/<title>.jsonl 2>&1

# own process, low priority. A scope, not a service unit: opencode works in $PWD, and a service unit sets that to the home folder
cd "<dir>" && systemd-run --user --scope --quiet --collect --unit=<unit> -p CPUWeight=1 -p IOWeight=1 nice -n 19 ionice -c3 \
  opencode run --standalone -m <model#variant> --auto --format json --title "<short title>" "<prompt>" \
  < /dev/null > <scratch>/<title>.jsonl 2>&1
```

Run that command with the Bash tool's `run_in_background: true` (max `timeout`), **not** with
`nohup … &` or a `( … & )` subshell. `opencode run` exits when the worker's turn ends, so the
harness notifies you the moment the worker stops — no polling, no "wait for idle" loop.

Write the brief to a file with the Write tool first (never an unquoted `<<EOF` heredoc: backticks in
the prose run as commands — a `` `sed …` `` once hung a launch 16 min). The launch passes
`"$(cat <brief file>)"`.

Always close stdin (`< /dev/null`): started in the background with stdin open, `opencode run`
waits for input and never starts the session. Confirm it started: the `.jsonl` gets a
`step_start` line within a minute, or the session export gains messages.

If the run was started detached anyway, wait until its session is gone from `opencode api session.active`. Never wait on `pgrep -f "<title>"`: it matches the watcher's own
command line and never ends.

Then find the session id: `opencode session list` (run in `<dir>`), newest first.

## Watchdog (every FREE worker, user 2026-12-16)

Right after launching or resuming a FREE worker, start a Monitor on its stream (timeout max, re-arm on expiry
while the worker runs):

`python3 -I ~/.claude/skills/opencode-orchestrator/scripts/watchdog.py <scratch>/<title>.jsonl`

Every 10 min it computes each step's **model time** = step duration minus its tool time (builds and tests
excluded, so a slow `--release` build is never "throttled"). Events:
- `THROTTLED` (last 3 steps ≥ 2 min model time each, the script's setting): look at the worker and compare with
  `model-roster` "Model speed". Really throttled → log the model `limited` with `throttled: ~N min/step`
  and resume/relaunch the job on the next FREE list model (`model-roster`).
- `SILENT` (no event for 30 min inside an open step; may be a very long test run): check the export
  before acting.
- `DONE`: the stream went idle; the launch notification normally arrives first.
Wall-clock slowness alone is not throttling: always look at model time.

## Read what the worker really did

- The `.jsonl` stream can stop early while the session goes on in opencode's background
  service. **The source of truth is the session export:**
  `cd "<dir>" && opencode session export <session-id> > <scratch>/<title>-export.json`
  (to a file first: piping it straight into a JSON parser truncates large sessions)
- The session is finished when its last message has `"type": "idle"`; `info.outcome` says how it
  ended. The worker's final report is the text of the last assistant message.
- Summarise with a short script: per assistant message, tool name + input path/command, and
  every text block. Look at the last ~5 messages first.
- Do not touch the target directory while the worker is running: check the export first.

## Stop a running worker

Killing `opencode run` does not stop a session of the shared service. Stop it through the service:

```bash
opencode api session.active                                      # ids of the sessions running now
opencode api session.interrupt --param sessionID=<session-id>    # stops the agent and the command it is running
```

`{"interrupted":true}` = stopped, `false` = it wasn't running. Resume it as below. Interrupt only sessions you started: the service
also runs the user's own.

A `--standalone` worker isn't in that list: `systemctl --user stop <unit>.scope`. Its conversation is lost, so read its unfinished
edits and start a new worker.

## Resume (answer the worker)

```bash
cd "<dir>" && opencode run --session <session-id> -m <model#variant> --auto --format json "<answer + next step>" \
  < /dev/null > <scratch>/<title>-2.jsonl 2>&1
```

