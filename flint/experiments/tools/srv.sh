#!/usr/bin/env bash
# Start flint/serve.sh (unchanged) with env overrides + extra args, wait for health, run tests, stop cleanly.
#   [FLINT_CONTEXT=.. FLINT_CPU_MOE=.. FLINT_MODEL=..] TESTS="pre-probes|servertest-args|post-probes" [EXTRA='cmd "$1"'] tools/srv.sh <label> [-- extra llama-server args]
# servertest results -> runs/server-ledger.jsonl, probe results -> runs/exp5-ledger.jsonl, log -> runs/server-<label>.log
set -euo pipefail
HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd); FLINT=$(dirname "$HERE")
label=${1:?label}; shift; [ "${1:-}" = "--" ] && shift
export FLINT_SPEC=${FLINT_SPEC:-none}
log="$HERE/runs/server-$label.log"
url="http://127.0.0.1:${FLINT_PORT:-8081}"
"$HERE/tools/quiet.sh" || { echo "CPU not quiet"; exit 3; }
source "$FLINT/../scripts/lib_server.sh"
server_comm=llama-server
server_start "$log" "$FLINT/serve.sh" "$@"
ready() {
  server_healthy "${FLINT_PORT:-8081}" &&
    curl -sf --max-time 5 "$url/v1/models" | grep -q '"flint-local"'
}
if ! server_wait "$(( ${FLINT_GPU_WAIT:-120} + 900 ))" 1 ready; then
  echo "$label: server did not become ready (see $log)" >&2
  tail -20 "$log"
  exit 1
fi
echo "$label ready (pid $(server_pids)); vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"
grep -E "MoE cache size|KV buffer size|compute buffer size|model buffer size" "$log" | sed 's/^/  /' | head -8
IFS='|' read -r PRE ST POST <<< "${TESTS:-warmup|--reps 4 --skip code|greedy,depth}"
[ -n "$PRE" ] && python3 -I "$HERE/tools/exp5probe.py" --url "$url" --label "$label" --cases "$PRE"
[ -n "$ST" ] && python3 -I "$FLINT/tools/servertest.py" --url "$url" --label "$label" --ledger "$HERE/runs/server-ledger.jsonl" $ST
[ -n "$POST" ] && python3 -I "$HERE/tools/exp5probe.py" --url "$url" --label "$label" --cases "$POST"
# EXTRA: one more command against the live server, e.g. the shared code eval (label is passed as $1).
[ -n "${EXTRA:-}" ] && bash -c "$EXTRA" _ "$label"
echo "$label done; vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"
# Flag runs that shared the GPU with another compute job (other sessions don't always take the lock).
others=$(nvidia-smi --query-compute-apps=pid,process_name --format=csv,noheader | grep -v -E "llama-server|comfyui|main.py|helium|--type=gpu-process" || true)
[ -n "$others" ] && echo "$label CONTAMINATED: other GPU compute jobs at the end of the run: $others"
server_stop
grep -oE "llama_moe_cache: (ubatch|large).*" "$log" | sed "s/^/  /" || true
