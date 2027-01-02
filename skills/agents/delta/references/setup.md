# Setting up a repo for Delta (once)

**Shared folder**: turn a normal checkout (with a git remote) into the folder several threads work in. Without this, recorded
conversations there are saved but Agent Blame links nothing to them (tested 2026-12-20).
```bash
REF=$(delta --json worktree create --reuse-checkout "<folder>" | python3 -c 'import json,sys;print(json.load(sys.stdin)["reference"])')
delta worktree mount --existing-checkout "$REF" "<folder>"   # long-running: run it as a user service, restarted always
```
Every conversation recorded in it is a thread on the same files. Each thread's children have their own copy and land in it.

## What a worker copy gets

- Delta checkouts skip git clean/smudge filters → anything a filter rewrites must be committed in final form.
- `.agents/linked` (committed; lists gitignored files such as `Cargo.lock`): Delta symlinks them into worker copies by
  itself. It is ONE shared file: a job that changes dependencies changes it for every worker, so run it alone.
- `.agents/prepare` (committed script, tested 2026-12-19) runs when a worker copy opens, before the agent. It may only
  write INSIDE the copy: writing elsewhere hangs the mount (no app window to grant permission), writing git hooks fails.
  It never runs for a shared folder (`worktree mount`). Keep it fast; not for hooks or dependencies.
- A worker copy has no git hooks, and loses installed ones when it is mounted again (tested 2026-12-28; commits and files stay). A worker installs the commit hooks only (prek: `prek install -t pre-commit -t commit-msg`): a pre-push hook would run at every
  landing. The shared folder and the push clone get all of them (the repo's hook setup, `just setup`).
- Pi custom models need real `contextWindow`/output limits in `~/.pi/agent/models.json` (verify with
  `pi --list-models <id>`); a missing one made Pi compact at 128k and crash.

## Finish the setup

- **Service**: one user service per shared folder runs the mount command above and restarts always. Copy an existing `delta-shared-*.service`
  (`~/.config/systemd/user/`), and change the reference and the folder.
- **Repo skills**: `land` and `delta-repo-notes`. Use those of a repo that is already set up as the example, and write this repo's own branch, commands and folders.
- **Push clone**: a second clone that only pushes, with all hooks.
- **Check**: one small job from start to landing, then `delta blame` on a line it changed names its conversation.
