#!/bin/bash
# Build KRAFTON's llama.cpp fork (branch raon-1-mini) in its OWN worktree and build dir, so the shared
# src-r2 checkout and r2-build CMakeCache are not touched.   tools/build.sh [ref]
#   Output: /mnt/scratch/llama.cpp/krafton-raon-<sha9>/bin + COMMIT.txt. Same cmake flags as build-r2.sh;
#   GGML_CUDA_FA_QUANTS keeps the fork's default (q4_0, q8_0, f16, bf16, f8_e4m3 pairs).
set -eo pipefail
REF=${1:-krafton-raon-1-mini}
SRC=/mnt/scratch/llama.cpp/src-raon
B=/mnt/scratch/llama.cpp/raon-build
[ -d "$SRC" ] || git -C /mnt/scratch/llama.cpp/src-r2 worktree add --detach "$SRC" "$REF"
git -C "$SRC" checkout -q --detach "$REF"
eval "$(~/.local/bin/micromamba shell hook -s bash)"
micromamba activate /mnt/scratch/envs/llama-build-cuda
export TMPDIR=/mnt/scratch/envs/tmp; set -u
sha=$(git -C "$SRC" rev-parse --short=9 HEAD)
OUT=/mnt/scratch/llama.cpp/krafton-raon-$sha
[ -e "$OUT/bin/llama-server" ] && { echo "SKIP $OUT exists"; exit 0; }
cmake -S "$SRC" -B "$B" -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA=ON \
  -DCMAKE_CUDA_ARCHITECTURES=86 -DCMAKE_CUDA_HOST_COMPILER="$CXX" -DLLAMA_CURL=OFF -DGGML_NATIVE=ON \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DCMAKE_INSTALL_RPATH='$ORIGIN/../lib;/mnt/scratch/envs/llama-build-cuda/lib' -DCMAKE_BUILD_RPATH=/mnt/scratch/envs/llama-build-cuda/lib > "$B.cmake.log" 2>&1
grep -E "GGML_CUDA_FA_QUANTS|LLAMA_BUILD_UI" "$B/CMakeCache.txt" || true
nice cmake --build "$B" -j 10 --target llama-server llama-bench llama-perplexity llama-cli
mkdir -p "$OUT"; cp -a "$B/bin" "$OUT/bin"
git -C "$SRC" log -1 --format='%H %cd %an %s' > "$OUT/COMMIT.txt"
echo "krafton-ai/llama.cpp branch raon-1-mini, merge-base with ggml-org master: $(git -C "$SRC" merge-base HEAD origin/master)" >> "$OUT/COMMIT.txt"
echo "BUILD_OK $OUT $(date +%T)"
