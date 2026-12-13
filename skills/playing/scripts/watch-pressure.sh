#!/usr/bin/env bash
# Log memory pressure / swap / top RSS every 30 s to $1; exit (and print an alert) when PSI avg10 > ${2:-30}.
L=${1:?log path}; T=${2:-30}
while true; do
  p=$(awk -F'[= ]' 'NR==1{print $3}' /proc/pressure/memory); s=$(free -m | awk '/Swap/{print $3}')
  top=$(ps -eo rss=,ni=,comm= --sort=-rss | head -4 | awk '{printf "%s(%dMB,ni%s) ", $3, $1/1024, $2}')
  echo "$(date +%T) psi=$p swapMB=$s $top" >> "$L"
  awk -v p="$p" -v t="$T" 'BEGIN{exit !(p>t)}' && { echo "ALERT $(date +%T) memory pressure avg10=$p"; tail -3 "$L"; ps -eo pcpu,rss,ni,comm --sort=-rss | head -8; exit 0; }
  sleep 30
done
