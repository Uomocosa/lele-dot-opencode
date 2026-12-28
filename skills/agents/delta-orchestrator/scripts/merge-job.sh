#!/usr/bin/env bash
# merge-job.sh <work dir> <job>: bring a finished job up to date, compile it, merge it into this shared folder and commit it.
# Run it from the shared folder. The last line is the result: MERGED, CONFLICT, LOST, SLOWER, or why it stopped.
#
# Needs in <work dir>: parent.id, child-<job>.id (thread ids), msg-<job>.txt (commit message), report-<job>.md (with the test runner's
# summary line, or "Suite: with the milestone" when the tests run later, or "Suite: not needed" when no source file changed; and a "New folders: ..." line) and merge.env:
#   CHECK='<command that compiles everything>'   PROTECTED='<files no job may change>'   SOURCES='<regex of source files>'
#   BUILD_DIR='<build folder prefix; the job name is added>'   FORMAT='<command that formats the code>' (optional)
# suite-time.txt holds the suite's last accepted test time in seconds; it is updated after each merge.
set -uo pipefail
D=$(realpath "$1") job=$2
SHARED=$(git rev-parse --show-toplevel) || exit 1
if [ "${LOCKED:-}" != 1 ]; then
  LOCKED=1 exec flock -o "$(git rev-parse --absolute-git-dir)/orchestrator.lock" "$0" "$D" "$job"
fi
cd "$SHARED" || exit 1
for f in parent.id "child-$job.id" "msg-$job.txt" "report-$job.md" merge.env; do
  [ -s "$D/$f" ] || { echo "STOPPED: no $f"; exit 1; }
done
. "$D/merge.env"
P=$(cat "$D/parent.id") C=$(cat "$D/child-$job.id")
[ -z "$(git status --porcelain)" ] || { echo "STOPPED: the shared folder isn't clean"; exit 1; }

delta_merge() { # <into> <from> <result file>: prints the number of conflicted files
  timeout 400 delta --json thread merge --into "$1" "$2" 2>/dev/null >"$3" || return 1
  python3 -c 'import json,sys
w=json.load(open(sys.argv[1]))["worktrees"]
print(sum(len(x["text_conflicts"]) for x in w)) if w else sys.exit(1)' "$3"
}

grep -qE '^[-* ]*New folders:' "$D/report-$job.md" ||
  { echo "STOPPED: the report doesn't name its new folders ('New folders: ...', each with delta add, or 'none')"; exit 1; }

# 1. The suite's time, from the job's own run
# (the summary line with the most tests: the others are filtered runs)
took=$(sed -nE 's/.*Summary \[ *([0-9.]+)s\] *([0-9]+).*/\2 \1/p' "$D/report-$job.md" | sort -s -n -k1,1 | tail -1 | cut -d' ' -f2)
no_suite=$(grep -cE '^[-*` ]*Suite: (not needed|with the milestone)' "$D/report-$job.md")
later=$(grep -cE '^[-*` ]*Suite: with the milestone' "$D/report-$job.md")
[ "$no_suite" = 0 ] || took= # a summary line in such a report is a filtered run
[ -n "$took" ] || [ "$no_suite" -gt 0 ] || { echo "STOPPED: the report has no suite summary line"; exit 1; }
if [ -n "$took" ] && [ -s "$D/suite-time.txt" ] && [ "${SLOWER_OK:-}" != 1 ]; then
  awk -v a="$took" -v b="$(cat "$D/suite-time.txt")" 'BEGIN{exit !(a > 1.5*b)}' &&
    { echo "SLOWER: the suite took $took s, before $(cat "$D/suite-time.txt") s (SLOWER_OK=1 merges anyway)"; exit 5; }
fi

# 2. Mount the child and keep a copy of the job's edits
log="$D/merge-mount-$job.log"; rm -f "$log"
setsid delta --json thread mount --owner "merge-$job" "$C" >"$log" 2>/dev/null </dev/null &
mount=$!
keep=$(mktemp -d)
trap 'kill "$mount" 2>/dev/null; rm -rf "$keep"' EXIT
for _ in $(seq 180); do grep -q '"directory"' "$log" 2>/dev/null && break; sleep 1; done
K=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["worktrees"][0]["directory"])' "$log") || { echo "STOPPED: no mount"; exit 1; }
list() { git -C "$1" -c core.quotepath=off status --porcelain -uall --no-renames; }
edited() { git -C "$K" -c core.quotepath=off diff --name-only --no-renames --diff-filter=M HEAD; }
seen=-; for _ in $(seq 20); do now=$(list "$K"); [ -n "$now" ] && [ "$now" = "$seen" ] && break; seen=$now; sleep 2; done
old=$(git -C "$K" rev-parse HEAD)
edited >"$keep/edited"
while read -r f; do mkdir -p "$keep/mine/$(dirname "$f")"; cp "$K/$f" "$keep/mine/$f"; done <"$keep/edited"

# 3. Parent into child, then format and compile the combined files there
n=$(delta_merge "$C" "$P" "$D/merge-into-$job.json") || { echo "STOPPED: merging into the child failed"; exit 1; }
[ "$n" = 0 ] || { echo "CONFLICT: $n file(s), see merge-into-$job.json"; exit 2; }
for _ in $(seq 20); do [ "$(git -C "$K" rev-parse HEAD)" = "$(git rev-parse HEAD)" ] && [ -n "$(list "$K")" ] && break; sleep 2; done
[ "$(git -C "$K" rev-parse HEAD)" = "$(git rev-parse HEAD)" ] || { echo "STOPPED: the child isn't at the shared folder's commit"; exit 1; }
# Delta can lose an edit without reporting a conflict (2026-12-23): compare with git's own merge of the same three versions
lost() {
  while read -r f; do
    git show "$old:$f" >"$keep/base" 2>/dev/null && git show "HEAD:$f" >"$keep/theirs" 2>/dev/null || continue
    git merge-file -p "$keep/mine/$f" "$keep/base" "$keep/theirs" >"$keep/want" 2>/dev/null || { echo "$f (git sees a conflict: compare by hand)" >>"$keep/unsure"; continue; }
    cmp -s "$keep/want" "$K/$f" || { mkdir -p "$D/want-$job/$(dirname "$f")"; cp "$keep/want" "$D/want-$job/$f"; echo "$f"; }
  done <"$keep/edited"
  edited | grep -Fxv -f "$keep/edited" | sed 's/$/ (not edited by the job, but differs from the commit)/'
}
for _ in $(seq 15); do rm -rf "$D/want-$job"; : >"$keep/unsure"; bad=$(lost); [ -z "$bad" ] && break; sleep 2; done
cat "$keep/unsure"
[ -z "$bad" ] || { echo "$bad"; echo "LOST: Delta's refresh changed the files above without a conflict; what they should hold is in want-$job/"; exit 6; }
files=$(list "$K" | cut -c4-)
[ -n "$files" ] || { echo "STOPPED: the child has no changes"; exit 1; }
[ -z "$(git -C "$K" diff --stat HEAD -- $PROTECTED)" ] || { echo "STOPPED: the job changes a protected file"; exit 1; }
(cd "$K" && echo "$files" | tr '\n' '\0' | xargs -0 grep -lE '^(<<<<<<<|>>>>>>>)' 2>/dev/null) && { echo "CONFLICT: markers left in the child"; exit 2; }
if echo "$files" | grep -qE "$SOURCES"; then
  [ -n "$took" ] || [ "$later" -gt 0 ] || { echo "STOPPED: source files changed, but the report has no suite run"; exit 1; }
  if [ -n "${FORMAT:-}" ]; then # two jobs adding to one sorted list merge cleanly, but unformatted
    (cd "$K" && bash -c "$FORMAT") >"$D/merge-format-$job.log" 2>&1 || { echo "STOPPED: formatting failed, see merge-format-$job.log"; exit 1; }
    files=$(list "$K" | cut -c4-)
  fi
  (cd "$K" && CARGO_TARGET_DIR="$BUILD_DIR$job" nice -n 19 bash -c "$CHECK") >"$D/merge-check-$job.log" 2>&1 ||
    { echo "STOPPED: doesn't compile with the jobs merged before it, see merge-check-$job.log"; exit 1; }
fi

# 4. Child into the shared folder, then the same files with the same content
n=$(delta_merge "$P" "$C" "$D/merge-$job.json") || { echo "STOPPED: merging into the shared folder failed"; exit 1; }
[ "$n" = 0 ] || { echo "STOPPED: conflicts in the shared folder, see merge-$job.json"; exit 3; }
same() {
  [ "$(list . | sort)" = "$(list "$K" | sort)" ] || return 1
  while read -r f; do [ ! -e "$f" ] && [ ! -e "$K/$f" ] || cmp -s "$f" "$K/$f" || return 1; done <<<"$files"
}
for _ in $(seq 30); do same && break; sleep 2; done
same || { echo "STOPPED: the shared folder differs from the child, nothing committed"; exit 3; }

# 5. Commit, with the hooks
unset CARGO_TARGET_DIR
git add -A && nice -n 19 git commit -q -F "$D/msg-$job.txt" 2>&1 | tail -20
[ -z "$(git status --porcelain)" ] || { echo "STOPPED: the commit failed, the files are staged in the shared folder"; exit 4; }
[ -z "$took" ] || echo "$took" >"$D/suite-time.txt"
git show --stat --format='%h %s' HEAD | tail -45
echo "MERGED $job $(git rev-parse --short HEAD)"
