#!/usr/bin/env bash
# KL divergence between runs of llama-perplexity, against reference logits from the NariQ 3.0 bpw file on the
# nari-labs fork (f16 K/V). No BF16 (or any higher-precision) copy of Qwen3.8-27B is on disk, so this measures what a
# change does relative to the card's default file (the 2.5 bpw file, K/V types), not NariQ's error against BF16.
# Reference logits live in /mnt/scratch/tmp-qwen38-27b-nariq/kld.
#   tools/kld.sh base                                     reference logits (3.0 bpw file, fork build)
#   tools/kld.sh <label> <model.gguf> [bin dir] [extra llama-perplexity args]
# Run inside a gpu_run session (tools/gpu_batch.sh), or set KLD_GPU_RUN=1.
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
if [[ -n ${KLD_GPU_RUN:-} ]]; then
  exec env KLD_GPU_RUN= GPU_RUN_MEM=${GPU_RUN_MEM:-24G} "$HOME/anime-pipeline/tools/gpu_run" --free --need 10400 --wait 14400 prlimit --core=0 "$0" "$@"
fi
FORK=/mnt/scratch/llama.cpp/nari-2644f7de4/bin
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
K=/mnt/scratch/tmp-qwen38-27b-nariq/kld; out=$R/runs/kld; mkdir -p "$K" "$out"
REF=/mnt/models/llm/qwen38-27b-nariq/nari-labs/Qwen3.8-27B-NariQ-3.0bpw.gguf
common=(-ngl 99 --fit off -fa on -c 512 -b 512 -ub ${KLD_UB:-128} -t 6 --chunks ${KLD_CHUNKS:-16})
declare -A TEXT=([wiki]=/mnt/scratch/data/wikitext-2-dl/wikitext-2-raw/wiki.test.raw [code]=$R/../inkling-2-mini/runs/data/kld-code.txt)
label=${1:?label}
if [[ $label == base ]]; then
  for t in ${KLD_TEXTS:-wiki code}; do
    "$FORK/llama-perplexity" -m "$REF" "${common[@]}" -f "${TEXT[$t]}" --kl-divergence-base "$K/ref-$t.bin" \
      > "$out/base-$t.log" 2>&1 < /dev/null || echo "FAILED base $t"
    echo "== base $t ($REF, $FORK)"; grep -E "Final estimate" "$out/base-$t.log" || tail -3 "$out/base-$t.log"
  done | tee -a "$out/summary.txt"; exit 0
fi
model=${2:?model}; bin=${3:-$FORK}; shift 3 || shift $#
for t in ${KLD_TEXTS:-wiki code}; do
  "$bin/llama-perplexity" -m "$model" "${common[@]}" "$@" -f "${TEXT[$t]}" --kl-divergence-base "$K/ref-$t.bin" --kl-divergence \
    > "$out/$label-$t.log" 2>&1 < /dev/null || echo "FAILED $label $t"
  echo "== $label $t ($(readlink -f "$model") $bin $*)"
  grep -E "Mean PPL\(Q\)|Mean PPL\(base\)|Mean    KLD|99.0%   KLD|Same top p" "$out/$label-$t.log" || tail -3 "$out/$label-$t.log"
done | tee -a "$out/summary.txt"
