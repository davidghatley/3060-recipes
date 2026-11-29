#!/usr/bin/env bash
# Run a script of several tools/run.sh calls inside ONE gpu_run hold (one turn in the shared queue; keep it under ~30 min).
#   tools/batch.sh <script>      (log it yourself: tools/batch.sh runs/batches/bNN.sh > runs/batches/bNN.log 2>&1)
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
while [ "$(ps -eo comm= | grep -cE '^(cicc|ptxas|cc1plus|nvcc)$' || true)" -gt 0 ]; do echo "waiting: compiler jobs on the host $(date +%T)"; sleep 60; done
cd "$R"
echo "batch $1 queued $(date +%T)"
exec env GPU_RUN_MEM="${GPU_RUN_MEM:-44G}" "$HOME/anime-pipeline/tools/gpu_run" --need "${NL_NEED:-10500}" --wait "${NL_WAIT:-14400}" \
  env NL_NO_GPU_RUN=1 WAIT_IDLE=0 prlimit --core=0 bash -c 'echo "lock taken $(date +%T)"; bash "$1"; echo "batch done $(date +%T)"' _ "$@"
