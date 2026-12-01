#!/usr/bin/env bash
# Inkling-2-Mini on llama-server: loop-core experts on the GPU, the rest in RAM, 64k context. See PLAN.md / RESULTS.md.
# Build: stock llama.cpp master f6d944f6d (2026-11-29), no patches; see README.md, "Round 4". INK_BUILD=r2inkfix runs the
# round-2 build instead (master 225a5345b + patches/0001 and 0002, the F16 relative-bias mask that made 64k fit there, ub 128).
# Every knob has an INK_* env override; extra args are passed to llama-server.
set -euo pipefail
D=/mnt/models/llm/inkling-2-mini
# Quant options other than the default were gated on the round-2 build, so they keep it unless INK_BUILD says otherwise.
case "${INK_QUANT:-iq4nl}" in
  iq4nl) d_model=$D/Inkling-2-Mini-IQ4_NL.gguf; d_build=master ;;            # the default (ggml-org IQ4_NL)
  nvfp4) d_model=$D/own/Inkling-2-Mini-NVFP4.gguf ;;         # the checkpoint's own NVFP4 experts: ~3x lower KLD, ~7% slower
  iq2xxs) d_model=$D/unsloth/Mainline_Support/Inkling-2-Mini-UD-IQ2_XXS.gguf; d_place=gpu ;;   # 2-bit, fits whole on the GPU: fastest, lowest quality (RESULTS.md, Round 2)
  iq3xxs) d_model=$D/unsloth/Mainline_Support/Inkling-2-Mini-UD-IQ3_XXS.gguf; d_place=wide ;;  # 3-bit: layers 3-19 on the GPU; +7% decode, +42% prefill, KLD 3.3x IQ4_NL
  q2kxl) d_model=$D/unsloth/Mainline_Support/Inkling-2-Mini-UD-Q2_K_XL.gguf; d_place=gpu; d_ub=64 ;;  # 2-bit, whole on the GPU, ub 64 to fit 64k
  *) echo "INK_QUANT must be iq4nl, nvfp4, iq3xxs, q2kxl or iq2xxs (or set INK_MODEL)" >&2; exit 2 ;;
esac
# INK_PROFILE=128k was gated on the round-2 build as well (6-15 layout, ub 64, no op offload); it keeps that build too.
[ "${INK_PROFILE:-64k}" = 128k ] && d_build=r2inkfix
# INK_SPEC=dflash2: incoai's DFlash2 drafter (Inkling-2-Mini-DFlash2 @ 4f9088ea, converted to Q8_0 locally, README.md),
# 2 draft tokens, backend sampling, draft ubatch 16. It needs llama.cpp master from 55d482814 (#33073) on, so it always
# runs on the master build. INK_DRAFT, INK_DRAFT_N, INK_DRAFT_UB override. Measured in RESULTS.md, "Round 3" and "Round 4".
SPEC_ARGS=()
case "${INK_SPEC:-none}" in
  none) ;;
  dflash2)
    [ "${INK_BUILD:-master}" = master ] || { echo "INK_SPEC=dflash2 needs INK_BUILD=master" >&2; exit 2; }
    d_build=master; d_spec_ub=128
    SPEC_ARGS=(--spec-draft-model "${INK_DRAFT:-/mnt/models/llm/inkling-2-mini-dflash2/local/Inkling-2-Mini-DFlash2-Q8_0.gguf}"
               --spec-type draft-dflash2 --spec-draft-n-max "${INK_DRAFT_N:-2}" --spec-draft-ngl 99
               --spec-draft-n-ubatch "${INK_DRAFT_UB:-16}" -bs) ;;
  *) echo "INK_SPEC must be none or dflash2" >&2; exit 2 ;;
esac
case "${INK_BUILD:-${d_build:-r2inkfix}}" in
  master)   d_bin=/mnt/scratch/llama.cpp/master-f6d944f6d/bin            # stock, #32740 compact bias merged: ub 1024 fits at 64k
            # ub 1024 by default; with the drafter ub 128 (ub 512 fails on the first request, PLAN #63); with INK_MMPROJ ub 512
            # (ub 1024 + projector runs out of VRAM on the first image, PLAN #62)
            if [ -n "${d_spec_ub:-}" ]; then d_ub=$d_spec_ub; elif [ -n "${d_ub:-}" ]; then :; elif [ -n "${INK_MMPROJ:-}" ]; then d_ub=512; else d_ub=1024; fi ;;
  r2inkfix) d_bin=/mnt/scratch/llama.cpp/r2inkfix-19c41d2ff/bin ;;       # 225a5345b + F16-mask patches; ub 128 is what fits at 64k
  *) echo "INK_BUILD must be master or r2inkfix (or set INK_BIN)" >&2; exit 2 ;;
esac
BIN=${INK_BIN:-$d_bin}
MODEL=${INK_MODEL:-$d_model}
export LD_LIBRARY_PATH="/mnt/scratch/envs/llama-build-cuda/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# experts may be mmap'd from RAM: gpu_run's memcap counts page cache, 20 GB would bind
export GPU_RUN_MEM=${GPU_RUN_MEM:-44G}

# Expert placement (-ot). Layers 6-17 are the loop core and run 3x per token, so their experts go on the GPU first.
# INK_PROFILE=128k: core layers 16-17 back to RAM (6-15 on the GPU), ub 64, no op offload (a core layer in RAM + op offload
# gives NaN, PLAN #7 and #18). Use the default 6-17 layout for speed up to 64k, and this one only for 128k.
# The 128k boundary on this build with ~0.95 GB of the card on the desktop (PLAN #31/#32, RESULTS "The 128k boundary"):
#   6-15 ub 64   runs (124k prompt, needles 3/3)        6-15 ub 128/192/256   do not load
#   6-16 ub 64   loads, OOM on the first request         6-16 ub 128           does not load
# On master + PR #32740: 6-15 ub 256 and 6-16 ub 128 both run a 104k prompt (INK_BIN=<that build> INK_OT=... INK_UBATCH=...).
EXTRA=()
if [ "${INK_PROFILE:-64k}" = 128k ]; then
  : "${INK_OT:=blk\.([0-5]|1[6-9]|2[0-3])\.ffn_.*_exps=CPU}" "${INK_CONTEXT:=131072}" "${INK_UBATCH:=64}"
  EXTRA=(--no-op-offload)
fi
case "${INK_PLACEMENT:-${d_place:-core}}" in
  cpu)  d_ot='exps=CPU' ;;                                          # baseline: every routed expert in RAM (needs --no-op-offload, see PLAN #7)
  core) d_ot='blk\.([0-5]|1[89]|2[0-3])\.ffn_.*_exps=CPU' ;;       # core 6-17 experts on GPU, the rest in RAM
  wide) d_ot='blk\.([0-2]|2[0-3])\.ffn_.*_exps=CPU' ;;             # layers 3-19 on GPU (fits with UD-IQ3_XXS at 64k)
  gpu)  d_ot='' ;;                                                  # everything on the GPU (only the 2-bit quants fit)
  *) echo "INK_PLACEMENT must be cpu, core, wide or gpu (or set INK_OT)" >&2; exit 2 ;;
esac
OT=${INK_OT:-$d_ot}
OT_ARGS=(); [ -n "$OT" ] && OT_ARGS=(-ot "$OT")
KV=${INK_KV:-q8_0}
UB=${INK_UBATCH:-${d_ub:-128}}            # master: ub 1024 (prefill ~3.8x ub 128, PLAN #59); r2inkfix: the F16 mask caps it at 128
# INK_LOAD_MODE=none (master): +15% prefill at 8k, -0.6% decode, 4.4 s instead of 1.4 s to start (PLAN #64); default mmap
LM_ARGS=(); [ -n "${INK_LOAD_MODE:-}" ] && LM_ARGS=(--load-mode "$INK_LOAD_MODE")
MMPROJ_ARGS=()
[ -n "${INK_MMPROJ:-}" ] && MMPROJ_ARGS=(--mmproj "$INK_MMPROJ")
CACHE_ARGS=()
[ "${INK_MOE_CACHE_MIB:-0}" != 0 ] && CACHE_ARGS=(--moe-cache-mib "$INK_MOE_CACHE_MIB" --moe-cache-cpu-share "${INK_MOE_CACHE_SHARE:-0.95}")

# INK_NO_GPU_RUN=1: start llama-server directly (already inside a gpu_run session, or a box without the shared GPU queue)
RUN=("$HOME/anime-pipeline/tools/gpu_run" --need "${INK_NEED:-10000}" --wait "${INK_WAIT:-3600}")
[ -n "${INK_NO_GPU_RUN:-}" ] && RUN=()
exec "${RUN[@]}" \
  "$BIN/llama-server" -m "$MODEL" --alias inkling-2-mini "${MMPROJ_ARGS[@]}" \
  -ngl 99 "${OT_ARGS[@]}" "${CACHE_ARGS[@]}" "${SPEC_ARGS[@]}" --fit off \
  -c "${INK_CONTEXT:-65536}" -np 1 -t "${INK_THREADS:-6}" \
  -b "${INK_BATCH:-2048}" -ub "$UB" "${LM_ARGS[@]}" \
  -fa on -ctk "$KV" -ctv "$KV" --jinja --reasoning-format deepseek \
  --temp 1.0 \
  --host 127.0.0.1 --port "${INK_PORT:-8085}" "${EXTRA[@]}" "$@"
