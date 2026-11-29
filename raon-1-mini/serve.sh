#!/usr/bin/env bash
# KRAFTON Raon-1-mini (30B-A4B MoE: 18 Raon Delta Attention + 7 gated-MLA layers, 262k window) as KRAFTON's own
# Q4_K_M GGUF, on KRAFTON's llama.cpp fork (branch raon-1-mini). Routed experts in RAM, hot ones cached on the card.
# See PLAN.md / RESULTS.md for how each default was chosen. Every knob has an RA_* env override; extra args go to
# llama-server. The server runs inside gpu_run and holds the shared GPU lock for its whole life.
#   RA_PROFILE   default (PLAN rows 4, 8): every routed expert in RAM, 4900 MiB MoE cache, q8_0 KV, DFlash2 n 3, ub 1024,
#                        --load-mode none, 262k window
#                nospec  (rows 3, 3/4 deep): no drafter, f16 KV, cache 5000: +12% prefill, -15% decode at empty context,
#                        -23% at 128k against the default
#                prompt  (row 10): nospec with ub 2048 and cache 4200: +29% prefill at 8k, +22% at 32k over nospec, -8% decode
#                stock   (row 1): llama.cpp's own --fit split, no tuning flags, 262k (the baseline)
#                card    (row 0): the GGUF card's llama-server line (-c 262144, --reasoning on, card samplers)
#   RA_PLACEMENT cpu   (every routed expert in RAM + the MoE cache)
#                ncmoe (experts of the first RA_NCMOE layers in RAM, the rest fixed on the GPU)
#                fit   (stock: no -ngl/-ot, --fit on picks the split)
#   RA_OT        raw -ot pattern (overrides RA_PLACEMENT)
#   RA_MOE_CACHE_MIB  llama.cpp's MoE cache of hot RAM-resident experts (0 = off)
#   RA_SPEC      none | dflash (KRAFTON's DFlash2 drafter);  RA_DRAFT_N (draft length), RA_DRAFT_SAMPLING greedy|probabilistic, RA_DRAFT_UB (drafter ubatch, default 128)
#   RA_BS=1      backend sampling (-bs)
#   RA_CONTEXT RA_KV RA_UBATCH RA_BATCH RA_THREADS RA_LOAD_MODE RA_OP_OFFLOAD(0|1)
#   RA_THINK=0   thinking off by default (requests can still send reasoning_effort); RA_EFFORT default effort level
#   RA_PRESENCE  presence penalty (card: 1.5 for chat, 0 for coding and math; default here 0)
#   RA_MODEL RA_DRAFT RA_BIN RA_PORT RA_NEED RA_WAIT RA_NO_GPU_RUN=1 (already inside gpu_run)
set -euo pipefail
BIN=${RA_BIN:-/mnt/scratch/llama.cpp/krafton-raon-b5547cce7/bin}   # krafton-ai/llama.cpp raon-1-mini @ b5547cce7
D=/mnt/models/llm/raon-1-mini/krafton
MODEL=${RA_MODEL:-$D/raon-1-mini-Q4_K_M.gguf}
DRAFT=${RA_DRAFT:-$D/dflash-raon-1-mini-Q8_0.gguf}
export LD_LIBRARY_PATH="/mnt/scratch/envs/llama-build-cuda/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# experts are read from RAM (page cache or anonymous memory): gpu_run's memcap counts page cache, 20 GB would bind
export GPU_RUN_MEM=${GPU_RUN_MEM:-44G}

# p_place p_cache p_kv p_ub p_spec p_n p_bs p_lm
case "${RA_PROFILE:-default}" in
  default) p_place=cpu; p_cache=4900; p_kv=q8_0; p_ub=1024; p_spec=dflash; p_n=3; p_bs=0; p_lm=none ;;
  nospec)  p_place=cpu; p_cache=5000; p_kv=f16;  p_ub=1024; p_spec=none;   p_n=3; p_bs=0; p_lm=none ;;
  prompt)  p_place=cpu; p_cache=4200; p_kv=f16;  p_ub=2048; p_spec=none;   p_n=3; p_bs=0; p_lm=none ;;
  stock)   p_place=fit; p_cache=0;    p_kv=;     p_ub=;     p_spec=none;   p_n=3; p_bs=0; p_lm= ;;
  card)    p_place=fit; p_cache=0;    p_kv=;     p_ub=;     p_spec=none;   p_n=3; p_bs=0; p_lm= ;;
  *) echo "RA_PROFILE must be default, nospec, prompt, stock or card" >&2; exit 2 ;;
esac
PLACEMENT=${RA_PLACEMENT:-$p_place}
case "$PLACEMENT" in
  ncmoe) PLACE=(-ngl 99 --n-cpu-moe "${RA_NCMOE:-24}" --fit off) ;;
  cpu)   PLACE=(-ngl 99 --cpu-moe --fit off) ;;
  fit)   PLACE=() ;;
  *) echo "RA_PLACEMENT must be ncmoe, cpu or fit" >&2; exit 2 ;;
esac
[ -n "${RA_OT:-}" ] && PLACE=(-ngl 99 -ot "$RA_OT" --fit off)

ARGS=()
CACHE=${RA_MOE_CACHE_MIB-$p_cache}; [ "$PLACEMENT" = cpu ] || CACHE=${RA_MOE_CACHE_MIB:-0}
# (this fork's base, 2026-10-19, has --moe-cache-mib but not the later --moe-cache-cpu-share)
[ "$CACHE" != 0 ] && ARGS+=(--moe-cache-mib "$CACHE")
[ "${RA_OP_OFFLOAD:-1}" = 0 ] && ARGS+=(--no-op-offload)
LOAD_MODE=${RA_LOAD_MODE-$p_lm}; [ -n "$LOAD_MODE" ] && ARGS+=(--load-mode "$LOAD_MODE")
KV=${RA_KV-$p_kv}; [ -n "$KV" ] && ARGS+=(-ctk "$KV" -ctv "$KV")
UB=${RA_UBATCH-$p_ub}; [ -n "$UB" ] && ARGS+=(-ub "$UB")
[ -n "${RA_BATCH:-}" ] && ARGS+=(-b "$RA_BATCH")
[ -n "${RA_THREADS:-}" ] && ARGS+=(-t "$RA_THREADS")
[ "${RA_BS:-$p_bs}" = 1 ] && ARGS+=(-bs)
case "${RA_SPEC:-$p_spec}" in
  none) ;;
  dflash) ARGS+=(--spec-draft-model "$DRAFT" --spec-type draft-dflash --spec-draft-n-max "${RA_DRAFT_N:-$p_n}"
                 --spec-draft-sampling "${RA_DRAFT_SAMPLING:-probabilistic}" --spec-draft-ngl all
                 --spec-draft-n-ubatch "${RA_DRAFT_UB:-128}") ;;  # drafter ub: its logits buffer is ub x 259,840 x 4 B
  *) echo "RA_SPEC must be none or dflash" >&2; exit 2 ;;
esac
[ -n "${RA_EFFORT:-}" ] && ARGS+=(--reasoning-effort "$RA_EFFORT")

if [ "${RA_PROFILE:-default}" = card ]; then
  # the GGUF card's llama-server line, verbatim apart from -m (local file) and the port
  SAMPLE=(--alias Raon-1-mini --ctx-size "${RA_CONTEXT:-262144}" --parallel 1 --n-predict 32768 --temp 1.0 --top-p 0.95
          --top-k 20 --min-p 0.0 --repeat-penalty 1.0 --frequency-penalty 0.0 --presence-penalty 1.5 --reasoning on
          --chat-template-kwargs '{"enable_thinking": true, "truncate_history_thinking": false}')
else
  SAMPLE=(--alias raon-1-mini -c "${RA_CONTEXT:-262144}" -np 1 --jinja --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0
          --presence-penalty "${RA_PRESENCE:-0}")
  [ "${RA_PROFILE:-default}" = stock ] || SAMPLE+=(-fa on)
  [ "${RA_THINK:-1}" = 0 ] && SAMPLE+=(--chat-template-kwargs '{"enable_thinking": false}')
fi

RUN=("$HOME/anime-pipeline/tools/gpu_run" --need "${RA_NEED:-10500}" --wait "${RA_WAIT:-7200}")
[ -n "${RA_NO_GPU_RUN:-}" ] && RUN=()
exec "${RUN[@]}" \
  "$BIN/llama-server" -m "$MODEL" ${PLACE[@]+"${PLACE[@]}"} "${SAMPLE[@]}" \
  --host 127.0.0.1 --port "${RA_PORT:-8110}" ${ARGS[@]+"${ARGS[@]}"} "$@"
