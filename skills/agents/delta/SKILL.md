---
name: delta
description: Use when working in a repo recorded by Delta (delta.dev, Zed) - any agent, orchestrator or worker. What Delta is (threads, isolated copies, parent/child, Agent Blame) and how to ACT with its CLI - create, mount, land work with git, merge, message other threads - plus the exact recipes and known pitfalls. For reading history (search, show, blame) see delta-threads.
---

# Delta (acting with the CLI)

Reading history (`thread search`, `thread show`, `delta blame`) is the `delta-threads` skill. This one is how to
create, mount, land, merge and message. **Before you build a workaround, look in the vendor's docs**: `https://delta.dev/docs/llms.txt`. CLI: `delta` (Linux app: `~/.local/delta.app/bin/delta`; check
`delta --json thread contract`, the `delta` on PATH can be the git-delta pager). Parse `--json` with python3 (`jq`
may be missing).

## 1. The model

- A **thread** = one agent conversation + its own **isolated copy** of the repo's files (worktrees).
- A **child** thread (`thread create --parent P --isolated-worktrees`) gets its own copy forked from its parent.
  In its checkout the git remote `local` is the parent's folder: committed work goes both ways with plain git. Conversations are never merged.
- **Agent Blame**: every recorded edit is linked line → tool call → conversation, and survives commits,
  rebases, amends and landing in the parent.

## 2. Recipes

```bash
# a worker child of thread P
C=$(delta --json thread create --source <producer> --external-id <unique> --parent "$P" \
      --name "<name>" --isolated-worktrees | python3 -c 'import json,sys;print(json.load(sys.stdin)["thread_id"])')
[ -n "$C" ] || echo "no thread id"
delta --json thread mount --owner <name> "$C"   # long-running (background command): keeps the child checkout mounted, prints its path

# in the child's checkout, <int> = the parent's branch:
git fetch local && git rebase local/<int>       # refresh: the parent's latest into the child
flock "$(git remote get-url local)/orchestrator.lock" git push local HEAD:<int>   # land: the child's commits into the parent
delta --json thread merge --into "$P" "$C"      # only for UNCOMMITTED changes, child into parent (or the other way round)
delta worktree diff <into> --merge <from>       # preview of a merge and its conflicts, changes nothing (worktree references)
delta thread send "$P" "<message>"              # message another thread's agent
delta thread ask "<question>"                   # answer from past threads
delta thread ask --thread "$T" "<question>"     # answer from ONE thread (10-30 s); says so when it isn't in there
pi -p --approve --model <id> "/delta-join $C" "<prompt>" </dev/null   # worker without a terminal; run again = next round
opencode run --session <id> -m <model> --auto "/delta-join $C <build folder> <prompt>" </dev/null   # the same in opencode: plugin `delta-join`, session made with `opencode api session.create`
```

**Is this folder set up?** `delta --json worktree list` shows it as `mounted`, and the repo has `.agents/skills/land` and `.agents/skills/delta-repo-notes`.
Something missing → tell the user what, and propose `references/setup.md` (once per repo). Set up only after their yes, and never while a worker edits in that folder.

**Landing with git** (tested 2026-12-28): the push updates the parent's clean checkout in place, and git refuses it when another child was faster (fetch,
rebase, push again) or when the parent has unsaved edits. The `flock` is needed: two pushes at the same instant leave half-applied files staged in the
parent, and every later push is refused.

**`thread merge`** carries the child's uncommitted edits and new files. The parent updates a few seconds AFTER the command returns: wait ~10 s before reading it.

**Reading a merge result:** `"worktrees"` lists what merged; `"text_conflicts"` lists files now holding conflict
markers (resolve every one). An EMPTY `worktrees` means the setup is wrong (not a parent/child pair made with
`create --parent --isolated-worktrees`, e.g. a forked thread): stop and fix the setup. Delta still prints
`"operation":"merged"`, exit 0, in that case.

## 3. Pitfalls

- A failed `/delta-join` in `pi -p` still exits 0 and runs the prompt in the folder Pi was started in. Start it in an
  empty folder and have the worker check `pwd` first.
- Delta deletes a joined checkout when Pi exits (its files are kept in the thread): write reports to an absolute path
  outside it, and rejoin the thread instead of resuming the Pi session. In opencode: join again in the same session.
- After a joined checkout is gone, `opencode reload` fails until opencode's service restarts (2.0.22).
- **Undoing a child's merged files in the parent (stash, checkout) can undo them in the child too** (2026-12-23). Save a patch first.
- **A merge can lose an edit without a conflict** (`text_conflicts` empty, 2026-12-23) when both sides changed the file: land commits with
  git instead.
- `thread ask` answers from a transcript, it doesn't talk to the agent. To question the agent itself, rejoin its thread.
- `thread merge` only works between a thread and its DIRECT parent/child. The parent's conversation may have ended (tested after
  a reboot, 2026-12-19): merge `--into` the old parent.
- **A new folder needs `git add` or `delta add <folder>`**, run in the mounted checkout: Delta leaves it out until Git or Delta tracks a
  file in it, so build output isn't copied. Every new subfolder needs its own; `delta add` leaves Git's index
  untouched.
- `thread fork --subthread` forks a CONVERSATION (copies the transcript): never use it for workers.
- Standalone `delta worktree create` copies can't merge into each other.
- Delta refuses to mount inside another mount.
- Mounted checkouts of one repo all share the folder name (e.g. `.../worktrees/<id>/<repo>`): give each its
  own build dir explicitly, or builds collide.
