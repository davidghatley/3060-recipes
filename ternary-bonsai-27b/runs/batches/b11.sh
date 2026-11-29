# b11: window with MTP, draft K/V following the main type (b09: 112k q8_0 and 224k q4_0 fail by 150-180 MiB).
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 3 --max 128 --depths 2000; tools/mem.sh $LABEL'
M="TB_SPEC=mtp TB_DRAFT_N=3"
date; tools/srv.sh b11-96k-q8-mtp TB_CTX=98304 TB_KV=q8_0 $M -- bash -c "$T"
date; tools/srv.sh b11-104k-q8-mtp-ub256 TB_CTX=106496 TB_KV=q8_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b11-192k-q4-mtp-ub256 TB_CTX=196608 TB_KV=q4_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b11-208k-q4-mtp-ub256 TB_CTX=212992 TB_KV=q4_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b11-192k-q4-mtp TB_CTX=196608 TB_KV=q4_0 $M -- bash -c "$T"
date
