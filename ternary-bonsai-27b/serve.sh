#!/usr/bin/env bash
# PrismML Ternary Bonsai 2.5 27B (Qwen3.8-27B, ternary weights, 1.75 bpw) all in VRAM on one RTX 3060 12 GB.
# OpenAI-compatible on 127.0.0.1:8108. See README.md / RESULTS.md; experiment log in PLAN.md.
#   ./serve.sh                       default profile on the base PTQ1_0-mtp file (PrismML fork)
#   TB_PROFILE=long ./serve.sh       192k window, q4_0 K/V, MTP (lossy K/V, see RESULTS.md)
#   TB_PROFILE=full ./serve.sh       the full native 262k window, q4_0 K/V, no MTP (does not fit with it)
#   TB_PROFILE=card ./serve.sh       the command from prism-ml's consumer-GPU MTP preset (16k, MTP n=3, p-min 0)
#   TB_PROFILE=stock ./serve.sh      plain llama-server defaults (fit picks window, layers, slots) + --jinja
#   VARIANT=q2 ./serve.sh            Q2_0-mtp file on stock llama.cpp master (no fork needed)
#   VARIANT=uncensored ./serve.sh    AtomicChat's baked uncensored PTQ1_0 (no MTP head in that file)
#   VARIANT=uncensored-mtp ./serve.sh  the same weights + prism-ml's MTP head (local graft: tools/graft_mtp.py)
#   VARIANT=lora ./serve.sh          base PTQ1_0-mtp + AtomicChat's uncensored LoRA at runtime (scale 1.25)
#   TB_MMPROJ=1 ./serve.sh           also load the vision projector (image input)
# Every knob has a TB_* env override; extra args go to llama-server. Holds the shared GPU lock (gpu_run) while serving.
set -euo pipefail
W=/mnt/models/llm/ternary-bonsai-27b
FORK=/mnt/scratch/llama.cpp/prism-b12232-f70247610/bin
MASTER=/mnt/scratch/llama.cpp/master-225a5345b/bin
PTQ=$W/prism-ml/Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf
Q2=$W/prism-ml/Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf
UNC=$W/atomicchat/Ternary-Bonsai-2.5-27B-Uncensored-PTQ1_0.gguf
# Local copy: the PTQ1_0-mtp file with AtomicChat's 36 edited matrices copied in (tools/graft_mtp.py, verified byte-identical)
UNCMTP=${TB_UNCMTP:-$W/local/Ternary-Bonsai-2.5-27B-Uncensored-PTQ1_0-mtp-graft-local.gguf}
LORA=$W/atomicchat/Ternary-Bonsai-2.5-27B-Uncensored-LoRA.gguf
MMPROJ=$W/prism-ml/Ternary-Bonsai-2.5-27B-mmproj-Q8_0.gguf

# Variant: file, engine, whether the file has an MTP head, LoRA
v_lora=()
case "${VARIANT:-base}" in
  base)       v_m=$PTQ; v_bin=$FORK;   v_mtp=1 ;;
  q2)         v_m=$Q2;  v_bin=$MASTER; v_mtp=1 ;;
  uncensored) v_m=$UNC; v_bin=$FORK;   v_mtp=0 ;;
  uncensored-mtp) v_m=$UNCMTP; v_bin=$FORK; v_mtp=1 ;;
  lora)       v_m=$PTQ; v_bin=$FORK;   v_mtp=1; v_lora=(--lora-scaled "$LORA:${TB_LORA_SCALE:-1.25}") ;;
  *) echo "VARIANT must be base, q2, uncensored, uncensored-mtp or lora" >&2; exit 2 ;;
esac

# Profiles (PLAN.md rows). p_ctx=0 / p_fit=on: llama-server picks the window and layout itself (stock).
case "${TB_PROFILE:-default}" in
  stock)   p_ctx=0;      p_kv=f16;  p_ub=512; p_fa=auto; p_fit=on;  p_spec=none; p_n=3; p_pmin=0 ;;
  card)    p_ctx=16384;  p_kv=f16;  p_ub=512; p_fa=on;   p_fit=off; p_spec=mtp;  p_n=3; p_pmin=0 ;;
  default) p_ctx=98304;  p_kv=q8_0; p_ub=512; p_fa=on;   p_fit=off; p_spec=mtp;  p_n=3; p_pmin=0 ;;
  long)    p_ctx=196608; p_kv=q4_0; p_ub=256; p_fa=on;   p_fit=off; p_spec=mtp;  p_n=3; p_pmin=0 ;;
  full)    p_ctx=262144; p_kv=q4_0; p_ub=256; p_fa=on;   p_fit=off; p_spec=none; p_n=3; p_pmin=0 ;;
  *) echo "TB_PROFILE must be default, long, full, card or stock" >&2; exit 2 ;;
esac
# Smaller windows where the profile's does not fit (b12): the Q2_0 file is 1.6 GB larger; the mmproj adds 0.6 GB.
case "${VARIANT:-base}:${TB_PROFILE:-default}" in
  q2:default) p_ctx=49152 ;;
  q2:long)    p_ctx=98304 ;;
  q2:full)    p_ctx=131072 ;;
esac
if [ "${TB_MMPROJ:-0}" = 1 ] && [ "${VARIANT:-base}" != q2 ]; then
  case "${TB_PROFILE:-default}" in default) p_ctx=65536 ;; long) p_ctx=131072 ;; full) p_ctx=196608 ;; esac
fi
BIN=${TB_BIN:-$v_bin}
MODEL=${TB_MODEL:-$v_m}
[ -f "$MODEL" ] || { echo "model file not found: $MODEL (uncensored-mtp: run tools/graft_mtp.py first, see README)" >&2; exit 2; }
CTX=${TB_CTX:-$p_ctx}
KV=${TB_KV:-$p_kv}
KV_V=${TB_KV_V:-$KV}
SPEC=${TB_SPEC:-$p_spec}
[ "$v_mtp" = 0 ] && [ "$SPEC" = mtp ] && SPEC=none     # the uncensored file has no MTP head
NGL_ARGS=(-ngl "${TB_NGL:-99}"); [ "${TB_PROFILE:-default}" = stock ] && [ -z "${TB_NGL:-}" ] && NGL_ARGS=()
CTX_ARGS=(-c "$CTX"); [ "$CTX" = 0 ] && CTX_ARGS=()
SPEC_ARGS=()
case "$SPEC" in
  none) ;;
  # -ctkd/-ctvd: the MTP context's own K/V (one layer) is f16 unless set; it follows the main K/V type by default.
  mtp) SPEC_ARGS=(--spec-type draft-mtp --spec-draft-n-min 0 --spec-draft-n-max "${TB_DRAFT_N:-$p_n}" --spec-draft-p-min "${TB_DRAFT_PMIN:-$p_pmin}"
         -ctkd "${TB_KV_DRAFT:-$KV}" -ctvd "${TB_KV_DRAFT:-$KV_V}") ;;
  *) echo "TB_SPEC must be none or mtp" >&2; exit 2 ;;
esac
NP_ARGS=(-np "${TB_NP:-1}"); [ "${TB_PROFILE:-default}" = stock ] && [ -z "${TB_NP:-}" ] && NP_ARGS=()
MM_ARGS=(--no-mmproj); [ "${TB_MMPROJ:-0}" = 1 ] && MM_ARGS=(--mmproj "$MMPROJ")
# Sampling: the card's thinking-mode settings (temp 1.0, top-p 0.95, top-k 20, min-p 0, no penalties).
SAMP=${TB_SAMPLING:---temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 --repeat-penalty 1.0 --presence-penalty 0}
THINK=${TB_THINK:-on}

export LD_LIBRARY_PATH="/mnt/scratch/envs/llama-build-cuda/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# Everything sits in VRAM; the mmap'd file still counts in the page cache that memcap sees (AGENTS.md traps).
export GPU_RUN_MEM=${GPU_RUN_MEM:-24G}
# TB_NO_GPU_RUN=1: start llama-server directly (already inside a gpu_run session, see tools/gpu_batch.sh)
RUN=("$HOME/anime-pipeline/tools/gpu_run" --free --need "${TB_NEED:-10000}" --wait "${TB_WAIT:-3600}")
[ -n "${TB_NO_GPU_RUN:-}" ] && RUN=()
CMD=("$BIN/llama-server" -m "$MODEL" --alias "${TB_ALIAS:-ternary-bonsai-27b}" "${MM_ARGS[@]}" "${v_lora[@]}"
  "${NGL_ARGS[@]}" --fit "${TB_FIT:-$p_fit}" "${CTX_ARGS[@]}" "${NP_ARGS[@]}" -t "${TB_THREADS:-6}"
  -b "${TB_BATCH:-2048}" -ub "${TB_UBATCH:-$p_ub}" -fa "${TB_FA:-$p_fa}" -ctk "$KV" -ctv "$KV_V"
  "${SPEC_ARGS[@]}"
  --jinja --reasoning-format deepseek --reasoning "$THINK" $SAMP
  --host 127.0.0.1 --port "${TB_PORT:-8108}" ${TB_EXTRA:-} "$@")
if [ "${TB_DRY:-}" = 1 ]; then printf '%q ' "${CMD[@]}"; echo; exit 0; fi
exec "${RUN[@]}" prlimit --core=0 "${CMD[@]}"
