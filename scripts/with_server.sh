#!/usr/bin/env bash
# Start a recipe's serve script, wait until OUR server is healthy, run a test command, then stop the server cleanly.
# Generalised from inkling-2-mini/tools/serverrun.sh so new recipes don't each carry a copy.
#
#   PORT=8101 scripts/with_server.sh <label> <serve-script> <logdir> [serve args...] -- <test command...>
#
# The serve script must listen on 127.0.0.1:$PORT (export whatever env var it reads before calling this) and should
# go through gpu_run itself. The test command runs with PORT and LABEL exported.
#   READY_WAIT=7200   seconds to wait for load (includes time queued for the GPU lock)
#   READY_RE=...      regex the server log must contain before health is trusted (default: llama-server's listen line)
#   SERVER_COMM=...   process name of the server to signal (default llama-server)
set -euo pipefail
label=${1:?label}; serve=${2:?serve script}; logdir=${3:?log dir}; shift 3
sargs=(); while [ $# -gt 0 ] && [ "$1" != "--" ]; do sargs+=("$1"); shift; done
[ "${1:-}" = "--" ] && shift
[ $# -gt 0 ] || { echo "no test command after --" >&2; exit 2; }
: "${PORT:?set PORT (each recipe has its own test port)}"
export PORT LABEL=$label
source "$(dirname -- "${BASH_SOURCE[0]}")/lib_server.sh"
server_comm=${SERVER_COMM:-llama-server}
re=${READY_RE:-"listening on http://127\\.0\\.0\\.1:$PORT\$"}
mkdir -p "$logdir"; log="$logdir/server-$label.log"
server_start "$log" "$serve" "${sargs[@]}"
ready() { grep -Eq "$re" "$log" && server_healthy "$PORT"; }
t0=$(date +%s)
if ! server_wait "${READY_WAIT:-7200}" 1 ready; then
  echo "$label: server did not become ready (see $log)" >&2
  tail -20 "$log"
  exit 1
fi
echo "$label ready after $(( $(date +%s) - t0 )) s (includes any GPU-queue wait); vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"
"$@"
echo "$label done; vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"
