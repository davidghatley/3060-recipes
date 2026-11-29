# b05: draft length / p-min sweep with ngram-mod + 0.8B draft ("both"), 2.5 bpw, 16k f16. Control = both n4 (b04).
# Thinking off (code-0k x6, edit x4), plus thinking on (code-0k x6 x512) for the control and the best guess.
set -u
cd "$(dirname "$0")/../.."
t() { l=$1; shift; tools/srv.sh "$l" VARIANT=2.5 NQ_CTX=16384 NQ_KV=f16 "$@" -- bash -c \
  "python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --depths 0 && python3 -I tools/srvtest.py --label $l --reps 0 --depths '' --edit 4 --max 512 && { [ -z $THINK ] || python3 -I tools/srvtest.py --label $l-think --think on --reps 6 --max 512 --depths 0; }; tools/mem.sh $l"; }
THINK=1; t b05-both-n4-a NQ_SPEC=both NQ_DRAFT_N=4; THINK=
t b05-both-n8 NQ_SPEC=both NQ_DRAFT_N=8
THINK=1; t b05-both-n8-p0 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT_PMIN=0; THINK=
t b05-both-n12 NQ_SPEC=both NQ_DRAFT_N=12
t b05-both-n16-p0 NQ_SPEC=both NQ_DRAFT_N=16 NQ_DRAFT_PMIN=0
t b05-both-n4-b NQ_SPEC=both NQ_DRAFT_N=4
