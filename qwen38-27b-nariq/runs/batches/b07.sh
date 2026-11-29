# b07: repeat of the b05 winner (both, n8, p-min 0.75) with thinking on everywhere; p-min 0.6 / 0.9 and n6 around it; ngram-only control for thinking on.
set -u
cd "$(dirname "$0")/../.."
t() { l=$1; shift; tools/srv.sh "$l" VARIANT=2.5 NQ_CTX=16384 NQ_KV=f16 "$@" -- bash -c \
  "python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --depths 0 && python3 -I tools/srvtest.py --label $l --reps 0 --depths '' --edit 4 --max 512 && { [ -z $THINK ] || python3 -I tools/srvtest.py --label $l-think --think on --reps 6 --max 512 --depths 0; }; tools/mem.sh $l"; }
THINK=1
t b07-both-n8-a NQ_SPEC=both NQ_DRAFT_N=8
t b07-both-n8-p09 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT_PMIN=0.9
t b07-both-n8-p06 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT_PMIN=0.6
t b07-both-n6 NQ_SPEC=both NQ_DRAFT_N=6
t b07-ngram NQ_SPEC=ngram
t b07-both-n8-b NQ_SPEC=both NQ_DRAFT_N=8
