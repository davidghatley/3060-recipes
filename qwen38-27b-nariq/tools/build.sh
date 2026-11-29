#!/bin/bash
# Build nari-labs' llama.cpp fork (NariQ trellis types) for this recipe, in its OWN build dir, so the shared
# r2-build CMakeCache (used by build-r2.sh for other recipes) is not touched.
#   tools/build.sh [REF]      default REF = nari/nariq/b12431 (worktree /mnt/scratch/llama.cpp/src-nari)
# Same cmake flags as /mnt/scratch/llama.cpp/build-r2.sh (CUDA arch 86, native, Ninja, no curl, $ORIGIN rpath),
# plus the fork's own default flash-attention K/V set. Output: /mnt/scratch/llama.cpp/nari-<sha9>/bin + COMMIT.txt.
set -eo pipefail
SRC=/mnt/scratch/llama.cpp/src-nari
B=/mnt/scratch/llama.cpp/nari-build
REF=${1:-nari/nariq/b12431}
eval "$(~/.local/bin/micromamba shell hook -s bash)"
micromamba activate /mnt/scratch/envs/llama-build-cuda
export TMPDIR=/mnt/scratch/envs/tmp; set -u
git -C "$SRC" checkout -q --detach "$REF"
sha=$(git -C "$SRC" rev-parse --short=9 HEAD)
OUT=/mnt/scratch/llama.cpp/nari-$sha
[ -e "$OUT/bin/llama-server" ] && { echo "SKIP $OUT exists"; exit 0; }
# UI assets: the fork pins b12431 (nariq/ui.json); the upstream cmake fetches ggml-org/llama-ui from HF at build time.
export HF_UI_VERSION=${HF_UI_VERSION:-b12431}
cmake -S "$SRC" -B "$B" -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA=ON \
  -DCMAKE_CUDA_ARCHITECTURES=86 -DCMAKE_CUDA_HOST_COMPILER="$CXX" -DLLAMA_CURL=OFF -DGGML_NATIVE=ON \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DCMAKE_INSTALL_RPATH='$ORIGIN/../lib;/mnt/scratch/envs/llama-build-cuda/lib' \
  -DCMAKE_BUILD_RPATH=/mnt/scratch/envs/llama-build-cuda/lib > "$B.cmake.log" 2>&1
grep -E 'trellis:' "$B.cmake.log" || { echo "trellis CUDA support not configured"; exit 1; }
nice cmake --build "$B" -j 10 --target llama-server llama-bench llama-perplexity llama-cli llama-fit-params
mkdir -p "$OUT"; cp -a "$B/bin" "$OUT/bin"
git -C "$SRC" log -1 --format='%H %cd %s' > "$OUT/COMMIT.txt"
echo "base: $(git -C "$SRC" merge-base HEAD origin/master) (ggml-org master)" >> "$OUT/COMMIT.txt"
git -C "$SRC" log --oneline "$(git -C "$SRC" merge-base HEAD origin/master)"..HEAD >> "$OUT/COMMIT.txt"
grep -E 'GGML_CUDA_FA_QUANTS|CMAKE_CUDA_ARCHITECTURES' "$B/CMakeCache.txt" >> "$OUT/COMMIT.txt"
echo "BUILD_OK $OUT $(date +%T)"
