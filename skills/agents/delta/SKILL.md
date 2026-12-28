---
name: delta
description: Use when working in a repo recorded by Delta (delta.dev, Zed) - any agent, orchestrator or worker. What Delta is (threads, isolated copies, parent/child, Agent Blame) and how to ACT with its CLI - create, mount, merge (both directions), message other threads - plus the exact recipes and known pitfalls. For reading history (search, show, blame) see delta-threads.
---

# Delta (acting with the CLI)

Reading history (`thread search`, `thread show`, `delta blame`) is the `delta-threads` skill. This one is how to
create, mount, merge and message. CLI: `delta` (Linux app: `~/.local/delta.app/bin/delta`; check
`delta --json thread contract`, the `delta` on PATH can be the git-delta pager). Parse `--json` with python3 (`jq`
may be missing).

## 1. The model

- A **thread** = one agent conversation + its own **isolated copy** of the repo's files (worktrees).
- A **child** thread (`thread create --parent P --isolated-worktrees`) gets its own copy forked from its parent.
  Parent and child merge FILES both ways; conversations are never merged.
- **Agent Blame**: every recorded edit is linked line → tool call → conversation, and survives a merge into the
  parent.
- Delta does not replace git: after merging, commit and push as usual.

## 2. Recipes

```bash
# a worker child of thread P
C=$(delta --json thread create --source <producer> --external-id <unique> --parent "$P" \
      --name "<name>" --isolated-worktrees | python3 -c 'import json,sys;print(json.load(sys.stdin)["thread_id"])')
[ -n "$C" ] || echo "no thread id"
delta --json thread mount --owner <name> "$C"   # long-running (background command): keeps the child checkout mounted, prints its path

delta --json thread merge --into "$C" "$P"      # refresh: parent's latest into the child
delta --json thread merge --into "$P" "$C"      # hand-back: child into the parent
delta thread send "$P" "<message>"              # message another thread's agent
delta thread ask "<question>"                   # answer from past threads
delta thread ask --thread "$T" "<question>"     # answer from ONE thread (10-30 s); says so when it isn't in there
pi -p --approve --model <id> "/delta-join $C" "<prompt>" </dev/null   # worker without a terminal; run again = next round
```

**Shared folder**: turn a normal checkout (with a git remote) into the folder several threads work in. Without this, recorded
conversations there are saved but Agent Blame links nothing to them (tested 2026-12-20).
```bash
REF=$(delta --json worktree create --reuse-checkout "<folder>" | python3 -c 'import json,sys;print(json.load(sys.stdin)["reference"])')
delta worktree mount --existing-checkout "$REF" "<folder>"   # long-running: run it as a user service, restarted always
```
Every conversation recorded in it is a thread on the same files. Each thread's children have their own copy and merge back into it.

**What a merge carries** (tested 2026-12-18, throwaway repo, child forked from a parent with no new commits):
the child's git COMMITS (parent HEAD moved to the child's commit; result `"kept_destination_git_state": false`),
its uncommitted edits, and its new untracked files (a new folder only after `delta add`, §3). The parent checkout updates a few seconds AFTER the command
returns: wait ~10 s before reading it.
If the PARENT gained its own commits since the fork (the usual case after a landing), the parent keeps its git
history and the child's commits arrive only as uncommitted file changes (commit messages lost). So in a
worker child, committing gains nothing: workers don't commit.

**Reading a merge result:** `"worktrees"` lists what merged; `"text_conflicts"` lists files now holding conflict
markers (resolve every one). An EMPTY `worktrees` means the setup is wrong (not a parent/child pair made with
`create --parent --isolated-worktrees`, e.g. a forked thread): stop and fix the setup. Delta still prints
`"operation":"merged"`, exit 0, in that case.

## 3. Pitfalls

- A failed `/delta-join` in `pi -p` still exits 0 and runs the prompt in the folder Pi was started in. Start it in an
  empty folder and have the worker check `pwd` first.
- Delta deletes a joined checkout when Pi exits (its files are kept in the thread): write reports to an absolute path
  outside it, and rejoin the thread instead of resuming the Pi session.
- **Undoing a child's merged files in the parent (stash, checkout) can undo them in the child too** (2026-12-23). Save a patch first.
- **A merge can lose an edit without a conflict** (`text_conflicts` empty, 2026-12-23) when both sides changed the file: compare it with `git merge-file`, as
  `delta-orchestrator`'s merge script does.
- `thread ask` answers from a transcript, it doesn't talk to the agent. To question the agent itself, rejoin its thread.
- Merge only works between a thread and its DIRECT parent/child. The parent's conversation may have ended (tested after
  a reboot, 2026-12-19): merge `--into` the old parent.
- **A new folder needs `delta add <folder>`**, run in the mounted checkout: Delta leaves it out until Git or Delta tracks a
  file in it, so build output isn't copied. Files created in it later sync by themselves; every new subfolder needs its
  own. It is not `git add`: Git's index stays untouched.
- `thread fork --subthread` forks a CONVERSATION (copies the transcript): never use it for workers.
- Standalone `delta worktree create` copies can't merge into each other.
- Delta refuses to mount inside another mount.
- Delta checkouts skip git clean/smudge filters → anything a filter rewrites must be committed in final form.
- `.agents/linked` (committed; lists gitignored files such as `Cargo.lock`): Delta symlinks them into worker copies by
  itself. It is ONE shared file: a job that changes dependencies changes it for every worker, so run it alone.
- `.agents/prepare` (committed script, tested 2026-12-19) runs when a worker copy opens, before the agent. It may only
  write INSIDE the copy: writing elsewhere hangs the mount (no app window to grant permission), writing git hooks fails.
  It never runs for a shared folder (`worktree mount`). Keep it fast; not for hooks or dependencies.
- A fresh copy has no git hooks. Where commits or pushes happen, run the repo's hook setup once (`just setup`).
- Mounted checkouts of one repo all share the folder name (e.g. `.../worktrees/<id>/<repo>`): give each its
  own build dir explicitly, or builds collide.
- Pi custom models need real `contextWindow`/output limits in `~/.pi/agent/models.json` (verify with
  `pi --list-models <id>`); a missing one made Pi compact at 128k and crash.
