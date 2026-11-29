# b18: full profile (262k q4_0, no MTP, ub 256): decode at 0 and ~241k, needle at 50% (131k), pp 8k/32k.
cd "$(dirname "$0")/../.."
date; tools/srv.sh b18-full TB_PROFILE=full -- bash -c 'python3 -I tools/srvtest.py --label $LABEL --reps 6 --max 256 --pp 8000,32000 --depths 0,241000 --needles 131072; tools/mem.sh $LABEL'
date
