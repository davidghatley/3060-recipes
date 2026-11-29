# b19: full profile needle at ~95% of 262,144 (cold prefill of ~248k tokens = near-window prefill and TTFT).
cd "$(dirname "$0")/../.."
date; tools/srv.sh b19-full TB_PROFILE=full -- bash -c 'python3 -I tools/srvtest.py --label $LABEL --reps 0 --depths "" --needles 248500; python3 -I tools/srvtest.py --label $LABEL-think --think on --reps 6 --max 512 --depths 0; tools/mem.sh $LABEL'
date
