# Setting up a repo for Delta (once)

**Shared folder**: turn a normal checkout (with a git remote) into the folder several threads work in. Without this, recorded
conversations there are saved but Agent Blame links nothing to them (tested 2026-12-20).
```bash
REF=$(delta --json worktree create --reuse-checkout "<folder>" | python3 -c 'import json,sys;print(json.load(sys.stdin)["reference"])')
delta worktree mount --existing-checkout "$REF" "<folder>"   # long-running: run it as a user service, restarted always
```
Every conversation recorded in it is a thread on the same files. Each thread's children have their own copy and merge back into it.

## What a worker copy gets

- Delta checkouts skip git clean/smudge filters → anything a filter rewrites must be committed in final form.
- `.agents/linked` (committed; lists gitignored files such as `Cargo.lock`): Delta symlinks them into worker copies by
  itself. It is ONE shared file: a job that changes dependencies changes it for every worker, so run it alone.
- `.agents/prepare` (committed script, tested 2026-12-19) runs when a worker copy opens, before the agent. It may only
  write INSIDE the copy: writing elsewhere hangs the mount (no app window to grant permission), writing git hooks fails.
  It never runs for a shared folder (`worktree mount`). Keep it fast; not for hooks or dependencies.
- A fresh copy has no git hooks. Where commits or pushes happen, run the repo's hook setup once (`just setup`).
- Pi custom models need real `contextWindow`/output limits in `~/.pi/agent/models.json` (verify with
  `pi --list-models <id>`); a missing one made Pi compact at 128k and crash.
