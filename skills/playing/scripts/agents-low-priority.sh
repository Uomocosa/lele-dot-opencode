#!/usr/bin/env bash
# Put opencode's background service (where every worker build runs) at the lowest priority so
# games/Discord keep their resources: nice 19, idle IO, and a user scope with MemoryHigh=5G,
# CPUWeight=1, IOWeight=1. Idempotent; run once per boot after the first `opencode run`.
set -u
# Usage: agents-low-priority.sh [MEM]  (MEM = MemoryHigh, default 3G; e.g. 6G when not gaming)
MEM=${1:-3G}
# Delta workers run in agents.slice; set first, because the script stops below when opencode isn't running.
systemctl --user set-property --runtime agents.slice MemoryHigh="$MEM" CPUWeight=1 IOWeight=1
P=$(pgrep -f "opencode serve --service" | head -1) || { echo "opencode service not running"; exit 0; }
renice -n 19 -p "$P" >/dev/null; ionice -c3 -p "$P"
if ! grep -q agents.scope "/proc/$P/cgroup"; then
  systemctl --user stop agents.scope 2>/dev/null
  busctl --user call org.freedesktop.systemd1 /org/freedesktop/systemd1 \
    org.freedesktop.systemd1.Manager StartTransientUnit 'ssa(sv)a(sa(sv))' agents.scope fail 4 \
    PIDs au 1 "$P" MemoryHigh t 3221225472 CPUWeight t 1 IOWeight t 1 0 >/dev/null
fi
systemctl --user set-property --runtime agents.scope MemoryHigh="$MEM"
echo "opencode service $P: nice $(ps -o ni= -p "$P"), $(cat /proc/"$P"/cgroup)"
