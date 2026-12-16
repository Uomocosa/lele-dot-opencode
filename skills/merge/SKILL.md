---
name: merge
description: Use when the user invokes /merge (usually at the start of the day) to merge the verdigris branch clones (verdigris-parser, verdigris-ui, verdigris-datalog, verdigris-rule-engine, verdigris-p2p) into main and bring every branch up to date. Shows a daily brief first and waits for the user's "go"; never runs on its own.
---

# /merge — daily verdigris merge

The user typing `/merge` is their explicit command to merge into `main` (repo CLAUDE.md: only the
user merges). Everything else in this file follows from that one command, except step 3, which waits
for their "go".

Root: `/home/uomocosa/Syncthing/[R] Rust` (paths contain spaces and `[ ]`: always double-quote).
Main clone: `verdigris/` on `main`. Branch clones, in **merge order** (least to most coupled):

| Order | Clone dir | Branch |
|---|---|---|
| 1 | `verdigris-parser/` | `verdigris-parser` |
| 2 | `verdigris-ui/` | `verdigris-ui` |
| 3 | `verdigris-datalog/` | `verdigris-datalog` |
| 4 | `verdigris-rule-engine/` | `verdigris-rule-engine` |
| 5 | `verdigris-p2p/` | `verdigris-p2p` |
| 6 | `verdigris-casebook/` | `verdigris-casebook` |

Read the branch table in `verdigris/docs/WORKFLOW.md` first and merge every branch it lists.
This table is only the preferred order; branches not in it go last, in WORKFLOW.md order.

Every shell call starts with
`export PATH="/home/uomocosa/Syncthing/[R] Rust/bin:$HOME/.cargo/bin:$HOME/.local/bin:$HOME/.opencode/bin:$PATH" &&`
and appends `2>&1`. Never pipe `just` into tail/head/grep. Never `--no-verify`, never force-push,
never rebase.

## 1. Pre-flight (read-only)

For `verdigris/` and each branch clone:
- `git -C <dir> status --short` must be empty, and `git -C <dir> branch --show-current` must be the
  expected branch.
- No opencode worker running there: `cd <dir> && opencode session list` → export the newest session
  to a file and check its last message is `"type": "idle"`; also `pgrep -af "[n]extest|[c]argo"` shows
  nothing for that dir.
- `git -C <dir> fetch origin` then the branch must not be behind or diverged from its own origin
  (`git -C <dir> status -sb`). Unpushed local commits → push them first (`git push`), that is allowed.

A clone failing any check is **skipped** today and listed in the brief with the reason. `verdigris/`
failing a check → stop the whole run and report.

## 2. Daily brief (read-only), then STOP and wait for "go"

In `verdigris/`: `git fetch origin`. For each non-skipped branch `B`:
- commits not in main: `git log --oneline origin/main..origin/B`; none → "nothing to merge".
- changed files: `git diff --name-only origin/main...origin/B`.
- new branch notes: `git diff origin/main...origin/B -- docs/branch-notes/` (show the added lines).

Then build the **overlap table**: every file changed by 2+ branches, with the branches. Overlaps are
the likely conflicts and semantic clashes; also flag any branch note under "Heads-up for other branches".

Show one compact report: per branch (commits count, 1-line summary, notes highlights, skipped?),
the overlap table, and the plan ("will merge: parser, datalog; skip: ui (dirty)"). **Stop and wait for
the user's "go".** They may drop branches or reorder.

## 3. Merge (in verdigris/, on main)

`git -C verdigris checkout main && git -C verdigris merge --ff-only origin/main` first. Then for each
approved branch in order: `git -C verdigris merge --no-ff origin/B -m "merge: B into main"`.
A merge commit that brings changed `lele.toml` files into main needs the trailer
`Lele-Config-Request: <the plan or request it implements>` (verdigris's `lele-config-guard`
commit-msg hook rejects it otherwise; seen 2026-12-16 on the datalog merge).
Conflict → `git -C verdigris merge --abort`, stop, show the conflicting files and both sides' commits
touching them, and ask the user. Never resolve on your own.

## 4. Gate once (in verdigris/)

`just fmt`, `just clippy`, `just lint`, `just test` — foreground, max timeout, each once.
Red → find the culprit without resetting anything: re-run only the failing test(s) at each merge commit (`git -C verdigris checkout <merge-commit>` detached, `just t <name>`),
then `git checkout main`. Report the first merge commit where it turns red, and stop **before pushing**.
Leave main un-pushed and tell the user (options: fix on that branch tomorrow, or `git reset --hard
origin/main` in verdigris/ — the reset only with their explicit OK).

## 5. Push main

`git -C verdigris push origin main` (pre-push hooks run; if a hook fails, stop and report).

## 6. Bring every branch up to date (all clones, also those with nothing merged)

For each non-skipped clone: `git -C <dir> fetch origin && git -C <dir> merge --ff-only origin/main`
then `git -C <dir> push origin <branch>`. If ff-only fails (the branch got new commits meanwhile):
`git -C <dir> merge --no-ff origin/main -m "merge: main into <branch>"`, run `just test` there, push if
green, and report it. Conflict → abort, report, leave that clone untouched.

## 7. Archive branch notes

In `verdigris/` on main: move the entries in each `docs/branch-notes/<branch>.md` (keep the file and
its heading) into `docs/branch-notes/archive/<YYYY-MM-DD>.md` (one section per branch), commit
`docs(branch-notes): archive <date>`, push main, then repeat step 6's ff-only update for every clone.
No branch-notes dir yet → skip this step and say so.

## 8. Report

Merged (with merge hashes), skipped (why), gate result, overlap table, notes highlights and any
"Heads-up for other branches", branches that needed a merge commit in step 6, anything left for the user.
