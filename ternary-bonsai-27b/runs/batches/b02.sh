# b02: engines and packings, no speculation unless named. llama-server defaults (fit) on the fork, then
# control (PTQ1_0-mtp, fork b12232, 32k f16, np 1, ub 512) / Q2_0-mtp on stock master / Q2_0-mtp on the fork /
# control / PTQ1_0 on the card's release build b12128 / Q2_0 on master with MTP n=3 / control.
# Decode x6 x256 (thinking off) and x6 x512 (thinking on) at depth 0; pp 8k x2; greedy 3 x200.
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 6 --max 256 --pp 8000 --depths 0; python3 -I tools/srvtest.py --label $LABEL-think --think on --reps 6 --max 512 --depths 0; python3 -I tools/greedy.py --label $LABEL --out runs/greedy --max 200 --n 3 | cut -c1-160; tools/mem.sh $LABEL'
C="TB_CTX=32768 TB_KV=f16 TB_SPEC=none"
FORK=/mnt/scratch/llama.cpp/prism-b12232-f70247610/bin
date; tools/srv.sh b02-stock TB_PROFILE=stock -- bash -c "$T"
date; tools/srv.sh b02-ctl-a $C -- bash -c "$T"
date; tools/srv.sh b02-q2-master VARIANT=q2 $C -- bash -c "$T"
date; tools/srv.sh b02-q2-fork VARIANT=q2 TB_BIN=$FORK $C -- bash -c "$T"
date; tools/srv.sh b02-ctl-b $C -- bash -c "$T"
date; tools/srv.sh b02-rel TB_BIN=/mnt/scratch/llama.cpp/prism-b12128-d7b289683/bin $C -- bash -c "$T"
date; tools/srv.sh b02-q2-master-mtp3 VARIANT=q2 TB_CTX=32768 TB_KV=f16 TB_SPEC=mtp TB_DRAFT_N=3 -- bash -c "$T"
date; tools/srv.sh b02-ctl-c $C -- bash -c "$T"
date
