# b09: windows with MTP when the MTP context's K/V follows the main type (-ctkd/-ctvd, b08 showed it is f16 otherwise).
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 3 --max 128 --depths 2000; tools/mem.sh $LABEL'
M="TB_SPEC=mtp TB_DRAFT_N=3"
date; tools/srv.sh b09-262k-q4-mtp-ub256 TB_CTX=262144 TB_KV=q4_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b09-224k-q4-mtp-ub256 TB_CTX=229376 TB_KV=q4_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b09-128k-q8-mtp-ub256 TB_CTX=131072 TB_KV=q8_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b09-128k-q8-mtp TB_CTX=131072 TB_KV=q8_0 $M -- bash -c "$T"
date; tools/srv.sh b09-112k-q8-mtp TB_CTX=114688 TB_KV=q8_0 $M -- bash -c "$T"
date; tools/srv.sh b09-56k-f16-mtp-ctl TB_CTX=57344 TB_KV=f16 $M -- bash -c "$T"
date
