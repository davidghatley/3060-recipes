# b14: 2.5 long (ngram-mod, q4_0 K/V, 112k, ub 256), part 1: prefill 8k / 32k / 92% and decode at d0 and 92%.
set -u
cd "$(dirname "$0")/../.."
tools/srv.sh b14-25-long VARIANT=2.5 NQ_PROFILE=long -- bash -c \
  "python3 -I tools/srvtest.py --label b14-25-long --reps 6 --max 256 --pp 8000,32000,105513 --depths 0,105513; tools/mem.sh b14-25-long"
