#!/usr/bin/env bash
# KL divergence between runs of llama-perplexity, against reference logits from the base PTQ1_0 file on the fork.
# No BF16 (or any higher-precision) copy of this model is on disk, so this measures what a change does relative to
# the default file and engine (Q2_0 packing, stock master, K/V types, the uncensored edit), not the ternary model's
# own error against FP16. Reference logits live in /mnt/scratch/tmp-ternary-bonsai-27b/kld (~4 GB per text).
#   tools/kld.sh base                                     reference logits (PTQ1_0-mtp file, fork build)
#   tools/kld.sh <label> <model.gguf> [bin dir] [extra llama-perplexity args]
# Run inside a gpu_run session (tools/gpu_batch.sh), or set KLD_GPU_RUN=1.
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
if [[ -n ${KLD_GPU_RUN:-} ]]; then
  exec env KLD_GPU_RUN= GPU_RUN_MEM=${GPU_RUN_MEM:-24G} "$HOME/anime-pipeline/tools/gpu_run" --free --need 9000 --wait 14400 prlimit --core=0 "$0" "$@"
fi
FORK=/mnt/scratch/llama.cpp/prism-b12232-f70247610/bin
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
K=/mnt/scratch/tmp-ternary-bonsai-27b/kld; out=$R/runs/kld; mkdir -p "$K" "$out"
REF=/mnt/models/llm/ternary-bonsai-27b/prism-ml/Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf
common=(-ngl 99 --fit off -fa on -c 512 -b 2048 -ub 512 -t 6 --chunks ${KLD_CHUNKS:-16})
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
