# b10: K/V type under MTP n=3 at the same 56k window, decode at depth 0 and ~48k (x6 x256, think off), pp 32k.
# heretic (same arch, master) saw f16 +19% over q8_0 at 58k with MTP; recheck on the fork with -ctkd/-ctvd following.
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 6 --max 256 --pp 32000 --depths 0,48000; tools/mem.sh $LABEL'
M="TB_CTX=57344 TB_SPEC=mtp TB_DRAFT_N=3"
date; tools/srv.sh b10-f16-a $M TB_KV=f16 -- bash -c "$T"
date; tools/srv.sh b10-q8 $M TB_KV=q8_0 -- bash -c "$T"
date; tools/srv.sh b10-f16-b $M TB_KV=f16 -- bash -c "$T"
date; tools/srv.sh b10-q4 $M TB_KV=q4_0 -- bash -c "$T"
date; tools/srv.sh b10-f16-c $M TB_KV=f16 -- bash -c "$T"
date
