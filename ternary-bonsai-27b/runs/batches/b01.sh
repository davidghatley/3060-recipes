# b01: the card's consumer-GPU MTP preset on its release build (prism-b12128) vs controls on prism-b12232:
# no spec (32k f16, fa on, np 1, ub 512) / MTP n=3 p-min 0 / control / MTP n=2 / MTP n=3 p-min 0.1 / control.
# Decode x6 x256 at depth 0 (thinking off), x6 x512 thinking on; pp 8k x2; greedy 3 prompts x200 (thinking off).
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 6 --max 256 --pp 8000 --depths 0; python3 -I tools/srvtest.py --label $LABEL-think --think on --reps 6 --max 512 --depths 0; python3 -I tools/greedy.py --label $LABEL --out runs/greedy --max 200 --n 3 | cut -c1-160; tools/mem.sh $LABEL'
C="TB_CTX=32768 TB_KV=f16"
date; tools/srv.sh b01-card TB_PROFILE=card TB_BIN=/mnt/scratch/llama.cpp/prism-b12128-d7b289683/bin -- bash -c "$T"
date; tools/srv.sh b01-ctl-a $C TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b01-mtp3 $C TB_SPEC=mtp TB_DRAFT_N=3 -- bash -c "$T"
date; tools/srv.sh b01-ctl-b $C TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b01-mtp2 $C TB_SPEC=mtp TB_DRAFT_N=2 -- bash -c "$T"
date; tools/srv.sh b01-mtp3p1 $C TB_SPEC=mtp TB_DRAFT_N=3 TB_DRAFT_PMIN=0.1 -- bash -c "$T"
date; tools/srv.sh b01-ctl-c $C TB_SPEC=none -- bash -c "$T"
date
