#!/usr/bin/env bash
# Build Rosetta-IQ4_NL.gguf: the Rosetta adapter merged into Inkling-2-Mini, in ggml-org's IQ4_NL layout
# (IQ4_NL experts in layers 0-19 with ggml-org's imatrix, everything else Q8_0 / F32 as in their file).
#   tools/build.sh            both steps      tools/build.sh merge | quantize | check
# Needs (paths below, each with an env override):
#   ADAPTER  rexion-ai/rosetta @ 098669ea (adapter_model.safetensors + adapter_config.json)
#   NATIVE   thinkingmachines/Inkling-2-Mini's model-00001-of-00001.safetensors (19 GB; source of every edited weight)
#   BASE_Q8, BASE_IQ4, IMATRIX   ggml-org/Inkling-2-Mini-GGUF: Q8_0 (27.8 GB), IQ4_NL (17.6 GB, for the tensor types), imatrix.gguf
#   WORK     ~52 GB of scratch for the intermediate (experts of layers 0-19 as F16)
# CPU only. Merge ~35 min, quantize ~5 min on an i5-12500 (PLAN.md).
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
ADAPTER=${ADAPTER:-/mnt/models/llm/rosetta/rexion-ai}
NATIVE=${NATIVE:-/mnt/models/llm/inkling-2-mini/hf-native/model-00001-of-00001.safetensors}
BASE_Q8=${BASE_Q8:-/mnt/models/llm/inkling-2-mini/Inkling-2-Mini-Q8_0.gguf}
BASE_IQ4=${BASE_IQ4:-/mnt/models/llm/inkling-2-mini/Inkling-2-Mini-IQ4_NL.gguf}
IMATRIX=${IMATRIX:-/mnt/models/llm/inkling-2-mini/imatrix.gguf}
WORK=${WORK:-/mnt/work/models/rosetta-build}
OUT=${OUT:-/mnt/models/llm/rosetta/local/Rosetta-IQ4_NL.gguf}
LLAMA=${LLAMA:-/mnt/scratch/llama.cpp/master-f6d944f6d/bin}
GGUF_PY=${GGUF_PY:-/mnt/scratch/llama.cpp/src-master/gguf-py}
PY=${PY:-/mnt/scratch/envs/llama-convert-b12242/bin/python}
export LD_LIBRARY_PATH="/mnt/scratch/envs/llama-build-cuda/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
what=${1:-all}
mkdir -p "$WORK" "$(dirname "$OUT")" "$R/runs"
MID=$WORK/Rosetta-merged-intermediate.gguf
if [ "$what" = all ] || [ "$what" = merge ]; then
  : > "$R/runs/merge-report.jsonl"
  nice "$PY" -I "$R/tools/merge_adapter.py" --gguf-py "$GGUF_PY" --native "$NATIVE" --check-native \
    --types-from "$BASE_IQ4" --types-out "$WORK/tensor-types.txt" --report "$R/runs/merge-report.jsonl" \
    "$ADAPTER" "$BASE_Q8" "$MID" 2>&1 | tee "$R/runs/merge.log"
fi
if [ "$what" = all ] || [ "$what" = quantize ]; then
  # every tensor's type is named, so the result has ggml-org's layout whatever the default mixture for IQ4_NL is
  nice "$LLAMA/llama-quantize" --allow-requantize --imatrix "$IMATRIX" --tensor-type-file "$WORK/tensor-types.txt" \
    "$MID" "$OUT.part" IQ4_NL "$(nproc)" 2>&1 | tee "$R/runs/quantize.log" | grep -vE '^\[ *[0-9]+/ *[0-9]+\]' || true
  mv "$OUT.part" "$OUT"
fi
if [ "$what" = all ] || [ "$what" = quantize ] || [ "$what" = check ]; then
  "$PY" -I "$R/tools/check_types.py" --gguf-py "$GGUF_PY" "$BASE_IQ4" "$OUT" | tee "$R/runs/check-types.txt"
  ls -l "$OUT"; (cd "$(dirname "$OUT")" && sha256sum "$(basename "$OUT")") | tee "$R/runs/Rosetta-IQ4_NL.sha256"
fi
