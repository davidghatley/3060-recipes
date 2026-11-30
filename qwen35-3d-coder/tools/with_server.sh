#!/usr/bin/env bash
# Start serve.sh (env overrides as given, e.g. QC_SPEC=draft-mtp QC_BIN=...) on port $QC_PORT (default 8090), run a
# command against it, then stop the server with SIGINT and wait for it to exit.
#   QC_SPEC=draft-mtp tools/with_server.sh runs/x-server.log -- python3 -I tools/mtp_repro.py gen ...
# The server is found as a child of our own launcher, never by port: while we queue for the GPU lock, another
# session's server can answer on the same port. If we give up or are killed while still queued, the whole launcher
# tree is ended so no server starts later with nobody to stop it.
set -uo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"
log=$1; shift; [ "${1:-}" = "--" ] && shift
export QC_PORT=${QC_PORT:-8090}
source "$ROOT/../scripts/lib_server.sh"
server_comm=llama-server
server_start "$log" ./serve.sh
server_wait "$(( ${QC_GPU_WAIT:-120} + 900 ))" 1 server_healthy "$QC_PORT" ||
  { echo "server did not come up (see $log)"; exit 1; }
echo "server pid $(server_pids) spec=${QC_SPEC:-none} bin=${QC_BIN:-default} $(nvidia-smi --query-gpu=memory.used,temperature.gpu --format=csv,noheader)"
"$@"; rc=$?
server_stop
echo "command exit $rc"
exit $rc
