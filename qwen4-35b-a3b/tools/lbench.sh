#!/usr/bin/env bash
# llama-bench on the master-59b716523 build (inside tools/batch.sh: the lock is already held).  tools/lbench.sh <label> [llama-bench args...]
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
label=${1:?label}; shift
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
BIN=${QW_BIN:-/mnt/scratch/llama.cpp/master-59b716523/bin}
mkdir -p "$R/runs/bench"
echo "== $label $(date +%T) load $(cut -d' ' -f1-3 /proc/loadavg) args: $*" | tee "$R/runs/bench/$label.log"
"$BIN/llama-bench" -m "${QW_MODEL:-/mnt/models/llm/qwen4-35b-a3b/unsloth/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf}" -fa on "$@" -o md 2>>"$R/runs/bench/$label.err" | tee -a "$R/runs/bench/$label.log"
echo "== end $(date +%T) load $(cut -d' ' -f1-3 /proc/loadavg)" | tee -a "$R/runs/bench/$label.log"
