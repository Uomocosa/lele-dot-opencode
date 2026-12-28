#!/usr/bin/env bash
# run-claude.sh <model> ["/delta-join <thread>"] <prompt>: one round of a Claude Code worker. The justfile's _start calls it.
# Claude Code can't join a Delta thread without a terminal, so this mounts the thread's copy and starts Claude inside it.
# SESSION = the file that keeps the conversation's id: when it exists, the round continues that conversation.
set -euo pipefail
model=$1; shift
if [[ $1 == "/delta-join "* ]]; then
  thread=${1#/delta-join }; shift
  log=$(mktemp)
  delta --json thread mount --owner "claude-$$" "$thread" >"$log" </dev/null &
  mount=$!
  trap 'sleep 10; kill "$mount" 2>/dev/null || true; rm -f "$log"' EXIT # the last edits sync first
  for _ in $(seq 60); do grep -q '"directory"' "$log" && break; sleep 1; done
  cd "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["worktrees"][0]["directory"])' "$log")"
fi
if [ -s "$SESSION" ]; then
  conversation=(--resume "$(cat "$SESSION")")
else
  id=$(cat /proc/sys/kernel/random/uuid); conversation=(--session-id "$id"); echo "$id" >"$SESSION"
fi
claude -p --model "$model" --effort low --permission-mode auto "${conversation[@]}" "$*" </dev/null
