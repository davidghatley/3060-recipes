# b16: long profile (192k q4_0 + MTP n=3, ub 256): prefill 8k/32k, decode at 0 and ~180k, think-on decode.
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 6 --max 256 --pp 8000,32000 --depths 0,180000; python3 -I tools/srvtest.py --label $LABEL-think --think on --reps 6 --max 512 --depths 0; tools/mem.sh $LABEL'
date; tools/srv.sh b16-long TB_PROFILE=long -- bash -c "$T"
date
