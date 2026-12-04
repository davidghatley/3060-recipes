#!/usr/bin/env bash
# Qwen4-35B-A3B (35B MoE, 3B active: 30 Gated DeltaNet + 10 Qwen Sparse Attention layers, a 20B-value n-gram table,
# built-in MTP head, 1M native window) as Unsloth's UD-Q4_K_M GGUF on stock llama.cpp master. Routed experts in RAM,
# hot ones cached on the card, the n-gram table read from the NVMe on demand. See PLAN.md / RESULTS.md for how each
# default was chosen. Every knob has a QW_* env override; extra args go to llama-server. The server runs inside
# gpu_run and holds the shared GPU lock for its whole life.
#   QW_PROFILE   default  (PLAN rows 4, 6, 11): every routed expert in RAM, 3800 MiB MoE cache with 95% of the misses
#                         computed on the CPU, q8_0 KV, the file's MTP head as drafter (2 tokens), ub 1024, 131k window
#                nospec   (row 6): no drafter, cache 4300: +34% prefill, -19% decode against the default
#                stock    Unsloth's guide line: --load-mode mmap --lazy-mode on -ot per_layer_token_embd=CPU and the
#                         card's samplers; llama.cpp's own --fit picks the split and the window (the baseline)
#   QW_PLACEMENT cpu   (every routed expert in RAM + the MoE cache)
#                ncmoe (experts of the first QW_NCMOE layers in RAM, the rest fixed on the GPU)
#                fit   (stock: no -ngl, --fit on picks the split)
#   QW_OT        extra -ot pattern (appended to per_layer_token_embd=CPU)
#   QW_MOE_CACHE_MIB / QW_MOE_CACHE_SHARE   llama.cpp's MoE cache of hot RAM-resident experts (0 = off)
#   QW_SPEC      none | mtp (the file's own MTP head);  QW_DRAFT_N (draft length), QW_DRAFT_SAMPLING greedy|probabilistic, QW_DRAFT_UB (MTP context ubatch, default 64)
#   QW_BS=1      backend sampling (-bs)
#   QW_CONTEXT QW_KV QW_UBATCH QW_BATCH QW_THREADS QW_LOAD_MODE QW_LAZY QW_OP_OFFLOAD(0|1)
#   QW_THINK=0   thinking off by default (requests can still send chat_template_kwargs); QW_EFFORT default effort level
#   QW_MMPROJ=1  load the vision projector (mmproj-F16)
#   QW_OMP_PASSIVE=1  OpenMP worker threads sleep instead of spinning (OMP_WAIT_POLICY=passive): about half the server
#                CPU time for 4-9% less decode (PLAN rows 14, 15; lead from Rui Carmo). Off by default
#   QW_MODEL QW_PLE (another n-gram table file) QW_BIN QW_PORT QW_NEED QW_WAIT QW_NO_GPU_RUN=1 (already inside gpu_run)
set -euo pipefail
BIN=${QW_BIN:-/mnt/scratch/llama.cpp/master-59b716523/bin}   # ggml-org/llama.cpp master @ 59b716523, no patches
D=/mnt/models/llm/qwen4-35b-a3b/unsloth
MODEL=${QW_MODEL:-$D/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf}   # the table is file 00002, found next to it
export LD_LIBRARY_PATH="/mnt/scratch/envs/llama-build-cuda/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# experts are read from RAM (page cache): gpu_run's memcap counts page cache, 20 GB would bind
export GPU_RUN_MEM=${GPU_RUN_MEM:-44G}
[ "${QW_OMP_PASSIVE:-0}" = 1 ] && export OMP_WAIT_POLICY=passive

# p_place p_cache p_kv p_ub p_spec p_n p_ctx
case "${QW_PROFILE:-default}" in
  default) p_place=cpu; p_cache=3800; p_kv=q8_0; p_ub=1024; p_spec=mtp;  p_n=2; p_ctx=131072 ;;
  nospec)  p_place=cpu; p_cache=4300; p_kv=q8_0; p_ub=1024; p_spec=none; p_n=2; p_ctx=131072 ;;
  stock)   p_place=fit; p_cache=0;    p_kv=;    p_ub=;     p_spec=none; p_n=2; p_ctx= ;;
  *) echo "QW_PROFILE must be default, nospec or stock" >&2; exit 2 ;;
esac
PLACEMENT=${QW_PLACEMENT:-$p_place}
OT="per_layer_token_embd=CPU${QW_OT:+,$QW_OT}"
case "$PLACEMENT" in
  ncmoe) PLACE=(-ngl 99 --n-cpu-moe "${QW_NCMOE:-30}" --fit off) ;;
  cpu)   PLACE=(-ngl 99 --cpu-moe --fit off) ;;
  fit)   PLACE=() ;;
  *) echo "QW_PLACEMENT must be ncmoe, cpu or fit" >&2; exit 2 ;;
esac

ARGS=(--load-mode "${QW_LOAD_MODE:-mmap}" --lazy-mode "${QW_LAZY:-on}")
# QW_TABLE_OT=0 drops the -ot for the table (any -ot switches llama.cpp's --fit off)
[ "${QW_TABLE_OT:-1}" = 1 ] && ARGS+=(-ot "$OT")
CACHE=${QW_MOE_CACHE_MIB-$p_cache}; [ "$PLACEMENT" = cpu ] || CACHE=${QW_MOE_CACHE_MIB:-0}
[ "$CACHE" != 0 ] && ARGS+=(--moe-cache-mib "$CACHE")
[ "$CACHE" != 0 ] && ARGS+=(--moe-cache-cpu-share "${QW_MOE_CACHE_SHARE:-0.95}")
[ "${QW_OP_OFFLOAD:-1}" = 0 ] && ARGS+=(--no-op-offload)
KV=${QW_KV-$p_kv}; [ -n "$KV" ] && ARGS+=(-ctk "$KV" -ctv "$KV")
UB=${QW_UBATCH-$p_ub}; [ -n "$UB" ] && ARGS+=(-ub "$UB")
[ -n "${QW_BATCH:-}" ] && ARGS+=(-b "$QW_BATCH")
[ -n "${QW_THREADS:-}" ] && ARGS+=(-t "$QW_THREADS")
[ "${QW_BS:-0}" = 1 ] && ARGS+=(-bs)
CTX=${QW_CONTEXT-$p_ctx}; [ -n "$CTX" ] && ARGS+=(-c "$CTX")
[ -n "${QW_PLE:-}" ] && ARGS+=(--ple "$QW_PLE")
[ "${QW_MMPROJ:-0}" = 1 ] && ARGS+=(--mmproj "$D/mmproj-F16.gguf")
case "${QW_SPEC:-$p_spec}" in
  none) ;;
  mtp) ARGS+=(--spec-type draft-mtp --spec-draft-n-max "${QW_DRAFT_N:-$p_n}" --spec-draft-n-ubatch "${QW_DRAFT_UB:-64}")
       [ -n "${QW_DRAFT_SAMPLING:-}" ] && ARGS+=(--spec-draft-sampling "$QW_DRAFT_SAMPLING") ;;
  *) echo "QW_SPEC must be none or mtp" >&2; exit 2 ;;
esac
[ -n "${QW_EFFORT:-}" ] && ARGS+=(--reasoning-effort "$QW_EFFORT")
[ "${QW_PROFILE:-default}" = stock ] || ARGS+=(-fa on)
[ "${QW_THINK:-1}" = 0 ] && ARGS+=(--reasoning off)

RUN=("$HOME/anime-pipeline/tools/gpu_run" --need "${QW_NEED:-9800}" --wait "${QW_WAIT:-7200}")
[ -n "${QW_NO_GPU_RUN:-}" ] && RUN=()
exec "${RUN[@]}" \
  "$BIN/llama-server" -m "$MODEL" ${PLACE[@]+"${PLACE[@]}"} --alias qwen4-35b-a3b -np 1 --jinja \
  --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0 \
  --host 127.0.0.1 --port "${QW_PORT:-8112}" "${ARGS[@]}" "$@"
