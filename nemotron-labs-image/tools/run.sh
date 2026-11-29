#!/usr/bin/env bash
# One server start + one gate mode:  tools/run.sh <label> <mode> [serve.sh args...]
#   NL_* env passes through to serve.sh. Port 8107. Inside tools/batch.sh, serve.sh skips its own gpu_run.
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
label=${1:?label}; mode=${2:?mode}; shift 2
# quiet-host guard: the experts are read by CPU threads, so outside CPU load moves tok/s (b04: loadavg 16 halved it).
# Wait up to QUIET_WAIT s (default 900) for the 1-min load average to drop below QUIET_LOAD (default 3.5).
w=0; while awk -v m="${QUIET_LOAD:-3.5}" '{exit !($1 >= m)}' /proc/loadavg && [ "$w" -lt "${QUIET_WAIT:-900}" ]; do
  [ "$w" = 0 ] && echo "$label: waiting for a quiet host (loadavg $(cut -d' ' -f1 /proc/loadavg))"; sleep 15; w=$((w + 15)); done
export PORT=${PORT:-8107} NL_PORT=${PORT:-8107}
python3 -I -c 'import json,os,sys,time; print(json.dumps({"label": sys.argv[1], "case": "env", "t": int(time.time()), "env": {k: v for k, v in os.environ.items() if k.startswith("NL_") or k in ("GPU_RUN_MEM",)}, "args": sys.argv[2:]}))' "$label" "$@" >> "$R/runs/ledger.jsonl"
exec prlimit --core=0 "$R/../scripts/with_server.sh" "$label" "${SERVE:-$R/serve.sh}" "$R/runs" "$@" -- "$R/tools/gate.sh" "$mode"
