# b03: window probes on the fork, PTQ1_0-mtp: load + one decode after ~2k tokens of context + memory.
# A layout that loads can still fail on the first request, so each probe sends one.
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 1 --max 64 --depths 2000; tools/mem.sh $LABEL'
date; tools/srv.sh b03-262k-q4-ub512 TB_CTX=262144 TB_KV=q4_0 TB_UBATCH=512 TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b03-262k-q4-ub256 TB_CTX=262144 TB_KV=q4_0 TB_UBATCH=256 TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b03-262k-q4-mtp3-ub256 TB_CTX=262144 TB_KV=q4_0 TB_UBATCH=256 TB_SPEC=mtp TB_DRAFT_N=3 -- bash -c "$T"
date; tools/srv.sh b03-128k-q8-mtp3 TB_CTX=131072 TB_KV=q8_0 TB_SPEC=mtp TB_DRAFT_N=3 -- bash -c "$T"
date; tools/srv.sh b03-192k-q8-ub256 TB_CTX=196608 TB_KV=q8_0 TB_UBATCH=256 TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b03-64k-f16-mtp3 TB_CTX=65536 TB_KV=f16 TB_SPEC=mtp TB_DRAFT_N=3 -- bash -c "$T"
date; tools/srv.sh b03-96k-f16-mtp3 TB_CTX=98304 TB_KV=f16 TB_SPEC=mtp TB_DRAFT_N=3 -- bash -c "$T"
date; tools/srv.sh b03-128k-f16 TB_CTX=131072 TB_KV=f16 TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b03-q2-128k-q8 VARIANT=q2 TB_CTX=131072 TB_KV=q8_0 TB_SPEC=none -- bash -c "$T"
date; tools/srv.sh b03-q2-262k-q4-ub256 VARIANT=q2 TB_CTX=262144 TB_KV=q4_0 TB_UBATCH=256 TB_SPEC=none -- bash -c "$T"
date
