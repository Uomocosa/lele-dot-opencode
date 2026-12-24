#!/usr/bin/env python3
"""Rename the Delta thread of the Claude Code conversation that runs this (Remote Control sends Delta no title).

Sent as a separate producer, so the Claude plugin's own record sequence is never touched."""
import json, os, subprocess, sys, time

if len(sys.argv) != 2:
    sys.exit('usage: title.py "<epic>"  (run it from the conversation to rename)')
text = sys.argv[1][:200]
sid = os.environ.get("CLAUDE_CODE_SESSION_ID") or sys.exit("no CLAUDE_CODE_SESSION_ID: not inside a Claude Code conversation")


def delta(*args, stdin=None):
    return subprocess.run(["delta", "--json", "thread", *args], input=stdin, capture_output=True, text=True)


tid = next((t["id"] for t in json.loads(delta("list").stdout) if t.get("external_id") == sid), None)
if not tid:
    sys.exit(f"no Delta thread recorded for conversation {sid} yet (send one message first)")
rec = {"schemaVersion": 1, "sequence": 1, "update": {"sessionUpdate": "session_info_update", "title": text}}
out = delta("append", "--source", "orchestrator-title", "--external-id", f"title-{sid}-{int(time.time())}",
            "--producer-name", "orchestrator", tid, stdin=json.dumps(rec) + "\n")
ok = '"disposition":"recorded"' in out.stdout
print(f"{'titled' if ok else 'FAILED'}: {text!r}", file=sys.stderr)
print(tid)
sys.exit(0 if ok else out.stderr or 1)
