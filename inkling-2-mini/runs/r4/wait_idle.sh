#!/usr/bin/env bash
# Wait (outside the GPU lock) until the CPU has been >= 90% idle for 3 checks in a row, max $1 s (default 5400).
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
end=$(( $(date +%s) + ${1:-5400} )); ok=0
while [ "$(date +%s)" -lt "$end" ]; do
  i=$(idle); if [ "$i" -ge 90 ]; then ok=$((ok+1)); else ok=0; fi
  [ $ok -ge 3 ] && { echo "idle ${i}% at $(date +%T)"; exit 0; }
  sleep 20
done
echo "host not idle after ${1:-5400}s (last ${i}%)"; exit 1
