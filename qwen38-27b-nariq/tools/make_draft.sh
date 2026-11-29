#!/usr/bin/env bash
# The default draft model: ggml-org/Qwen3.5-0.8B-GGUF Q8_0 (@ 004fd086eccea9f7cf867aa07ba328773beef81d) requantized
# to Q4_K_M with the fork's llama-quantize (~8 s on the CPU+GPU). Saves ~0.3 GB of VRAM against the Q8_0 file at the
# same speed (PLAN.md b11). Usage: tools/make_draft.sh [input Q8_0 gguf] [output gguf]
set -euo pipefail
IN=${1:-/mnt/models/llm/qwen3.5-4b-3d-coder/draft/Qwen3.5-0.8B-Q8_0.gguf}
OUT=${2:-/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf}
BIN=/mnt/scratch/llama.cpp/nari-2644f7de4/bin
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
mkdir -p "$(dirname "$OUT")"
"$BIN/llama-quantize" --allow-requantize "$IN" "$OUT" Q4_K_M
sha256sum "$OUT"
