#!/usr/bin/env bash
# Nemotron-Labs-Image-30B-A3B visual-token generator (AtomicChat Q4_K_M GGUF) on llama-server, port 8107.
# It only writes visual tokens; tools/nli.py sends the prompt ids and runs NVIDIA's decoder (see generate.sh).
# Holds the shared GPU lock (gpu_run) for the server's lifetime. Every knob has an NL_* override; extra args go to
# llama-server. Defaults are the tuned config (PLAN.md, best-config.json).
#   NL_PROFILE    default | stock (the AtomicChat Quickstart line: -ngl 99 -c 6144 -np 1, nothing else;
#                 NL_STOCK_NGL=none drops -ngl so llama.cpp's --fit picks the split)
#   NL_PLACEMENT  cpu   (default: every routed expert in RAM + the MoE cache)
#                 ncmoe (routed experts of the first NL_NCMOE blocks in RAM, the rest fixed on the GPU; 36 does not fit)
#                 fit   (no -ngl/-ot: llama.cpp --fit picks the split)
#   NL_OT         raw -ot pattern (overrides NL_PLACEMENT)
#   NL_MOE_CACHE_MIB (7000) / NL_MOE_CACHE_SHARE (0.95)   llama.cpp's VRAM cache of hot RAM-resident experts (0 = off)
#   NL_CONTEXT NL_KV NL_UBATCH NL_BATCH NL_THREADS NL_LOAD_MODE NL_BS(1 = --backend-sampling, default; 0 = off) NL_NP
#   NL_MODEL NL_BIN NL_PORT NL_NEED NL_WAIT NL_NO_GPU_RUN=1 (already inside gpu_run)
set -euo pipefail
BIN=${NL_BIN:-/mnt/scratch/llama.cpp/master-b671865c7/bin}   # stock llama.cpp b671865c7 (AtomicChat's tested revision)
D=/mnt/models/llm/nemotron-labs-image
MODEL=${NL_MODEL:-$D/atomicchat/Nemotron-Labs-Image-30B-A3B-Q4_K_M.gguf}
export LD_LIBRARY_PATH="/mnt/scratch/envs/llama-build-cuda/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# routed experts are read from RAM (page cache or anonymous memory); gpu_run's memcap counts page cache
export GPU_RUN_MEM=${GPU_RUN_MEM:-44G}

PROFILE=${NL_PROFILE:-default}
ARGS=()
case "$PROFILE" in
  stock) PLACE=(); [ "${NL_STOCK_NGL:-99}" != none ] && PLACE=(-ngl "${NL_STOCK_NGL:-99}") ;;
  default)
    NCMOE=${NL_NCMOE:-36}   # counts blocks, not MoE layers: 36 = MoE blocks 1..34 in RAM, 36..51 (8 layers) on the GPU
    case "${NL_PLACEMENT:-cpu}" in
      ncmoe) PLACE=(-ngl 99 --n-cpu-moe "$NCMOE" --fit off) ;;
      cpu)   PLACE=(-ngl 99 --cpu-moe --fit off) ;;
      fit)   PLACE=() ;;
      *) echo "NL_PLACEMENT must be ncmoe, cpu or fit" >&2; exit 2 ;;
    esac
    [ -n "${NL_OT:-}" ] && PLACE=(-ngl 99 -ot "$NL_OT" --fit off)
    CACHE=${NL_MOE_CACHE_MIB:-7000}   # tuned (PLAN b05, b08); 0 = off
    [ "$CACHE" != 0 ] && ARGS+=(--moe-cache-mib "$CACHE" --moe-cache-cpu-share "${NL_MOE_CACHE_SHARE:-0.95}")
    LOAD_MODE=${NL_LOAD_MODE-}; [ -n "$LOAD_MODE" ] && ARGS+=(--load-mode "$LOAD_MODE")
    [ -n "${NL_KV:-}" ] && ARGS+=(-ctk "$NL_KV" -ctv "$NL_KV")
    [ -n "${NL_UBATCH:-}" ] && ARGS+=(-ub "$NL_UBATCH")
    [ -n "${NL_BATCH:-}" ] && ARGS+=(-b "$NL_BATCH")
    [ -n "${NL_THREADS:-}" ] && ARGS+=(-t "$NL_THREADS")
    [ "${NL_BS:-1}" = 1 ] && ARGS+=(--backend-sampling)   # +13 %, same tokens (PLAN b07)
    ARGS+=(-fa on)
    ;;
  *) echo "NL_PROFILE must be default or stock" >&2; exit 2 ;;
esac

RUN=("$HOME/anime-pipeline/tools/gpu_run" --need "${NL_NEED:-10500}" --wait "${NL_WAIT:-7200}")
[ -n "${NL_NO_GPU_RUN:-}" ] && RUN=()
exec ${RUN[@]+"${RUN[@]}"} \
  "$BIN/llama-server" -m "$MODEL" --alias nemotron-labs-image \
  ${PLACE[@]+"${PLACE[@]}"} -c "${NL_CONTEXT:-6144}" -np "${NL_NP:-1}" \
  --host 127.0.0.1 --port "${NL_PORT:-8107}" ${ARGS[@]+"${ARGS[@]}"} "$@"
