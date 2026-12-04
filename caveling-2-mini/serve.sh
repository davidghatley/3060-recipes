#!/usr/bin/env bash
# Caveling-2-Mini (caveman-so's concise-reasoning finetune of Inkling-2-Mini): picks the weights for a VARIANT, then execs
# ../inkling-2-mini/serve.sh, so engine build, expert placement, context and KV settings come from the base recipe.
# Engine: the base recipe's default build, stock llama.cpp master f6d944f6d.
#   VARIANT=attnq8  caveman-so's NVFP4-attnQ8 GGUF: the checkpoint's own NVFP4 experts, finetuned attention in Q8_0  [default]
#   VARIANT=nvfp4   the same with attention in BF16 (0.6 GB more on the GPU; did not load on this layout, RESULTS.md)
#   VARIANT=base    base Inkling-2-Mini with the same NVFP4 experts (the control for the token-count comparison)
# Profiles (CAV_PROFILE):
#   default  48k window, ubatch 512: the largest measured config that loads and passes a 46k prompt with ~1.85 GB of the
#            card held by the desktop (28.4 tok/s, 355 prefill; RESULTS.md)
#   roomy    the base recipe's 64k window and ubatch 1024. Needs the desktop near 0.95 GB of the card; not measured for Caveling
# Env overrides:
#   CAV_SPEC=dspark   the model's DSpark drafter (dspark-Caveling-2-Mini-Q8_0.gguf), CAV_DRAFT_N draft tokens (default 2)
#   CAV_MMPROJ=1      load the image projector
#   and everything the base serve.sh honours (INK_MODEL, INK_PORT, INK_BIN, INK_PLACEMENT, INK_OT, INK_UBATCH, INK_CONTEXT,
#   INK_KV, INK_LOAD_MODE, INK_NO_GPU_RUN, ...). Extra args are passed to llama-server.
set -euo pipefail
HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
C=/mnt/models/llm/caveling-2-mini
B=/mnt/models/llm/inkling-2-mini
VARIANT=${VARIANT:-attnq8}
case "$VARIANT" in
  attnq8) d_model=$C/Caveling-2-Mini-NVFP4-attnQ8.gguf; d_mmproj=$C/mmproj-Caveling-2-Mini-BF16.gguf ;;
  nvfp4) d_model=$C/Caveling-2-Mini-NVFP4.gguf; d_mmproj=$C/mmproj-Caveling-2-Mini-BF16.gguf ;;
  base)  d_model=$B/own/Inkling-2-Mini-NVFP4.gguf; d_mmproj=$B/mmproj-Inkling-2-Mini-Q8_0.gguf ;;
  *) echo "VARIANT must be attnq8, nvfp4 or base" >&2; exit 2 ;;
esac
export INK_MODEL=${INK_MODEL:-$d_model}
export INK_BUILD=${INK_BUILD:-master}
export INK_PORT=${INK_PORT:-8111}
case "${CAV_PROFILE:-default}" in
  default) export INK_CONTEXT=${INK_CONTEXT:-49152}; [ "${CAV_SPEC:-none}" = none ] && export INK_UBATCH=${INK_UBATCH:-${CAV_UBATCH:-512}} ;;
  roomy) ;;
  *) echo "CAV_PROFILE must be default or roomy" >&2; exit 2 ;;
esac
[ -n "${CAV_UBATCH:-}" ] && export INK_UBATCH=${INK_UBATCH:-$CAV_UBATCH}
ARGS=()
case "${CAV_SPEC:-none}" in
  none) ;;
  dspark) export INK_UBATCH=${INK_UBATCH:-128}
          ARGS+=(--spec-draft-model "${CAV_DRAFT:-$C/dspark-Caveling-2-Mini-Q8_0.gguf}" --spec-type draft-dspark
                 --spec-draft-n-max "${CAV_DRAFT_N:-2}" --spec-draft-ngl 99) ;;
  *) echo "CAV_SPEC must be none or dspark" >&2; exit 2 ;;
esac
[ -n "${CAV_EXTRA:-}" ] && ARGS+=($CAV_EXTRA)
[ -n "${CAV_MMPROJ:-}" ] && export INK_MMPROJ=${INK_MMPROJ:-$d_mmproj}
exec "$HERE/../inkling-2-mini/serve.sh" ${ARGS[@]+"${ARGS[@]}"} "$@"
