# b08: largest window with MTP n=3 per K/V type (b03: 64k f16 + MTP failed by 256 MiB, 128k q8_0 + MTP by 280 MiB,
# 262k q4_0 + MTP by 600 MiB; 262k q4_0 without MTP fits). One decode after ~2k tokens + memory per probe.
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 1 --max 64 --depths 2000; tools/mem.sh $LABEL'
M="TB_SPEC=mtp TB_DRAFT_N=3"
date; tools/srv.sh b08-64k-f16-mtp-ub256 TB_CTX=65536 TB_KV=f16 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b08-56k-f16-mtp TB_CTX=57344 TB_KV=f16 $M -- bash -c "$T"
date; tools/srv.sh b08-128k-q8-mtp-ub256 TB_CTX=131072 TB_KV=q8_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b08-112k-q8-mtp TB_CTX=114688 TB_KV=q8_0 $M -- bash -c "$T"
date; tools/srv.sh b08-224k-q4-mtp-ub256 TB_CTX=229376 TB_KV=q4_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b08-192k-q4-mtp-ub256 TB_CTX=196608 TB_KV=q4_0 TB_UBATCH=256 $M -- bash -c "$T"
date; tools/srv.sh b08-192k-q4-mtp TB_CTX=196608 TB_KV=q4_0 $M -- bash -c "$T"
date; tools/srv.sh b08-128k-q8-ub256 TB_CTX=131072 TB_KV=q8_0 TB_UBATCH=256 TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b08-160k-q8-ub256 TB_CTX=163840 TB_KV=q8_0 TB_UBATCH=256 TB_SPEC=none -- bash -c "$T"
date
