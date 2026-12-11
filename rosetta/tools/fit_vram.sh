#!/usr/bin/env bash
# Stand in for a busier card: hold BALLAST MiB of VRAM, then run one tools/run.sh test, then release it.
#   tools/fit_vram.sh <ballast MiB> <label> <mode>      (VARIANT, ROS_PROFILE, INK_* pass through)
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mib=${1:?ballast MiB}; label=${2:?label}; mode=${3:?mode}
python3 -I "${BALLAST_PY:-$HOME/.claude/skills/fit-check/scripts/vram_ballast.py}" "$mib" & bp=$!
trap 'kill $bp 2>/dev/null || true' EXIT
sleep 5
nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader > "$R/runs/$label-vram-before.txt"
INK_NEED=${INK_NEED:-8500} INK_WAIT=${INK_WAIT:-1800} "$R/tools/run.sh" "$label" "$mode" || echo "$label: run failed (exit $?)"
