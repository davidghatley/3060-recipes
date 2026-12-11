#!/usr/bin/env bash
# Rosetta (rexion-ai's decompilation LoRA for Inkling-2-Mini) on llama-server: picks the weights for a VARIANT, then execs
# ../inkling-2-mini/serve.sh, so engine build, expert placement, context and KV settings come from the base recipe.
# Engine: the base recipe's default build, stock llama.cpp master f6d944f6d. OpenAI-compatible on 127.0.0.1:8113.
#   VARIANT=merged  Rosetta-IQ4_NL.gguf: the adapter folded into Inkling-2-Mini and quantized in ggml-org's IQ4_NL layout
#                   (tools/build.sh makes it; same tensor types and sizes as the base file, so the base layout fits)  [default]
#   VARIANT=base    ggml-org's Inkling-2-Mini-IQ4_NL.gguf, no adapter (the control)
# Profiles (ROS_PROFILE):
#   default  48k window, ubatch 512: loads with 1.8 GB of the card held by a desktop (the base recipe's 64k / ubatch 1024
#            did not: 1330 MiB short at load, runs/fit0-base-64k-ub1024.txt)
#   roomy    the base recipe's 64k window and ubatch 1024, for a card with under ~1 GB taken
#   tight    default, with one loop-core layer fewer on the card (experts of layers 6-16, not 6-17): frees ~0.45 GB
# Reasoning effort is per request: chat_template_kwargs {"reasoning_effort": 0.35 | 0.55 | 0.95} are the paper's low,
# medium and high. tools/decompile.py builds Rosetta's prompt and sets it.
# Env overrides: everything the base serve.sh honours (INK_MODEL, INK_PORT, INK_BIN, INK_PLACEMENT, INK_OT, INK_UBATCH,
# INK_CONTEXT, INK_KV, INK_LOAD_MODE, INK_SPEC, INK_NO_GPU_RUN, ...). Extra args are passed to llama-server.
set -euo pipefail
HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
VARIANT=${VARIANT:-merged}
case "$VARIANT" in
  merged) d_model=/mnt/models/llm/rosetta/local/Rosetta-IQ4_NL.gguf; alias=rosetta ;;
  base)   d_model=/mnt/models/llm/inkling-2-mini/Inkling-2-Mini-IQ4_NL.gguf; alias=inkling-2-mini ;;
  *) echo "VARIANT must be merged or base" >&2; exit 2 ;;
esac
export INK_MODEL=${INK_MODEL:-$d_model}
export INK_BUILD=${INK_BUILD:-master}
export INK_PORT=${INK_PORT:-8113}
case "${ROS_PROFILE:-default}" in
  default) export INK_CONTEXT=${INK_CONTEXT:-49152} INK_UBATCH=${INK_UBATCH:-512} ;;
  roomy)   export INK_CONTEXT=${INK_CONTEXT:-65536} INK_UBATCH=${INK_UBATCH:-1024} ;;
  tight)   export INK_CONTEXT=${INK_CONTEXT:-49152} INK_UBATCH=${INK_UBATCH:-512}
           export INK_OT=${INK_OT:-'blk\.([0-5]|1[7-9]|2[0-3])\.ffn_.*_exps=CPU'} ;;
  *) echo "ROS_PROFILE must be default, roomy or tight" >&2; exit 2 ;;
esac
exec "$HERE/../inkling-2-mini/serve.sh" --alias "${ROS_ALIAS:-$alias}" "$@"   # a later --alias replaces the base script's
