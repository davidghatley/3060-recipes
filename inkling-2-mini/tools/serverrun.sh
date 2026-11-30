#!/usr/bin/env bash
# Start serve.sh with the given env overrides, wait for health, run servertest.py, then stop the server cleanly.
#   INK_CPU_MOE=12 tools/serverrun.sh <label> [servertest args...] [-- extra llama-server args]
#   INK_SERVE=<other serve script> and INK_LOGDIR=<dir> are optional overrides.
#   INK_TEST="<shell command>" runs instead of srvtest.py (from the recipe dir), e.g. the smoke test.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
label=${1:?label}; shift
targs=(); sargs=()
while [ $# -gt 0 ]; do
  if [ "$1" = "--" ]; then shift; sargs=("$@"); break; fi
  targs+=("$1"); shift
done
SERVE=${INK_SERVE:-$ROOT/serve.sh}
# Test runs use their own port (other sessions on this box serve on 8081, 8085 and 8091); serve.sh, srvtest.py and codeeval.py read INK_PORT.
export INK_PORT=${INK_PORT:-8097}
log="${INK_LOGDIR:-$ROOT/runs}/server-$label.log"
source "$ROOT/../scripts/lib_server.sh"
server_comm=llama-server
server_start "$log" "$SERVE" "${sargs[@]}"
if ! server_wait "${INK_READY_WAIT:-7200}" 1 server_healthy "$INK_PORT"; then
  echo "$label: server did not become ready (see $log)" >&2
  tail -20 "$log"
  exit 1
fi
echo "$label ready; vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"
if [ -n "${INK_TEST:-}" ]; then (cd "$ROOT" && eval "$INK_TEST"); else python3 -I "$ROOT/tools/srvtest.py" --label "$label" "${targs[@]}"; fi
echo "$label done; vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"
