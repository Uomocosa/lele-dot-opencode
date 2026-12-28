---
name: opencode-git-workflow
description: Use for git commands, commit messages, branch management, rebasing, merging, conflict resolution, stashing, and reverting. When you may commit, commit conventions, and dangerous-command safeguards.
---

# Git workflow

- **Commit, push, merge, rebase or amend only when told to**: by the user, by the brief you work from, or by a skill you were told to
  follow. A brief that says "commit" is the command; "leave it uncommitted" or no word about it means don't. When in doubt, ask.
- **Never create a branch unless the user asks for one.** Approval to commit is not approval to branch.
- **Messages**: conventional commits, `<type>(<scope>): <imperative, lowercase, no period>`; types `feat`, `fix`, `docs`, `refactor`,
  `test`, `chore`, `perf`, `style`; breaking changes get `!`. The body says why. No AI attribution lines.
- **One logical change per commit**, which passes the checks. Don't mix refactor with feature, or renames with logic.
- **Never rewrite commits that others have** (rebase, amend, reset). `git push --force-with-lease`, never `--force`, and only on your
  own branch. A published commit is undone with `git revert`.
- **Conflicts**: keep both sides' intent, remove every marker, run the checks, then `git rebase --continue` (stuck: `--abort`).
- **Look before you discard**: `git status` and `git diff` before `reset --hard`, `clean -fd`, `checkout -- <file>` or dropping a
  stash. Work you didn't write is never discarded.
- **A failing hook**: stop, read its output, fix the cause. Never `--no-verify`.
