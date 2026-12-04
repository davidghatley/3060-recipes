#!/usr/bin/env bash
# budget.sh: what this machine can give a model server right now, and whether a recipe's needs fit.
#   budget.sh                          print the budget
#   budget.sh --vram MiB --ram MiB     compare with a recipe's measured peaks (exit 1 if either does not fit)
# VRAM "free" is what the card reports now; RAM "available" is MemAvailable (page cache that can be dropped counts).
set -euo pipefail
need_v=0; need_r=0
while [ $# -gt 0 ]; do case $1 in --vram) need_v=$2; shift 2;; --ram) need_r=$2; shift 2;; *) echo "usage: budget.sh [--vram MiB] [--ram MiB]" >&2; exit 2;; esac; done
if command -v nvidia-smi >/dev/null; then
  IFS=', ' read -r v_total v_used < <(nvidia-smi --query-gpu=memory.total,memory.used --format=csv,noheader,nounits | head -1)
  v_free=$((v_total - v_used))
  echo "VRAM   total ${v_total} MiB   held now ${v_used} MiB   free ${v_free} MiB"
  nvidia-smi --query-compute-apps=used_memory,name --format=csv,noheader,nounits 2>/dev/null |
    awk -F', ' '{n=$2; sub(/ .*/,"",n); sub(/.*\//,"",n); printf "         %6d MiB  %s\n", $1, n}' | sort -rn | head -8
else echo "VRAM   nvidia-smi not found"; v_free=0; fi
r_total=$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo); r_avail=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)
swap=$(awk '/SwapTotal/{print int($2/1024)}' /proc/meminfo)
echo "RAM    total ${r_total} MiB   available ${r_avail} MiB   swap ${swap} MiB"
cg=/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)/memory.max
[ -r "$cg" ] && [ "$(cat "$cg")" != max ] && echo "       this shell is inside a memory cap of $(( $(cat "$cg") / 1048576 )) MiB (page cache counts against it)"
rc=0
if [ "$need_v" -gt 0 ]; then
  if [ "$need_v" -le "$v_free" ]; then echo "VRAM   need ${need_v} MiB: fits, $((v_free - need_v)) MiB spare"
  else echo "VRAM   need ${need_v} MiB: SHORT by $((need_v - v_free)) MiB"; rc=1; fi
fi
if [ "$need_r" -gt 0 ]; then
  if [ "$need_r" -le "$r_avail" ]; then echo "RAM    need ${need_r} MiB: fits, $((r_avail - need_r)) MiB spare"
  else echo "RAM    need ${need_r} MiB: SHORT by $((need_r - r_avail)) MiB"; rc=1; fi
fi
exit $rc
