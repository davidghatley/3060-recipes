#!/usr/bin/env bash
# Qwen3.8-27B in nari-labs' NariQ trellis format (3.0 or 2.5 bpw) all in VRAM on one RTX 3060 12 GB,
# on nari-labs' llama.cpp fork. OpenAI-compatible on 127.0.0.1:8109. See README.md / RESULTS.md; log in PLAN.md.
#   ./serve.sh                      default: VARIANT=2.5, the default profile
#   VARIANT=3.0 ./serve.sh          the card's default file (short window on a 12 GB card)
#   NQ_PROFILE=fast ./serve.sh      with the 0.8B draft model (3.0: 8k window; 2.5: same as default)
#   NQ_PROFILE=long ./serve.sh      the longest window that fits (2.5: 112k without the draft)
#   NQ_PROFILE=card ./serve.sh      the card's own command (-ngl 99 -c 131072 --jinja + its samplers; mmproj on)
#   NQ_PROFILE=stock ./serve.sh     what the fork's run.sh starts: -m FILE --min-p 0 (+ --mmproj --fit-target 2560); fit picks the rest
#   NQ_MMPROJ=1 ./serve.sh          the BF16 vision projector on the GPU (2.5 only, 32k, no draft)
#   NQ_MMPROJ=cpu ./serve.sh        the projector on the CPU (image encode slower, window kept)
#   NQ_THINK=off ./serve.sh         thinking off server-wide (per request: chat_template_kwargs.enable_thinking=false)
# Every knob has an NQ_* env override; extra args go to llama-server. Holds the shared GPU lock (gpu_run) while serving.
set -euo pipefail
W=/mnt/models/llm/qwen38-27b-nariq/nari-labs
FORK=/mnt/scratch/llama.cpp/nari-2644f7de4/bin
MMPROJ=$W/Qwen3.8-27B-NariQ-mmproj-BF16.gguf
VARIANT=${VARIANT:-2.5}
case "$VARIANT" in
  3.0|2.5) v_m=$W/Qwen3.8-27B-NariQ-${VARIANT}bpw.gguf ;;
  *) echo "VARIANT must be 3.0 or 2.5" >&2; exit 2 ;;
esac
PROFILE=${NQ_PROFILE:-default}
MM=${NQ_MMPROJ:-0}
# Profiles (RESULTS.md "Which config"). p_ctx=0 / p_fit=on: llama-server picks the window and layout itself.
# Windows are the largest that loaded with ~0.5 GB of the card left (PLAN.md b08/b09) and passed the near-window
# prefill, deep decode and needle gates. The 0.8B draft model and the projector on the GPU each cost window, so:
#   default  2.5: ngram-mod + 0.8B draft, q4_0 K/V, 64k     3.0: ngram-mod, q4_0 K/V, 40k
#   fast     both: ngram-mod + 0.8B draft, q4_0 K/V; 2.5 64k (same as default), 3.0 8k
#   long     2.5: ngram-mod, q4_0 K/V, 112k                  3.0: same as default (40k is the most that fits)
# NQ_MMPROJ=1 (projector on the GPU) fits only with 2.5 at 32k without the draft; NQ_MMPROJ=cpu keeps every window.
case "$PROFILE" in
  stock)   p_ctx=0;      p_kv=f16;  p_ub=512; p_fa=auto; p_fit=on;  p_spec=none;  MM=${NQ_MMPROJ:-1} ;;
  card)    p_ctx=131072; p_kv=f16;  p_ub=512; p_fa=auto; p_fit=off; p_spec=none; MM=${NQ_MMPROJ:-1} ;;
  default|fast|long)
    p_kv=q4_0; p_ub=256; p_fa=on; p_fit=off
    case "$PROFILE:$VARIANT" in
      default:2.5|fast:2.5) p_ctx=65536;  p_spec=both ;;
      default:3.0|long:3.0) p_ctx=40960;  p_spec=ngram ;;
      fast:3.0)             p_ctx=8192;   p_spec=both ;;
      long:2.5)             p_ctx=114688; p_spec=ngram ;;
    esac
    if [ "$MM" = 1 ]; then
      [ "$VARIANT" = 3.0 ] && { echo "the projector on the GPU does not fit next to the 3.0 bpw file; use NQ_MMPROJ=cpu" >&2; exit 2; }
      p_ctx=32768; p_spec=ngram
    fi ;;
  *) echo "NQ_PROFILE must be default, fast, long, card or stock" >&2; exit 2 ;;
esac
BIN=${NQ_BIN:-$FORK}
MODEL=${NQ_MODEL:-$v_m}
[ -f "$MODEL" ] || { echo "model file not found: $MODEL" >&2; exit 2; }
CTX=${NQ_CTX:-$p_ctx}
KV=${NQ_KV:-$p_kv}
KV_V=${NQ_KV_V:-$KV}
CTX_ARGS=(-c "$CTX"); [ "$CTX" = 0 ] && CTX_ARGS=()
NGL_ARGS=(-ngl "${NQ_NGL:-99}"); [ "$PROFILE" = stock ] && [ -z "${NQ_NGL:-}" ] && NGL_ARGS=()
NP_ARGS=(-np "${NQ_NP:-1}"); case "$PROFILE" in stock|card) [ -z "${NQ_NP:-}" ] && NP_ARGS=() ;; esac
FIT_ARGS=(--fit "${NQ_FIT:-$p_fit}")
MM_ARGS=(--no-mmproj); [ "$MM" = 1 ] && MM_ARGS=(--mmproj "$MMPROJ"); [ "$MM" = cpu ] && MM_ARGS=(--mmproj "$MMPROJ" --no-mmproj-offload)
# Speculation (NQ_SPEC): ngram-mod drafts from text already in the context (free: no model, ~0.1 GB); draft uses a
# separate small model with its own embedding and head (NQ_DRAFT=path; the fork refuses drafters such as DFlash
# that would share the target's trellis-coded embedding/head); both = ngram-mod first, then the draft model.
# Default draft: a Q4_K_M requant of ggml-org/Qwen3.5-0.8B-GGUF Q8_0 (tools/make_draft.sh), K/V q4_0 (PLAN.md b11).
DRAFT=${NQ_DRAFT:-/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf}
DRAFT_ARGS=(-md "$DRAFT" -ngld 99 --spec-draft-n-max "${NQ_DRAFT_N:-8}" --spec-draft-n-min "${NQ_DRAFT_NMIN:-0}"
            --spec-draft-p-min "${NQ_DRAFT_PMIN:-0.75}" -ctkd "${NQ_KV_DRAFT:-q4_0}" -ctvd "${NQ_KV_DRAFT:-q4_0}")
case "${NQ_SPEC:-$p_spec}" in
  none)  SPEC_ARGS=() ;;
  ngram) SPEC_ARGS=(--spec-type ngram-mod) ;;
  draft) SPEC_ARGS=(--spec-type draft-simple "${DRAFT_ARGS[@]}") ;;
  both)  SPEC_ARGS=(--spec-type ngram-mod,draft-simple "${DRAFT_ARGS[@]}") ;;
  *) echo "NQ_SPEC must be none, ngram, draft or both" >&2; exit 2 ;;
esac
# Sampling: the card's thinking-mode settings (temp 1.0, top-p 0.95, top-k 20, min-p 0, no penalties).
SAMP=${NQ_SAMPLING:---temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 --repeat-penalty 1.0 --presence-penalty 0}
THINK=${NQ_THINK:-on}
COMMON=(-t "${NQ_THREADS:-6}" -b "${NQ_BATCH:-2048}" -ub "${NQ_UBATCH:-$p_ub}" -fa "${NQ_FA:-$p_fa}" -ctk "$KV" -ctv "$KV_V")
JINJA=(--jinja)
REASON=(--reasoning-format deepseek --reasoning "$THINK")
if [ "$PROFILE" = card ]; then
  # The card's command as published: llama-server -m … --mmproj … -ngl 99 -c 131072 --jinja --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0
  COMMON=(); FIT_ARGS=(); SAMP="--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0"; [ -z "${NQ_THINK:-}" ] && REASON=()
elif [ "$PROFILE" = stock ]; then
  # nariq/run.sh: llama-server -m FILE --min-p 0 [--mmproj FILE --fit-target 2560] (the GGUF carries the other samplers)
  COMMON=(); FIT_ARGS=(); [ "$MM" = 1 ] && FIT_ARGS=(--fit-target 2560); SAMP="--min-p 0"; JINJA=()
  [ -z "${NQ_THINK:-}" ] && REASON=()
fi

export LD_LIBRARY_PATH="/mnt/scratch/envs/llama-build-cuda/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# Everything sits in VRAM, but the mmap'd file still counts in the page cache that memcap sees (AGENTS.md traps).
export GPU_RUN_MEM=${GPU_RUN_MEM:-24G}
# NQ_NO_GPU_RUN=1: start llama-server directly (already inside a gpu_run session, see tools/gpu_batch.sh)
RUN=("$HOME/anime-pipeline/tools/gpu_run" --free --need "${NQ_NEED:-10400}" --wait "${NQ_WAIT:-3600}")
[ -n "${NQ_NO_GPU_RUN:-}" ] && RUN=()
CMD=("$BIN/llama-server" -m "$MODEL" --alias "${NQ_ALIAS:-qwen38-27b-nariq}" "${MM_ARGS[@]}"
  "${NGL_ARGS[@]}" "${FIT_ARGS[@]}" "${CTX_ARGS[@]}" "${NP_ARGS[@]}" "${COMMON[@]}" "${SPEC_ARGS[@]}"
  "${JINJA[@]}" "${REASON[@]}" $SAMP
  --host 127.0.0.1 --port "${NQ_PORT:-8109}" ${NQ_EXTRA:-} "$@")
if [ "${NQ_DRY:-}" = 1 ]; then printf '%q ' "${CMD[@]}"; echo; exit 0; fi
exec "${RUN[@]}" prlimit --core=0 "${CMD[@]}"
