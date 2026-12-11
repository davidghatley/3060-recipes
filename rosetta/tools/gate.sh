#!/usr/bin/env bash
# Test command for ../scripts/with_server.sh (reads PORT and LABEL). One mode per server start.
#   speed     : 2 cold 8k prompts (prefill, TTFT) + 6 capped coding answers at empty context (decode)
#   deep      : 6 capped coding answers after 32k of context + needles in a ~32k and a ~62k prompt (50% / 95% of 64k)
#   needles   : the two needle prompts only
#   code      : scripts/codeeval.py (8 short coding tasks; a general-ability check, not the model's own task)
#   smoke     : one chat answer, reasoning and a tool call (../inkling-2-mini/tools/smoke.py)
#   decompile : tools/decompile.py gen. DEC_N functions (default 32) of DEC_SET at DEC_EFFORT (default 0.35) -> runs/decompile/$LABEL.gen.jsonl
#               score it afterwards, off the GPU:  tools/decompile.py score ...
# Speed and needles use ../inkling-2-mini/tools/srvtest.py unchanged, so numbers compare with the base recipe's.
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mode=${1:?mode}; url=http://127.0.0.1:$PORT
ROSETTA_SRC=${ROSETTA_SRC:-/mnt/scratch/src/rosetta-97eb35a}
DEC_SET=${DEC_SET:-/mnt/scratch/src/rosetta-datasets-e179131f/eval_humaneval_track_b.jsonl}
VERIFIER_PY=${VERIFIER_PY:-/mnt/scratch/envs/rosetta-verifier/bin/python}
host() { printf '{"label": "%s", "case": "host-%s", "t": %s, "loadavg": "%s", "compilers": %d}\n' "$LABEL" "$1" "$(date +%s)" \
  "$(cut -d' ' -f1-3 /proc/loadavg)" "$(ps -eo comm= | grep -cE '^(cicc|ptxas|cc1plus|nvcc|ninja)$' || true)" | tee -a "$R/runs/ledger.jsonl"; }
host start
srv() { python3 -I "$R/../inkling-2-mini/tools/srvtest.py" --url "$url" --label "$LABEL" --ledger "$R/runs/ledger.jsonl" "$@"; }
case "$mode" in
  speed) srv --pp 8000 --depths 0 --reps "${REPS:-6}" ;;
  deep) srv --pp "" --depths 32000 --reps "${REPS:-6}" --needles "${NEEDLES:-32000,62000}" ;;
  needles) srv --pp "" --depths "" --needles "${NEEDLES:-32000,62000}" ;;
  code) python3 -I "$R/../scripts/codeeval.py" --url "$url" --out "$R/runs" --label "$LABEL" ;;
  smoke) python3 -I "$R/../inkling-2-mini/tools/smoke.py" --url "$url" > "$R/runs/smoke-$LABEL.json"; cat "$R/runs/smoke-$LABEL.json" ;;
  decompile) "$VERIFIER_PY" "$R/tools/decompile.py" gen --src "$ROSETTA_SRC" --dataset "$DEC_SET" --n "${DEC_N:-32}" --offset "${DEC_OFFSET:-0}" \
      --effort "${DEC_EFFORT:-0.35}" --max-tokens "${DEC_MAX:-10240}" --max-new "${DEC_NEW:-0}" --parallel "${DEC_PAR:-1}" --port "$PORT" --out "$R/runs/decompile/$LABEL.gen.jsonl" | tee -a "$R/runs/decompile/$LABEL.gen.log" ;;
  *) echo "mode: speed|deep|needles|code|smoke|decompile" >&2; exit 2 ;;
esac
host end
# cgroup peak of our llama-server (the one listening on $PORT; gpu_run's memcap scope, page cache included) and VRAM
pid=$(ss -ltnpH "sport = :$PORT" 2>/dev/null | grep -o 'pid=[0-9]*' | head -1 | cut -d= -f2)
if [ -n "$pid" ]; then
  cg=$(cut -d: -f3 "/proc/$pid/cgroup"); f=/sys/fs/cgroup$cg/memory.peak
  peak=$(cat "$f" 2>/dev/null || echo 0); rss=$(awk '/VmHWM/{print $2}' "/proc/$pid/status")
  vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits)
  own=$(nvidia-smi --query-compute-apps=pid,used_memory --format=csv,noheader,nounits | awk -F', ' -v p="$pid" '$1==p{print $2}')
  printf '{"label": "%s", "case": "mem-%s", "t": %s, "cgroup_peak_mib": %d, "rss_hwm_mib": %d, "vram_mib": %s, "server_vram_mib": %s}\n' \
    "$LABEL" "$mode" "$(date +%s)" $((peak/1048576)) $((rss/1024)) "$vram" "${own:-null}" | tee -a "$R/runs/ledger.jsonl"
fi
