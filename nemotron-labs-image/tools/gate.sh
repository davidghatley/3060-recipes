#!/usr/bin/env bash
# Test command for ../scripts/with_server.sh (reads PORT and LABEL). One mode per server start.
#   speed  : one 400-token warm-up, then 6 capped samples (KEY, default apples@1024x1024, seeds 1-6, NPRED tokens,
#            default 1200 = the top ~18 rows of a 1024x1024 image); median decode tok/s is the hill-climb metric
#   img    : one full image per KEYS entry (default fox@1024x1024) at SEEDS (default 42), saved under runs/images/$LABEL
#   par    : NP (default 2) capped samples at once, aggregate tok/s (needs NL_NP=NP and NL_CONTEXT=NP*6144)
#   load   : nothing (startup + VRAM only)
# Generation numbers are llama-server's own timings (tools/nli.py gen). At the end: server cgroup memory peak (page
# cache included), RSS high-water mark, VRAM, and the server's startup time from its log.
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mode=${1:?mode}
host() { printf '{"label": "%s", "case": "host-%s", "t": %s, "loadavg": "%s", "compilers": %d, "vram_mib": %s}\n' "$LABEL" "$1" "$(date +%s)" \
  "$(cut -d' ' -f1-3 /proc/loadavg)" "$(ps -eo comm= | grep -cE '^(cicc|ptxas|cc1plus|nvcc|ninja)$' || true)" \
  "$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits)" | tee -a "$R/runs/ledger.jsonl"; }
pid=$(ss -ltnpH "sport = :$PORT" 2>/dev/null | grep -o 'pid=[0-9]*' | head -1 | cut -d= -f2)
host start
G=(python3 -I "$R/tools/nli.py" gen --port "$PORT" --label "$LABEL")
case "$mode" in
  speed) "${G[@]}" --key "${KEY:-apples@1024x1024}" --seed 99 --n-predict 400 --label "$LABEL-warm" ${EXTRA:+--extra "$EXTRA"}
         "${G[@]}" --key "${KEY:-apples@1024x1024}" --seed "${SEEDS:-1,2,3,4,5,6}" --n-predict "${NPRED:-1200}" --out "$R/runs/images/$LABEL" ${EXTRA:+--extra "$EXTRA"} ;;
  img)   "${G[@]}" --key "${KEYS:-fox@1024x1024}" --seed "${SEEDS:-42}" --out "$R/runs/images/$LABEL" ${EXTRA:+--extra "$EXTRA"} ;;
  par)   # NP parallel requests (server started with NL_NP=NP): seeds 1..NP at once, capped like speed; aggregate in the ledger
         "${G[@]}" --key "${KEY:-apples@1024x1024}" --seed 99 --n-predict 400 --label "$LABEL-warm"
         np=${NP:-2}; t0=$(date +%s.%N)
         for s in $(seq 1 "$np"); do "${G[@]}" --key "${KEY:-apples@1024x1024}" --seed "$s" --n-predict "${NPRED:-1200}" --out "$R/runs/images/$LABEL" & done; wait
         python3 -I -c 'import json,sys,time; t0=float(sys.argv[1]); n=int(sys.argv[2]); k=int(sys.argv[3]); w=time.time()-t0; print(json.dumps({"label": sys.argv[4], "case": "par-aggregate", "np": n, "tokens": n*k, "wall_s": round(w,2), "aggregate_tps": round(n*k/w,2)}))' "$t0" "$np" "${NPRED:-1200}" "$LABEL" | tee -a "$R/runs/ledger.jsonl" ;;
  load)  : ;;
  *) echo "mode: speed|img|load" >&2; exit 2 ;;
esac
host end
if [ -n "$pid" ]; then
  cg=$(cut -d: -f3 "/proc/$pid/cgroup"); f=/sys/fs/cgroup$cg/memory.peak
  peak=$(cat "$f" 2>/dev/null || echo 0); rss=$(awk '/VmHWM/{print $2}' "/proc/$pid/status")
  vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits)
  pvram=$(nvidia-smi --query-compute-apps=pid,used_memory --format=csv,noheader,nounits | awk -F', ' -v p="$pid" '$1==p{print $2}')
  printf '{"label": "%s", "case": "mem-%s", "t": %s, "cgroup_peak_mib": %d, "rss_hwm_mib": %d, "vram_mib": %s, "server_vram_mib": %s}\n' \
    "$LABEL" "$mode" "$(date +%s)" $((peak/1048576)) $((rss/1024)) "$vram" "${pvram:-null}" | tee -a "$R/runs/ledger.jsonl"
fi
