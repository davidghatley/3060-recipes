#!/usr/bin/env bash
# Run a tools/*.py script in the recipe's decoder env (isolated mode, offline, HF caches off the full / drive).
#   tools/py.sh tools/nli.py decode --tokens ...
export HF_HOME=/mnt/scratch/envs/nemotron-image/hf-home HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1 TOKENIZERS_PARALLELISM=false
exec "${NL_PY:-/mnt/scratch/envs/nemotron-image/bin/python}" -I "$@"
