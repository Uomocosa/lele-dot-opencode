#!/usr/bin/env python3
"""Watch an `opencode run --format json` stream for a throttled or silent FREE model.

Usage: watchdog.py <worker.jsonl> [--every 600] [--slow 120] [--steps 3] [--silent 1800]

Model time of a step = step duration minus the time its tool calls (shell, builds, tests) took,
so long builds never count as throttling. Prints one line per alert (Monitor events) and exits
when the stream shows the run finished (a final step_finish with no new events for --every).
"""
import argparse
import json
import os
import sys
import time


def read_steps(path):
    steps, current, last_event_ms, last_kind = [], None, 0, None
    with open(path, encoding="utf-8", errors="replace") as stream:
        for line in stream:
            try:
                event = json.loads(line)
            except ValueError:
                continue
            stamp = event.get("timestamp")
            if isinstance(stamp, (int, float)):
                last_event_ms = max(last_event_ms, stamp)
            kind = event.get("type")
            last_kind = kind
            if kind == "step_start":
                current = {"start": stamp, "tools": 0.0}
            elif kind == "tool_use" and current is not None:
                times = event.get("part", {}).get("state", {}).get("time", {})
                if times.get("start") and times.get("end"):
                    current["tools"] += (times["end"] - times["start"]) / 1000
            elif kind == "step_finish" and current is not None and current["start"]:
                total = (stamp - current["start"]) / 1000
                steps.append(max(0.0, total - current["tools"]))
                current = None
    # A finished run ends with its final text and no step_finish.
    open_step = current is not None and last_kind != "text"
    return steps, last_event_ms, open_step


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("path")
    parser.add_argument("--every", type=int, default=600)
    parser.add_argument("--slow", type=int, default=120)
    parser.add_argument("--steps", type=int, default=3)
    parser.add_argument("--silent", type=int, default=1800)
    args = parser.parse_args()
    alerted_at = 0
    while True:
        time.sleep(args.every)
        try:
            steps, last_ms, open_step = read_steps(args.path)
        except OSError as error:
            print(f"watchdog: cannot read {args.path}: {error}", flush=True)
            return 1
        recent = steps[-args.steps:]
        if len(recent) == args.steps and min(recent) >= args.slow and len(steps) != alerted_at:
            alerted_at = len(steps)
            pretty = ", ".join(f"{value / 60:.1f}" for value in recent)
            print(f"THROTTLED: last {args.steps} steps model time {pretty} min", flush=True)
        idle = time.time() - os.path.getmtime(args.path)
        if open_step and idle >= args.silent:
            print(f"SILENT: no event for {idle / 60:.0f} min inside an open step", flush=True)
        if not open_step and idle >= args.every:
            print("DONE: stream idle with no open step", flush=True)
            return 0


if __name__ == "__main__":
    sys.exit(main())
