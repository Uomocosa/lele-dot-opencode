---
name: playing
description: Use when the user says /playing, "I'm playing", "gaming", or "stopped playing" / "/playing stop". Switches agent work between gaming mode (games and Discord keep their RAM/CPU; no pushes, no full test runs) and normal mode. Works with any project.
---

# playing — share the machine with a game

Agent builds (cargo, rustc, rust-lld) can use several GB of RAM and swap a game out. This skill
switches between two modes. Workers do not need to be told: CPU and disk priority are relative
(nice 19, CPUWeight 1, idle IO) and adapt by themselves; only the memory cap changes.

Scripts (in this skill's `scripts/`):
- `agents-low-priority.sh [MEM]`: opencode's background service (where every worker build runs) gets
  nice 19 + idle IO and is placed in the user scope `agents.scope` (CPUWeight 1, IOWeight 1, MemoryHigh MEM).
  Also sets MEM on `agents.slice`, where Delta workers run. Idempotent. MEM defaults to 3G.
- `watch-pressure.sh <log> [threshold]`: logs memory pressure every 30 s; exits with an ALERT above the
  threshold (default 30).

## `/playing` (or "I'm playing")

1. `~/.config/opencode/skills/playing/scripts/agents-low-priority.sh 3G`
2. Start `watch-pressure.sh <shared work dir>/resources.log 30` as a background run; on ALERT, name the
   process using the memory and, if it is an agent build outside `agents.scope`, tell the user the exact
   command to stop it (killing processes needs their OK).
3. Until "stopped playing":
   - no pushes, no `just test-all` / full e2e runs; commits are fine;
   - every own build/test runs as `systemd-run --user --scope --quiet -p MemoryHigh=3G -p CPUWeight=1 -p IOWeight=1 nice -n 19 <cmd>`;
   - launch workers with `nice -n 19 ionice -c3`; iterate with package-scoped test runs (`just tp`);
   - do NOT freeze or pause workers (user decision 2026-12-06).
4. Reply with one line: mode, current memory pressure (`head -1 /proc/pressure/memory`), swap use.

## `/playing stop` (or "stopped playing")

1. `~/.config/opencode/skills/playing/scripts/agents-low-priority.sh 6G`
2. Stop the pressure watcher if it runs.
3. Pushes and full runs are allowed again: do what was held back (e.g. a pending milestone push).
4. Reply with one line: mode, memory pressure, what was held back and is now running.

## If the machine lags while playing

Check `/proc/pressure/memory`, `free -m`, and the biggest RSS / swap users (`VmSwap` in `/proc/*/status`).
Usual causes: a workspace-wide test filter re-linking every test binary (use `just tp`), or an agent
build started before `agents.scope` existed (outside the cap). zram is installed (`zramswap`, priority
above the disk swap file).
