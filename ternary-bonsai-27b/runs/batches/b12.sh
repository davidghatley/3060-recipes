# b12: fit probes for the Q2_0 variant on master (1.6 GB larger file) and for image input (mmproj +0.63 GB).
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 3 --max 128 --depths 2000; tools/mem.sh $LABEL'
I='python3 -I tools/image_test.py --label $LABEL | grep -E "found|answer"; tools/mem.sh $LABEL'
date; tools/srv.sh b12-q2-48k-q8-mtp VARIANT=q2 TB_CTX=49152 TB_KV=q8_0 TB_SPEC=mtp -- bash -c "$T"
date; tools/srv.sh b12-q2-96k-q4-mtp-ub256 VARIANT=q2 TB_CTX=98304 TB_KV=q4_0 TB_UBATCH=256 TB_SPEC=mtp -- bash -c "$T"
date; tools/srv.sh b12-q2-160k-q4-ub256 VARIANT=q2 TB_CTX=163840 TB_KV=q4_0 TB_UBATCH=256 TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b12-default-mmproj TB_MMPROJ=1 -- bash -c "$I"
date; tools/srv.sh b12-64k-q8-mmproj TB_MMPROJ=1 TB_CTX=65536 -- bash -c "$I"
date; tools/srv.sh b12-full-mmproj TB_PROFILE=full TB_MMPROJ=1 TB_CTX=196608 -- bash -c "$I"
date
